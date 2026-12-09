#!/usr/bin/env bash
# Set up a fresh Omarchy install.
#
#   ./bootstrap.sh              run every task in TASKS, in order
#   ./bootstrap.sh <task>...    run only these tasks, e.g. ./bootstrap.sh dotfiles
#
# Each task is a function below. To stop using one, comment it out in TASKS.
# To add one, write a function and list it. Every task is safe to re-run.

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TASKS=(
  # --- Install tools and apps ---
  base
  dev
  desktop
  # virt

  # --- Configure ---
  ssh_keys          # first, so the repos below can be cloned over SSH
  zsh_setup         # before dotfiles, which links into ~/.oh-my-zsh/custom
  dotfiles
  omarchy           # everything that calls omarchy-* commands
  croatian_eid      # after omarchy, which installs Chrome
  locale_setup
  system_files      # copies system/ into /etc

  # --- Clone repos ---
  repos_personal

  # --- Work tools and configs ---
  work
)

# Work tools and configs. It's cloned to ~/work/setup and its bootstrap.sh is run.
WORK_REPO="git@github.com:amahran/work-b.git"

# ---------------------------------------------------------------- helpers

bold() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
die() { printf '\033[31m%s\033[0m\n' "$*" >&2; exit 1; }

# Install packages from the repos or the AUR (skips what's installed).
pkgs() { yay -S --needed --noconfirm "$@"; }

# clone <git url> <path under ~>
clone() {
  if [[ -d $HOME/$2/.git ]]; then
    echo "  exists  ~/$2"
  else
    git clone --recurse-submodules "$1" "$HOME/$2"
  fi
}

# ---------------------------------------------------------------- install

# already shipped with Omarchy:
# git curl unzip ripgrep fd fzf bat jq tldr zoxide man-db wl-clipboard
# tmux base-devel neovim tree-sitter-cli
# docker docker-compose docker-buildx
# sudo systemctl enable --now docker.socket
base() {
  bold "Base tools and fonts"
  pkgs stow age tree man-pages 7zip pv \
    otf-monaspace-nerdfonts

  # Build the man page index now; man-db.timer skips itself on battery, which
  # leaves `man -k` (nvim's <leader>sm) with nothing to search.
  sudo mandb --quiet

  # yazi and its support tools
  pkgs yazi chafa
}

dev() {
  bold "Development (Neovim toolchain, LSP prerequisites, debugger, direnv)"
  pkgs cmake ninja gdb srecord
  # clang ships clangd (C/C++ LSP for nvim). Omarchy's installer used to bring
  # it, but its package list no longer does.
  pkgs clang llvm cppcheck doxygen
  pkgs github-cli
  # Per-folder environment (.envrc); hooked into zsh by the direnv oh-my-zsh plugin
  pkgs direnv

  # `vi` opens nvim (system-wide, so sudo and other tools get it too)
  sudo ln -sfn /usr/bin/nvim /usr/local/bin/vi
}

desktop() {
  bold "Desktop apps"
  pkgs zathura zathura-pdf-mupdf claude-desktop \
    v4l-utils # v4l-utils: for link2c-static-frame.sh (Insta360 Link 2C)
  pkgs bitwarden pdfarranger gnome-calculator
  # chromium: a second browser beside Chrome (Omarchy no longer installs it)
  pkgs chromium
  # Microsoft fonts (AUR), so Office documents render with their own fonts
  pkgs ttf-ms-fonts

  # nordvpn
  pkgs nordvpn-bin
  sudo systemctl enable --now nordvpnd.service
  sudo usermod -aG nordvpn "$USER"

  # Smartcard readers (German eAT / Croatian eOI)
  # (pcsc_scan from pcsc-tools shows the reader and whether a card is in it)
  pkgs pcsclite ccid pcsc-tools
  sudo systemctl enable --now pcscd.socket
  # German eAT (Aufenthaltstitel) online ID
  pkgs ausweisapp

  # Scanning (Brother MFC-L2860DWE over the network). NAPS2 has its own eSCL
  # driver; sane-airscan makes the scanner show up under its SANE driver too.
  pkgs naps2-bin sane-airscan
  # OCR for scanned PDFs (ocrmypdf is AUR), with German text recognition
  pkgs ocrmypdf tesseract-data-deu
}

virt() {
  bold "Virtual machines"
  pkgs libvirt qemu-full virt-manager virt-viewer dnsmasq edk2-ovmf dmidecode
  sudo systemctl enable --now libvirtd.service
  sudo usermod -aG libvirt "$USER"
}

# ---------------------------------------------------------------- configure

locale_setup() {
  bold "Locale (English, UK dates, A4, metric)"
  # en_US has US Letter paper, which GTK print dialogs default to over the
  # printer's own A4. en_GB: dd/mm/yyyy with English names, A4, metric.
  if ! locale -a | grep -qx en_GB.utf8; then
    sudo sed -i 's/^#en_GB.UTF-8 UTF-8/en_GB.UTF-8 UTF-8/' /etc/locale.gen
    sudo locale-gen
  fi
  # Replaces /etc/locale.conf, so LANG has to be repeated. Takes effect at the
  # next login.
  sudo localectl set-locale LANG=en_US.UTF-8 \
    LC_TIME=en_GB.UTF-8 LC_PAPER=en_GB.UTF-8 LC_MEASUREMENT=en_GB.UTF-8
  echo "  set dates, paper and units to en_GB"
}

# Croatian eID card (eOI), for e-Građani and other logins through idp.akd.hr.
# Certilia maintains certiliamiddleware in the AUR (its .deb, repackaged), so
# `omarchy update` keeps it current. It adds AKD's CAs to the system trust
# store, TEST ones included; system_files distrusts those (system/etc/
# ca-certificates/trust-source/blocklist). Chrome and Chromium need its PKCS#11
# library; without it the site says no valid certificate was chosen. Loaded into Chrome directly, though, the library
# crashes Chrome whenever the card is removed or loses contact. So the p11-kit
# user server loads it (drop-in in eid/), and Chrome gets p11-kit's client
# module, which reaches the card over a socket. Insert the card before starting
# Chrome: if Chrome starts without it, restart Chrome once the card is in.
croatian_eid() {
  bold "Croatian eID (eOI)"
  # Our own repackage of the same .deb, used before the AUR package existed.
  # Both hold the same files, so the old one goes first (its dependencies stay).
  if pacman -Q certilia-middleware &>/dev/null; then
    sudo pacman -R --noconfirm certilia-middleware
  fi
  pkgs certiliamiddleware

  "$DOTFILES/stow.sh" eid
  systemctl --user daemon-reload
  systemctl --user enable p11-kit-server.socket
  # Restart to pick up a changed drop-in. The server deletes the socket file
  # when it stops, so the socket unit is restarted after it to bring it back.
  systemctl --user stop p11-kit-server.service
  systemctl --user restart p11-kit-server.socket

  local nssdb="$HOME/.pki/nssdb" lib=/usr/lib/pkcs11/p11-kit-client.so
  if [[ ! -f $nssdb/cert9.db ]]; then
    install -d -m 700 "$nssdb"
    certutil -N -d "sql:$nssdb" --empty-password
  fi
  # An earlier version of this task loaded the Certilia library into Chrome.
  if modutil -dbdir "sql:$nssdb" -list | grep -q "library name: /opt/certiliamiddleware/"; then
    modutil -dbdir "sql:$nssdb" -force -delete "Certilia eOI"
  fi
  if modutil -dbdir "sql:$nssdb" -list | grep -q "library name: $lib"; then
    echo "  ok      registered in ~/.pki/nssdb"
  else
    # FRIENDLY: Chrome can list the card's certificates before asking for the PIN.
    modutil -dbdir "sql:$nssdb" -force -add "Certilia eOI (p11-kit)" -libfile "$lib" -mechanisms FRIENDLY
    echo "  registered in ~/.pki/nssdb (restart Chrome)"
  fi
}

# System config files. system/ mirrors /, and each file is copied (not linked)
# to the same path, since stow only links into ~.
system_files() {
  bold "System config files"
  local src dst trust_changed=0
  if [[ ! -d $DOTFILES/system ]]; then
    echo "  none"
    return
  fi
  while IFS= read -r -d '' src; do
    dst="/${src#"$DOTFILES/system/"}"
    if sudo cmp -s "$src" "$dst"; then
      echo "  ok      $dst"
    else
      sudo install -D -m 644 "$src" "$dst"
      echo "  copied  $dst"
      if [[ $dst == /etc/ca-certificates/* ]]; then trust_changed=1; fi
    fi
  done < <(find "$DOTFILES/system" -type f -print0)
  if ((trust_changed)); then
    sudo update-ca-trust
    echo "  updated the system trust store"
  fi
  # logind.conf.d changes need `sudo systemctl reload systemd-logind` or a
  # reboot (restarting logind would end the session).
}

ssh_keys() {
  bold "SSH keys"
  # secrets/ssh.tar.age holds the keys (see README, Secrets). Existing files are
  # kept.
  local f="$DOTFILES/secrets/ssh.tar.age"
  install -d -m 700 "$HOME/.ssh"
  if [[ -f $f ]]; then
    age -d "$f" | tar -C "$HOME" -x --skip-old-files
  else
    echo "  skipped: secrets/ssh.tar.age not found"
  fi

  # Push over SSH from now on (cloning stays on HTTPS).
  git -C "$DOTFILES" remote set-url --push origin git@github.com:amahran/.dotfiles.git
  git -C "$DOTFILES/nvim/.config/nvim" remote set-url --push origin git@github.com:amahran/nvim.git 2>/dev/null || true
}

dotfiles() {
  bold "Dotfiles"
  git -C "$DOTFILES" submodule update --init --recursive
  "$DOTFILES/stow.sh" # the list of stowed folders is in stow.sh
}

zsh_setup() {
  bold "zsh + oh-my-zsh"
  pkgs zsh
  if [[ ! -f $HOME/.oh-my-zsh/oh-my-zsh.sh ]]; then
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
  fi
  sed -i 's/^plugins=(.*)/plugins=(git zsh-autosuggestions fzf zoxide direnv)/' "$HOME/.zshrc"

  if [[ $(getent passwd "$USER" | cut -d: -f7) == /usr/bin/zsh ]]; then
    echo "  already zsh"
  else
    chsh -s /usr/bin/zsh
  fi
}

# Everything that goes through Omarchy's own installers and settings. On another
# distro, replace this task.
omarchy() {
  bold "Omarchy apps and settings"
  command -v omarchy-pkg-add >/dev/null ||
    die "Omarchy not found. Install it first, or drop the omarchy task from TASKS."

  # Omarchy's LazyVim plugins (seeded from /etc/skel); the stowed nvim config
  # uses vim.pack, so nothing reads them.
  rm -rf "$HOME/.local/share/nvim/lazy" "$HOME/.local/state/nvim/lazy"

  # Chrome
  pacman -Qq google-chrome &>/dev/null || omarchy-install-browser chrome
  omarchy-default-browser chrome
  # Ghostty as the terminal. After `dotfiles`, so the stowed ghostty config is kept.
  omarchy-install-terminal ghostty

  # VS Code. Omarchy's installer overwrites settings.json, so only run it once.
  pacman -Qq visual-studio-code-bin &>/dev/null || omarchy-install-editor-vscode

  # Nautilus as the file manager, beside Omarchy's Folio. Both packages ship
  # /usr/share/dbus-1/services/org.freedesktop.FileManager1.service, so pacman
  # needs --overwrite for it; the stowed copy in ~/.local/share (nautilus/)
  # decides which one answers. Super + Shift + F is rebound in bindings.lua.
  # sushi is the Space quick preview; nautilus-python runs Omarchy's LocalSend
  # and transcode menu entries (~/.local/share/nautilus-python/extensions).
  pacman -Qq nautilus sushi nautilus-python &>/dev/null ||
    sudo pacman -S --needed --noconfirm \
      --overwrite /usr/share/dbus-1/services/org.freedesktop.FileManager1.service \
      nautilus sushi nautilus-python
  xdg-mime default org.gnome.Nautilus.desktop inode/directory
}

# ---------------------------------------------------------------- repos

repos_personal() {
  bold "Personal repos"
  mkdir -p "$HOME/personal"
  # clone git@github.com:amahran/<repo>.git personal/<repo>
}

# ---------------------------------------------------------------- work

work() {
  bold "Work setup"
  if [[ -z $WORK_REPO ]]; then
    echo "  skipped: WORK_REPO is not set in bootstrap.sh"
    return
  fi
  clone "$WORK_REPO" work/setup
  "$HOME/work/setup/bootstrap.sh"
}

# ----------------------------------------------------------------

((EUID != 0)) || die "Run as your normal user, not root."

(($#)) || set -- "${TASKS[@]}"
for task in "$@"; do
  declare -F "$task" >/dev/null || die "Unknown task: $task"
  "$task"
done

bold "Done: $*"
echo "Reboot so group changes (docker needs a reboot) and the new configs take effect."
