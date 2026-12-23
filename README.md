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

## Build a Linux app

Use `pkgs.buildNshPackage` with the overlay above, or
`nsh.lib.${system}.buildNshPackage` with this flake's Nixpkgs pin:

```nix
pkgs.buildNshPackage {
  pname = "hello";
  version = "1.0.0";
  src = ./.;
}
```

The builder runs `nsh package --target linux --offline` and installs the GTK
app, desktop entry, AppStream metadata and optional icon. `pname` names the
launcher in `bin`; the display name and bundle version come from `nsh.json`.
Keep generated `.nsh` and `target` directories out of `src`.

Pure TSX apps need no Cargo dependencies. For a Rust extension, set `vendorHash`.
This example builds the viewer from the root of `nsh-pdfium` so the example's
relative dependency on its parent is available:

```nix
pkgs.buildNshPackage {
  pname = "nsh-pdfium-example";
  version = "0.1.0";
  src = ./.;
  appDir = "example";
  vendorHash = pkgs.lib.fakeHash;

  postInstall = ''
    install -m644 sample.pdf "$out/libexec/$pname/nsh/sample.pdf"
  '';
  preFixup = ''
    gappsWrapperArgs+=(--set PDFIUM_DYNAMIC_LIB_PATH "${pkgs.pdfium}/lib")
  '';
}
```

Build once and replace `lib.fakeHash` with the `got:` hash reported by Nix.
The separate `vendor` derivation runs `nsh vendor` with network access and
captures the generated workspace lockfile. The app builds offline and fails
if the lockfile changes. Refresh the hash after dependency or SDK changes.
The hash verifies the vendor tree; it cannot prevent a fresh resolution from
changing if upstream dependencies move.

- `appDir` defaults to `.` relative to the unpacked source. Build and install
  hooks run from that directory. Add native libraries through `buildInputs`
  and build tools through `nativeBuildInputs`.
- For Git modules, commit `nsh.lock` and set `nshModules` to an attribute set
  mapping each locked `dir` (e.g. `github.com/owner/repo/0123456789ab`) to its
  pinned Nix source, such as `pkgs.fetchFromGitHub { ... }`. Both stages use
  these sources. `--offline` alone only controls Cargo, not NSH's Git resolver.

## Behaviour on NixOS

- The wrapper defaults `NSH_RUNTIME` to the packaged runtimes and `NSH_TSC` to
  the TypeScript compiler from Nixpkgs. Unset any existing overrides to use them.
- Manage versions and components through Nix. `nsh upgrade` and `nsh component
  add/remove` cannot modify the read-only installation.
- For pure TSX, `nsh package --target linux` uses the patched prebuilt runner rather than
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

