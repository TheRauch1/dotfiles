{
  description = "Neovim cockpit dotfiles, as a home-manager module: configs only, the importer brings the tools";

  # No inputs: the home-manager module uses the importer's pkgs for config
  # rendering (agents.nix) and installs nothing itself. The tools and the
  # packages live in the importer (e.g. the nixos flake: modules/tools.nix,
  # pkgs/).
  outputs = { self }:
    {
      homeManagerModules.default = import ./nix/home.nix self;
    };
}
