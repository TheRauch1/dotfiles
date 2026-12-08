#!/usr/bin/env bash
# prefix ?: the keys (KEYS), then the ones overlays add to ide
# (~/.config/dotfiles.d/<name>/ide.KEYS, next to their ide.tmux.conf).
cat "$(dirname "$0")/KEYS"
for f in "${DOTFILES_D:-$HOME/.config/dotfiles.d}"/*/ide.KEYS; do
  [[ -f $f ]] && cat "$f"
done
printf '\n  (press any key)'
read -rsn1
