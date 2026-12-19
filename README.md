# nsh-nix

Nix packages for the official [Native Shell](https://nsh.dev) Linux binaries.

Targets: `x86_64-linux` and `aarch64-linux`.

| Flake output | Included runtimes |
| --- | --- |
| `default`, `native-shell-bin` | Linux (GTK 4) |
| `native-shell-full` | Linux, Web, GPUI and TUI |

```sh
nix run . -- --version
nix run .#native-shell-full -- component list
nix shell .#native-shell-full
nsh init hello --template ts
nsh test hello --target linux
```

## Use in another flake

Add `inputs.nsh.url = "github:js0ny/nsh.nix";` and include
`nsh.packages.${system}.native-shell-full` in your devShell.

For example:

```nix
let
  pkgs = import nixpkgs {
    inherit system;
    overlays = [ nsh.overlays.default ];
  };
in
pkgs.mkShell {
  packages = [
    (pkgs.native-shell-bin.override {
      # all options default to false
      withWeb = true; 
      withGpui = true;
      withTui = false;
    })
  ];
}
```

## Behaviour on NixOS

- The wrapper defaults `NSH_RUNTIME` to the packaged runtimes and `NSH_TSC` to
  the TypeScript compiler from Nixpkgs. Unset any existing overrides to use them.
- Manage versions and components through Nix. `nsh upgrade` and `nsh component
  add/remove` cannot modify the read-only installation.
- `nsh package --target linux` uses the patched prebuilt runner rather than
  downloading a linker and relinking against FHS libraries. The app retains
  unused components and references the Nix store. Its tarball is **not** a
  standalone distribution for other Linux systems. Keep the runtime closure
  available for as long as the app is in use.

## Maintenance

```sh
gh api repos/longbridge/nsh/releases/latest | python3 scripts/update.py
nix flake check -L
nix flake check --all-systems --no-build
```

