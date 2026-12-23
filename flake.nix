{
  description = "Waveform, a keyboard-first SoundCloud client";

  inputs = {
    nixpkgs.url = "nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    devshell = {
      url = "github:numtide/devshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    flake-utils,
    devshell,
    ...
  }:
    {
      overlays.default = final: _prev: {
        waveform = final.callPackage ./nix/package.nix {};
      };
    }
    // flake-utils.lib.eachDefaultSystem (system: let
      pkgs = import nixpkgs {
        inherit system;
        overlays = [devshell.overlays.default self.overlays.default];
      };
      toolchain = import ./nix/toolchain.nix {inherit pkgs;};
    in {
      packages = pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        inherit (pkgs) waveform;
        default = pkgs.waveform;
      };
      devShells.default = import ./nix/devshell.nix {inherit pkgs toolchain;};
      formatter = pkgs.alejandra;
    });
}
