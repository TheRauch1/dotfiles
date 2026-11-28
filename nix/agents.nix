# pi and opencode pointed at an agentgateway, on machines that run one. The
# gateway holds every credential; the agents hold none.
#
# Which models to offer is per machine, not in this (public) repo: a JSON
# list in `modelsFile` (see nix/render-agents.sh for the format). Each switch
# turns it into ~/.pi/agent/{models,mcp}.json and
# ~/.config/opencode/opencode.json, as plain files: the agents write back to
# them. After editing the list, switch again.
{ config, lib, pkgs, ... }:

let
  cfg = config.dotfiles.agents;
  render = pkgs.writeShellApplication {
    name = "render-agents";
    runtimeInputs = [ pkgs.jq pkgs.coreutils ];
    text = builtins.readFile ./render-agents.sh;
  };
in
{
  options.dotfiles.agents = {
    gateway = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "http://localhost:4000";
      description = ''
        The agentgateway the agents use. null leaves their configs alone
        (e.g. pi set up by cockpit/pi-endpoint.sh).
      '';
    };

    modelsFile = lib.mkOption {
      type = lib.types.str;
      default = "/etc/agentgateway/models.json";
      description = "This machine's model list; missing means no models.";
    };

    opencodePassword = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        The opencode server's password (HTTP basic auth, user "opencode"),
        for its background service, a manually run `opencode serve` and the
        clients that connect to one. Ends up in the Nix store: set it from a
        private repo, and only for a server that listens on localhost.
      '';
    };
  };

  config = lib.mkIf (config.dotfiles.enable && cfg.gateway != null) (lib.mkMerge [
    {
      home.activation.agentConfigs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${lib.getExe render} ${lib.escapeShellArgs [ cfg.modelsFile cfg.gateway ]} "$HOME" \
          || echo "dotfiles: agent configs not updated (see above)" >&2
      '';
    }
    (lib.mkIf (cfg.opencodePassword != null) {
      home.sessionVariables.OPENCODE_PASSWORD = cfg.opencodePassword;
      home.activation.opencodeService = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run install -Dm600 ${pkgs.writeText "service.json" (builtins.toJSON { password = cfg.opencodePassword; })} \
          "$HOME/.config/opencode/service.json"
      '';
    })
  ]);
}
