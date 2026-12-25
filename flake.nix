{
  description = "Native Shell CLI and prebuilt runtimes for Linux";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      forAllSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
      ];
      packagesFor = pkgs: {
        native-shell-bin = pkgs.callPackage ./packages/native-shell-bin.nix { };
        native-shell-full = pkgs.callPackage ./packages/native-shell-bin.nix {
          withWeb = true;
          withGpui = true;
          withTui = true;
        };
      };
    in
    {
      overlays.default =
        final: _:
        (packagesFor final)
        // {
          buildNshPackage = final.callPackage ./packages/build-nsh-package.nix { };
        };
      lib = forAllSystems (system: {
        buildNshPackage = nixpkgs.legacyPackages.${system}.callPackage ./packages/build-nsh-package.nix {
          inherit (self.packages.${system}) native-shell-bin;
        };
      });
      packages = forAllSystems (
        system:
        let
          packages = packagesFor nixpkgs.legacyPackages.${system};
        in
        packages // { default = packages.native-shell-bin; }
      );

      checks = forAllSystems (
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
