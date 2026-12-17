# dotfiles

Neovim, tuned for terminal use over SSH (a Linux box or VM, from a laptop
or an iPad) and for working with a coding agent ([pi](https://pi.dev)). This repo is
**the configuration only**: Neovim, pi/opencode configs, the shell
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
flake's `tools` aspect: neovim, the language servers; its `pkgs/`: pi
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
| `bin/`             | `~/.local/bin/` (from the Nix store: edits take a switch) | `pd`, `osc52-test` (does copying reach your terminal's clipboard?) |
| `shell/rc.sh`      | `~/.config/dotfiles/rc.sh` | PATH, editor, aliases, terminal fallback; sourced by your shell |
| `flake.nix`, `nix/` | (home-manager)   | The home-manager module (configs only) and the agent configs; the tools come from the importer (the nixos flake) |
| `ghostty/config`   | `~/.config/ghostty/config`   | Option key works as Alt; terminfo copied on ssh |
| `foot/foot.ini`    | `~/.config/foot/foot.ini`    | foot, set up like Ghostty (a fallback for VMs without 3D acceleration, where Ghostty is slow) |
| `git/gitconfig-personal` | `~/.gitconfig-personal` | Personal GitHub identity (`therauch1`, noreply email); your own `~/.gitconfig` includes it for TheRauch1 remotes |
| `agents/command-rules.json` | `~/.config/agents/command-rules.json` (store, with the machine's `dotfiles.agents.commandRules`) | The agents' command rules, one list for all: git push/reset/rebase/... ask, oc/kubectl read verbs run, the rest of oc/kubectl asks. Applied by pi's gate and by opencode (the nixos flake renders its permissions) |
| `pi/extensions/command-gate.ts` | `~/.pi/agent/extensions/` | pi's side of the command rules (test: `node tests/pi/test_command_gate.ts`) |

## Daily use

| Command   | Does                                                         |
|-----------|--------------------------------------------------------------|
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

## The agents

No agent (pi, claude, codex, opencode, omp) runs on the host: the nixos
flake starts each in a pod (`ai-run`, e.g. opencode from Zed). This repo
holds what they share: their instructions and their command rules.

Which commands an agent may run, asks about or never runs is one list:
[agents/command-rules.json](agents/command-rules.json), with a machine's
entries on top (`dotfiles.agents.commandRules`; an entry replaces this
repo's for that command). pi's command gate and opencode's permissions
(rendered by the nixos flake) apply it.

[agents/AGENTS.md](agents/AGENTS.md) is every agent's global instructions
(`~/.claude/CLAUDE.md`, `~/.pi/agent/AGENTS.md`, `~/.omp/agent/AGENTS.md`,
`~/.codex/AGENTS.md`, `~/.config/opencode/AGENTS.md`): a refusal or a "no" is the person's decision, so
stop and say what you wanted, never try it another way.

## Overlays

Another repo can add to this setup without editing it. Link it at
`~/.config/dotfiles.d/<name>/` (or under `$DOTFILES_D`); everything in it
is optional:

| In the overlay                | Used by   | What happens |
|-------------------------------|-----------|--------------|
| `nvim/lua/overlay/<mod>.lua`  | Neovim    | `<overlay>/nvim` joins the runtimepath after lazy.nvim has started, then every `overlay/*.lua` is required (overlays and modules sorted by name) once the keymaps are set. A module that fails is reported with one error message and startup continues. |
| `shell.sh`                    | bash, zsh | `shell/rc.sh` sources every `dotfiles.d/*/shell.sh` at its end. |
| `CHEATSHEET.md`               | Neovim    | Appended to `SPC ?` (cheat sheet). |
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

