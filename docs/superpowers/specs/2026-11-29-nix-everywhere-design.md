# Nix everywhere: one home-manager setup for the VMs, WSL and the Mac

> **Superseded in part (2026-12-05):** the direction held up, but the
> packaging did not. pi and opencode are **not** built in dotfiles any more;
> they (and the tools) live in the private nixos flake (`pkgs/`,
> `modules/tools.nix`), and dotfiles is a pure config module. The WSL/Mac
> entry points are `homeConfigurations.wsl` / `.macbook` in nixos, not in
> dotfiles. See the READMEs of dotfiles and nixos.

## Intent

Today the user-level setup exists twice:

- **Tools:** `mise/config.toml` and `nix/home.nix` hold the same list, kept in sync by hand.
- **Links:** `setup.sh` and `nix/home.nix` both link nvim, cockpit, the pi extensions and `bin/`, each in its own way.
- **Personal tools in the system repo:** the NixOS repo holds things that belong to the user, not the VM. That's the pi and opencode packages (`nixos/pkgs/`), the agent configs (`nixos/home/agents.nix`), claude-code, btop and atuin. The Mac and WSL never get them.

mise also isn't reliable enough any more: npm language servers break, and "latest" drifts between machines.

So dotfiles becomes the one home-manager setup for every machine. Each machine gets it the same way:

| Machine | How it gets dotfiles |
|---|---|
| NixOS VM at home (VMware, host `nixos`) | home-manager module, imported by the nixos flake |
| NixOS VM at work (VMware Workstation, not built yet) | the same, as a second host in the nixos flake |
| WSL (Ubuntu 24.04) | standalone home-manager |
| Mac | standalone home-manager |

The nixos repo keeps only what is about that machine: sway, waybar, rofi, VS Code, agentgateway and the VMware workarounds. mise and the tool-installing half of `setup.sh` go away once the Mac is on Nix.

## Goals

- One tool list and one linking mechanism, used by every machine.
- The work VM is a second host of the nixos flake, nearly identical to the home VM. Nothing about either network goes in git: no addresses, hostnames of local services, model servers or keys. Those are entered on the machine itself.
- pi and opencode are built once, in dotfiles. They need to be newer than nixpkgs.
- Every machine gets opencode, atuin, btop and gh the same way. Claude Code comes from Nix on the NixOS VMs only (`dotfiles.claudeCode.enable`). On WSL and the Mac it stays on its own self-updating installer, as the user decided on 2026-11-29. Git config is not managed (see calls).
- The nixos repo shrinks to system concerns. It imports dotfiles and adds the VM-only home bits: sway, waybar, rofi and VS Code.
- Updates are deliberate and undoable. `flake.lock` is committed in both repos, and `home-manager switch --rollback` undoes a bad one.
- Configs stay live-linked to the checkout, as today, so editing nvim/ or cockpit/ needs no rebuild.

## Non-goals

- nix-darwin. Nix does not manage macOS system settings.
- GUI apps on the Mac. Ghostty and others stay in Homebrew, and Nix supplies only CLI tools and configs.
- The Windows side of WSL (Windows Terminal profile etc.) and NixOS-WSL. Ubuntu stays.

## Anti-goals: these would make it a failure even if it works

- **home-manager taking over hand-written shell files.** On WSL, `~/.zshrc` is oh-my-zsh, the agnoster theme, fzf and conda, plus the dotfiles line. home-manager must not own `~/.zshrc` there.
- **Overwriting `~/.pi/agent/models.json` or `settings.json` on WSL or the Mac.** On WSL they point pi at an endpoint set by `pi-endpoint.sh`. Only a machine with agentgateway gets generated agent configs.
- **Breaking the running `ide` session on WSL** (tmux socket `ide`, 9 windows) during the switch.
- **Secrets in the Nix store or in git.** Nothing new beyond the opencode localhost password that is already there.
- **The VM build changing behaviour** while things move between repos.

## Constraints

- **The dotfiles repo is public.** Nothing private goes in it: no hostnames, no model or server names, no addresses, no passwords. The opencode password is set by the nixos host config, which is in a private repo.
- **WSL:**
  - Ubuntu 24.04 with systemd on, so a multi-user Nix daemon works.
  - sudo needs a password, so the user runs the Nix installer.
  - 199G free.
- **Tools installed outside mise today:**
  - claude-code: native installer, `~/.local/bin/claude`, self-updating.
  - opencode: `~/.opencode/bin`.
  - btop and tmux: apt.
  - git: system.
- `shell/rc.sh` puts `~/.local/bin` and then the mise shims ahead of everything else on PATH.
- **The NixOS VM:**
  - It is on nixos-26.05, with nixpkgs-unstable only to get build tools (bun) for pi and opencode.
  - It has no `flake.lock` in git.
  - `apply.sh` overrides the `dotfiles` input with the local checkout.
- The `dotfiles` flake (`flake.nix`, `nix/`) is still untracked. `github:TheRauch1/dotfiles` has no flake yet, so the VM only builds through the `apply.sh` override.

## Approaches considered

1. **Nix + home-manager everywhere, mise removed (picked).**
   - For: one tool list, rollbacks, and pinned versions shared by every machine.
   - Against: Nix has to be installed on the Mac and WSL, there is no more "latest", and Nix errors now show up on all three machines.
   - The user picked it after weighing the Nix-on-Mac/WSL risks. Those are handled by using standalone home-manager only (no nix-darwin), the Determinate installer on the Mac, and GUI apps through Homebrew.
2. **Keep mise on the Mac and WSL, generate both mise and Nix from one list.**
   - For: smaller, and no Nix outside the VM.
   - Against: mise stays, and mise is the unreliable part.
3. **Nix only on the VM, mise only elsewhere, both lists kept by hand.**
   - That's today's state, and the problem this design fixes.

## Design

### dotfiles flake

**Inputs:**

- `nixpkgs`: nixos-unstable. User tools want freshness, and unstable has the build tools pi and opencode need.
- `home-manager`: master, following `nixpkgs`.

`flake.lock` is committed.

**Outputs:**

- `homeManagerModules.default`: everything personal (below). It uses the pkgs of whoever imports it, as today.
- `overlays.default`: `pi-coding-agent` and `opencode`, moved from `nixos/pkgs/` with their package.nix files.
  - The build tools come from dotfiles' own `nixpkgs`, so they work under NixOS 26.05 too. That's the same trick as `nixos/hosts/nixos/configuration.nix` today.
  - Importers apply it: the nixos flake in `nixpkgs.overlays`, the `homeConfigurations` in their pkgs. The module can't, because home-manager ignores `nixpkgs.*` options under `useGlobalPkgs`.
- `homeConfigurations.wsl`: x86_64-linux, WSL (named by role, not hostname: this repo is public).
- `homeConfigurations.mac`: aarch64-darwin, added in phase 2.
- Each `homeConfigurations` entry is a small file under `hosts/` that imports the module and sets its options.

### The module (`nix/home.nix`, split into files as it grows)

**Options:**

| Option | Default | What |
|---|---|---|
| `dotfiles.enable` | | Enables the module. |
| `dotfiles.checkout` | | Where the checkout lives. Kept from today. |
| `dotfiles.repo` | | The repo URL to clone from. Kept from today. |
| `dotfiles.ghostty.enable` | false | Ghostty and its config. True on the VM. The Mac links only the config, with the app from Homebrew. |
| `dotfiles.shell` | | How the shell picks up dotfiles (below). |
| `dotfiles.agents.gateway` | null | null or a URL. When set, generates pi `models.json` and `mcp.json`, plus `opencode.json` and `service.json`, pointing at it. That's today's `nixos/home/agents.nix`, moved. When null, pi and opencode configs are left alone. |

`dotfiles.shell` takes one of two values:

- `"home-manager"`: home-manager owns `.bashrc`/`.zshrc`. Used on the VM.
- `"rc-line"`: home-manager leaves the user's shell files alone, and the existing `. ~/.config/dotfiles/rc.sh` line does the work. Used on WSL and the Mac.

**Packages:**

- Today's list from `nix/home.nix`.
- Moved from nixos: claude-code, btop, opencode (the free-models-off wrapper), git, and atuin (`programs.atuin`, sync off, shell integration via the chosen shell mode).

**Links:** as today, `mkOutOfStoreSymlink` into the checkout.

**`shell/rc.sh`:**

- Sources `~/.nix-profile/etc/profile.d/hm-session-vars.sh` when it exists, so `home.sessionVariables` work in "rc-line" mode.
- In phase 3 the mise shims leave PATH.
- `~/.local/bin` stays first for the `bin/` commands.

### nixos repo

- **flake.nix:** keeps `nixpkgs` 26.05. `dotfiles.inputs.nixpkgs.follows = "nixpkgs-unstable"`, so there is one unstable in the lock. `flake.lock` gets committed.
- **Removed:**
  - `pkgs/`, and the overlay in `hosts/nixos/configuration.nix` (the dotfiles module brings it).
  - `home/agents.nix`.
  - claude-code and btop from `home/packages.nix`.
  - atuin from `home/default.nix`.
- **`home/default.nix`:**
  - Sets `dotfiles.shell = "home-manager"` and `dotfiles.ghostty.enable = true`.
  - Sets `dotfiles.agents.gateway = "http://localhost:4000"` when `osConfig.local.agentgateway.enable`.
  - The model list no longer lives in Nix. It comes from the machine's `/etc/agentgateway/models.json` (see "Machine-local settings").
- **Kept:**
  - sway, waybar, rofi, vscode, foot, pavucontrol and fonts.
  - The agentgateway module.
  - `apply.sh` with its override.

### Two NixOS hosts, machine-local settings

**Hosts.** The nixos flake gets one host per VM:

- `nixos`: the home VM, as today.
- `work`: added once that VM exists.

Shared NixOS config moves to `hosts/common/`: sway, the VMware workarounds, nix gc, users, and the agentgateway module. Each host directory keeps only:

- `hardware-configuration.nix`;
- the hostname;
- what really differs (`local.agentgateway.enable`, ...).

home-manager is the same for both.

**Machine-local settings.** The work VM's models and endpoints differ completely from home, and neither network belongs in git. So the gateway's model setup moves out of the repo and onto each machine, in `/etc/agentgateway/`:

- **`config.yaml`:** the whole gateway config.
  - It's created once from `modules/agentgateway/config.example.yaml`, which has no addresses or names, only the structure and Context7. After that it is never overwritten (tmpfiles `C`, copy if missing).
  - The container mounts this file instead of the store copy.
  - The user edits it with `sudo -e`, then restarts the gateway.
- **`gateway.env`:** keys, as today.
- **`models.json`:** the models the agents should offer. No secrets, so it's readable by the user.
  - For example, `[{"id": "local/<model>", "name": "...", "context": 131072, "output": 32768, "input": ["text","image"], "reasoning": true}]`.
  - On each switch, home-manager activation turns it into pi `models.json` and `opencode.json`. Today those come from Nix values.
  - If the file is missing, the agents get the gateway but no models.
- **Fields.** Required per entry: `id`, `name`, `context`, `output`, `input`, `reasoning`.
  - Optional per entry: `compat` (pi) and `thinkingLevelMap` (pi).
  - If `compat` is left out, today's llama.cpp values apply: `supportsDeveloperRole=false`, `supportsStore=false`, `maxTokensField=max_tokens`, `supportsReasoningEffort=true`.
  - If `thinkingLevelMap` is left out, pi's default applies.
  - `cost` is always 0.
  - opencode's default model is the first entry. Its model key is the `id` after the first `/`.
  - With today's model, home and work both produce exactly today's files.

This also removes the `LOCAL_LLM_URL` variable added on 2026-11-29: the address just sits in the machine's own `config.yaml`.

Rejected alternatives:

- **Keep config.yaml in git and use only env vars for addresses.** At work it isn't just the addresses that differ but the endpoints, their count and their providers.
- **A private second repo for machine settings.** That's more to keep in sync, and a work machine shouldn't pull a personal repo of secrets.

### Migration, in phases

Each phase leaves every machine working.

**Phase 1a: restructure, VM first.**

1. Move the overlay and agents into dotfiles, then commit and push the dotfiles flake.
2. Point nixos at it. On the VM, `nixos-rebuild build` must succeed, and its result is compared against the current system:
   - same pi, opencode, claude-code, btop and atuin versions;
   - same generated agent config files;
   - waybar unchanged.
3. The user switches.

**Phase 1a': machine-local gateway settings and `hosts/common/`, on the home VM.**

1. Before switching, the user copies today's settings into `/etc/agentgateway/`: the endpoint into `config.yaml`, the model list into `models.json`.
2. Check after switching:
   - `curl localhost:4000/v1/models` lists the model;
   - pi and opencode show the same model as before;
   - Context7 works through `/mcp`.

The work VM comes later. Install NixOS, add `hosts/work/` with its hardware config, then switch. On first boot the gateway starts from the example config, and the user fills in `/etc/agentgateway/` there.

**Phase 1b: WSL.**

1. The user installs Nix with the Determinate Systems installer, which needs sudo. It's the same installer as on the Mac, it turns flakes on and it has a clean uninstaller. Before planning, check that it puts `~/.nix-profile/bin` on PATH for Ubuntu's zsh (`/etc/zsh/zshrc`). If it doesn't, `rc.sh` adds it.
2. `nix run home-manager -- switch -b hm-bak --flake ~/dev/dotfiles#wsl`.

What that does on WSL:

- **Existing links are replaced, not broken.** setup.sh's links (`~/.config/nvim` → checkout, etc.) become home-manager links to the same checkout, and `-b hm-bak` moves anything in the way aside. The running nvim and tmux keep working: they already have their files open, and the directory they point to is the same.
- **Nothing visible changes in running shells.** The mise shims stay ahead of `~/.nix-profile/bin` on PATH. Nix tools take over only in new shells, after rc.sh changes in phase 3, or with mise removed.
- **Checks:**
  - a new shell finds the Nix nvim, pi, gh and LSPs (with PATH reordered for the test shell only);
  - a new ide window works;
  - `~/.pi/agent/models.json` and `settings.json` are untouched (checksum before and after).

During phase 1b the user removes the old `~/.opencode` install and its PATH line in `~/.zshrc` by hand, so the Nix opencode is the one that runs.

**Phase 2: Mac.**

1. The Determinate installer, then the darwin `homeConfiguration`.
2. Ghostty and other apps stay in Homebrew.

**Phase 3: remove mise** once both machines have run a week or two.

- Drop the mise shims from rc.sh and delete `mise/config.toml`.
- `setup.sh` becomes a short bootstrap: check for Nix, then run home-manager switch for this host.
- Remove the old apt btop if wanted.
- Update the README.

### Updating

In dotfiles:

1. `nix flake update`
2. `home-manager switch --flake .#<host>` on WSL and the Mac
3. `./apply.sh` for the VM; the nixos lock follows dotfiles via `nix flake update dotfiles`.

pi and opencode get bumped in their package.nix, as today. A bad update is undone with `home-manager switch --rollback`, or by `git revert` on the lock.

## Overlays

`~/.config/dotfiles.d/` overlays stay as they are, except for `mise.toml`, which goes away in phase 3. None exist on WSL, and the user hasn't named any on the Mac. If one turns up there, it gets a way to add Nix packages then.

## Left to the builder

- Splitting the module into files.
- The exact host file layout under `hosts/`.
- Whether `hosts/` holds per-host `home.username`/`homeDirectory`.
- How to diff the VM closures in phase 1a (e.g. `nix store diff-closures`).
- The test commands for each phase.

## Calls made (not confirmed by the user)

- nixos-unstable for the dotfiles flake; the VM's system stays on 26.05.
- home-manager does not own `~/.zshrc` on WSL and the Mac ("rc-line" mode).
- Agent configs (pi, opencode) are generated only on machines with agentgateway.
- The `ide` session on WSL is left running through the switch, not restarted.
- The machine-local gateway and model files, and their paths (see "Machine-local settings"), plus the `models.json` fields and defaults.
- Git config (identity, ignores) is not managed by home-manager on any machine. Hand-written `~/.gitconfig` files stay. Nix only supplies the git binary. That way no work email goes in git.
- atuin behaves the same everywhere: Ctrl-R and the up arrow, as on the VM today. On WSL and the Mac it loads after fzf (rc.sh runs last in `.zshrc`), so it wins Ctrl-R. The existing zsh history is imported once (`atuin import auto`).
- The Determinate installer on WSL and the Mac.
