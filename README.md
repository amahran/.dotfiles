# dotfiles (Omarchy)

My configs and setup scripts for an [Omarchy](https://omarchy.org) machine.
This replaces the old Ansible playbook: Omarchy now provides the base system
(Hyprland, bar, terminal, Docker, firewall, fonts, ...), and this repo only
adds what's personal on top.

| Path | What it is |
|---|---|
| `bootstrap.sh` | One-command setup: a list of tasks (install, configure, clone repos) |
| `encrypt.sh` | Re-encrypts `secrets/` from the live files after you change or rotate keys |
| `stow.sh` | Links the configs into `~` with GNU Stow, backing up whatever is in the way |
| `zsh/ git/ tmux/ ghostty/ yazi/ zathura/ mbake/ direnv/ bin/ nvim/` | Stow packages for portable configs |
| `hypr/` | Hyprland overrides (`bindings/input/looknfeel/autostart/workspaces.lua`). `monitors.lua` is left to Omarchy |
| `omarchy/` | Omarchy hook that reports config changes after `omarchy update` |
| `folio/` | Folio plugin that lists the `smb://`/`sftp://` bookmarks in a Servers section of the sidebar (Folio's Pinned section shows only local folders). Linked as a whole folder, since Folio runs plugin commands only from inside the plugin's own folder |
| `nautilus/` | Makes Nautilus, not Omarchy's Folio, answer "show in folder" requests (a D-Bus service file read before the system one), and puts GTK's Open/Save dialogs back in place of Folio's (`hyprland-portals.conf`). The `omarchy` task installs Nautilus and makes it the default for folders |
| `claude-desktop/` | Launch flags for Claude Desktop: points it at GNOME Keyring, which Electron can't detect under Hyprland |
| `mise/` | Global mise tools (`glab`, `node`). Omarchy's agent wrappers also run `mise use -g`, so what they add shows up as a diff here |
| `wireplumber/` | Audio device rules: hides the Scarlett Solo's Input 2 (Inst/Line), which Omarchy's audio panel lists under the same name as the mic input |
| `system/` | Files for outside `~`, mirroring `/`: today AKD's TEST certificate authorities, listed as distrusted (see 4.7). The `system_files` task copies them with sudo (not stowed) |
| `eid/` | Stow package for the Croatian eID: a p11-kit server drop-in that hosts the card library outside Chrome. Stowed by the `croatian_eid` task, not by `stow.sh` |

`vim/` (a plain vim config) is kept for machines without nvim but is **not**
stowed. The old i3/X-era configs are in git history.

---

## 1. Before you start

- Omarchy is installed and you went through the first-boot wizard.
- Windows still boots: pick it once from the Limine menu. If it's missing, run
  `sudo limine-scan` and follow the prompts.
- Wi-Fi is connected.
- You know the passphrases for the files in `secrets/` (see *Secrets* below).

Secure Boot stays **off** — Omarchy requires that.

## 2. Get this repo

Open a terminal (`Super + Return`) and run:

```bash
git clone --recurse-submodules -b omarchy https://github.com/amahran/.dotfiles.git ~/.dotfiles
cd ~/.dotfiles
```

HTTPS is used on purpose: the SSH keys don't exist yet. The `ssh_keys`
task switches the push URL to SSH later.

## 3. Run the bootstrap

```bash
./bootstrap.sh
```

It asks for your sudo password and the `secrets/` passphrases, then runs every task
in the `TASKS` list at the top of `bootstrap.sh`, in order:

- **Install tools and apps** — `tools_base`, `tools_dev`, `tools_desktop`,
  `tools_virt`, `tools_nordvpn`, `tools_smartcard` (these three also enable
  their services and groups).
- **Configure** — `ssh_keys` (decrypts the keys in `secrets/ssh.tar.age` into
  `~/.ssh`; `~/.ssh/config` itself is stowed from `ssh/`), `oh_my_zsh` (see
  4.9), `dotfiles` (nvim submodule + `stow.sh`, which
  moves Omarchy's versions of the same files to `~/.dotfiles-backup/<timestamp>/`;
  preview with `./stow.sh --check`), `omarchy` (everything done through
  Omarchy's own commands: Chrome, Ghostty, VS Code, sudoless Docker),
  `croatian_eid` (installs Certilia's `certiliamiddleware` from the AUR, runs its PKCS#11
  library in the p11-kit user server, and registers p11-kit's client module in
  Chrome's `~/.pki/nssdb`; see 4.7), `locale_setup` (keeps English but uses en_GB for dates, paper size and
  units: dd/mm/yyyy, A4, metric; print dialogs otherwise default to US
  Letter), `system_files` (copies `system/` into `/` and refreshes the
  trust store when a certificate file changed). Existing
  SSH files are never overwritten.
- **Clone repos** — `repos_personal`.
- **Work** — `work` clones the private repo set in `WORK_REPO` to
  `~/work/setup` and runs its own `bootstrap.sh`. Everything for the current
  job (tools, secrets, VPN, services, configs, repos) lives there, not in this
  public repo. It can add shell config as `~/.oh-my-zsh/custom/*.zsh` (oh-my-zsh
  loads those automatically) and the git
  identity as `~/.gitconfig-work` (used for repos under `~/work/`).

Run single tasks by name, e.g. `./bootstrap.sh dotfiles` or
`./bootstrap.sh work`.

To change what runs, edit `TASKS`: comment out a task to skip it, or write a
new function and add it. When you change jobs, point `WORK_REPO` at the new
job's private repo (or leave it empty).

Then **log out and back in** (`Super + Escape` → Log out) so the new groups,
the zsh login shell and the Hyprland bindings are all picked up.

## 4. Manual steps after the bootstrap

### 4.1 Check the basics
```bash
ssh -T git@github.com          # GitHub accepts your key
git -C ~/.dotfiles remote -v   # push URL is git@github.com:...
ls -l ~/.oh-my-zsh/custom/personal.zsh ~/.config/nvim ~/.config/hypr/bindings.lua   # all symlinks into ~/.dotfiles
```

### 4.2 Neovim
Start `nvim` once. `vim.pack` installs the plugins, then Mason installs the
LSP servers and formatters (clangd, pyright, lua_ls, neocmake, dockerls,
black, shfmt, cmakelang, mbake). Wait until Mason is done, restart nvim, and
run `:checkhealth`.

### 4.3 tmux
Start `tmux`. TPM clones itself on first start; press `Ctrl+a` then `I` to
install the plugins. Your prefix is still `Ctrl+a` (Omarchy's default config
used `Ctrl+Space`; yours replaced it).

### 4.4 Hyprland
Omarchy's `Super` bindings stay (`Super + F1` lists them).
`hypr/.config/hypr/bindings.lua` adds the i3 habits on top:

- `Super + h/j/k/l` focus and `Super + Shift + h/j/k/l` swap windows; the
  arrow keys keep working.
- `Super + Backspace` opens a terminal, `Super + D` the app launcher,
  `Alt + Shift + C` resets the Insta360 Link 2C to a static frame.

Omarchy keys these replace moved to:

| Omarchy action | Was | Now |
|---|---|---|
| Toggle window split | `Super + J` | `Super + Alt + J` |
| Keybindings | `Super + K` | `Super + F1` |
| Toggle workspace layout | `Super + L` | `Super + Alt + L` |
| Toggle window transparency | `Super + Backspace` | `Super + Alt + Backspace` |

Lock stays on Omarchy's `Super + Ctrl + L`. `autostart.lua` opens Chrome on
workspace 1, Ghostty on 3 and the Claude web app on 4 at login.

**Workspaces:** `workspaces.lua` (loaded from `bindings.lua`) turns off
Omarchy's per-monitor workspace numbering, so workspace 3 stays 3 on any
monitor and undocking doesn't shuffle them. To get Omarchy's way back, delete
the `require("hypr.workspaces")` line at the end of `bindings.lua`.

**Monitors:** set each screen's resolution, refresh rate, scale and position
in the Displays panel on the bar. Omarchy saves them per physical monitor (make,
model and serial, so the dock's changing `DP-n` names don't matter) in
`~/.local/state/omarchy/monitors/settings`, outside the dotfiles. It also sets
`GDK_SCALE` from them. `~/.config/hypr/monitors.lua` stays Omarchy's own file.

### 4.5 Chrome
Open Chrome and sign in.

Don't set a DNS provider under Omarchy's *Setup → Network → DNS* if you use
a VPN with its own DNS: that writes a global override that also replaces the
VPN's DNS servers.

### 4.6 NordVPN
```bash
nordvpn login
```

### 4.7 Smartcard readers
`pcscd` is enabled. Plug in the reader (or use the laptop's built-in slot) and
check it with `pcsc_scan`. Install AusweisApp if you need the German eID.

**Croatian eID (eOI):** after `./bootstrap.sh croatian_eid`, insert the card,
then start Chrome, and log in at e-Građani; Chrome asks you to pick the
Identification certificate, then for its PIN. Chrome only sees the card if it
was in the reader when Chrome started, so restart Chrome if you inserted it
later. The card library runs in `p11-kit-server.service`, not in Chrome,
because it crashes whatever process hosts it when the card is removed (check
with `journalctl --user -u p11-kit-server`). Certilia Client (in the app
launcher) shows the card and its certificates and changes PINs. If the site still
says no valid certificate was chosen, the card's certificates may not be
activated or may be suspended or revoked: check them in the eOI portal
(eoi.akd.hr). The middleware comes from Certilia's own AUR package,
`certiliamiddleware`, so `omarchy update` keeps it current. That package also
adds AKD's certificate authorities to the system trust store, five TEST ones
included. Those can sign a certificate for any website, so
`system/etc/ca-certificates/trust-source/blocklist/` lists them as distrusted;
the card login doesn't need them. Check with
`trust list --filter=blocklist | grep -i test`.

### 4.8 Optional
- **Docker without sudo:** Omarchy deliberately keeps you out of the `docker`
  group (it's equivalent to root). The `omarchy` task opts in anyway
  (*Setup → Security → Sudoless Docker*); it needs a reboot. Undo it with
  `omarchy-remove-security-sudoless-docker`.
- **VS Code:** installed by the `omarchy` task through `omarchy-install-editor-vscode`
  (Omarchy theme, libsecret keyring, self-update off).
- **SSH server:** off by default. *Setup → Security → SSHD* turns it on, opens
  the firewall, and disables password logins once a key is authorized.
- **Firmware:** *Update → Firmware* in the Omarchy menu.

### 4.9 zsh
The `oh_my_zsh` task runs the oh-my-zsh installer, which writes its default
`~/.zshrc` (not tracked here), then sets the plugins line to
`plugins=(git zsh-autosuggestions fzf zoxide direnv)` and makes zsh your shell.
Your own aliases, functions and key bindings are in
`zsh/.oh-my-zsh/custom/personal.zsh`, which oh-my-zsh loads automatically.
Update oh-my-zsh with `omz update`.

The `direnv` plugin hooks [direnv](https://direnv.net) (installed by `dev`)
into zsh: entering a folder with an `.envrc` loads its variables, leaving it
unloads them. A new or changed `.envrc` only runs after `direnv allow` in that
folder. The work repo uses this for `~/work/repos/.envrc` (API tokens for
scripts under `~/work/repos`), so no secrets live in shell rc files.
`direnv/.config/direnv/direnv.toml` keeps it quiet: no loading/unloading or
`export +VAR` lines, only errors (such as a blocked `.envrc`).

## 5. Living with it

- **Updates:** always `omarchy update` (or the update icon in the bar), never
  `pacman -Syu` / `yay -Syu`.
- **After an update:** the hook in `omarchy/` prints and notifies if the update
  changed a managed config. Omarchy writes *through* the stow symlinks, so
  the change shows up in this repo: review it with `git -C ~/.dotfiles diff`
  and keep it or `git checkout` it.
- **Don't run** `omarchy refresh <x>`, *Update → Config* or
  `omarchy reinstall configs` for configs you manage here. They overwrite
  them (with a `.bak` copy).
- **Add a package:** add it to the right `tools_*` function in `bootstrap.sh`
  and run that task, e.g. `./bootstrap.sh tools_dev`.
- **Add a config:** put it in a stow package folder (mirroring its path under
  `~`), add the package to `DEFAULT_PACKAGES` in `stow.sh` if it's new, run
  `./bootstrap.sh dotfiles`. For a file outside `~` (e.g. in `/etc`), put it
  under `system/` at its full path and run `./bootstrap.sh system_files`.
- **Never edit** `/usr/share/omarchy`. It belongs to the Omarchy package and is
  replaced on update.

## Secrets

Your SSH keys are kept in `secrets/`, encrypted with
[age](https://age-encryption.org) using a passphrase. The repo is public, so
use a long, random passphrase. `.gitignore` only lets `*.age` files in
`secrets/` be committed.

Create or update the archive (e.g. after rotating a key) with:

```bash
./encrypt.sh
```

It packs the files listed in `SSH_FILES` at the top of `encrypt.sh`
(`~/.ssh/github`, `github.pub`) into `secrets/ssh.tar.age`. Commit
the new file afterwards. `~/.ssh/config` isn't secret: it's a normal stowed
file in `ssh/.ssh/config`, so edit it and commit like any other config.

`./bootstrap.sh ssh_keys` decrypts it again (asking for the passphrase); if
the file is missing, the task is skipped. Work secrets belong in the private
work repo.

The old ansible-vault copies are still public, in github.com/amahran/ansible
and in this repo's history (`git/.gitconfig-work`), so rotate those SSH keys.
