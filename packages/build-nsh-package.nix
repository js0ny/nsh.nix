{
  lib,
  stdenv,
  native-shell-bin,
  wrapGAppsHook4,
  pkg-config,
  cargo,
  rustc,
  gitMinimal,
  cacert,

  adwaita-icon-theme,
}:
{
  pname,
  version,
  src,
  appDir ? ".",
  vendorHash ? null,
  nshModules ? { },
  nativeBuildInputs ? [ ],
  buildInputs ? [ ],
  runtimeDependencies ? null,
  meta ? { },
  passthru ? { },
  ...
}@args:
let
  nsh = native-shell-bin;
  rustTools = [
    cargo
    rustc
  ];
  prepare = ''
    export HOME="$TMPDIR/home" NSH_HOME="$TMPDIR/nsh" CARGO_HOME="$TMPDIR/cargo"
    mkdir -p "$HOME" "$NSH_HOME" "$CARGO_HOME"
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (dir: module: ''
        mkdir -p "$NSH_HOME/nshms"/${lib.escapeShellArg (dirOf dir)}
        ln -s ${module} "$NSH_HOME/nshms"/${lib.escapeShellArg dir}
      '') nshModules
    )}
    cd ${lib.escapeShellArg appDir}
  '';
  fetchVendor =
    source:
    stdenv.mkDerivation (finalAttrs: {
      name = "${pname}-vendor-${nsh.version}";
      src = source;
      nativeBuildInputs = [
        nsh
        gitMinimal
        cacert
      ]
      ++ rustTools;
      outputHashMode = "recursive";
      outputHash = vendorHash;
      dontConfigure = true;
      dontFixup = true;
      buildPhase = prepare + ''
        export SSL_CERT_FILE="${cacert}/etc/ssl/certs/ca-bundle.crt"
        nsh vendor
      '';
      installPhase = ''
        mkdir -p "$out"
        mv .nsh/vendor "$out/vendor"
        # NSH rewrites this path on use. Keep the build directory out of the hash.
        substituteInPlace "$out/vendor/config.toml" --replace-fail "$PWD/.nsh/vendor" .
        cp .nsh/rust-describe/Cargo.lock "$out/Cargo.lock"
      '';
    });
in
stdenv.mkDerivation (
  finalAttrs:
  let
    withRust = vendorHash != null;
    vendor = fetchVendor finalAttrs.src;
  in
  (removeAttrs args [
    "appDir"
    "vendorHash"
    "nshModules"
  ])
  // {
    nativeBuildInputs = [
      nsh
      wrapGAppsHook4
    ]
    ++ lib.optionals withRust (rustTools ++ [ pkg-config ])
    ++ nativeBuildInputs;
    buildInputs = nsh.appBuildInputs ++ buildInputs;
    runtimeDependencies =
      if runtimeDependencies != null then
        runtimeDependencies
      else if withRust then
        [ ]
      else
        nsh.runtimeDependencies;
    dontConfigure = true;
    dontWrapGApps = true;
    buildPhase =
      prepare
      + lib.optionalString withRust ''
        export CARGO_NET_OFFLINE=true CARGO_BUILD_JOBS="$NIX_BUILD_CORES"
        mkdir -p .nsh/rust-describe
        # QuickJS copies sources with their permissions before patching them in OUT_DIR.
        cp -r --reflink=auto ${vendor}/vendor .nsh/vendor
        chmod -R u+w .nsh/vendor
        install -m644 ${vendor}/Cargo.lock .nsh/rust-describe/Cargo.lock
      ''
      + ''
        runHook preBuild
        nsh package --target linux --offline --out "$TMPDIR/nsh-out"
        ${lib.optionalString withRust "cmp ${vendor}/Cargo.lock .nsh/rust-describe/Cargo.lock"}
        runHook postBuild
      '';
    installPhase = ''
      runHook preInstall
      app="$out/libexec/$pname"
      mkdir -p "$out/bin" "$out/libexec"
      cp -r "$TMPDIR/nsh-out"/*/ "$app"
      # NSH derives the runner name from the display name, not the package name.
      runner=$(grep -h '^Exec=' "$app"/*.desktop | cut -d= -f2)
      test -x "$app/$runner"
      install -Dm644 -t "$out/share/applications" "$app"/*.desktop
      substituteInPlace "$out/share/applications"/*.desktop --replace-fail "Exec=$runner" "Exec=$pname"
      install -Dm644 -t "$out/share/metainfo" "$app"/*.metainfo.xml
      for icon in "$app"/*.png; do
        if [ -f "$icon" ]; then
          install -Dm644 -t "$out/share/icons/hicolor/256x256/apps" "$icon"
        fi
      done
      runHook postInstall
    '';
    postFixup = ''
      # Let stdenv shrink the prebuilt runner's RPATH before restoring dlopen dependencies.
      ${lib.optionalString (finalAttrs.runtimeDependencies != [ ]) ''
        patchelf --add-rpath ${lib.makeLibraryPath finalAttrs.runtimeDependencies} "$app/$runner"
      ''}
      makeWrapper "$app/$runner" "$out/bin/$pname" "''${gappsWrapperArgs[@]}" \
        --suffix XDG_DATA_DIRS : "${adwaita-icon-theme}/share"
    '';
    passthru = passthru // lib.optionalAttrs withRust { inherit vendor; };
    meta = {
      mainProgram = finalAttrs.pname;
      inherit (nsh.meta) platforms;
    }
    // meta;
  }
)
