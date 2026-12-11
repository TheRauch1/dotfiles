# dotfiles

Neovim, tuned for terminal use over SSH (a Linux box or VM, from a laptop
or an iPad) and for working with a coding agent ([pi](https://pi.dev)). This repo is
**the configuration only**: Neovim, Cockpit, pi/opencode configs, the shell
snippet and the `bin/` commands, linked to the checkout at `~/dev/dotfiles`,
so edits need no rebuild. The tools themselves (Neovim, language servers,
pi, opencode, ...) and the home-manager entry points live in the
[nixos](https://github.com/TheRauch1/nixos) flake (private): its `tools`
aspect is shared by the NixOS VMs and by the standalone home-manager
configurations for WSL (`#wsl`) and the MacBook (`#macbook`).

## Install

### NixOS

The tools and the wiring live in the nixos flake (its `tools` aspect and the
kajra module); this repo is pulled in as an input:

```nix
inputs.dotfiles = {
  url = "github:TheRauch1/dotfiles";
};
# in the home-manager config:
imports = [ inputs.dotfiles.homeManagerModules.default ];
dotfiles.enable = true;
dotfiles.shell = "home-manager";    # it owns ~/.zshrc (with suggestions) and ~/.bashrc
dotfiles.ghostty.enable = true;     # Ghostty + ghostty/config (package: the tools aspect, on Linux)
dotfiles.foot.enable = true;        # foot + foot/foot.ini (looks like Ghostty)
dotfiles.claudeCode.enable = true;  # elsewhere Claude Code's own installer
```

This repo installs no packages: the importer provides them (the nixos
flake's `tools` aspect: neovim, tmux, the language servers; its `pkgs/`: pi
and opencode), and renders the agent configs on machines with a gateway
(its `agents` aspect; see the nixos README). The pi/opencode binaries and
the Nix logic live there, not here.

### WSL (Ubuntu 24.04, or Linux without NixOS)

1. **systemd** (new Ubuntu WSL images have it on). If `ps -p 1 -o comm=`
   doesn't print `systemd`, put this in `/etc/wsl.conf`, then run
   `wsl --shutdown` from Windows:

   ```ini
   [boot]
   systemd=true
   ```

2. **Nix**, with the [Determinate installer](https://determinate.systems/nix-installer/)
   (asks for your sudo password); open a new shell afterwards:

   ```bash
   curl -fsSL https://install.determinate.systems/nix | sh -s -- install
   ```

3. **This repo and the nixos flake**, then the switch (`--override-input`
   uses the local dotfiles checkout, so uncommitted changes count; without
   it the pinned GitHub one is used):

   ```bash
   git clone https://github.com/TheRauch1/dotfiles ~/dev/dotfiles
   git clone git@github.com:TheRauch1/nixos ~/dev/nixos
   nix run github:nix-community/home-manager -- switch -b hm-bak --flake ~/dev/nixos#wsl --override-input dotfiles path:$HOME/dev/dotfiles
   ```

   `nixos` is a private repo: the machine needs GitHub SSH access, or a
   tarball copy. Without `--override-input` the step works with the pinned
   public dotfiles alone.

4. **The shell hook.** home-manager leaves your `~/.zshrc` / `~/.bashrc`
   alone; this one line in each shell you use picks up the Nix tools,
   `EDITOR=nvim`, atuin (Ctrl-R) and the git-aware prompt. Then open a new
   shell:

   ```bash
   echo '[ -f ~/.config/dotfiles/rc.sh ] && . ~/.config/dotfiles/rc.sh' >> ~/.zshrc   # and/or ~/.bashrc
   ```

5. **Claude Code** keeps its own installer (it updates itself):
   `curl -fsSL https://claude.ai/install.sh | bash`.

6. **pi's model:** `~/.config/cockpit/pi-endpoint.sh <name> <base-url>` (see
   [below](#cockpit-one-ssh-session-all-projects-and-agents)).

**Updating**, any time later:

```bash
cd ~/dev/nixos && git pull && cd ~/dev/dotfiles && git pull
home-manager switch --flake ~/dev/nixos#wsl --override-input dotfiles path:$HOME/dev/dotfiles
home-manager switch --rollback             # if the new one is broken
```

### macOS

No nix-darwin; Nix manages only the user environment. GUI applications
stay in Homebrew.

1. **Nix**, with the Determinate installer; open a new shell afterwards:

   ```bash
   curl -fsSL https://install.determinate.systems/nix | sh -s -- install
   ```

2. **Ghostty** (and anything else graphical) from Homebrew:
   `brew install --cask ghostty`. The dotfiles only link its config.

3. **This repo and the nixos flake**, then the switch:

   ```bash
   git clone https://github.com/TheRauch1/dotfiles ~/dev/dotfiles
   git clone git@github.com:TheRauch1/nixos ~/dev/nixos
   nix run github:nix-community/home-manager -- switch -b hm-bak --flake ~/dev/nixos#macbook --override-input dotfiles path:$HOME/dev/dotfiles
   ```

   `nixos` is a private repo: the Mac needs GitHub SSH access, or a tarball
   copy. Everything after the first switch works the same as on WSL: add
   the `rc.sh` line to your `~/.zshrc` (step 4 above), updating and
   `--rollback` as above.

4. **Claude Code** keeps its own installer:
   `curl -fsSL https://claude.ai/install.sh | bash`.

## What's here

| Path               | Linked to          | What                                     |
|--------------------|--------------------|------------------------------------------|
| `nvim/`            | `~/.config/nvim`   | Neovim config ([cheat sheet](nvim/CHEATSHEET.md)) |
| `bin/`             | `~/.local/bin/` (from the Nix store: edits take a switch) | `ide`, `dev`, `pd`, `ide-pane`, `agent-run`, `box` (a scratch container per project, for agents: `box python3 x.py`), `osc52-test` (does copying reach your terminal's clipboard?) |
| `nono/profiles/`   | `~/.config/nono/profiles/` | The agents' sandbox ([below](#the-agents-sandbox-nono)) |
| `shell/rc.sh`      | `~/.config/dotfiles/rc.sh` | PATH, editor, aliases, terminal fallback; sourced by your shell |
| `flake.nix`, `nix/` | (home-manager)   | The home-manager module (configs only) and the agent configs; the tools come from the importer (the nixos flake) |
| `ghostty/config`   | `~/.config/ghostty/config`   | Option key works as Alt; terminfo copied on ssh |
| `foot/foot.ini`    | `~/.config/foot/foot.ini`    | foot, set up like Ghostty (for VMs, where Ghostty is slow) |
| `cockpit/`         | `~/.config/cockpit`          | `dev` and `ide` sessions, agent hooks ([below](#cockpit-one-ssh-session-all-projects-and-agents)) |
| `git/gitconfig-personal` | `~/.gitconfig-personal` | Personal GitHub identity (`therauch1`, noreply email); your own `~/.gitconfig` includes it for TheRauch1 remotes |
| `pi/extensions/cockpit.ts` | `~/.pi/agent/extensions/` | Tells Neovim what pi is doing |
| `agents/command-rules.json` | `~/.config/agents/command-rules.json` (store, with the machine's `dotfiles.agents.commandRules`) | The agents' command rules, one list for all: git push/reset/rebase/... ask, oc/kubectl read verbs run, the rest of oc/kubectl asks. Applied by pi's gate, by opencode (the nixos flake renders its permissions) and, in the sandbox, by nono (a site profile's command policies) |
| `pi/extensions/command-gate.ts` | `~/.pi/agent/extensions/` | pi's side of the command rules; off in nono when the site profile asks instead (`AGENT_COMMAND_GATE=nono`) (test: `node tests/pi/test_command_gate.ts`) |
| `skills/` | `~/.agents/skills/`, `~/.claude/skills/`, `~/.freehand/skills/` | Agent skills for every agent: `ide-panes` (run sudo, long and interactive commands in a pane you can see, with `ide-pane`) |

## Daily use

| Command   | Does                                                         |
|-----------|--------------------------------------------------------------|
| `dev`     | All projects + their agents in one Neovim that survives SSH drops and restarts (see Cockpit) |
| `ide`     | The same with tmux in charge: a tab per project, agent pane on the right (see Cockpit) |
| `pd`      | In a git repo: live-updating diff (same as `SPC g d` in Neovim) |
| `z <dir>` / `zi` | zoxide: jump to a directory you have been in (by part of its name) / pick one |
| `↑` / `↓` | earlier commands that start with what you typed (`git c` then `↑`); on an empty line, all of them |
| `Ctrl-R` | atuin: search the whole history (all shells, with folder and exit code), as a list under the prompt |
| `Ctrl-T` | fzf: pick a file (from here down) and put its path where the cursor is |
| `Alt-C`  | fzf: pick a folder below this one and go there |
| typing   | zsh: the rest of a command you ran before shows in grey (from atuin), only one that can work here: a folder that exists, a git branch you have, `--continue` only during a rebase, an `oc project` you have used on the cluster you are logged in to, no unknown commands (`shell/suggest.zsh`); else the rest of the word Tab would complete. `→` or `End` takes it, `Alt-→` one word of it; what you type is coloured (an unknown command red) |
| `Tab`    | completes regardless of upper / lower case; with several choices zsh shows a menu: the arrows move, `Enter` takes one |

The prompt (starship, [shell/starship.toml](shell/starship.toml)) shows who
and where you are, in full: `kajra@nixos-work:~/dev/nixos-work`. Then the
git branch and what is left to do there: `+` staged, `!` changed, `?` new
files (something to commit), `⇡2` commits not pushed, `⇣1` to pull, `not
pushed` a branch with no upstream yet, `✓` everything pushed. Last, how long
a slow command took and the exit code of a failed one.

In Neovim press `SPC` for a menu of everything and `SPC ?` for the
[cheat sheet](nvim/CHEATSHEET.md).

In Neovim, URLs are real terminal links (OSC 8): Ctrl+click opens them,
even when wrapped; Shift+Ctrl+click if a multiplexer captures the mouse.
`vim.g.osc8_links = false` turns it off.
Markdown renders in place (render-markdown.nvim; `SPC t m` toggles), and
the text of `[text](url)` links is clickable too.

## Cockpit: one SSH session, all projects and agents

Built for a small laptop screen and nothing but an SSH session into the
dev machine. Every project is a tab with its own agent (pi); the status line
shows which agent is working (`◐`) or waiting for you (`●`), and you get a
notification when one is done.

Two ways to work, per tab:

- **Watch layout** (default for `SPC p p`): the live diff on the left,
  refreshing as the agent edits, and the agent on the right, as in `ide`.
  Files you open go to the left. For prompting and watching. `Alt+a`
  hops between the two (under 120 columns they share the screen and
  `Alt+a` flips).
- **Code + drawer** (`SPC a w` toggles): Neovim gets the whole width; the
  agent is a drawer that slides over the code with `Alt+a` and away again,
  still working.

```
dev            # open (or reattach to) the cockpit
dev work       # a separate one, e.g. per machine or client; `dev ls` lists them
```

- **Projects:** `SPC p p` opens a project from `~/dev` in its own tab,
  `SPC TAB 1..9` switches.
- **Conversations:** `SPC a p` lists this project's earlier pi
  conversations (newest first, with their first prompt) and reopens one;
  `SPC a n` starts a fresh one; `SPC a i` sends a prompt from anywhere.
- **Talk to the agent from the code:** select lines and `SPC a s` pastes
  them with `path:lines` into the agent (no Enter, so you add the
  question). `SPC a e` sends the file's errors, `SPC a h` the git change.
- **Review what it did:** `]a` / `[a` walk the files it changed (they reload
  by themselves), `SPC a r` is the live diff of everything.
- **Coming back:** `dev` runs Neovim inside a hidden tmux (own socket and
  config, `cockpit/tmux.conf`), so a dropped SSH connection or a closed
  laptop costs nothing: SSH in, `dev`, you're back mid-sentence. After the
  machine itself restarts, `dev` reopens every project with its layout and
  the file and line you left, and each agent resumes the exact conversation
  it had (`pi --session`; `pi -c` if unknown).
  Saved in `~/.local/state/nvim/cockpit/<name>.json`.
- **Small screens:** under 120 columns the drawer is fullscreen; `Alt+z`
  toggles fullscreen anywhere.

All keys: `SPC ?`, section "Agent drawer". Another agent CLI works too:
`vim.g.agent_cmd = { "claude" }` (state is then guessed from its output).

**Your model:** `cockpit/pi-endpoint.sh spark http://spark.r4uch.xyz:8000/v1`
adds an OpenAI-compatible endpoint to pi (`~/.pi/agent/models.json`) with
the models it lists, and makes it pi's default.

**Windows Terminal:** `cockpit/windows-terminal.json` has a profile that
SSHs into the VM and runs `dev` in one click, and frees the keys Neovim and
pi need (Alt+Enter, Alt+arrows). Alt+a and Alt+z already reach the VM.

### Or: `ide`, with tmux in charge

The same idea laid out like VS Code, for when you want the agent always in
view: tmux shows one tab per project (with the agent's ◐ / ● / ! in the
tab), and each project tab is Neovim (code, file tree, git panel, its open
files as tabs at the top) with the agent in its own pane on the right, a
quarter of the width. A project comes back with its file tabs. Agents run in
tmux, not inside Neovim, so they keep going if Neovim is closed or crashes.
Only the projects you open are active, so a big `~/dev` stays fast.

```
ide            # open (or reattach); after a reboot it reopens every project
               # and continues each agent's last conversation
```

| Key | Does |
|-----|------|
| `Ctrl+b p` / `Alt+p` | open a project (or `.cockpit` workspace) from `~/dev`; any other folder: `Ctrl-o` in the picker lists every folder in your home, or type a path (`/…`, `~/…`) and Enter |
| `Alt+1..9`, click a tab | switch project |
| `Alt+a` / `Alt+z` | editor ↔ agent / zoom a pane |
| `Ctrl+h/j/k/l` | to the pane or Neovim window in that direction, across both (`Ctrl+b Ctrl+l`: the key itself, e.g. to clear a shell) |
| `Ctrl+b g` / `Alt+g` | lazygit in a popup |
| `Ctrl+b t` | a normal shell in a popup |
| `Ctrl+b w` | jump to the next agent waiting for you |
| `Ctrl+b X` | close a project (not reopened next time) |
| `Ctrl+b R` | reload a project: editor and agent restart where they were (Neovim must have no unsaved changes) |
| `Ctrl+b Q` | restart all of `ide` (tmux, every editor and agent), e.g. after `git pull` of this repo: every project comes back and you land on the same tab |
| `Ctrl+b ?` | all keys ([cockpit/ide/KEYS](cockpit/ide/KEYS)) |

In its Neovim, `SPC a s/e/h/i` paste into the agent pane next to it.
The agent is pi by default; `IDE_AGENT=claude ide`, or `echo codex >
.cockpit-agent` in a project, picks another. For their ◐ / ● / ! in the
tabs, add [cockpit/hooks/claude-settings.json](cockpit/hooks/claude-settings.json)
to `~/.claude/settings.json`, and for codex `notify = ["node",
"~/.config/cockpit/hooks/agent-state.mjs", "waiting"]` to
`~/.codex/config.toml` (codex only reports "done", so no ◐).

Agents can open panes of their own with `ide-pane` (skill:
[skills/ide-panes](skills/ide-panes/SKILL.md)), full width under the
editor and the agent: for long builds and test runs you can watch
(`ide-pane run`), and for anything that needs you, such as a sudo
password or a login (`ide-pane ask`). An `ask` pane takes the focus and
marks the tab `!` until you have answered. A pane that succeeds closes
itself; a failed one stays until you press Enter.

#### The agents' sandbox (nono)

Every agent (pi, claude, codex, opencode, omp, freehand) runs inside
[nono](https://github.com/nolabs-ai/nono): Landlock, a filtering proxy and
a command broker. The cockpit's agent pane and Neovim's agent drawer start
them with `agent-run <agent>`; Neovim, tmux and the panes `ide-pane` opens
stay outside. Inside, an agent has:

- read and write on the project (in a workspace: the repos it links to),
  its own state (`~/.claude`, `~/.pi`, ...), the cockpit state and `~/.cache`.
  A project can be any folder but your home itself, one that holds it (`/`,
  `/home`) or one of its dot-folders (`~/.ssh`, `~/.config`, ...): there
  `agent-run` refuses to start, on every machine;
- read on the Nix system, the dev tools (mise, node, uv) and the skills;
- the network on an allowlist (`network.allow_domain` in
  [nono/profiles/agent-base.json](nono/profiles/agent-base.json); add a domain
  there, it applies at the next start) plus the agentgateway on port 4000;
- no `~/.ssh`, `~/.kube`, `~/.docker`, shell history or keyrings;
- no Unix sockets but the Nix daemon's: not the tmux server, whose panes run
  outside the sandbox. `ide-pane` is the one way there, a command nono
  mediates with the tmux socket (`agent-run` passes `AGENT_TMUX_SOCKET`):
  `list`, `wait`, `tail`, `close` run, `run` and `ask` ask you first.

Each `nono/profiles/agent-<name>.json` extends `agent-base` and
`agent-site`, the machine's additions (`dotfiles.nono.siteProfile`; empty by
default). A host puts its proxy, domains and **command policies** there: a CLI
then runs in a sandbox of its own with the credentials the agent doesn't get,
e.g. git's ssh with the ssh-agent socket, jira with a phantom token that
nono's proxy swaps for the real one (nixos-work's `home/nono-site.nix`).
`~/.config/dotfiles.d/*/agent-env.sh` is sourced by `agent-run`, outside the
sandbox, to hand nono those secrets.

Which commands an agent may run, asks about or never runs is one list:
[agents/command-rules.json](agents/command-rules.json), with a machine's
entries on top (`dotfiles.agents.commandRules`; an entry replaces this
repo's for that command). Outside the sandbox pi's command gate and
opencode's permissions (rendered by the nixos flake) apply it; inside, a
site profile's command policies do, for every agent (nono's question in the
agent's pane: `Grant access? [y/N]`), and pi and opencode stand down so
nothing asks twice.

[agents/AGENTS.md](agents/AGENTS.md) is every agent's global instructions
(`~/.claude/CLAUDE.md`, `~/.pi/agent/AGENTS.md`, `~/.omp/agent/AGENTS.md`,
`~/.codex/AGENTS.md`, `~/.config/opencode/AGENTS.md`,
`~/.freehand/AGENTS.md`): a refusal or a "no" is the person's decision, so
stop and say what you wanted, never try it another way.

`NONO_SANDBOX=0` starts an agent without the sandbox; `nono why --path <p>`
explains a denial. sudo, logins and containers go through `ide-pane`.

A machine can run its agents somewhere else instead: `dotfiles.agents.runner`
names a program, `agent-run <agent> [args]` then runs `<runner> <agent>
[args]`, no nono profile is linked, and the nixos flake leaves nono out
(the nixos flake's NixOS machines run every agent in a pod this way, with its `ai-run`; WSL and the Mac keep nono).

#### Projects that span several repos

Like a VS Code multi-root workspace: list the repos in a `.cockpit` file
anywhere under `~/dev`, and `Ctrl+b p` offers it next to the repos.

```
# ~/dev/acme.cockpit
api      ~/dev/acme-api
web      ~/dev/acme-web
~/dev/shared-lib          # name defaults to the folder name
agent    claude           # optional, default pi
```

It opens as one tab, `acme`, working in `~/ws/acme/` (a folder of links:
`api/`, `web/`, `shared-lib/`). One agent sees and edits all the repos and
is told they're separate repos (a generated `AGENTS.md`/`CLAUDE.md`). The
file tree shows each repo, the git panel follows the repo of the file
you're in, and `Ctrl+b g` opens lazygit on that repo (from the agent pane
it asks which one). Edit the `.cockpit` file and press `Ctrl+b R` to
reload the tab with the new list.

## Overlays

Another repo can add to this setup without editing it. Link it at
`~/.config/dotfiles.d/<name>/` (or under `$DOTFILES_D`); everything in it
is optional:

| In the overlay                | Used by   | What happens |
|-------------------------------|-----------|--------------|
| `nvim/lua/overlay/<mod>.lua`  | Neovim    | `<overlay>/nvim` joins the runtimepath after lazy.nvim has started, then every `overlay/*.lua` is required (overlays and modules sorted by name) once the keymaps are set. A module that fails is reported with one error message and startup continues. |
| `shell.sh`                    | bash, zsh | `shell/rc.sh` sources every `dotfiles.d/*/shell.sh` at its end. |
| `CHEATSHEET.md`               | Neovim    | Appended to `SPC ?` (cheat sheet). |
| `ide.tmux.conf`               | ide       | Sourced at the end of `ide`'s tmux config: keys of its own (or replacing one). |
| `ide.KEYS`                    | ide       | Appended to `Ctrl+b ?` (the keys). |
| `setup.sh`                    | you       | Run by hand, if the overlay ships one: e.g. links itself into `dotfiles.d`, installs, logs in. Safe to re-run. |

Overlays only add, never edit files here. Removing the `dotfiles.d/<name>` link removes the overlay.

Tests for the Neovim config run headless:
`nvim --headless -c "luafile tests/nvim/run.lua"` (set `TEST_DIR` to run
another directory of `test_*.lua` files, `TEST_FILTER` to pick tests).

## Language servers

Optional; LSP features turn on per language when the server is on `PATH`.
See the table at the end of the [cheat sheet](nvim/CHEATSHEET.md#language-servers).

## Formatters

`conform.nvim` formats on save (`SPC c f` by hand) with the formatter of the
filetype: ruff, rustfmt, gofmt, shfmt, prettier(d), nixfmt and dockerfmt. The
last two come from this repo's `nix/home.nix`; the rest come from whatever is
on `PATH` (the importer's tools, or apt/brew on machines without Nix). A missing formatter is skipped silently.

## Highlighting

Tree-sitter, from prebuilt parsers: the nixos flake links about 50
(`pkgs/neovim/treesitter.nix` there) at `~/.local/share/nvim/treesitter`,
and `nvim/lua/plugins/treesitter.lua` loads them; Neovim brings its own for
Lua, Vim, C, Markdown and help. Nothing compiles a parser. Without the flake
(apt/brew), the other languages keep Vim's regex syntax files, and for Nix
and Dockerfiles `after/syntax/` and `lua/config/highlights.lua` fill in the
groups `syntax/nix.vim` and `syntax/dockerfile.vim` leave unlinked (asserted
in `tests/nvim/test_highlights.lua`).

## lazygit

`lazygit/config.yml`, linked to `~/.config/lazygit/config.yml`: diffs through
delta (syntax colour, changed words marked), the log without walking the
whole history first, no tips or update checks. In Neovim (`SPC g g`),
snacks.nvim adds the theme's colours and makes `e` open the file in that
Neovim.

