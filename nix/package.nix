{
  lib,
  pkgs,
  flutter341,
  xdg-utils,
  makeDesktopItem,
  copyDesktopItems,
}: let
  root = ../.;
  toolchain = import ./toolchain.nix {inherit pkgs;};
  libraries = toolchain.pluginLibraries;
  version = lib.head (builtins.match ".*\nversion: ([0-9.]+).*" (builtins.readFile ../pubspec.yaml));
in
  flutter341.buildFlutterApplication {
    pname = "waveform";
    inherit version;

    src = lib.fileset.toSource {
      inherit root;
      fileset = lib.fileset.difference (lib.fileset.unions [
        ../pubspec.yaml
        ../pubspec.lock
        ../analysis_options.yaml
        ../lib
        ../linux
        ../assets
        ../third_party
      ]) (lib.fileset.fileFilter (f: f.hasExt "wvd") root);
    };

    autoPubspecLock = ../pubspec.lock;

    # gsettings schemas: wrapGAppsHook3 adds them to XDG_DATA_DIRS, WebKit needs them for dpi
    buildInputs = libraries ++ [pkgs.gsettings-desktop-schemas];

    nativeBuildInputs = [copyDesktopItems];

    extraWrapProgramArgs = [
      "--prefix"
      "LD_LIBRARY_PATH"
      ":"
      (lib.makeLibraryPath libraries)
      "--prefix"
      "PATH"
      ":"
      (lib.makeBinPath [xdg-utils])
    ];

    desktopItems = [
      (makeDesktopItem {
        name = "waveform";
        desktopName = "Waveform";
        comment = "Minimal SoundCloud client";
        exec = "waveform_app %u";
        icon = "waveform";
        categories = ["AudioVideo" "Audio" "Player"];
        mimeTypes = ["x-scheme-handler/waveform"];
      })
    ];

    postInstall = ''
      install -Dm644 assets/icon/icon.png $out/share/icons/hicolor/1024x1024/apps/waveform.png
    '';

    meta = {
      description = "Keyboard-first SoundCloud client for desktop";
      license = lib.licenses.mit;
      mainProgram = "waveform_app";
      platforms = lib.platforms.linux;
    };
  }
