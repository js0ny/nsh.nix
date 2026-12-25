{
  lib,
  runCommand,
  webkitgtk_6_0,
  glib-networking,
  adwaita-icon-theme,
  native-shell-bin,
  buildNshPackage,
}:
let
  src = runCommand "nsh-example-src" { nativeBuildInputs = [ native-shell-bin ]; } ''
    export HOME="$TMPDIR"
    nsh init hello-world --template ts
    rm -r hello-world/.nsh
    mkdir -p "$out"
    mv hello-world "$out/example"
  '';
  args = {
    pname = "nsh-example";
    version = "1.0.0";
    inherit src;
    appDir = "example";
    doInstallCheck = true;
    installCheckPhase = ''
      wrapper="$out/bin/$pname"
      test -x "$wrapper"
      grep -aFq '${glib-networking}/lib/gio/modules' "$wrapper"
      grep -aFq '${adwaita-icon-theme}/share' "$wrapper"
      if grep -aFq GST_PLUGIN_SYSTEM_PATH_1_0 "$wrapper"; then
        echo 'Unexpected GStreamer plug-in path in the app wrapper' >&2
        exit 1
      fi
      test -s "$out/libexec/$pname/nsh/bundle.nshc"
      grep -Fx "Exec=$pname" "$out/share/applications"/*.desktop
      test -s "$out/share/metainfo"/*.metainfo.xml

      rpath=$(patchelf --print-rpath "$app/$runner")
      if [[ -n "$runtimeDependencies" ]]; then
        [[ ":$rpath:" == *":${lib.getLib webkitgtk_6_0}/lib:"* ]]
      else
        [[ ":$rpath:" != *":${lib.getLib webkitgtk_6_0}/lib:"* ]]
      fi
    '';
  };
  app = buildNshPackage args;
  slim = app.overrideAttrs { runtimeDependencies = [ ]; };
  rust = buildNshPackage (args // { vendorHash = lib.fakeHash; });
in
assert rust.runtimeDependencies == [ ];
assert app.runtimeDependencies == native-shell-bin.runtimeDependencies;
assert slim.drvPath == (buildNshPackage (args // { runtimeDependencies = [ ]; })).drvPath;
{
  inherit app;
  app-slim = slim;
}
