# Nix everywhere, phase 1: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** dotfiles becomes the one home-manager setup. The home NixOS VM consumes it, and WSL runs it standalone. Phase 1 of the spec; the Mac and mise removal come later.

**Architecture:**
- **The dotfiles flake** (public) has three outputs:
  - a home-manager module (tools, links, shell hook, agent configs rendered from a machine-local `models.json`);
  - an overlay (pi, opencode);
  - `homeConfigurations.wsl`.
- **The nixos flake** (private):
  - consumes the module and the overlay;
  - splits into `hosts/common/` and `hosts/nixos/`;
  - makes agentgateway's config machine-local in `/etc/agentgateway/`.

**Tech Stack:** Nix flakes, home-manager, nixpkgs-unstable (dotfiles) and nixos-26.05 (system), jq, bash.

**Spec:** `docs/superpowers/specs/2026-11-29-nix-everywhere-design.md`

## Global Constraints

- dotfiles is public: no hostnames, model or server names, addresses or passwords in it.
- No secrets in the Nix store or in git.
- Configs stay out-of-store symlinks into `dotfiles.checkout`.
- On WSL, home-manager must not write `~/.zshrc`, `~/.bashrc`, `~/.pi/agent/models.json` or `~/.pi/agent/settings.json` (rc-line mode, no gateway).
- The running `ide` tmux session on WSL must survive the switch.
- Building is done on the VM (WSL has no Nix until task 5). Switching the VM is the user's job (sudo).

## Review Focus

1. `/etc/agentgateway/models.json` missing, or `[]`: the agents get the gateway and no models, activation does not fail. Covered by the render test.
2. A model id without a `/`: the opencode key falls back to the whole id. Covered by the render test.
3. The example gateway config must start a gateway with no LLM endpoints (fresh work VM). Tested on the VM with podman.
4. The WSL switch with setup.sh's links already in place: `-b hm-bak` moves them aside, and nvim still resolves to the checkout. Checked in task 5.
5. bash and zsh both source `~/.config/dotfiles/hm.sh` without errors when atuin is missing (before the first switch). Checked in task 2.

---

### Task 1: dotfiles flake, overlay and packages

**Files:**
- Modify: `flake.nix`
- Create: `nix/overlay.nix`
- Create: `nix/pkgs/pi-coding-agent/package.nix` (moved from `nixos/pkgs/`)
- Create: `nix/pkgs/opencode/package.nix` (moved from `nixos/pkgs/`)
- Create: `flake.lock`

**Interfaces:**
- **Produces:**
  - `overlays.default`: an overlay adding `pi-coding-agent` and `opencode`. It takes `bun` and `models-dev` from the dotfiles `nixpkgs` input.
  - `homeManagerModules.default`.
  - `homeConfigurations.wsl` (task 3).
- **Inputs:**
  - `nixpkgs` = `github:NixOS/nixpkgs/nixos-unstable`
  - `home-manager` = `github:nix-community/home-manager`, following `nixpkgs`.

- [ ] Move both package.nix files; write the overlay as a function of the flake's `nixpkgs`.
- [ ] `nix flake lock` on the VM, then copy `flake.lock` back.
- [ ] Verify on the VM: `nix build .#…` isn't exposed, so build with `nix eval --raw` on the overlaid pi/opencode version strings. Expect the same versions as the VM runs today.

### Task 2: the module (tools, links, shell modes, agents)

**Files:**
- Modify: `nix/home.nix`
- Create: `nix/agents.nix`
- Create: `nix/render-agents.sh`
- Create: `tests/nix/test_render_agents.sh`
- Modify: `shell/rc.sh`

**Interfaces:**

| Option | Type | Default |
|---|---|---|
| `dotfiles.shell` | `enum [ "home-manager" "rc-line" ]` | `"rc-line"` |
| `dotfiles.claudeCode.enable` | bool | false |
| `dotfiles.agents.gateway` | nullOr str | null |
| `dotfiles.agents.modelsFile` | str | `"/etc/agentgateway/models.json"` |
| `dotfiles.agents.opencodePassword` | nullOr str | null |

`nix/render-agents.sh <models.json> <gateway-url> <home>` writes:
- `<home>/.pi/agent/models.json` (0644): provider `agentgateway`
- `<home>/.pi/agent/mcp.json` (0644)
- `<home>/.config/opencode/opencode.json` (0644)

A missing or `[]` models file gives an empty model list. In opencode, the model key is the id after the first `/`; an id without a `/` uses the whole id. The default `model` is `agentgateway/<key of the first entry>`, and is left out when there are no models.

pi defaults:
- per-model `compat`, when given, is passed through;
- the provider `compat` is `{supportsDeveloperRole:false, supportsStore:false, maxTokensField:"max_tokens", supportsReasoningEffort:true}`;
- `cost` is all 0;
- `thinkingLevelMap` is passed through when given.

**Packages:**
- today's `nix/home.nix` list;
- `btop`;
- opencode wrapped with `OPENCODE_DISABLE_FREE_MODELS=1`;
- `claude-code` when `claudeCode.enable`;
- `programs.atuin` (sync off).

**Shell modes:**
- `"home-manager"`: `programs.bash.enable` plus the rc.sh hook in `initExtra`, and atuin's bash integration.
- `"rc-line"`: writes `~/.config/dotfiles/hm.sh`, which sources `hm-session-vars.sh`, puts `~/.nix-profile/bin` ahead of the mise shims (with `~/.local/bin` still first) and inits atuin for zsh or bash. `shell/rc.sh` sources `hm.sh` when it exists.

- [ ] Write `tests/nix/test_render_agents.sh`. Three cases:
  1. Today's model, as the fixture `tests/nix/fixtures/models.json` with `local/test-model`: the output matches `tests/nix/fixtures/expected/*` (compared with `jq -S`).
  2. A missing file: the model lists are empty and there is no `model` key in opencode.json.
  3. An id `plain` without a `/`: the opencode key is `plain`.
- [ ] Run it and expect a failure (no script yet).
- [ ] Write `render-agents.sh` with bash and jq, then run the test and expect a pass.
- [ ] Write `agents.nix`: activation runs the script after `writeBoundary`, then writes `service.json` (0600) when a password is set, plus `home.sessionVariables.OPENCODE_PASSWORD`.
- [ ] Update `home.nix` and `rc.sh`, then run `bash -n` and `zsh -n` on rc.sh and on a sample `hm.sh`.
- [ ] Commit.

### Task 3: `homeConfigurations.wsl`

**Files:**
- Create: `nix/hosts/wsl.nix`
- Modify: `flake.nix`

Settings: `home.username = "kajra"`, `homeDirectory = "/home/kajra"`, `stateVersion = "26.05"`, `dotfiles.enable`, `shell = "rc-line"`, no gateway, no claudeCode. pkgs come from the dotfiles nixpkgs with the overlay.

- [ ] On the VM: `nix build path:~/dev/dotfiles#homeConfigurations.wsl.activationPackage` succeeds.
- [ ] The resulting `home-files` contain no `.zshrc`, `.bashrc` or `.pi/agent/models.json`.
- [ ] Commit, then push dotfiles.

### Task 4: nixos repo consumes dotfiles, hosts/common, machine-local gateway

**Files:**
- Modify: `nixos/flake.nix`. `dotfiles.inputs.nixpkgs.follows = "nixpkgs-unstable"` and `dotfiles.inputs.home-manager.follows = "home-manager"`.
- Create: `nixos/hosts/common/default.nix`. Everything in today's `configuration.nix` except:
  - hardware;
  - hostname;
  - the GRUB device;
  - `local.agentgateway`.
- Modify: `nixos/hosts/nixos/configuration.nix`. It keeps only the items listed above, and imports `../common`.
- Delete: `nixos/pkgs/`, `nixos/home/agents.nix`. Remove the overlay block; use `inputs.dotfiles.overlays.default`.
- Modify: `nixos/home/default.nix` and `nixos/home/packages.nix`.
  - Remove atuin, claude-code and btop.
  - Set `dotfiles.shell = "home-manager"` and `dotfiles.claudeCode.enable = true`.
  - Set `dotfiles.agents.gateway = if osConfig.local.agentgateway.enable then "http://localhost:4000" else null`.
  - Set `dotfiles.agents.opencodePassword` (the value stays in the private nixos repo).
- Rename: `modules/agentgateway/config.yaml` to `config.example.yaml`. It has no LLM endpoints, only a commented example; MCP has Context7.
- Modify: `modules/agentgateway/default.nix`.
  - tmpfiles:
    - `d /etc/agentgateway 0755`;
    - `C /etc/agentgateway/config.yaml` from the example, then `z … 0644 agentgateway agentgateway`;
    - `f /etc/agentgateway/models.json 0644 root root - []`;
    - `gateway.env` as before.
  - The container mounts `/etc/agentgateway/config.yaml:/config.yaml:ro`.
- Modify: `nixos/README.md`.
- Create: `nixos/flake.lock`.

- [ ] Start the example config in a throwaway podman container on the VM. It must start and answer `GET /v1/models` with an empty list.
- [ ] Build on the VM (`nixos-rebuild build`, with the dotfiles override) and diff closures against the current system. Expected:
  - pi, opencode, claude-code, btop and atuin versions unchanged;
  - waybar config unchanged.
- [ ] Render today's files: run `render-agents.sh` on the VM with the model list the user will put in `/etc/agentgateway/models.json`. Compare to the current `~/.pi/agent/models.json` and `opencode.json` with `jq -S`. Expected difference: only the pi provider key (`local` becomes `agentgateway`).
- [ ] Commit and push nixos, with `flake.lock` locked against the pushed dotfiles.
- [ ] User: write `/etc/agentgateway/config.yaml` (endpoint) and `models.json` (model list), then switch.

### Task 5: WSL

- [ ] In a tmux session `nix-install` (outside `ide`), the user installs Nix:

  ```sh
  curl -fsSL https://install.determinate.systems/nix | sh -s -- install
  ```

- [ ] Record checksums of `~/.pi/agent/models.json` and `settings.json`.
- [ ] Run:

  ```sh
  nix run home-manager -- switch -b hm-bak --flake ~/dev/dotfiles#wsl
  ```

- [ ] Checks:
  - In a fresh `zsh -i`, `command -v nvim pi gh rg opencode atuin` point to Nix paths, while `claude` stays at `~/.local/bin`.
  - `~/.config/nvim` resolves to the checkout.
  - The checksums are unchanged.
  - `tmux -L ide ls` still lists the session.
- [ ] With the user's OK: remove `~/.opencode` and its PATH line in `~/.zshrc` (backed up first), then `atuin import auto`.
