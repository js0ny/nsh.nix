# nsh-nix

Nix packages for the official [Native Shell](https://nsh.dev) binaries.

| Systems | Flake package | Included runtimes |
| --- | --- | --- |
| `x86_64-linux`, `aarch64-linux` | `default`, `native-shell-bin` | Linux (GTK 4) |
| `x86_64-linux`, `aarch64-linux` | `native-shell-full` | Linux, Web, GPUI and TUI |
| `aarch64-darwin` | `default`, `native-shell-bin` | macOS (AppKit) |
| `aarch64-darwin` | `native-shell-full` | macOS, Web, GPUI and TUI |

```sh
nix run . -- --version
nix run .#native-shell-full -- component list
nix shell .#native-shell-full
nsh init hello --template ts
nsh test hello # pass --target linux for GTK or --target macos for AppKit
```

## Use in another flake

Add `inputs.nsh.url = "github:js0ny/nsh.nix";` and include
`nsh.packages.${system}.native-shell-bin` in your devShell. Use
`native-shell-full` instead if you need Web, GPUI and TUI as well.

For example, to select specific runtimes:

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

## Build a desktop app

Use `pkgs.buildNshPackage` with the overlay above, or
`nsh.lib.${system}.buildNshPackage` with this flake's Nixpkgs pin:

```nix
pkgs.buildNshPackage {
  pname = "hello";
  version = "1.0.0";
  src = ./.;
}
```

The builder runs `nsh package --offline` for the host platform. On Linux it
installs the GTK app, desktop entry, AppStream metadata and optional icon. On
Apple Silicon it installs an ad-hoc signed `.app` in `Applications/`. On both,
`pname` names the launcher in `bin`; the display name and bundle version come
from `nsh.json`. Keep generated `.nsh` and `target` directories out of `src`.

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
  runtimeEnv.PDFIUM_DYNAMIC_LIB_PATH = "${pkgs.pdfium}/lib";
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
- `runtimeEnv` sets default environment variables for the launcher. On macOS
  it also writes them to the bundle's `LSEnvironment` for Finder launches.
- For Git modules, commit `nsh.lock` and set `nshModules` to an attribute set
  mapping each locked `dir` (e.g. `github.com/owner/repo/0123456789ab`) to its
  pinned Nix source, such as `pkgs.fetchFromGitHub { ... }`. Both stages use
  these sources. `--offline` alone only controls Cargo, not NSH's Git resolver.

### Runtime libraries

On Linux, `runtimeDependencies` adds library directories to the runner's RPATH
for libraries loaded with `dlopen`. The prebuilt TSX runner defaults to
`native-shell-bin.runtimeDependencies`. A Rust build (`vendorHash` set)
defaults to `[]`. Passing a list **replaces** the default, including via
`overrideAttrs`. Both modes keep GIO's TLS backend and the Adwaita icon theme
as a fallback, even with an empty list.

NSH can compile WebView or Sound support into a Rust runner without linking
the corresponding libraries. For WebView, set:

```nix
runtimeDependencies = [ pkgs.webkitgtk_6_0 ];
```

For Sound, add `pkgs.gst_all_1.gstreamer` and `pkgs.gst_all_1.gst-plugins-base`
to the list. Put any required GStreamer plug-ins in `buildInputs` so the GTK
wrapper sets their search path. To use the full SDK runtime list, set
`runtimeDependencies = pkgs.native-shell-bin.runtimeDependencies;` with the
overlay enabled.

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

