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

case $- in
  *i*)
    # zsh: behave like bash where it differs by default. Emacs keys even
    # though EDITOR is nvim; `# comments` on the command line; a `?` or `*`
    # that matches no file stays as typed (URLs) instead of an error;
    # Ctrl / Alt + arrows stop at each / of a path.
    if [ -n "${ZSH_VERSION-}" ]; then
      bindkey -e
      setopt INTERACTIVE_COMMENTS NO_NOMATCH
      WORDCHARS='*?_-.[]~&;!#$%^(){}<>'
    fi

    # Up / Down: the earlier commands that start with what you typed (type
    # `git c`, then Up), all of them on an empty line. Ctrl-R searches the
    # whole history (atuin). Ctrl or Alt + Left / Right jump a word (bash:
    # /etc/inputrc already does).
    if [ -n "${ZSH_VERSION-}" ]; then
      autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
      zle -N up-line-or-beginning-search
      zle -N down-line-or-beginning-search
      bindkey '^[[A' up-line-or-beginning-search
      bindkey '^[OA' up-line-or-beginning-search
      bindkey '^[[B' down-line-or-beginning-search
      bindkey '^[OB' down-line-or-beginning-search
      bindkey '^[[1;5C' forward-word
      bindkey '^[[1;5D' backward-word
      bindkey '^[[1;3C' forward-word
      bindkey '^[[1;3D' backward-word
      bindkey '^[[H' beginning-of-line
      bindkey '^[[F' end-of-line
      bindkey '^[[3~' delete-char
    elif [ -n "${BASH_VERSION-}" ]; then
      bind '"\e[A": history-search-backward'
      bind '"\eOA": history-search-backward'
      bind '"\e[B": history-search-forward'
      bind '"\eOB": history-search-forward'
    fi

    # Tab: upper / lower case don't matter (and - is the same as _), and
    # the choices show on the first Tab, not the second. zsh: as a menu,
    # the arrows move through it, Enter takes one.
    if [ -n "${ZSH_VERSION-}" ]; then
      zstyle ':completion:*' matcher-list 'm:{a-zA-Z-_}={A-Za-z_-}'
      zstyle ':completion:*' menu select
      # The grey suggestion as you type: only a command from your history
      # that can work here (a folder that exists, a git branch you have,
      # ...), else what Tab would complete. How: shell/suggest.zsh.
      [ -f ~/.config/dotfiles/suggest.zsh ] && . ~/.config/dotfiles/suggest.zsh
    elif [ -n "${BASH_VERSION-}" ]; then
      bind 'set completion-ignore-case on'
      bind 'set completion-map-case on'
      bind 'set show-all-if-ambiguous on'
      bind 'set colored-completion-prefix on'
      bind 'set mark-symlinked-directories on'
    fi

    # fzf: Ctrl-T puts a file you pick (from here down) where the cursor
    # is, Alt-C goes into a folder you pick. fd lists them, so what
    # .gitignore leaves out stays out. Ctrl-R stays atuin's: fzf leaves it
    # alone when FZF_CTRL_R_COMMAND is set but empty.
    if command -v fzf >/dev/null 2>&1; then
      FZF_CTRL_R_COMMAND=
      if command -v fd >/dev/null 2>&1; then
        FZF_CTRL_T_COMMAND='fd --hidden --follow --exclude .git'
        FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
      fi
      if [ -n "${ZSH_VERSION-}" ]; then
        # Only with a line editor (not `zsh -i -c`, which some tools run).
        if [[ -z ${ZSH_EXECUTION_STRING-} ]]; then eval "$(fzf --zsh)"; fi
      elif [ -n "${BASH_VERSION-}" ]; then
        eval "$(fzf --bash)"
      fi
    fi

    # The window title, "user@host: folder", as the plain prompt set it;
    # starship's prompt (shell/starship.toml) doesn't.
    _dotfiles_title() {
      case $PWD in
        "$HOME" | "$HOME"/*) set -- "~${PWD#"$HOME"}" ;;
        *) set -- "$PWD" ;;
      esac
      set -- "$1" "${HOSTNAME:-${HOST-}}"
      printf '\033]0;%s@%s: %s\007' "${USER-}" "${2%%.*}" "$1"
    }
    if [ -n "${ZSH_VERSION-}" ]; then
      precmd_functions+=(_dotfiles_title)
    else
      starship_precmd_user_func=_dotfiles_title
    fi
    ;;
esac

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
