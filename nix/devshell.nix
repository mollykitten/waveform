{
  pkgs,
  toolchain,
}:
pkgs.devshell.mkShell {
  name = "waveform";
  packages = toolchain.packages;

  env = import ./env.nix {
    inherit pkgs toolchain;
  };

  commands = [
    {
      name = "run";
      help = "flutter run on this desktop";
      command = ''flutter run -d ${
          if pkgs.stdenv.hostPlatform.isDarwin
          then "macos"
          else "linux"
        } "$@"'';
    }
    {
      name = "run-mock";
      help = "run offline with mock data";
      command = ''run --dart-define=MOCK=true "$@"'';
    }
    {
      name = "check";
      help = "flutter analyze and flutter test";
      command = ''flutter analyze && flutter test "$@"'';
    }
  ];
}
