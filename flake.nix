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
      overlays.default = final: _: packagesFor final;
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
        in
        {
          smoke = pkgs.callPackage ./tests/smoke.nix { inherit native-shell-bin native-shell-full; };
        }
      );
    };
}
