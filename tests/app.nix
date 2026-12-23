{
  runCommand,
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
in
buildNshPackage {
  pname = "nsh-example";
  version = "1.0.0";
  inherit src;
  appDir = "example";
  doInstallCheck = true;
  installCheckPhase = ''
    test -x "$out/bin/$pname"
    test -s "$out/libexec/$pname/nsh/bundle.nshc"
    grep -Fx "Exec=$pname" "$out/share/applications"/*.desktop
    test -s "$out/share/metainfo"/*.metainfo.xml
  '';
}
