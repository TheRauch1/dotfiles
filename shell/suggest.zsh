# zsh: the grey suggestion as you type (zsh-autosuggestions; Right or End
# takes it) is a command from your history that can work here: the newest
# one you ran in this folder, else anywhere, that passes the checks below.
# Ones that worked (or that you stopped with Ctrl-C) come before ones that
# failed; "command not found" never comes back. With none, the rest of the
# word Tab would complete, if that passes too.
#
# The checks only look (files, git's refs); they never run what they check.
# - The command exists: an alias, function, builtin, program on PATH, or a
#   file that can run (./build.sh).
# - cd / pushd / z: the folder exists from here (z: zoxide knows one).
# - cat, less, rm, ls, source, ...: the files exist. python / bash / node:
#   the script exists. Any other ./ ../ ~/ / path: its folder exists.
#   > file: its folder exists.
# - git: in a repo, a subcommand or alias git knows; switch / checkout /
#   merge / rebase / push to a branch (or commit) that exists; switch -c /
#   checkout -b / branch to one that doesn't yet; --continue / --abort only
#   while a merge, rebase, cherry-pick or am waits; stash pop with a stash;
#   pull / fetch / push to a remote you have, plain pull / push only with
#   an upstream; add / restore / rm files that exist or git tracks.
# - make, just, npm, cargo, nix, docker compose: in a project with the file
#   they need (Makefile, justfile, package.json, Cargo.toml, flake.nix,
#   compose.yaml, ...); a just recipe / npm script that exists.
# - oc, kubectl, helm: what the cluster has is only known by asking it (not
#   on every key), so only what's here: the files -f / -k / --values name
#   exist; oc project to a project you have used on the cluster you're
#   logged in to now, --context / use-context to a context, both as in
#   ~/.kube/config. Paths in a pod (oc rsh, exec) aren't checked.
# ssh, docker, echo, ...: their arguments aren't local paths, so only the
# command is checked.
#
# Sourced by rc.sh in interactive zsh.

# zsh-autosuggestions asks each _zsh_autosuggest_strategy_<name> in turn
# for $suggestion. Set at the first prompt: atuin's init, later in
# ~/.zshrc, puts its own unchecked one first.
_dotfiles_suggest_setup() {
  ZSH_AUTOSUGGEST_STRATEGY=(dotfiles)
  precmd_functions=(${precmd_functions:#_dotfiles_suggest_setup})
}
precmd_functions+=(_dotfiles_suggest_setup)

_zsh_autosuggest_strategy_dotfiles() {
  emulate -L zsh -o extended_glob
  local entry cmd
  local -a good bad
  unset _dotfiles_suggest_refs
  if (( $+commands[atuin] )); then
    # "<exit code> <command>", NUL after each, the newest last.
    local -a q=(atuin search --print0 --search-mode prefix --format '{exit} {command}')
    for entry in \
      ${(Oa)${(0)"$(ATUIN_QUERY=$1 $q --filter-mode directory --limit 30 2>/dev/null)"}} \
      ${(Oa)${(0)"$(ATUIN_QUERY=$1 $q --filter-mode global --limit 100 2>/dev/null)"}}
    do
      cmd=${entry#* }
      [[ $cmd == "$1"* ]] || continue
      (( ${good[(Ie)$cmd]} || ${bad[(Ie)$cmd]} )) && continue
      case ${entry%% *} in
        (0|-1|130|141|143) good+=($cmd) ;;  # worked, unknown, Ctrl-C, closed pipe, killed
        (126|127) ;;                        # not found, can't run
        (*) bad+=($cmd) ;;
      esac
    done
  else
    good=(${(M)${(v)history}:#"$1"*})
  fi
  for cmd in $good $bad; do
    if _dotfiles_suggest_ok $cmd 2>/dev/null; then
      typeset -g suggestion=$cmd
      return
    fi
  done
  # None: what Tab would complete (zsh-autosuggestions' own strategy, which
  # sets $suggestion), if that can work too (not git stash pop without a
  # stash).
  if (( $+functions[_zsh_autosuggest_strategy_completion] )); then
    _zsh_autosuggest_strategy_completion "$1"
    if [[ -n $suggestion ]] && ! _dotfiles_suggest_ok $suggestion 2>/dev/null; then
      typeset -g suggestion=
    fi
  fi
}

# Whether every command in $1 (split at ; && || | & and parentheses) can
# work here.
_dotfiles_suggest_ok() {
  emulate -L zsh -o extended_glob
  local w
  local -a part
  for w in "${(@z)1}" ';'; do
    case $w in
      (';'|'&&'|'||'|'|'|'|&'|'&'|'&!'|'&|'|';;'|';&'|';|'|'('|')'|'{'|'}'|'!')
        if (( $#part )); then
          _dotfiles_suggest_command "${part[@]}" || return 1
        fi
        part=() ;;
      (*) part+=("$w") ;;
    esac
  done
  return 0
}

# One command, as its words.
_dotfiles_suggest_command() {
  local cmd REPLY
  # What only starts the real command: NAME=value, sudo, env, if, then, ...
  while (( $# )); do
    case $1 in
      ([[:alpha:]_][[:alnum:]_]#=*) shift ;;
      (sudo|doas)
        shift
        while [[ $1 == -* ]]; do
          [[ $1 == -[ugCDprT] && $# -gt 1 ]] && shift  # their value
          shift
        done ;;
      (env)
        shift
        while [[ $1 == -* || $1 == [[:alpha:]_][[:alnum:]_]#=* ]]; do shift; done ;;
      (command|builtin|exec|noglob|nocorrect|nohup|time|if|then|else|elif|do|while|until) shift ;;
      (*) break ;;
    esac
  done
  (( $# )) || return 0
  cmd=$1
  shift
  # Loops, tests, $VAR, $(...): nothing to check without running them.
  [[ $cmd == ('(('*|'[['*|for|foreach|case|select|repeat|function|coproc) ]] && return 0
  _dotfiles_suggest_path $cmd || return 0
  cmd=$REPLY
  if [[ $cmd == */* ]]; then
    [[ -f $cmd && -x $cmd ]] || return 1
  else
    whence -- $cmd >/dev/null || return 1
  fi
  case ${cmd:t} in
    (cd|pushd) _dotfiles_suggest_cd "$@" ;;
    (z) _dotfiles_suggest_z "$@" ;;
    (git) _dotfiles_suggest_git "$@" ;;
    (make|just|npm|pnpm|yarn|bun|cargo|nix|nix-shell|nix-build|nixos-rebuild|home-manager|darwin-rebuild|docker|podman|docker-compose)
      _dotfiles_suggest_project ${cmd:t} "$@" ;;
    (oc|kubectl|helm) _dotfiles_suggest_kube ${cmd:t} "$@" ;;
  esac || return 1
  _dotfiles_suggest_files ${cmd:t} "$@"
}

# $1 as the shell would read it, in REPLY: quotes removed, a leading ~
# expanded. Fails for what only running it would tell: $VAR, $(...),
# globs, {a,b}, <(...), ~user.
_dotfiles_suggest_path() {
  [[ $1 == *[\$\`*?]* || $1 == *\[*\]* || $1 == *\{*,*\}* || $1 == [\<\>=]\(* ]] && return 1
  REPLY=${(Q)1}
  case $REPLY in
    ('~') REPLY=$HOME ;;
    ('~/'*) REPLY=$HOME/${REPLY#\~/} ;;
    ('~'*) return 1 ;;
  esac
  return 0
}

# The nearest file matching the pattern $1 in the folder $2 (default: here)
# or one above it, in REPLY.
_dotfiles_suggest_up() {
  local d=${${2:-$PWD}:a}
  local -a found
  while :; do
    found=($d/${~1}(N[1]))
    if (( $#found )); then
      REPLY=$found[1]
      return 0
    fi
    [[ $d == / ]] && return 1
    d=${d:h}
  done
}

# cd / pushd: the folder exists from here (or in $cdpath).
_dotfiles_suggest_cd() {
  local REPLY d
  while [[ $1 == -[qsLP]## ]]; do shift; done
  [[ $1 == -- ]] && shift
  (( $# == 1 )) || return 0                # home, or cd old new
  [[ $1 == (-|[+-]<->) ]] && return 0      # the last folder, the stack
  _dotfiles_suggest_path $1 || return 0
  [[ -d $REPLY ]] && return 0
  [[ $REPLY == (/|./|../)* ]] && return 1
  for d in $cdpath; do
    [[ -d $d/$REPLY ]] && return 0
  done
  return 1
}

# z (zoxide): a folder like cd, or one zoxide knows (not this one).
_dotfiles_suggest_z() {
  (( $+functions[__zoxide_z] && $+commands[zoxide] )) || return 0
  local REPLY
  (( $# )) || return 0
  if (( $# == 1 )) && _dotfiles_suggest_path $1; then
    [[ $REPLY == (-|[+-]<->) || -d $REPLY ]] && return 0
  fi
  zoxide query --exclude "$PWD" -- "${(@Q)@}" >/dev/null 2>&1
}

# git's branches, remote branches, tags and stash (refs/...), once.
_dotfiles_suggest_ref() {
  if (( ! ${+_dotfiles_suggest_refs} )); then
    typeset -ga _dotfiles_suggest_refs
    _dotfiles_suggest_refs=(${(f)"$(git for-each-ref --format='%(refname)' refs/heads refs/remotes refs/tags refs/stash 2>/dev/null)"})
  fi
  (( $# == 0 || ${_dotfiles_suggest_refs[(Ie)refs/$1]} ))
}

# What git switch takes: a branch, or one on a remote (git makes it here).
_dotfiles_suggest_branch() {
  local REPLY
  _dotfiles_suggest_path $1 || return 0
  [[ $REPLY == - ]] && return 0
  _dotfiles_suggest_ref heads/$REPLY && return 0
  local -a remote=(${(M)_dotfiles_suggest_refs:#refs/remotes/[^/]##/$REPLY})
  (( $#remote ))
}

# A commit: a branch, remote branch, tag, the last one (-), or what git
# rev-parse finds (HEAD~2, a hash, @{u}, v1^, ...).
_dotfiles_suggest_commit() {
  local REPLY
  _dotfiles_suggest_path $1 || return 0
  [[ $REPLY == (-|*..*) ]] && return 0
  _dotfiles_suggest_ref heads/$REPLY || _dotfiles_suggest_ref remotes/$REPLY ||
    _dotfiles_suggest_ref tags/$REPLY && return 0
  [[ $REPLY == (*[~^@:]*|HEAD|FETCH_HEAD|ORIG_HEAD|[[:xdigit:]](#c4,)) ]] || return 1
  git rev-parse -q --verify "$REPLY^{commit}" >/dev/null 2>&1
}

# A remote of this repo (or a URL / path).
_dotfiles_suggest_remote() {
  local REPLY
  _dotfiles_suggest_path $1 || return 0
  [[ $REPLY == *[:/.]* ]] && return 0
  local -a remotes=(${(f)"$(git remote 2>/dev/null)"})
  (( ${remotes[(Ie)$REPLY]} ))
}

# Files for git add / restore (they exist, or git tracks them) or git rm
# ($1 = tracked: git tracks them).
_dotfiles_suggest_gitfiles() {
  local only_tracked=$1 w REPLY
  local -a ask
  shift
  for w in "$@"; do
    _dotfiles_suggest_path $w || continue
    [[ $REPLY == :* ]] && continue         # :/ and other pathspec magic
    [[ -z $only_tracked && -e $REPLY ]] && continue
    ask+=($REPLY)
  done
  (( ! $#ask )) || git ls-files --error-unmatch -- $ask >/dev/null 2>&1
}

_dotfiles_suggest_git() {
  local sub w gitdir dashdash= REPLY
  local -a opts pos
  # Its own options, before the subcommand.
  while [[ $1 == -* ]]; do
    case $1 in
      (-C|--git-dir*|--work-tree*|--namespace*) return 0 ;;  # another repo
      (-c|--config-env) shift; (( $# )) && shift ;;
      (*) shift ;;
    esac
  done
  (( $# )) || return 0
  sub=${(Q)1}
  shift
  local -a known=(${(f)"$(git --list-cmds=main,others,alias,nohelpers 2>/dev/null)"})
  (( $#known && ! ${known[(Ie)$sub]} )) && return 1
  [[ $sub == (clone|init|help|version|config|ls-remote|archive) ]] && return 0
  gitdir=$(git rev-parse --git-dir 2>/dev/null) || return 1
  for w in "$@"; do
    if [[ -z $dashdash && $w == -?* ]]; then
      if [[ $w == -- ]]; then dashdash=1; else opts+=($w); fi
    else
      pos+=($w)
    fi
  done
  case $sub in
    (switch)
      if (( ${opts[(I)(-c|--create|--orphan)]} )); then
        (( $#pos )) || return 0
        _dotfiles_suggest_branch_new $pos[1] || return 1
        (( $#pos < 2 )) || _dotfiles_suggest_commit $pos[2]
      elif (( ${opts[(I)(-C|--force-create)]} )); then
        (( $#pos < 2 )) || _dotfiles_suggest_commit $pos[2]
      elif (( ${opts[(I)(-d|--detach)]} )); then
        (( ! $#pos )) || _dotfiles_suggest_commit $pos[1]
      else
        (( ! $#pos )) || _dotfiles_suggest_branch $pos[1]
      fi ;;
    (checkout)
      if (( ${opts[(I)(-b|--orphan)]} )); then
        (( $#pos )) || return 0
        _dotfiles_suggest_branch_new $pos[1] || return 1
        (( $#pos < 2 )) || _dotfiles_suggest_commit $pos[2]
      elif (( ${opts[(I)-B]} )); then
        (( $#pos < 2 )) || _dotfiles_suggest_commit $pos[2]
      elif [[ -z $dashdash ]] && (( $#pos )); then
        _dotfiles_suggest_branch $pos[1] || _dotfiles_suggest_commit $pos[1] ||
          _dotfiles_suggest_gitfiles '' $pos[1]
      fi ;;
    (branch)
      if (( ${opts[(I)(-d|-D|--delete)]} )); then
        local kind=heads
        (( ${opts[(I)(-r|--remotes)]} )) && kind=remotes
        for w in $pos; do
          _dotfiles_suggest_path $w || continue
          _dotfiles_suggest_ref $kind/$REPLY || return 1
        done
      elif (( ${opts[(I)(-m|-c|--move|--copy)]} )); then
        (( $#pos )) || return 0
        _dotfiles_suggest_branch_new $pos[-1] || return 1
        (( $#pos < 2 )) || _dotfiles_suggest_branch $pos[1]
      elif (( ! $#opts && $#pos )); then
        _dotfiles_suggest_branch_new $pos[1] || return 1
        (( $#pos < 2 )) || _dotfiles_suggest_commit $pos[2]
      fi ;;
    (merge)
      if (( ${opts[(I)(--abort|--continue|--quit)]} )); then
        [[ -e $gitdir/MERGE_HEAD ]]
      elif (( $#pos )); then
        _dotfiles_suggest_commit $pos[-1]
      fi ;;
    (rebase)
      if (( ${opts[(I)(--continue|--abort|--skip|--quit|--edit-todo|--show-current-patch)]} )); then
        [[ -d $gitdir/rebase-merge || -d $gitdir/rebase-apply ]]
      elif (( $#pos )); then
        _dotfiles_suggest_commit $pos[-1]
      fi ;;
    (cherry-pick|revert)
      if (( ${opts[(I)(--continue|--abort|--skip|--quit)]} )); then
        [[ -e $gitdir/CHERRY_PICK_HEAD || -e $gitdir/REVERT_HEAD || -d $gitdir/sequencer ]]
      elif (( $#pos )); then
        _dotfiles_suggest_commit $pos[-1]
      fi ;;
    (am)
      if (( ${opts[(I)(--continue|--abort|--skip|--quit|--resolved)]} )); then
        [[ -d $gitdir/rebase-apply ]]
      fi ;;
    (bisect)
      [[ ${(Q)pos[1]} == (|start|help|replay) || -e $gitdir/BISECT_LOG ]] ;;
    (stash)
      [[ ${(Q)pos[1]} != (pop|apply|drop|show|branch) ]] || _dotfiles_suggest_ref stash ;;
    (pull|fetch|push)
      if (( ! $#pos )); then
        # Plain pull / push: the branch has an upstream (or push makes one).
        [[ $sub == fetch ]] || (( ${opts[(I)(--all|--mirror|--tags|-u|--set-upstream)]} )) ||
          git rev-parse -q --verify '@{upstream}' >/dev/null 2>&1 ||
          [[ $sub == push && ( $(git config --get push.autoSetupRemote) == true ||
            $(git config --get push.default) == (current|matching) ) ]]
        return
      fi
      _dotfiles_suggest_remote $pos[1] || return 1
      [[ $sub == push ]] && (( ! ${opts[(I)(-d|--delete|--mirror|--all|--tags)]} )) || return 0
      for w in $pos[2,-1]; do
        _dotfiles_suggest_path $w || continue
        [[ $REPLY == (*:*|+*|HEAD|refs/*) ]] && continue
        _dotfiles_suggest_ref heads/$REPLY || _dotfiles_suggest_ref tags/$REPLY || return 1
      done ;;
    (add|restore)
      (( ${opts[(I)(-s*|--source*|--pathspec-from-file*)]} )) && return 0
      _dotfiles_suggest_gitfiles '' $pos ;;
    (rm)
      _dotfiles_suggest_gitfiles tracked $pos ;;
  esac
}

# A name for a new branch: no branch has it yet.
_dotfiles_suggest_branch_new() {
  local REPLY
  _dotfiles_suggest_path $1 || return 0
  ! _dotfiles_suggest_ref heads/$REPLY
}

# A flake on disk (., ./x#y, ~/dev/nixos#z, path:...): its folder, or one
# above, has flake.nix. Others (github:..., nixpkgs#hello) pass.
_dotfiles_suggest_flake() {
  local REPLY
  _dotfiles_suggest_path $1 || return 0
  REPLY=${${REPLY%%\#*}#path:}
  [[ $REPLY == (.|/)* ]] || return 0
  [[ -d $REPLY ]] || return 1
  _dotfiles_suggest_up flake.nix $REPLY
}

# Build tools and the like: in a project that has the file they need.
_dotfiles_suggest_project() {
  local tool=$1 w i REPLY
  shift
  local -a args=("$@") pos=(${@:#-*})
  case $tool in
    (make)
      (( ${args[(I)(-C*|-f*|--file*|--makefile*|--directory*)]} )) && return 0
      [[ -f GNUmakefile || -f makefile || -f Makefile ]] ;;
    (just)
      (( ${args[(I)(-f*|-d*|-g|--justfile*|--working-directory*|--global-justfile)]} )) && return 0
      _dotfiles_suggest_up '(#i)justfile' || _dotfiles_suggest_up .justfile || return 1
      # The recipe: the first word that isn't NAME=value.
      for w in $pos; do
        [[ $w == *=* ]] && continue
        local -a recipes=($(just --summary 2>/dev/null))
        (( ! $#recipes || ${recipes[(Ie)${(Q)w}]} ))
        return
      done ;;
    (npm|pnpm|yarn|bun)
      (( ${args[(I)(-g|--global|-C|--prefix*|--dir*|--cwd*)]} )) && return 0
      case ${(Q)pos[1]} in
        (run|run-script|rum|urn)
          _dotfiles_suggest_up package.json || return 1
          (( $#pos > 1 )) || return 0
          _dotfiles_suggest_script $REPLY ${(Q)pos[2]} ;;
        (test|t|tst)
          _dotfiles_suggest_up package.json && _dotfiles_suggest_script $REPLY test ;;
        (start)
          _dotfiles_suggest_up package.json ;;
      esac ;;
    (cargo)
      (( ${args[(I)--manifest-path*]} )) && return 0
      [[ ${(Q)pos[1]} == (b|build|r|run|t|test|c|check|clippy|fmt|bench|d|doc|clean|update|tree|add|remove|rm|metadata|package|publish) ]] || return 0
      _dotfiles_suggest_up Cargo.toml ;;
    (nix)
      # Option values (-o result) end up in pos too; they aren't flakes.
      for w in $pos[2,-1]; do
        [[ $w == (*\#*|.|..) ]] || continue
        _dotfiles_suggest_flake $w || return 1
      done
      # Nothing named: the flake here.
      case ${(Q)pos[1]} in
        (build|run|develop|fmt) (( $#pos > 1 )) || _dotfiles_suggest_up flake.nix ;;
        (flake) [[ ${(Q)pos[2]} == (init|new|clone|) ]] || (( $#pos > 2 )) || _dotfiles_suggest_up flake.nix ;;
      esac ;;
    (nix-shell|nix-build)
      (( ${args[(I)(-p|--packages|-E|--expr)]} || $#pos )) && return 0
      [[ -f default.nix || ( $tool == nix-shell && -f shell.nix ) ]] ;;
    (nixos-rebuild|home-manager|darwin-rebuild)
      for (( i = 1; i <= $#args; i++ )); do
        case $args[i] in
          (--flake) _dotfiles_suggest_flake "${args[i+1]}" || return 1 ;;
          (--flake=*) _dotfiles_suggest_flake "${args[i]#--flake=}" || return 1 ;;
        esac
      done ;;
    (docker|podman|docker-compose)
      [[ $tool == docker-compose || ${(Q)args[1]} == compose ]] || return 0
      (( ${args[(I)(-f*|--file*|--project-directory*)]} )) && return 0
      _dotfiles_suggest_up '(compose|docker-compose).y(a|)ml' ;;
  esac
}

# oc / kubectl / helm: the local files they're given exist, and the project
# or context they switch to is in the kubeconfig.
_dotfiles_suggest_kube() {
  local tool=$1 w i
  shift
  local -a args=("$@") pos=(${@:#-*})
  local sub=${(Q)pos[1]}
  for (( i = 1; i <= $#args; i++ )); do
    w=$args[i]
    case $w in
      (--context|--kube-context) _dotfiles_suggest_kubectx name "${args[i+1]}" || return 1 ;;
      (--context=*|--kube-context=*) _dotfiles_suggest_kubectx name "${w#*=}" || return 1 ;;
      (-f|--filename|-k|--kustomize|--values|--kubeconfig)
        # oc logs -f, attach -f: follow, no file.
        [[ $w == -f && $tool != helm && $sub == (logs|attach) ]] && continue
        _dotfiles_suggest_local "${args[i+1]}" || return 1 ;;
      (--filename=*|--kustomize=*|--values=*|--kubeconfig=*)
        _dotfiles_suggest_local "${w#*=}" || return 1 ;;
    esac
  done
  case $tool:$sub in
    (oc:project) (( $#pos < 2 )) || _dotfiles_suggest_kubectx namespace $pos[2] ;;
    (oc:config|kubectl:config)
      [[ ${(Q)pos[2]} != use-context ]] || (( $#pos < 3 )) || _dotfiles_suggest_kubectx name $pos[3] ;;
  esac
}

# A local file or folder given to an option: it exists (- and URLs pass).
_dotfiles_suggest_local() {
  local REPLY
  _dotfiles_suggest_path "$1" || return 0
  [[ -z $REPLY || $REPLY == (-|*:*) || -e $REPLY ]]
}

# Whether the kubeconfig has a context named $2 ($1 = name), or one for the
# namespace $2 on the cluster of the current context ($1 = namespace: what
# oc project leaves there). Yes when that can't be read.
_dotfiles_suggest_kubectx() {
  local REPLY line section current cluster ns i
  _dotfiles_suggest_path "$2" || return 0
  local want=$REPLY file=${KUBECONFIG:-$HOME/.kube/config}
  [[ $file != *:* && -r $file ]] || return 0
  # As oc and kubectl write it:
  #   contexts:
  #   - context:
  #       cluster: <cluster>
  #       namespace: <namespace>
  #       user: <user>
  #     name: <context>
  #   current-context: <context>
  local -a names clusters namespaces
  while IFS= read -r line; do
    case $line in
      ([[:alpha:]]*)
        section=${line%%:*}
        [[ $section == current-context ]] && current=${(Q)line#*: } ;;
      ('    cluster: '*) cluster=${(Q)line#*: } ;;
      ('    namespace: '*) ns=${(Q)line#*: } ;;
      ('  name: '*)
        if [[ $section == contexts ]]; then
          names+=("${(Q)line#*: }") clusters+=("$cluster") namespaces+=("$ns")
        fi
        cluster= ns= ;;
    esac
  done < $file
  (( $#names )) || return 0
  if [[ $1 == name ]]; then
    (( ${names[(Ie)$want]} ))
    return
  fi
  i=${names[(Ie)$current]}
  (( i )) || return 0
  cluster=$clusters[i]
  for (( i = 1; i <= $#names; i++ )); do
    [[ $clusters[i] == $cluster && $namespaces[i] == $want ]] && return 0
  done
  return 1
}

# Whether the package.json $1 has the script $2 (or $2 is a file, for bun).
_dotfiles_suggest_script() {
  (( $+commands[jq] )) || return 0
  [[ -e $2 ]] || jq -e --arg s $2 '.scripts[$s]' $1 >/dev/null 2>&1
}

# Files a command is given: the ones cat, less, rm, ... read exist; the
# script python / bash / ... runs exists; any other ./ ../ ~/ / path is in
# a folder that exists; so is the file > writes, for every command.
_dotfiles_suggest_files() {
  local cmd=$1 w REPLY kind=other
  shift
  case $cmd in
    (cat|bat|less|more|head|tail|source|.|rm|rmdir|wc|stat|file|diff|unzip|xdg-open|open|ls|eza|du) kind=read ;;
    (bash|sh|zsh|python|python3|node|ruby|perl) kind=script ;;
    # Checked on their own, or their paths are somewhere else (a server,
    # a container) or just text.
    (cd|pushd|z|git|ssh|mosh|scp|rsync|docker|podman|echo|printf|print) kind=none ;;
    # Local paths only in oc cp / rsync (pod:/path is skipped below).
    (oc|kubectl) [[ ${(Q)${@:#-*}[1]} == (cp|rsync) ]] || kind=none ;;
  esac
  while (( $# )); do
    w=$1
    shift
    case $w in
      (\<)
        if _dotfiles_suggest_path "$1"; then [[ -e $REPLY ]] || return 1; fi
        (( $# )) && shift
        continue ;;
      ([0-9]#(\>|\>\>|\>\||\>\!)|\&\>|\&\>\>)
        if _dotfiles_suggest_path "$1"; then [[ -d ${REPLY:h} ]] || return 1; fi
        (( $# )) && shift
        continue ;;
      (\<\<|\<\<-|\<\<\<|[0-9]#\>\&|[0-9]#\<\&)
        (( $# )) && shift
        continue ;;
      (-*|+*|<->)
        # python -m / -c, bash -c: no script file.
        [[ $kind == script && $w == (-c|-m|-e|--eval|-) ]] && kind=other
        continue ;;
      (*:*) continue ;;  # URLs, host:path, a:b
    esac
    [[ $kind == none ]] && continue
    _dotfiles_suggest_path $w || continue
    case $kind in
      (read) [[ -e $REPLY ]] || return 1 ;;
      (script) [[ -e $REPLY ]] || return 1; kind=other ;;
      (*)
        # Only paths as typed, not quoted text (sed 's/a/b/', awk '/x/').
        [[ $w == *[\'\"\\]* ]] && continue
        [[ $REPLY == (/*|.|..|./*|../*) ]] || continue
        [[ -e $REPLY || -d ${REPLY:h} ]] || return 1 ;;
    esac
  done
  return 0
}
