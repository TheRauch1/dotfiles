#!/usr/bin/env bash
# prefix p: fuzzy-pick a git project under ~/dev (or $IDE_PROJECTS; worktrees, whose
# .git is a file, count too), or a workspace file (*.cockpit, several repos in
# one tab), and open it.
# Any other folder works too: Ctrl-o switches the list to every folder in your
# home (and back), or type a path (/..., ~/...) and press Enter. Its agent
# starts there like in a project, except in your home itself, a folder that
# holds it, or one of its dot-folders (agent-run refuses those).
. "$(dirname "$0")/lib.sh"
root=${IDE_PROJECTS:-$HOME/dev}
projects() {
  if command -v fd >/dev/null; then
    fd -H -t d -t f -d 3 --prune '^\.git$' "$root" -x dirname {} 2>/dev/null
  else
    find "$root" -maxdepth 3 -name .git \( -type d -o -type f \) -prune 2>/dev/null | xargs -n1 dirname
  fi | sort -u | sed "s|^$HOME/|~/|"
  # Workspaces first would hide repos while typing; list them after.
  find "$root" -maxdepth 3 -name '*.cockpit' -type f 2>/dev/null | sort | sed "s|^$HOME/|~/|"
}
# Every folder in your home, but not its dot-folders or what .gitignore files
# leave out (node_modules, build output).
folders() {
  if command -v fd >/dev/null; then
    fd -t d . "$HOME" 2>/dev/null
  else
    find "$HOME" -mindepth 1 \( -name '.*' -o -name node_modules \) -prune -o -type d -print 2>/dev/null
  fi | sed "s|/$||; s|^$HOME/|~/|"
}
case ${1:-} in
  --projects) projects; exit ;;
  --folders) folders; exit ;;
esac

self="$IDE_HOME/$(basename "$0")"
if command -v fzf >/dev/null; then
  # Ctrl-o: the prompt says which list is showing; transform flips it.
  flip="[[ \$FZF_PROMPT == project* ]] \
    && echo 'change-prompt(folder> )+reload(\"$self\" --folders)' \
    || echo 'change-prompt(project> )+reload(\"$self\" --projects)'"
  out=$(projects | fzf --prompt 'project> ' --height 100% --reverse --no-info \
    --header 'Ctrl-o: any folder / projects · or type a path (/…, ~/…) and Enter' \
    --print-query --with-shell 'bash -c' --bind "ctrl-o:transform:$flip")
  status=$?
  # 0: picked, 1: nothing matches (what you typed may be a path); else Esc.
  ((status == 0 || status == 1)) || exit 0
  query=$(sed -n 1p <<<"$out")
  pick=$(sed -n 2p <<<"$out")
  # A path you typed that exists wins over whatever it happens to match.
  typed=${query/#\~/$HOME}
  if [[ $query == /* || $query == "~"* ]] && [[ -d $typed || ($typed == *.cockpit && -f $typed) ]]; then
    pick=$query
  fi
else
  mapfile -t items < <(projects)
  items+=("another folder (type its path)")
  PS3='project> '
  select pick in "${items[@]}"; do break; done
  if [[ ${pick:-} == "another folder"* ]]; then read -e -r -p 'folder: ' pick; fi
fi
[[ -n ${pick:-} ]] || exit 0
pick=${pick/#\~/$HOME}
if [[ ! -e $pick ]]; then
  echo "No such folder: $pick (any key closes)"
  read -rsn1
  exit 1
fi
exec "$IDE_HOME/open-project.sh" "$pick"
