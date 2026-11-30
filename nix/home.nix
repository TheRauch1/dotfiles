# home-manager module: the tools, and the configs linked to a live checkout of
# this repo, so editing nvim/ or cockpit/ needs no rebuild and lazy.nvim can
# still write nvim/lazy-lock.json. Used by the NixOS VMs (imported by their
# flake) and standalone on WSL and the Mac (flake.nix: homeConfigurations).
#
#   imports = [ dotfiles.homeManagerModules.default ];
#   nixpkgs.overlays = [ dotfiles.overlays.default ];   # pi, opencode
#   dotfiles.enable = true;
self:
{ config, lib, pkgs, ... }:

let
  cfg = config.dotfiles;
  live = path: config.lib.file.mkOutOfStoreSymlink "${cfg.checkout}/${path}";
  commands = builtins.attrNames (builtins.readDir "${self}/bin");
  ownShell = cfg.shell == "home-manager";

  # opencode with free models (opencode Zen models with no price) hidden on
  # every run, its server included, whatever environment launches it.
  opencode = pkgs.symlinkJoin {
    name = "opencode-${pkgs.opencode.version}";
    paths = [ pkgs.opencode ];
    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
    postBuild = ''
      rm $out/bin/opencode
      makeWrapper ${lib.getExe pkgs.opencode} $out/bin/opencode \
        --set OPENCODE_DISABLE_FREE_MODELS 1
    '';
    inherit (pkgs.opencode) meta;
  };
in
{
  imports = [ ./agents.nix ];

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
      # ssh: pushes from the checkout work with the machine's GitHub key. A new
      # machine gets the checkout copied by hand (a tarball), not cloned, so
      # the clone never has to work before the key is there.
      default = "git@github.com:TheRauch1/dotfiles.git";
      description = "Cloned to `checkout` when that doesn't exist yet.";
    };

    shell = lib.mkOption {
      type = lib.types.enum [ "home-manager" "rc-line" ];
      default = "rc-line";
      description = ''
        "home-manager": home-manager owns ~/.bashrc and sources shell/rc.sh
        from it. "rc-line": your own ~/.bashrc / ~/.zshrc stay untouched and
        their line `. ~/.config/dotfiles/rc.sh` (setup.sh adds it) picks up
        the Nix profile, session variables and atuin.
      '';
    };

    ghostty.enable = lib.mkEnableOption "Ghostty and its config";

    foot.enable = lib.mkEnableOption ''
      foot and its config (foot/foot.ini), set up like Ghostty. For
      machines where Ghostty is slow, such as VMs without a GPU path
    '';

    claudeCode.enable = lib.mkEnableOption ''
      Claude Code from nixpkgs. Off where its own installer (self-updating)
      is used instead
    '';
  };

  config = lib.mkIf cfg.enable {
    home.packages = with pkgs; [
      neovim
      tmux
      git
      pi-coding-agent
      opencode
      gh
      ripgrep
      fd
      lazygit
      fzf
      btop
      nodejs
      uv

      # Language servers: Neovim finds them on PATH.
      ruff
      ty
      rust-analyzer
      tinymist
      typescript # 5.x, so Neovim uses typescript-language-server (see lsp.lua)
      typescript-language-server
      bash-language-server
      yaml-language-server
      vscode-langservers-extracted

      # Formatters conform runs on save for the languages mise doesn't cover.
      nixfmt
      dockerfmt
    ]
    ++ lib.optional cfg.ghostty.enable ghostty
    ++ lib.optional cfg.foot.enable foot
    ++ lib.optional cfg.claudeCode.enable claude-code;

    # Shell history in a searchable database; Ctrl-R opens it. Local only:
    # nothing is synced.
    programs.atuin = {
      enable = true;
      settings.auto_sync = false;
      # In "rc-line" mode rc.sh starts it instead (see hm.sh below).
      enableBashIntegration = ownShell;
      enableZshIntegration = ownShell;
    };

    programs.bash.enable = lib.mkIf ownShell true;
    programs.bash.initExtra = ''
      [ -f ~/.config/dotfiles/rc.sh ] && . ~/.config/dotfiles/rc.sh
    '';
    programs.zsh.initContent = ''
      [ -f ~/.config/dotfiles/rc.sh ] && . ~/.config/dotfiles/rc.sh
    '';

    xdg.configFile = {
      "nvim".source = live "nvim";
      "cockpit".source = live "cockpit";
      "dotfiles/rc.sh".source = live "shell/rc.sh";
    } // lib.optionalAttrs cfg.ghostty.enable {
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
            if [ -n "''${ZSH_VERSION-}" ]; then
              eval "$(${lib.getExe pkgs.atuin} init zsh)"
            elif [ -n "''${BASH_VERSION-}" ]; then
              . ${pkgs.bash-preexec}/share/bash/bash-preexec.sh
              eval "$(${lib.getExe pkgs.atuin} init bash)"
            fi
            ;;
        esac
      '';
    };

    home.file = {
      # Personal GitHub identity (name, noreply email). ~/.gitconfig, which is
      # hand-written and not managed here, includes it for TheRauch1 remotes.
      ".gitconfig-personal".source = live "git/gitconfig-personal";
      ".pi/agent/extensions/cockpit.ts".source = live "pi/extensions/cockpit.ts";
      ".pi/agent/extensions/command-gate.ts".source = live "pi/extensions/command-gate.ts";
    } // lib.genAttrs (map (c: ".local/bin/${c}") commands)
      (f: { source = live "bin/${baseNameOf f}"; });

    # atuin only records from the moment it is installed. A machine whose
    # shells predate it imports that history once: the missing DB is the
    # marker, so later switches never import (and never duplicate) again.
    home.activation.atuinImport = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -e "$HOME/.local/share/atuin/history.db" ]; then
        [ -f "$HOME/.bash_history" ] && run ${lib.getExe pkgs.atuin} import bash || true
        [ -f "$HOME/.zsh_history" ] && run ${lib.getExe pkgs.atuin} import zsh || true
      fi
    '';

    home.activation.dotfilesCheckout = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -e ${lib.escapeShellArg cfg.checkout} ]; then
        run ${pkgs.git}/bin/git clone ${lib.escapeShellArg cfg.repo} ${lib.escapeShellArg cfg.checkout} \
          || echo "dotfiles: clone failed; links into ${cfg.checkout} stay broken until it exists" >&2
      fi
    '';
  };
}
