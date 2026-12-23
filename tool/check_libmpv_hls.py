#!/usr/bin/env python3
"""play generated hls streams (fmp4 aac and mp3) with a libmpv library.

    python tool/check_libmpv_hls.py <path to libmpv-2.dll or libmpv.so.2>

soundcloud serves aac as fragmented mp4 hls (#EXT-X-MAP). a libmpv that cannot read it leaves the
player at 0:00 with no sound (#138). needs ffmpeg in PATH; no audio device is
used. exits 0 when playback of every stream advances past one second.
"""

import ctypes
import functools
import http.server
import os
import subprocess
import sys
import tempfile
import threading
import time

TIMEOUT = 25


KINDS = ("fmp4", "mp3")


def generate(folder, kind):
    source = ["ffmpeg", "-v", "error", "-f", "lavfi",
              "-i", "sine=440:duration=20", "-b:a", "128k"]
    if kind == "fmp4":
        output = ["-c:a", "aac", "-f", "hls", "-hls_time", "5",
                  "-hls_playlist_type", "vod", "-hls_segment_type", "fmp4",
                  "-hls_fmp4_init_filename", "init.mp4",
                  "-hls_segment_filename", "s%d.m4s", "p.m3u8"]
    else:
        output = ["-c:a", "libmp3lame", "-f", "segment", "-segment_time", "5",
                  "-segment_format", "mp3", "-segment_list", "p.m3u8",
                  "s%d.mp3"]
    subprocess.run(source + output, cwd=folder, check=True)
    path = os.path.join(folder, "p.m3u8")
    with open(path, encoding="utf-8") as playlist:
        text = playlist.read()
    assert ("#EXT-X-MAP" in text) == (kind == "fmp4"), text
    # soundcloud signs every segment url with a query string
    for extension in (".mp4", ".m4s", ".mp3"):
        text = text.replace(extension, extension + "?Policy=x&Signature=y")
    with open(path, "w", encoding="utf-8") as playlist:
        playlist.write(text)


def serve(folder):
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(
        ("127.0.0.1", 0), functools.partial(Quiet, directory=folder))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f"http://127.0.0.1:{server.server_port}/p.m3u8"


def play(library, url):
    """returns the furthest position reached, in seconds."""
    mpv = ctypes.CDLL(os.path.abspath(library))
    mpv.mpv_create.restype = ctypes.c_void_p
    mpv.mpv_get_property_string.restype = ctypes.c_void_p
    handle = ctypes.c_void_p(mpv.mpv_create())

    def get(name):
        raw = mpv.mpv_get_property_string(handle, name.encode())
        if not raw:
            return None
        value = ctypes.string_at(raw).decode("utf-8", "replace")
        mpv.mpv_free(ctypes.c_void_p(raw))
        return value

    for key, value in {"ao": "null", "vid": "no", "idle": "yes",
                       "terminal": "yes", "msg-level": "all=warn"}.items():
        code = mpv.mpv_set_option_string(handle, key.encode(), value.encode())
        if code < 0:
            print(f"note: option {key} refused ({code})")
    assert mpv.mpv_initialize(handle) >= 0, "mpv_initialize failed"
    print("mpv:", get("mpv-version"), "| ffmpeg:", get("ffmpeg-version"))
    args = (ctypes.c_char_p * 3)(b"loadfile", url.encode(), None)
    assert mpv.mpv_command(handle, args) >= 0, "loadfile failed"

    reached = 0.0
    deadline = time.monotonic() + TIMEOUT
    while reached <= 1 and time.monotonic() < deadline:
        time.sleep(0.2)
        reached = max(reached, float(get("time-pos") or 0))
    print("codec:", get("audio-codec-name"), "| reached:", reached)
    return reached


def check(library, kind):
    folder = tempfile.mkdtemp()
    generate(folder, kind)
    reached = play(library, serve(folder))
    print(kind, "ok" if reached > 1 else "FAILED")
    sys.stdout.flush()
    # skip interpreter teardown: mpv threads are still running
    os._exit(0 if reached > 1 else 1)


def main():
    library = sys.argv[1]
    if len(sys.argv) > 2:
        check(library, sys.argv[2])
    # one process per stream: libmpv is never torn down
    codes = [subprocess.run([sys.executable, __file__, library, kind]).returncode
             for kind in KINDS]
    sys.exit(1 if any(codes) else 0)


if __name__ == "__main__":
    main()
