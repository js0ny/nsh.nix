{
  lib,
  stdenv,
  fetchurl,
  makeWrapper,
  typescript,
  versionCheckHook,

  withWeb ? false,
  withGpui ? false,
  withTui ? false,
}:
let
  sources = lib.importJSON ./sources.json;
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
    [ (asset "nsh-macos-arm64.tar.gz") ]
    ++ lib.optional withWeb (asset "nsh-web.tar.gz")
    ++ lib.optional withGpui (asset "nsh-gpui-macos-arm64.tar.gz")
    ++ lib.optional withTui (asset "nsh-tui-macos-arm64.tar.gz");
  sourceRoot = "nsh";

  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 bin/nsh "$out/bin/nsh"
    # Use the prebuilt runner rather than downloading a linker during packaging.
    rm -rf runtime/macos/nsh-macos-app.link
    cp -R runtime "$out/"
    if [ -d components ]; then
      cp -R components "$out/"
    fi
    install -Dm644 LICENSE-APACHE "$out/share/licenses/native-shell/LICENSE-APACHE"
    wrapProgram "$out/bin/nsh" \
      --set-default NSH_RUNTIME "$out/runtime" \
      --set-default NSH_TSC "${lib.getExe typescript}"
    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  versionCheckProgramArg = "--version";

  meta = {
    description = "Native Shell CLI and prebuilt runtimes for TSX and Rust applications on macOS";
    homepage = "https://nsh.dev";
    license = lib.licenses.asl20;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "nsh";
    platforms = [ "aarch64-darwin" ];
  };
})
