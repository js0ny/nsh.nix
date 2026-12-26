{
  description = "Native Shell CLI and prebuilt runtimes for Linux and macOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      linuxSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      systems = linuxSystems ++ [ "aarch64-darwin" ];
      forLinuxSystems = nixpkgs.lib.genAttrs linuxSystems;
      packagesFor =
        pkgs: system:
        let
          packageFile =
            if system == "aarch64-darwin" then
              ./packages/native-shell-bin-darwin.nix
            else
              ./packages/native-shell-bin-linux.nix;
        in
        {
          native-shell-bin = pkgs.callPackage packageFile { };
          native-shell-full = pkgs.callPackage packageFile {
            withWeb = true;
            withGpui = true;
            withTui = true;
          };
        };
    in
    {
      overlays.default =
        final: prev:
        let
          inherit (prev.stdenv.hostPlatform) system;
        in
        nixpkgs.lib.optionalAttrs (builtins.elem system systems) (packagesFor final system)
        // nixpkgs.lib.optionalAttrs (builtins.elem system linuxSystems) {
          buildNshPackage = final.callPackage ./packages/build-nsh-package.nix { };
        };
      lib = forLinuxSystems (system: {
        buildNshPackage = nixpkgs.legacyPackages.${system}.callPackage ./packages/build-nsh-package.nix {
          inherit (self.packages.${system}) native-shell-bin;
        };
      });
      packages = nixpkgs.lib.genAttrs systems (
        system:
        let
          packages = packagesFor nixpkgs.legacyPackages.${system} system;
        in
        packages // { default = packages.native-shell-bin; }
      );

      checks = forLinuxSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (self.packages.${system}) native-shell-bin native-shell-full;
          apps = pkgs.callPackage ./tests/app.nix {
            inherit native-shell-bin;
            inherit (self.lib.${system}) buildNshPackage;
          };
        in
        {
          smoke = pkgs.callPackage ./tests/smoke.nix { inherit native-shell-bin native-shell-full; };
          inherit (apps) app app-slim;
        }
      );
    };
}
