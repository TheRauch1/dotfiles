# Shell setup, sourced from ~/.bashrc and ~/.zshrc (setup.sh adds the line).
# The commands themselves (dev, ide, pd) are scripts in ../bin, linked to
# ~/.local/bin.

export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$HOME/.local/go/bin:$HOME/go/bin:$PATH"
export COLORTERM=truecolor
export EDITOR=nvim
export VISUAL=nvim

# Small habits that don't deserve a command of their own.
alias f='fzf'
alias gp='git pull'

# A terminal the server doesn't know (e.g. Ghostty's xterm-ghostty over SSH)
# breaks tmux, nvim and tput. Fall back to a common one; colors stay 24-bit
# via COLORTERM. Better: install the terminfo once, from the client:
#   infocmp -x xterm-ghostty | ssh host -- tic -x -
if [ -n "$TERM" ] && command -v infocmp >/dev/null 2>&1 && ! infocmp "$TERM" >/dev/null 2>&1; then
  export TERM=xterm-256color
fi

# Nix profile, session variables and atuin, where home-manager doesn't own
# the shell files (dotfiles.shell = "rc-line"; written by nix/home.nix).
[ -f ~/.config/dotfiles/hm.sh ] && . ~/.config/dotfiles/hm.sh

# zoxide, if the importer installed it: `z <part of a path>` jumps to a
# directory you have been in, `zi` picks one with fzf. (Projects in the
# cockpits: prefix p / SPC p p.)
if command -v zoxide >/dev/null 2>&1; then
  case $- in
    *i*)
      if [ -n "${ZSH_VERSION-}" ]; then
        eval "$(zoxide init zsh)"
      elif [ -n "${BASH_VERSION-}" ]; then
        eval "$(zoxide init bash)"
      fi
      ;;
  esac
fi

# Overlays (~/.config/dotfiles.d/<name>/shell.sh), see README "Overlays".
for f in $(find -L "${DOTFILES_D:-$HOME/.config/dotfiles.d}" -mindepth 2 -maxdepth 2 -name shell.sh 2>/dev/null | sort); do
  . "$f"
done
