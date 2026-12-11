# home-manager module: the configs, linked to a live checkout of this repo
# so editing nvim/ or cockpit/ needs no rebuild and lazy.nvim can still
# write nvim/lazy-lock.json. Installs nothing by itself: the importer
# provides the tools (e.g. the nixos flake's tools aspect: neovim, tmux,
# the agents, ...).
#
#   imports = [ dotfiles.homeManagerModules.default ];
#   dotfiles.enable = true;
self:
{ config, lib, pkgs, ... }:

let
  cfg = config.dotfiles;
  live = path: config.lib.file.mkOutOfStoreSymlink "${cfg.checkout}/${path}";
  commands = builtins.attrNames (builtins.readDir "${self}/bin");
  ownShell = cfg.shell == "home-manager";
in
{
  options.dotfiles = {
    enable = lib.mkEnableOption "the dotfiles (Neovim, cockpit, pi, tools)";

    checkout = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/dev/dotfiles";
      description = ''
        Where this repo is checked out. The configs link here, not into the
        Nix store. Cloned from `repo` on activation if missing.
      '';
    };

    repo = lib.mkOption {
      type = lib.types.str;
      # Public repo: an anonymous https clone works anywhere; set the
      # ssh URL to push from this checkout with the machine's GitHub key.
      default = "https://github.com/TheRauch1/dotfiles.git";
      description = "Cloned to `checkout` when that doesn't exist yet.";
    };

    shell = lib.mkOption {
      type = lib.types.enum [ "home-manager" "rc-line" ];
      default = "rc-line";
      description = ''
        "home-manager": home-manager owns ~/.bashrc and sources shell/rc.sh
        from it. "rc-line": your own ~/.bashrc / ~/.zshrc stay untouched and
        their line `. ~/.config/dotfiles/rc.sh` picks up the Nix profile,
        session variables and atuin.
      '';
    };

    ghostty.enable = lib.mkEnableOption ''
      the Ghostty config. The importer decides on the package (the nixos
      flake installs Ghostty on Linux; the Mac uses Homebrew, this only
      links the config)
    '';

    foot.enable = lib.mkEnableOption ''
      the foot config (foot/foot.ini), set up like Ghostty. For machines
      where Ghostty is slow, such as VMs without a GPU path; the importer
      installs the package
    '';

    agents.commandRules = lib.mkOption {
      type = lib.types.attrsOf lib.types.attrs;
      default = { };
      description = ''
        The agents' command rules, per command (format and semantics:
        agents/command-rules.json): this repo's, and a machine's own on top.
        A command set here replaces this repo's entry for it whole (e.g.
        kubectl = { default = "deny"; }). Written to
        ~/.config/agents/command-rules.json for pi's command gate; the
        opencode and nono renderers read the option.
      '';
    };

    agents.runner = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = lib.literalExpression ''lib.getExe pkgs.my-agent-container'';
      description = ''
        A sandbox of this machine's own for the agents, instead of nono:
        bin/agent-run (the cockpit's agent pane, Neovim's agent drawer)
        hands every agent to it as `<runner> <agent> [args...]`. Linked to
        ~/.config/agents/runner; the nono profiles are then not linked. null
        (the default) runs the agents in nono.
      '';
    };

    nono.siteProfile = lib.mkOption {
      type = lib.types.path;
      default = live "nono/agent-site.json";
      defaultText = lib.literalExpression ''"<checkout>/nono/agent-site.json" (adds nothing)'';
      description = ''
        This machine's nono profile agent-site, which every agent profile
        (nono/profiles/agent-<name>.json) extends after agent-base: an
        upstream proxy, more domains, command policies that broker the
        credentials of CLIs. The default adds nothing.
      '';
    };

    claudeCode.enable = lib.mkEnableOption ''
      kept for the importers: the nixos flake installs Claude Code from
      nixpkgs when this is set; elsewhere its own self-updating installer
      is used
    '';
  };

  config = lib.mkIf cfg.enable {
    # This repo's rules at default priority: a machine's entry for a command
    # replaces it.
    dotfiles.agents.commandRules = lib.mapAttrs (_: lib.mkDefault)
      (lib.importJSON "${self}/agents/command-rules.json").commands;

    programs.bash.enable = lib.mkIf ownShell true;
    programs.bash.initExtra = ''
      [ -f ~/.config/dotfiles/rc.sh ] && . ~/.config/dotfiles/rc.sh
    '';
    # zsh, where home-manager owns it (the NixOS machines' login shell):
    # the rest of a command from your history in grey as you type (atuin
    # feeds it, shell/suggest.zsh keeps what can work here), colours for what you type, completion with a menu (rc.sh).
    programs.zsh = {
      enable = lib.mkIf ownShell true;
      initContent = ''
        [ -f ~/.config/dotfiles/rc.sh ] && . ~/.config/dotfiles/rc.sh
      '';
      # EDITOR=nvim would otherwise start the line editor in vi mode.
      defaultKeymap = "emacs";
      history = {
        size = 10000;
        save = 100000;
        ignoreSpace = true;
      };
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;
    };
    # Up / Down search zsh's own history: start it from bash's, once (atuin
    # already has that for Ctrl-R and the suggestions).
    home.activation.zshHistoryFromBash = lib.mkIf ownShell
      (lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ ! -e "${config.programs.zsh.history.path}" ] && [ -f "$HOME/.bash_history" ]; then
          run cp "$HOME/.bash_history" "${config.programs.zsh.history.path}"
        fi
      '');

    xdg.configFile = {
      "nvim".source = live "nvim";
      "lazygit/config.yml".source = live "lazygit/config.yml";
      "cockpit".source = live "cockpit";
      "dotfiles/rc.sh".source = live "shell/rc.sh";
      "dotfiles/suggest.zsh".source = live "shell/suggest.zsh";
      "starship.toml".source = live "shell/starship.toml";
      # From the store, not live: a machine's rules are merged in.
      "agents/command-rules.json".text = builtins.toJSON { commands = cfg.agents.commandRules; };
    } // (if cfg.agents.runner != null then {
      "agents/runner".source = cfg.agents.runner;
    } else {
      # The agents' sandbox profiles (bin/agent-run), one link per file so the
      # host's agent-site sits next to them. Live: a new domain in
      # agent-base.json applies at the next agent start.
      "nono/profiles/agent-site.json".source = cfg.nono.siteProfile;
    } // lib.mapAttrs' (f: _: lib.nameValuePair "nono/profiles/${f}" { source = live "nono/profiles/${f}"; })
      (builtins.readDir "${self}/nono/profiles"))
    // lib.optionalAttrs cfg.ghostty.enable {
      "ghostty/config".source = live "ghostty/config";
    } // lib.optionalAttrs cfg.foot.enable {
      "foot/foot.ini".source = live "foot/foot.ini";
    } // lib.optionalAttrs (!ownShell) {
      # Sourced by rc.sh: what home-manager would otherwise put in the shell
      # files it owns.
      "dotfiles/hm.sh".text = ''
        # Written by home-manager (dotfiles.shell = "rc-line"); sourced by rc.sh.
        if [ -f ${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh ]; then
          . ${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh
        fi
        # Nix's tools ahead of anything older (mise); ~/.local/bin stays first.
        export PATH="$HOME/.local/bin:${config.home.profileDirectory}/bin:$PATH"
        case $- in
          *i*)
            # atuin (if the importer installed it) on Ctrl-R; Up / Down stay
            # the shell's (rc.sh). zsh needs nothing else, bash needs
            # bash-preexec (the nixos flake puts it at
            # ~/.local/share/bash-preexec/bash-preexec.sh).
            if command -v atuin >/dev/null 2>&1; then
              if [ -n "''${ZSH_VERSION-}" ]; then
                eval "$(atuin init zsh --disable-up-arrow)"
              elif [ -n "''${BASH_VERSION-}" ]; then
                if [ -f "$HOME/.local/share/bash-preexec/bash-preexec.sh" ]; then
                  . "$HOME/.local/share/bash-preexec/bash-preexec.sh"
                  eval "$(atuin init bash --disable-up-arrow)"
                fi
              fi
            fi
            # The prompt (shell/starship.toml), after atuin: starship then
            # hooks into bash-preexec instead of setting its own trap.
            if command -v starship >/dev/null 2>&1 && [ "$TERM" != dumb ]; then
              if [ -n "''${ZSH_VERSION-}" ]; then
                eval "$(starship init zsh)"
              elif [ -n "''${BASH_VERSION-}" ]; then
                eval "$(starship init bash --print-full-init)"
              fi
            fi
            # zsh: the rest of a command from your history in grey as you type
            # (atuin feeds it, shell/suggest.zsh keeps what can work here).
            if [ -n "''${ZSH_VERSION-}" ]; then
              . ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh
            fi
            ;;
        esac
      '';
    };

    # lazygit looks in ~/Library/Application Support on macOS; this points
    # it (and snacks.nvim's lazygit) at the linked config everywhere.
    home.sessionVariables.LG_CONFIG_FILE = "${config.xdg.configHome}/lazygit/config.yml";

    home.file = {
      # Personal GitHub identity (name, noreply email). ~/.gitconfig, which is
      # hand-written and not managed here, includes it for TheRauch1 remotes.
      ".gitconfig-personal".source = live "git/gitconfig-personal";
      ".pi/agent/extensions/cockpit.ts".source = live "pi/extensions/cockpit.ts";
      ".pi/agent/extensions/command-gate.ts".source = live "pi/extensions/command-gate.ts";
    }
    # Every agent's global instructions: a refusal or a "no" is final, never
    # something to work around (agents/AGENTS.md).
    // lib.genAttrs [
      ".claude/CLAUDE.md"
      ".pi/agent/AGENTS.md"
      ".omp/agent/AGENTS.md"
      ".codex/AGENTS.md"
      ".config/opencode/AGENTS.md"
      ".freehand/AGENTS.md"
    ] (_: { source = live "agents/AGENTS.md"; })
    # The commands from the Nix store, not live like the rest: the agents'
    # sandbox (nono, with command policies) only executes files from
    # directories nothing can write to, and agents run ide-pane. Editing
    # bin/ therefore takes a switch to apply.
    // lib.genAttrs (map (c: ".local/bin/${c}") commands)
      (f: { source = "${self}/bin/${baseNameOf f}"; })
    # The agent skills, in each agent's own skills directory: ~/.agents/skills
    # (pi, codex), ~/.claude/skills (Claude Code, opencode), ~/.freehand/skills.
    // lib.concatMapAttrs (skill: _:
      lib.genAttrs [ ".agents/skills/${skill}" ".claude/skills/${skill}" ".freehand/skills/${skill}" ]
        (_: { source = live "skills/${skill}"; }))
      (builtins.readDir "${self}/skills");

    home.activation.dotfilesCheckout = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -e ${lib.escapeShellArg cfg.checkout} ]; then
        if command -v git >/dev/null 2>&1; then
          run git clone ${lib.escapeShellArg cfg.repo} ${lib.escapeShellArg cfg.checkout} \
            || echo "dotfiles: clone failed; links into ${cfg.checkout} stay broken until it exists" >&2
        else
          echo "dotfiles: git not on PATH; clone ${lib.escapeShellArg cfg.repo} to ${lib.escapeShellArg cfg.checkout} by hand" >&2
        fi
      fi
    '';
  };
}
