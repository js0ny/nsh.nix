{
  runCommand,
  xvfb-run,
  makeFontsConf,
  dejavu_fonts,
  native-shell-bin,
  native-shell-full,
}:
runCommand "native-shell-smoke"
  {
    nativeBuildInputs = [
      native-shell-bin
      xvfb-run
    ];
    FONTCONFIG_FILE = makeFontsConf { fontDirectories = [ dejavu_fonts ]; };
  }
  ''
    export HOME="$TMPDIR" GTK_A11Y=none GSK_RENDERER=cairo GDK_BACKEND=x11
    nsh init hello --template ts
    nsh check hello
    nsh test hello
    xvfb-run -a nsh test hello --target linux
    nsh package hello --target linux
    test -x .nsh/out/hello/hello

    full=${native-shell-full}/bin/nsh
    "$full" component list 2>&1 | grep -E '^gpui +installed'
    "$full" test hello --target tui
    "$full" package hello --target web
    touch "$out"
  ''
