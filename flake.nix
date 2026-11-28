{
  description = "Neovim cockpit dotfiles, as a home-manager module";

  # nixos-unstable: the tools here want to be fresh. A NixOS importer can
  # point this at its own unstable input (inputs.dotfiles.inputs.nixpkgs.follows)
  # so there is only one in its lock.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager }:
    let
      overlay = import ./nix/overlay.nix nixpkgs;

      # A standalone home-manager setup (no NixOS) for one kind of machine.
      home = system: hostModule:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            overlays = [ overlay ];
            config.allowUnfreePredicate = pkg:
              builtins.elem (nixpkgs.lib.getName pkg) [ "claude-code" ];
          };
          modules = [ self.homeManagerModules.default hostModule ];
        };
    in
    {
      # Importers apply the overlay themselves (home-manager ignores
      # nixpkgs.* options under useGlobalPkgs).
      overlays.default = overlay;
      homeManagerModules.default = import ./nix/home.nix self;

      # Named by kind of machine, not hostname: this repo is public.
      homeConfigurations.wsl = home "x86_64-linux" ./nix/hosts/wsl.nix;
    };
}
