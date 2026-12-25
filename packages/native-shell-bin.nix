{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  wrapGAppsHook4,
  versionCheckHook,
  typescript,

  gtk4,
  glib,
  pango,
  cairo,
  graphene,
  harfbuzz,
  fontconfig,
  glib-networking,
  adwaita-icon-theme,
  webkitgtk_6_0,
  gst_all_1,
  libglvnd,
  vulkan-loader,
  wayland,
  libx11,
  libxtst,

  gtk3,
  webkitgtk_4_1,
  libsoup_3,
  libxcb,
  libxkbcommon,

  withWeb ? false,
  withGpui ? false,
  withTui ? false,
}:
let
  sources = lib.importJSON ./sources.json;
  appBuildInputs = [
    stdenv.cc.cc.lib
    gtk4
    glib
    pango
    cairo
    graphene
    harfbuzz
    fontconfig
    glib-networking
    adwaita-icon-theme
  ];
  arch =
    {
      x86_64-linux = "x86_64";
      aarch64-linux = "arm64";
    }
    .${stdenv.hostPlatform.system};
in
stdenv.mkDerivation (finalAttrs: {
  pname = "native-shell-bin";
  inherit (sources) version;

  srcs =
    let
      asset =
        name:
        fetchurl {
          url = "https://github.com/longbridge/nsh/releases/download/v${finalAttrs.version}/${name}";
          hash = sources.hashes.${name};
        };
    in
    [ (asset "nsh-linux-${arch}.tar.gz") ]
    ++ lib.optional withWeb (asset "nsh-web.tar.gz")
    ++ lib.optional withGpui (asset "nsh-gpui-linux-${arch}.tar.gz")
    ++ lib.optional withTui (asset "nsh-tui-linux-${arch}.tar.gz");
  sourceRoot = "nsh";

  nativeBuildInputs = [
    autoPatchelfHook
    wrapGAppsHook4
  ];
  passthru = { inherit appBuildInputs; };
  buildInputs =
    appBuildInputs
    ++ [
      gst_all_1.gstreamer
      gst_all_1.gst-plugins-base
    ]
    ++ lib.optionals withGpui [
      gtk3
      webkitgtk_4_1
      libsoup_3
      libxcb
      libxkbcommon
    ];

  # The host loads these on demand rather than via DT_NEEDED.
  runtimeDependencies = map lib.getLib [
    webkitgtk_6_0
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    libglvnd
    vulkan-loader
    wayland
    libx11
    libxtst
  ];

  dontBuild = true;
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 bin/nsh "$out/bin/nsh"
    # The optional link kit targets FHS paths and fetches a linker into the
    # installation. Use the patched prebuilt runner for local packages instead.
    rm -rf runtime/linux/nsh-linux-app.link
    cp -r runtime "$out/"
    if [ -d components ]; then
      cp -r components "$out/"
    fi
    install -Dm644 LICENSE-APACHE "$out/share/licenses/native-shell/LICENSE-APACHE"
    runHook postInstall
  '';

  preFixup = ''
    # Avoid implicit component downloads into the read-only distribution.
    gappsWrapperArgs+=(
      --set-default NSH_RUNTIME "$out/runtime"
      --set-default NSH_TSC "${lib.getExe typescript}"
    )
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";

  meta = {
    description = "Native Shell CLI and prebuilt runtimes for TSX and Rust applications";
    homepage = "https://nsh.dev";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "nsh";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
