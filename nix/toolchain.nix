{pkgs}: let
  inherit (pkgs) lib stdenv;

  # as in the apt list of .github/workflows/release.yml
  pluginLibraries = lib.optionals stdenv.hostPlatform.isLinux (with pkgs; [
    webkitgtk_4_1
    libsoup_3
    glib-networking # TLS for the sign-in webview
    mpv-unwrapped
    libayatana-appindicator
  ]);

  # no GStreamer plugins on purpose: with them WebKit's WebAudio deadlocks when the sign-in page
  # navigates (AudioDestinationGStreamer::stop); the webview needs no sound, playback uses libmpv

  # pkg-config and the linker also need their transitive dependencies
  node = val: {
    key = val.outPath;
    inherit val;
  };
  closure = roots:
    map (e: e.val) (lib.genericClosure {
      startSet = map node roots;
      operator = {val, ...}: map node (lib.filter lib.isDerivation (val.buildInputs or [] ++ val.propagatedBuildInputs or []));
    });

  flutter = pkgs.flutter341.override {
    extraPkgConfigPackages = closure pluginLibraries;
    # -L only: extraLibraries would also add -isystem paths that break <cstdlib>
    extraLinkerFlags =
      map (p: "-rpath,${lib.getLib p}/lib") pluginLibraries
      ++ map (p: "-L${lib.getLib p}/lib") (closure pluginLibraries);
  };
in {
  inherit pluginLibraries;
  packages = [flutter] ++ lib.optionals stdenv.hostPlatform.isLinux [pkgs.gnumake pkgs.clang];
}
