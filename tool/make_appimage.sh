#!/usr/bin/env bash
# packs the flutter linux bundle into a self-contained AppImage with embedded
# update info (gh-releases-zsync) and writes the .zsync next to it.
#
#   tool/make_appimage.sh build/linux/x64/release/bundle v0.4.0
#
# produces waveform-<tag>-x86_64.AppImage and waveform-<tag>-x86_64.AppImage.zsync
# in the current directory.
#
# the AppImage carries everything it needs to start: gtk 3, webkit2gtk 4.1 with
# its helper processes, libsoup 3, libmpv, appindicator, gio modules, gl drivers
# and the c library with its loader. quick-sharun collects them from the build
# machine, so what is installed there is what ships. glibc is bundled because
# these libraries need the build machine's glibc (2.39 on ubuntu 24.04), which
# older distributions do not have. the tar.gz still uses system libraries.
#
# build machine packages: see .github/workflows/linux.yml.
set -euo pipefail

bundle="${1:?usage: tool/make_appimage.sh <bundle-dir> <tag>}"
tag="${2:?usage: tool/make_appimage.sh <bundle-dir> <tag>}"
[ "$(uname -m)" = "x86_64" ] || { echo "x86_64 only" >&2; exit 2; }

# the script checks the sha256 of everything it downloads itself
SHARUN_COMMIT=da09b84720cd22383a6e06137512d8fb3d850286
SHARUN_SCRIPT_SHA256=307e8cb8a24e8610d8752461c0c1f2d75755524323cdfbc7f1d8c4793fa54340
TOOL_VERSION=1.9.1
TOOL_SHA256=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
UPDATE_INFO='gh-releases-zsync|mollykitten|waveform|latest|waveform-*-x86_64.AppImage.zsync'
here="$(cd "$(dirname "$0")/.." && pwd)"
bundle="$(cd "$bundle" && pwd)"
libdir=/usr/lib/x86_64-linux-gnu
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

curl -fsSL -o "$work/appimagetool" \
  "https://github.com/AppImage/appimagetool/releases/download/$TOOL_VERSION/appimagetool-x86_64.AppImage"
echo "$TOOL_SHA256  $work/appimagetool" | sha256sum -c -
chmod +x "$work/appimagetool"

curl -fsSL -o "$work/quick-sharun.sh" \
  "https://raw.githubusercontent.com/pkgforge-dev/Anylinux-AppImages/$SHARUN_COMMIT/useful-tools/quick-sharun.sh"
echo "$SHARUN_SCRIPT_SHA256  $work/quick-sharun.sh" | sha256sum -c -

appdir="$work/Waveform.AppDir"
mkdir -p "$work/tmp"
# quick-sharun keeps the icon's file name, and the desktop file asks for waveform
cp "$here/assets/icon/icon.png" "$work/waveform.png"
# I_WANT_FAT_APPIMAGE: ubuntu's mesa links llvm, which quick-sharun refuses by
# default for its size. the llvm-free mesa it suggests is built for arch only.
# libmpv is opened at run time, so nothing links to it and it has to be named.
# quick-sharun starts the app for a few seconds under xvfb to find more of those.
(cd "$work" && env \
  APPDIR="$appdir" \
  TMPDIR="$work/tmp" \
  DESKTOP="$here/linux/appimage/waveform.desktop" \
  ICON="$work/waveform.png" \
  FLUTTER_DATA_DIR="$bundle/data" \
  DEPLOY_GLIBC=1 \
  I_WANT_FAT_APPIMAGE=1 \
  sh "$work/quick-sharun.sh" \
    "$bundle/waveform_app" "$bundle"/lib/*.so "$libdir/libmpv.so.2")

# a live process does not prove that what is opened on demand is there
missing=0
for pattern in \
  'libwebkit2gtk-4.1.so*' WebKitWebProcess WebKitNetworkProcess \
  'libgtk-3.so*' 'libsoup-3.0.so*' 'libmpv.so*' 'libayatana-appindicator3.so*' \
  libgiognutls.so 'libpixbufloader*' gschemas.compiled \
  'ld-linux*' libc.so.6 libapp.so libflutter_linux_gtk.so; do
  [ -n "$(find "$appdir" -name "$pattern" -print -quit)" ] ||
    { echo "::error::$pattern is not in the AppDir"; missing=1; }
done
[ "$missing" = 0 ] || exit 1

# the window's class is the application id (linux/CMakeLists.txt). a launcher
# entry with another class leaves the window without its icon in the dock.
grep -qx 'StartupWMClass=com.waveform.waveform_app' "$appdir"/*.desktop ||
  { echo "::error::the desktop entry in the AppDir has the wrong StartupWMClass"; exit 1; }

# never pack a widevine profile, before and after squashing
"$here/tool/check_no_wvd.sh" "$appdir"

out="waveform-$tag-x86_64.AppImage"
rm -f "$out" "$out.zsync"
APPIMAGE_EXTRACT_AND_RUN=1 ARCH=x86_64 "$work/appimagetool" \
  --updateinformation "$UPDATE_INFO" "$appdir" "$out"
chmod +x "$out"
[ -f "$out.zsync" ] || { echo "::error::$out.zsync was not produced (install zsync)"; exit 1; }

mkdir "$work/extracted"
(cd "$work/extracted" && "$OLDPWD/$out" --appimage-extract >/dev/null)
"$here/tool/check_no_wvd.sh" "$work/extracted"
ls -lh "$out" "$out.zsync"
