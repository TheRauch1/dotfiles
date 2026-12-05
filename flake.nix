{
  description = "Neovim cockpit dotfiles, as a home-manager module: configs only, the importer brings the tools";

  # No inputs: the module installs nothing (it only links the configs). The
  # tools, the agent-config rendering and the packages live in the importer
  # (e.g. the nixos flake: modules/tools.nix, modules/agents/, pkgs/).
  outputs = { self }:
    {
      homeManagerModules.default = import ./nix/home.nix self;
    };
}
