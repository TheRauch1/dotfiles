# Packages newer than nixpkgs. `unstable` is this flake's nixpkgs input:
# opencode needs its bun and models-dev even when the importer's pkgs are an
# older release (the NixOS VMs are on 26.05).
unstable: final: prev:
let
  fresh = unstable.legacyPackages.${final.stdenv.hostPlatform.system};
in
{
  pi-coding-agent = final.callPackage ./pkgs/pi-coding-agent/package.nix { };
  opencode = final.callPackage ./pkgs/opencode/package.nix {
    inherit (fresh) bun models-dev;
  };
}
