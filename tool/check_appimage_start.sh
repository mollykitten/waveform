#!/usr/bin/env bash
# starts a built AppImage on a bare system without network and checks that it
# shows a window and stays up, and that the webkit in it renders a page (the
# sign-in window needs it). signing in itself needs the network: not checked.
#
#   tool/check_appimage_start.sh waveform-v0.4.0-x86_64.AppImage
#
# the app runs in an unmodified ubuntu image (no gtk, webkit, mpv or gl) with
# --network none. the x server and xdotool live in a second container and share
# only the x socket, so that they bring no libraries to the app. needs docker.
set -euo pipefail

appimage="$(readlink -f "${1:?usage: tool/check_appimage_start.sh <AppImage>}")"
# the oldest base the appimage.github.io catalog tests on
image="${APPIMAGE_CHECK_IMAGE:-ubuntu:22.04}"
name="appimage-check-$$"
work="$(mktemp -d)"
cleanup() {
  docker rm -f "$name-app" "$name-x" >/dev/null 2>&1 || true
  docker volume rm "$name-sock" >/dev/null 2>&1 || true
  docker image rm "$name-x" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT

docker build -q -t "$name-x" - >/dev/null <<EOF
FROM $image
RUN apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends xvfb xauth xdotool x11-utils >/dev/null
EOF
docker pull -q "$image" >/dev/null

docker volume create "$name-sock" >/dev/null
docker run -d --name "$name-x" --network none -v "$name-sock:/tmp/.X11-unix" \
  "$name-x" Xvfb :99 -ac -screen 0 1280x800x24 >/dev/null
for _ in $(seq 1 20); do
  docker exec "$name-x" xdpyinfo -display :99 >/dev/null 2>&1 && break
  sleep 0.5
done

# no fuse in a container, so the runtime extracts and runs
docker run -d --name "$name-app" --network none --user 1000:1000 \
  -e HOME=/tmp/home -e DISPLAY=:99 -e APPIMAGE_EXTRACT_AND_RUN=1 \
  -v "$name-sock:/tmp/.X11-unix" -v "$appimage:/app.AppImage:ro" \
  "$image" sh -c 'mkdir -p /tmp/home && exec /app.AppImage' >/dev/null

window=""
for second in $(seq 1 30); do
  sleep 1
  [ "$(docker inspect -f '{{.State.Running}}' "$name-app")" = true ] || break
  if [ -z "$window" ] &&
    docker exec -e DISPLAY=:99 "$name-x" xdotool search --onlyvisible --name . >/dev/null 2>&1; then
    window="$second"
  fi
done
running="$(docker inspect -f '{{.State.Running}}' "$name-app")"

# the bundled webkit, with its helper processes: MiniBrowser ships next to
# them. the app's own start has already set up the paths they are found by
page=""
if [ "$running" = true ]; then
  docker exec "$name-app" sh -c \
    'echo "<title>loading</title><script>document.title = \"webkit-renders\"</script>" >/tmp/page.html'
  # with the environment of the running app, as webkit inherits it from there
  docker exec -d "$name-app" sh -c '
    for p in /proc/[0-9]*; do
      grep -qa "[b]in/waveform_app" "$p/cmdline" 2>/dev/null && break
    done
    exec xargs -0 -a "$p/environ" sh -c \
      "exec env \"\$@\" /tmp/appimage_extracted_*/lib/webkit2gtk-4.1/MiniBrowser file:///tmp/page.html" sh \
      >/tmp/webkit.log 2>&1'
  for second in $(seq 1 20); do
    sleep 1
    if docker exec -e DISPLAY=:99 "$name-x" xdotool search --name webkit-renders >/dev/null 2>&1; then
      page="$second"
      break
    fi
  done
  echo "--- webkit processes ---"
  docker exec "$name-app" sh -c '
    for p in /proc/[0-9]*; do tr "\0" " " <"$p/cmdline" 2>/dev/null; echo; done | grep -E "WebKit|MiniBrowser" || true
    echo "--- webkit log ---"
    cat /tmp/webkit.log'
fi

docker logs "$name-app" >"$work/log" 2>&1
echo "--- app log ---"
cat "$work/log"
echo "--- windows ---"
docker exec -e DISPLAY=:99 "$name-x" sh -c 'xwininfo -root -tree | grep "\": (" || true'
if [ "$running" = true ]; then
  echo "--- processes and mapped webkit/mpv ---"
  docker exec "$name-app" sh -c '
    for p in /proc/[0-9]*; do tr "\0" " " <"$p/cmdline" 2>/dev/null; echo; done | grep . || true
    cat /proc/[0-9]*/maps 2>/dev/null | grep -oE "/[^ ]*(webkit2gtk|libmpv)[^ ]*\.so[^ ]*" | sort -u'
fi

fail=0
if grep -qE 'error while loading shared libraries|cannot open shared object file' "$work/log"; then
  echo "::error::the AppImage misses a shared library"
  fail=1
fi
if [ "$running" != true ]; then
  echo "::error::the app exited (status $(docker inspect -f '{{.State.ExitCode}}' "$name-app"))"
  fail=1
fi
if [ -z "$window" ]; then
  echo "::error::no window on screen"
  fail=1
fi
if [ "$running" = true ] && [ -z "$page" ]; then
  echo "::error::the bundled webkit did not render a page"
  fail=1
fi
[ "$fail" = 0 ] || exit 1
echo "ok: window after ${window}s, still running after 30s, webkit page after ${page}s, on $image without network"
