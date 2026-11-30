# dotfiles

Neovim, tuned for terminal use over SSH (a Linux box or VM, from a laptop
or an iPad) and for working with a coding agent ([pi](https://pi.dev)). Tools come from
[Nix](https://nixos.org) through [home-manager](https://github.com/nix-community/home-manager),
so the same setup, at the same versions (`flake.lock`), runs on NixOS, WSL and
macOS. Configs are linked to the checkout at `~/dev/dotfiles`, so edits need
no rebuild.

## Install

### WSL (or Linux without NixOS)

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

3. **This repo** and the first switch (`nix run` fetches home-manager
   itself; `-b hm-bak` moves files in the way aside instead of failing):

   ```bash
   git clone https://github.com/TheRauch1/dotfiles ~/dev/dotfiles
   nix run home-manager -- switch -b hm-bak --flake ~/dev/dotfiles#wsl
   ```

4. **The shell hook.** home-manager leaves your `~/.zshrc` / `~/.bashrc`
   alone; this one line in each shell you use picks up the Nix tools,
   `EDITOR=nvim` and atuin (Ctrl-R). Then open a new shell:

   ```bash
   echo '[ -f ~/.config/dotfiles/rc.sh ] && . ~/.config/dotfiles/rc.sh' >> ~/.zshrc   # and/or ~/.bashrc
   ```

5. **Claude Code** keeps its own installer (it updates itself):
   `curl -fsSL https://claude.ai/install.sh | bash`.

6. **pi's model:** `~/.config/cockpit/pi-endpoint.sh <name> <base-url>` (see
   [below](#cockpit-one-ssh-session-all-projects-and-agents)).

`nix/hosts/wsl.nix` is written for the user `kajra` (`/home/kajra`); for
another user, change `home.username` and `home.homeDirectory` there first.

**Updating**, any time later:

```bash
cd ~/dev/dotfiles
git pull                                   # configs; links pick them up
nix flake update                           # newer tool versions (optional)
home-manager switch --flake ~/dev/dotfiles#wsl
home-manager switch --rollback             # if the new one is broken
```

### macOS (until it moves to Nix too)

```bash
git clone https://github.com/TheRauch1/dotfiles ~/dev/dotfiles
~/dev/dotfiles/setup.sh
```

`setup.sh` is a plain bash script: it symlinks the configs into place
(backing up anything already there), links the commands in `bin/` to
`~/.local/bin`, adds the `rc.sh` line to `~/.bashrc` / `~/.zshrc`, and
installs [mise](https://mise.jdx.dev) and the tools in `mise/config.toml`.
Re-run it any time, e.g. after `git pull`. Don't use it on a machine set up
with Nix.

### NixOS


```nix
inputs.dotfiles = {
  url = "github:TheRauch1/dotfiles";
  inputs.nixpkgs.follows = "nixpkgs-unstable";
};
nixpkgs.overlays = [ inputs.dotfiles.overlays.default ];   # pi, opencode
# in the home-manager config:
imports = [ inputs.dotfiles.homeManagerModules.default ];
dotfiles.enable = true;
dotfiles.shell = "home-manager";    # it owns ~/.bashrc
dotfiles.ghostty.enable = true;     # Ghostty + ghostty/config
dotfiles.foot.enable = true;        # foot + foot/foot.ini (looks like Ghostty)
dotfiles.claudeCode.enable = true;  # elsewhere Claude Code's own installer
dotfiles.agents.gateway = "http://localhost:4000";
```

With `agents.gateway` set, pi and opencode are configured for that
[agentgateway](https://agentgateway.dev) on each switch, offering the models
in the machine's `/etc/agentgateway/models.json` (format in
`nix/render-agents.sh`; test: `bash tests/nix/test_render_agents.sh`).
Options are in `nix/home.nix` and `nix/agents.nix`.

## What's here

| Path               | Linked to          | What                                     |
|--------------------|--------------------|------------------------------------------|
| `nvim/`            | `~/.config/nvim`   | Neovim config ([cheat sheet](nvim/CHEATSHEET.md)) |
| `bin/`             | `~/.local/bin/`    | `ide`, `dev`, `pd` |
| `shell/rc.sh`      | `~/.config/dotfiles/rc.sh` | PATH, editor, aliases, terminal fallback; sourced by your shell |
| `flake.nix`, `nix/` | (home-manager)   | Tools and language servers, these links, shell hook, agent configs; `nix/hosts/` per kind of machine |
| `mise/config.toml` | `~/.config/mise/config.toml` | The same tools via mise, for `setup.sh` (macOS until it uses Nix) |
| `ghostty/config`   | `~/.config/ghostty/config`   | Option key works as Alt; terminfo copied on ssh |
| `foot/foot.ini`    | `~/.config/foot/foot.ini`    | foot, set up like Ghostty (for VMs, where Ghostty is slow) |
| `cockpit/`         | `~/.config/cockpit`          | `dev` and `ide` sessions, agent hooks ([below](#cockpit-one-ssh-session-all-projects-and-agents)) |
| `git/gitconfig-personal` | `~/.gitconfig-personal` | Personal GitHub identity (`therauch1`, noreply email); your own `~/.gitconfig` includes it for TheRauch1 remotes |
| `pi/extensions/cockpit.ts` | `~/.pi/agent/extensions/` | Tells Neovim what pi is doing |
| `pi/extensions/command-gate.ts` | `~/.pi/agent/extensions/` | Bash rules for pi: read-only oc/kubectl run, other oc/kubectl and git push/reset/rebase/... ask first (test: `node tests/pi/test_command_gate.ts`) |

## Daily use

| Command   | Does                                                         |
|-----------|--------------------------------------------------------------|
| `dev`     | All projects + their agents in one Neovim that survives SSH drops and restarts (see Cockpit) |
| `ide`     | The same with tmux in charge: a tab per project, agent pane on the right (see Cockpit) |
| `pd`      | In a git repo: live-updating diff (same as `SPC g d` in Neovim) |

In Neovim press `SPC` for a menu of everything and `SPC ?` for the
[cheat sheet](nvim/CHEATSHEET.md).

In Neovim, URLs are real terminal links (OSC 8): Ctrl+click opens them,
even when wrapped; Shift+Ctrl+click if a multiplexer captures the mouse.
`vim.g.osc8_links = false` turns it off.
Markdown renders in place (render-markdown.nvim; `SPC t m` toggles), and
the text of `[text](url)` links is clickable too.

## Cockpit: one SSH session, all projects and agents

Built for a small laptop screen and nothing but an SSH session into the
dev machine. Every project is a tab with its own agent (pi); the tab line
shows which agent is working (`◐`) or waiting for you (`●`), and you get a
notification when one is done.

Two ways to work, per tab:

- **Watch layout** (default for `SPC p p`): the agent on the left, the live
  diff on the right, refreshing as the agent edits. For prompting and
  watching. `Alt+a` hops between the two (under 120 columns they share
  the screen and `Alt+a` flips).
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
tab), and each project tab is Neovim (code, file tree, git panel) with the
agent in its own pane on the right, a quarter of the width. Agents run in
tmux, not inside Neovim, so they keep going if Neovim is closed or crashes.
Only the projects you open are active, so a big `~/dev` stays fast.

```
ide            # open (or reattach); after a reboot it reopens every project
               # and continues each agent's last conversation
```

| Key | Does |
|-----|------|
| `Ctrl+b p` / `Alt+p` | open a project (or `.cockpit` workspace) from `~/dev` |
| `Alt+1..9`, click a tab | switch project |
| `Alt+a` / `Alt+z` | editor ↔ agent / zoom a pane |
| `Ctrl+b g` / `Alt+g` | lazygit in a popup |
| `Ctrl+b t` | a normal shell in a popup |
| `Ctrl+b w` | jump to the next agent waiting for you |
| `Ctrl+b X` | close a project (not reopened next time) |
| `Ctrl+b R` | reload a project: editor and agent restart where they were (Neovim must have no unsaved changes) |
| `Ctrl+b Q` | restart all of `ide` (tmux, every editor and agent), e.g. after `git pull` + `setup.sh`: every project comes back and you land on the same tab |
| `Ctrl+b ?` | all keys ([cockpit/ide/KEYS](cockpit/ide/KEYS)) |

In its Neovim, `SPC a s/e/h/i` paste into the agent pane next to it.
The agent is pi by default; `IDE_AGENT=claude ide`, or `echo codex >
.cockpit-agent` in a project, picks another. For their ◐ / ● / ! in the
tabs, add [cockpit/hooks/claude-settings.json](cockpit/hooks/claude-settings.json)
to `~/.claude/settings.json`, and for codex `notify = ["node",
"~/.config/cockpit/hooks/agent-state.mjs", "waiting"]` to
`~/.codex/config.toml` (codex only reports "done", so no ◐).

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
| `mise.toml`                   | mise      | The overlay's `setup.sh` links it to `~/.config/mise/conf.d/<name>.toml` (native mise feature). |
| `CHEATSHEET.md`               | Neovim    | Appended to `SPC ?` (cheat sheet). |
| `pi/command-gate.json`        | pi        | `{"rules": [{"match": "kubectl*", "approval": "deny"}]}`: `*`-glob rules (`allow`, `prompt`, `deny`) checked before the pi command gate's own; first match wins. A file that does not parse blocks every bash command until fixed and `/reload`ed. |
| `setup.sh`                    | you       | Run by hand: links the overlay into `dotfiles.d`, installs, logs in. Safe to re-run. |

Overlays only add, never edit files here. Removing the
`dotfiles.d/<name>` link (and its `conf.d` file) removes the overlay.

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
on `PATH` (mise, apt, brew). A missing formatter is skipped silently.

Nix and Dockerfile highlighting does not use treesitter (that needs a C
toolchain): `after/syntax/` and `lua/config/highlights.lua` fill in the groups
`syntax/nix.vim` and `syntax/dockerfile.vim` leave unlinked. The colour
coverage is asserted in `tests/nvim/test_highlights.lua`.
