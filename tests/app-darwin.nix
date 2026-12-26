{
  jq,
  runCommand,
  native-shell-bin,
  buildNshPackage,
}:
let
  src = runCommand "nsh-macos-example-src" { nativeBuildInputs = [ native-shell-bin jq ]; } ''
    export HOME="$TMPDIR"
    nsh init hello-world --template ts
    rm -r hello-world/.nsh
    jq '.name = "Sample App" | .macos.infoPlist.LSEnvironment.NSH_EXISTING = "kept"' \
      hello-world/nsh.json > nsh.json
    mv nsh.json hello-world/nsh.json
    mkdir -p "$out"
    mv hello-world "$out/example"
  '';
in
buildNshPackage {
  pname = "nsh-example";
  version = "1.0.0";
  inherit src;
  appDir = "example";
  runtimeEnv.NSH_TEST_VAR = "a value with spaces";
  doInstallCheck = true;
  installCheckPhase = ''
    app="$out/Applications/Sample App.app"
    plist="$app/Contents/Info.plist"
    test -s "$app/Contents/Resources/nsh/bundle.nshc"
    test -x "$out/bin/$pname"
    grep -Fq 'a value with spaces' "$out/bin/$pname"
    test "$(/usr/bin/plutil -extract LSEnvironment.NSH_TEST_VAR raw -o - "$plist")" = 'a value with spaces'
    test "$(/usr/bin/plutil -extract LSEnvironment.NSH_EXISTING raw -o - "$plist")" = kept
    /usr/bin/codesign --verify --strict "$app"
  '';
}
