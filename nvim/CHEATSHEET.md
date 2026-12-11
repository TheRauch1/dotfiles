# Neovim on iPad — Cheat Sheet

Open anytime with `SPC ?`. Press `SPC` and wait: a menu shows every key.
Doom Emacs-style keys: `SPC` opens a menu of everything.

## Modes (vim)

| Key         | Does                                       |
|-------------|--------------------------------------------|
| `i` / `a`   | start typing (before / after cursor)       |
| `jk`        | back to normal mode (iPad has no Esc)      |
| `C-[`       | also Esc                                   |
| `C-s`       | save (files also auto-save after 5 s idle) |
| `u` / `C-r` | undo / redo (undo survives restarts)       |
| `v` / `V`   | select chars / lines                       |

## Files & projects

| Key         | Does                                     |
|-------------|------------------------------------------|
| `SPC SPC`   | find file in project                     |
| `SPC .`     | browse files here (h up, l open, q close)|
| `SPC f f`   | find file below this file's folder       |
| `SPC f r`   | recent files                             |
| `SPC ,`     | switch buffer                            |
| `SPC p p`   | open project (`~/dev`): in `ide` its tmux tab, like prefix p |
| `SPC /`     | search; words hit line or path           |
| `SPC *`     | search word under cursor in project      |
| `SPC s s`   | search in this file                      |
| `SPC s r`   | resume the last search                   |
| `` SPC ` `` | flip to previous file                    |
| `SPC 1..9`  | go to file tab 1..9 (the numbers in the top bar; `Alt+1..9` = project) |
| `]b` / `[b` | next / prev file tab (`C-PageDown` / `C-PageUp` too) |
| `SPC b d`   | close this file (its tab), `SPC b O` all the others |
| `SPC f y`   | copy file path                           |

Every file you open gets a numbered tab in the top bar, at the end, so the
numbers stay put (like the project tabs above it): `SPC 1..9` goes there,
click one to switch, middle click closes it, `●` = unsaved, `E2 W1` = its
errors and warnings. A project's tabs come back when it reopens (ide's
prefix Q / R, `ide` after a reboot).

In a picker: type to filter, `C-n`/`C-p` or arrows move, `RET` opens,
`C-v` opens beside (vertical split), `C-s` below (horizontal split),
`jk` / `Esc` leaves the input, `Esc` again closes.

## Folder browser (oil, `SPC o -` or `SPC .`)

It's a text buffer: edit names, `dd` to delete, `o` to add, then `:w` applies.

| Key         | Does                    |
|-------------|-------------------------|
| `j` / `k`   | down / up               |
| `l` / `RET` | open file or folder     |
| `h` / `-`   | up one folder           |
| `g.`        | show / hide dotfiles    |
| `q`         | close                   |

## Right sidebar: file tree + git panel (like VS Code)

File tree (`SPC o p`) on top, git panel (`SPC o g`) below it.
`SPC w h` / `SPC w l` (or `C-w h` / `C-w l`) moves between sidebar and code.

The git panel opens by itself when you open a file in a git repo on a
wide screen (150+ columns), follows you between repos, and refreshes
when files change on disk. `q` / `SPC o g` hides it (stays hidden until
`SPC o g` again).

| Key (file tree) | Does                           |
|-----------------|--------------------------------|
| `j` / `k`       | move                           |
| `TAB` / `l`     | expand / open                  |
| `h`             | collapse                       |
| `RET`           | open file                      |
| `a` / `d` / `r` | new file (`dir/` = folder) / delete / rename |
| `H`             | show / hide hidden files       |
| `q`             | hide                           |
| `SPC o P`       | show the current file in the tree |

| Key (git panel) | Does                           |
|-----------------|--------------------------------|
| `RET`           | open file                      |
| `=`             | side-by-side diff of the file  |
| `s` / `u`       | stage / unstage file           |
| `S`             | stage everything               |
| `x`             | discard changes (asks first)   |
| `cc`            | commit staged (asks for message) |
| `P`             | push                           |
| `q`             | hide panel                     |

## Code

| Key         | Does                          |
|-------------|-------------------------------|
| `gd`        | go to definition (`F12` too)  |
| `gD`        | references (`S-F12` too)      |
| `K`         | docs for symbol               |
| `SPC c a`   | code actions (LSP)            |
| `SPC c r`   | rename symbol (`F2` too)      |
| `SPC c f`   | format buffer                 |
| `SPC c x`   | list errors (file), `SPC c X` project |
| `]e` / `[e` | next / prev error             |
| `]]` / `[[` | next / prev use of the symbol under the cursor (they're lit up) |
| `gcc`       | comment line (`gc` + motion)  |
| `ys` `cs` `ds` | add / change / delete surrounding |
| `SPC t f`   | format on save on / off       |

Completion pops up while typing: `Tab` / `S-Tab` move, `RET` accepts,
`C-e` closes, `C-space` opens it.

Python formats with ruff on save; Rust with rustfmt (if installed);
Typst via tinymist. JS/TS/JSON/YAML only if prettier is installed.

## Multi-cursor (like Cmd+D in VS Code)

Neovim's own (`:help multicursor`): what you do happens at every cursor
(typing, `ciw`, `.`, even macros), and `u` undoes it everywhere at once.

| Key             | Does                                                    |
|-----------------|---------------------------------------------------------|
| `C-d` or `M-d`  | select word under cursor; again = add next match        |
| `M-D`           | add previous match instead                              |
| `n` / `N`       | skip to the next / previous match                       |
| `R` (visual)    | a cursor on every match of the selection (`zq*`: of the word) |
| `cgn` / `ciw`   | change the match / word at every cursor: type the new text |
| `Q`             | a cursor here; on a cursor: remove it                   |
| `Q` (visual)    | a cursor on every selected line                         |
| `C-click`       | a cursor where you click                                |
| `]C` / `[C`     | jump to the next / previous cursor                      |
| `Esc Esc`       | done (first Esc leaves typing, second removes the cursors) |
| `gQ`            | bring the last cursors back                             |

`C-d` also works on a selection. Motions move only the cursor you're on;
`q=` makes them move every cursor.

Colours: blue = will change (the match you're on and every cursor's),
underlined only = a match you skip, a light block = an extra cursor. The
bottom bar says how many cursors there are.

`M-` is Option on the iPad (Blink: Option as Meta) and in Ghostty
(`macos-option-as-alt`). `C-d` works everywhere, Windows Terminal too.
(It replaces vim's half-page-down; use `C-f` / `C-b` or the trackpad.)

## Agent drawer (one pi per project)

Start everything with `dev` in the shell: it restores your projects (one
tab each, with their layout and conversation) and survives SSH drops.
`SPC p p` opens a project in the watch layout: live diff left, agent
right (under 120 columns one at a time). The status line: `●` agent waiting for
you, `◐` working, `○` idle.

| Key            | Does                                             |
|----------------|--------------------------------------------------|
| `Alt+a`        | agent ↔ live diff (watch layout), or show / hide the drawer |
| `Alt+z`        | agent full width ↔ back                          |
| `SPC a w`      | watch layout on / off (agent beside the live diff) |
| `SPC a i`      | type a prompt from anywhere, Enter sends it      |
| `SPC a p`      | reopen an earlier conversation of this project   |
| `SPC a s`      | send selection (with `path:lines`), no Enter     |
| `SPC a f`      | send this file as `@path`                        |
| `SPC a e`      | send this file's errors ("Fix these")            |
| `SPC a h`      | send the git change under the cursor             |
| `]a` / `[a`    | next / prev file the agent changed               |
| `SPC a l`      | files the agent changed (quickfix)               |
| `SPC a r`      | review: live diff of everything                  |
| `SPC a a`      | all agents: jump to one                          |
| `SPC a k` / `n`| restart agent (continue / fresh conversation)    |
| `C-x`          | inside the drawer: leave typing mode (scroll, copy) |

The status line shows the agent's state; you get a notification when it
starts waiting (`vim.g.agent_autopeek = true` opens it instead).

## Windows & workspaces

| Key                   | Does                     |
|-----------------------|--------------------------|
| `SPC w v` / `SPC w s` | split right / below      |
| `SPC w h/j/k/l`       | go to window left/down/up/right |
| `Ctrl-h/j/k/l`        | the same, and on to the tmux pane past the edge (in `ide`) |
| `SPC w w`             | next window              |
| `SPC w d`             | close window             |
| `SPC w m`             | maximize / restore       |
| `SPC w 1..9`          | jump to window by number |
| `SPC TAB TAB`         | list projects (`dev` only, see below) |
| `SPC TAB n` / `d`     | new / close project      |
| `SPC TAB 1..9`        | switch project           |

Projects: in `ide` each one is a tmux tab with its own Neovim and agent
(`Alt+1..9`, prefix p opens one, prefix X closes it); the top bar here shows
its open files. In `dev` (one Neovim for all projects) they are Neovim tab
pages (`SPC TAB ...`), listed with their numbers in the bottom bar; click one
to switch, middle click to close it.

## Live diff (watch a coding agent work)

`SPC g d` turns the current window into a live diff: every change in the
repo since the last commit, new files included, all expanded, refreshed
every 2 seconds when something changes. `:LiveDiff [dir]` does the same.

| Key (live diff)   | Does                                  |
|-------------------|---------------------------------------|
| `C-j` / `C-k`     | next / prev hunk or file              |
| `]f` / `[f`       | next / prev file (also `]]` `[[`)     |
| `TAB`             | fold / unfold a file                  |
| `RET`             | jump to that line in the file         |
| `s` / `u`         | stage / unstage the file              |
| `x`               | discard the file's changes (asks first) |
| `cc`              | commit (opens lazygit)                |
| `gr`              | refresh now                           |
| `q`               | back to the previous buffer           |

Open files reload by themselves when changed on disk. If you have unsaved
edits in a file that also changed on disk, you get a warning instead (no
prompt): `:e!` takes the disk version, `:w` keeps yours.

## Git

| Key       | Does                                          |
|-----------|-----------------------------------------------|
| `SPC g g` | lazygit (SPC stage, c commit, P push, p pull, e open the file here, ? all keys, q close) |
| `SPC g b` | switch branch: type to filter, RET checks out, C-a creates a new branch, C-x deletes |
| `SPC g d` | live diff (see above)                         |
| `SPC g D` | side-by-side diff of all changes (`q` closes) |
| `SPC g h` | history of this file, `SPC g H` of the repo   |
| `SPC g l` | git log                                       |
| `SPC g S` | changed files (picker)                        |
| `]d` / `[d` | next / prev change in this file             |
| `SPC g s` / `SPC g r` | stage / revert the change at the cursor |
| `SPC g =` | show the change at the cursor                 |
| `SPC g b` | blame line, `SPC g B` whole file              |
| `SPC g o` | copy the GitHub URL of this line              |
| `SPC o g` | git panel in the right sidebar                |
| `SPC o e` | terminal popup, `SPC o E` in a new tab        |

## GitHub: pull requests, reviews, CI (gh CLI)

Needs `gh auth login` once. `SPC g p` opens the menu:

| Key         | Does                                    |
|-------------|-----------------------------------------|
| `SPC g p l` | open pull requests                      |
| `SPC g p m` | my pull requests                        |
| `SPC g p r` | waiting for my review                   |
| `SPC g p p` | this branch's pull request              |
| `SPC g p v` | view a PR by number or URL              |
| `SPC g p n` | new pull request                        |
| `SPC g p a` | GitHub Actions runs, `A` this branch's  |
| `SPC g p R` | any other repo (OWNER/REPO)             |
| `SPC g p o` | octo.nvim (line-by-line review comments) |

Commands: `:GhPrList [OWNER/REPO]`, `:GhPr 123 [OWNER/REPO]`,
`:GhRuns [OWNER/REPO]`, `:GhRun ID [OWNER/REPO]`.

Buffers with running checks refresh themselves every 15 s and say when CI
finishes.

| Key (gh buffers) | Does                                           |
|------------------|------------------------------------------------|
| `RET`            | open PR / run, log of a check, diff of a file  |
| `TAB`            | PR list: show a PR's checks; run: show steps   |
| `?`              | all keys of this buffer                        |
| `d`              | diff                                           |
| `c`              | check out the PR's branch                      |
| `a` / `r`        | approve / request changes                      |
| `C`              | comment (`C-c C-c` sends, `C-c C-k` cancels)   |
| `m`              | merge (squash / merge / rebase / auto-merge)   |
| `L`              | log of the check at the cursor (`]e` `[e`: errors) |
| `R`              | rerun failed checks (or the job at the cursor) |
| `X`              | cancel a run                                   |
| `f` / `/`        | PR list: filter / search (`label:bug`, ...)    |
| `b`              | runs: this branch / all                        |
| `O`              | open the PR in octo.nvim                       |
| `o` / `Y`        | copy the github.com URL                        |
| `gr` / `q`       | refresh / back                                 |

## Toggles & help

| Key       | Does                     |
|-----------|--------------------------|
| `SPC t z` | zen mode                 |
| `SPC t w` | word wrap                |
| `SPC t l` | relative line numbers    |
| `SPC t m` | markdown rendering       |
| `SPC t d` | errors and warnings (diagnostics) on / off, everywhere |
| `SPC t h` | inlay hints (grey types / parameter names) |
| `SPC t c` | sticky scroll (enclosing code pinned at the top) |
| `SPC t i` | indent guides            |
| `SPC h k` | search all keys          |
| `SPC h h` | help pages               |
| `SPC h n` | notification history     |
| `SPC h l` | plugins (lazy.nvim)      |
| `SPC :`   | run any command          |
| `SPC q q` | save all and quit        |

URLs are clickable (OSC 8): Ctrl+click, or Shift+Ctrl+click if a multiplexer captures the mouse.
Markdown is rendered in place (the cursor line stays raw); Ctrl+click the text of a `[text](url)` link.

## iPad setup tips

- Blink Shell: Settings → Keyboard → Caps Lock → Esc, and Option as Meta.
- Copying (`y`) lands on the iPad clipboard via OSC 52 (also through tmux).
  To paste from the iPad, use Cmd+V (it types the text in).
- Touch / trackpad: tap to place the cursor, two-finger scroll, click in the tree.
- Nerd Font icons are off; set `vim.g.have_nerd_font = true` in `init.lua`
  if your terminal font has them.

## Language servers

From the nixos flake (or a project's mise), found on PATH; missing ones
are skipped.

| Language      | Server                                   |
|---------------|------------------------------------------|
| Python        | ty (types, hover, go to) + ruff (lint, format) |
| JS / TS       | TypeScript 7's own `tsc --lsp` (typescript-language-server if TS < 7) |
| Rust          | rust-analyzer                            |
| Typst         | tinymist                                 |
| Bash          | bash-language-server                     |
| YAML          | yaml-language-server                     |
| Helm          | helm_ls (templates: hover and completion from the Kubernetes schema, `helm lint` errors on save) |
| JSON/HTML/CSS | vscode-langservers-extracted             |
| Nix           | nixd                                     |
| Lua           | lua-language-server (knows Neovim's API) |
| Dockerfile    | dockerfile-language-server               |
| TOML          | taplo                                    |
| Markdown      | marksman (links, headings)               |
| Go            | gopls (if installed)                     |

Colours come from tree-sitter parsers, like VS Code's grammars: Neovim's own
(Lua, Vim, Markdown, C, help) plus about 50 prebuilt ones from the nixos
flake (YAML, Helm, Python, Go, Rust, TypeScript, Nix, Bash, ...). Without
those, Vim's regex syntax files; nothing ever asks to install a compiler.
