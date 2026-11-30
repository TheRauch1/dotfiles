# A flake-shaped file: the constructs a Nix buffer is read for.
{
  description = "test";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  outputs =
    { self, nixpkgs, ... }:
    let
      # Comment, with a TODO: marker.
      inherit (nixpkgs) lib;
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      count = 42;
      ratio = 1.5;
      name = "world";
      greeting = "hello ${name}, ${toString count} times";
      script = ''
        echo "indented ${name}"
      '';
      path = ./flake.nix;
      url = https://example.test/x;
      fn = x: x + 1;
      nested = rec { a = true; b = null; c = [ 1 2 ]; };
    in
    {
      packages.${system}.default = pkgs.hello;
      checks.${system} = lib.optionalAttrs (count > 0) { inherit nested; };
      formatter = pkgs.nixfmt;
      services.foo.enable = true;
      environment.systemPackages = [ pkgs.hello pkgs.git ];
    };
}
