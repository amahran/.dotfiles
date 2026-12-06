# Personal zsh settings. oh-my-zsh loads every *.zsh in its custom/ folder.

path+=(~/.local/scripts)   # tmux-sessionizer, tmux-cht.sh, ... (from bin/)

alias cd=z
alias cdi=zi

# yazi: `y` opens yazi and cds into the directory you quit in
y() {
  local tmp="$(mktemp -t yazi-cwd.XXXXXX)" cwd
  yazi "$@" --cwd-file="$tmp"
  cwd="$(<"$tmp")"
  [[ -n $cwd && $cwd != $PWD ]] && builtin cd -- "$cwd"
  rm -f -- "$tmp"
}

# Open a TODO file in nvim
todo() {
  local file=$(find ~/work/todo ~/personal/todo -type f 2>/dev/null | fzf)
  [[ -n $file ]] && nvim "$file"
}

bindkey -s '^f' 'tmux-sessionizer\n'   # Ctrl+F
bindkey -s '\ee' 'todo\n'              # Alt+E

# Inside tmux, tag the pane with the SSH destination (user@host) while ssh runs,
# so the tmux status bar can show it (see @ssh_host in tmux.conf).
if [[ -n $TMUX ]]; then
  ssh() {
    local dest
    dest=$(command ssh -G "$@" 2>/dev/null |
      awk '$1=="user"{u=$2} $1=="host"{h=$2} END{if (h) print u "@" h}')
    [[ -z $dest ]] && { command ssh "$@"; return }
    tmux set -p -t "$TMUX_PANE" @ssh_host "$dest"
    {
      command ssh "$@"
    } always {
      tmux set -pu -t "$TMUX_PANE" @ssh_host
    }
  }
fi
