import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:ffi/ffi.dart';

/// Set before the first WebView2 is created: the widget starts playback from
/// script on READY, without a click in the hidden window.
void enableWebPlayerAutoplay() {
  if (!Platform.isWindows) return;
  final set = DynamicLibrary.open('kernel32.dll')
      .lookupFunction<
        Int32 Function(Pointer<Utf16>, Pointer<Utf16>),
        int Function(Pointer<Utf16>, Pointer<Utf16>)
      >('SetEnvironmentVariableW');
  final key = 'WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS'.toNativeUtf16();
  final value = '--autoplay-policy=no-user-gesture-required'.toNativeUtf16();
  set(key, value);
  calloc.free(key);
  calloc.free(value);
}

typedef WebAudioEvent = ({String event, int pos});

const _html = r'''<!doctype html><meta charset="utf-8">
<style>body{margin:0;background:#000}iframe{border:0;width:400px;height:166px}</style>
<iframe id="sc" allow="autoplay; encrypted-media"></iframe>
<script src="https://w.soundcloud.com/player/api.js"></script>
<script>
let active = null;
let playWanted = true;
let wantVolume = 100;
let state = {event: 'idle', pos: 0};
const emit = (event, pos = 0) => { state = {event, pos}; };
window.__waveState = () => JSON.stringify(state);
window.__wavePlay = (url, start) => {
  if (!window.SC) { emit('error'); return; }
  active = null;
  playWanted = true;
  const f = document.getElementById('sc');
  emit('loading');
  f.src = 'https://w.soundcloud.com/player/?' + new URLSearchParams({url, auto_play: 'true',
    hide_related: 'true', show_artwork: 'false', show_comments: 'false', show_user: 'false',
    show_reposts: 'false', show_teaser: 'false', visual: 'false'});
  const w = SC.Widget(f);
  active = w;
  w.bind(SC.Widget.Events.READY, () => {
    if (active !== w) return;
    w.setVolume(wantVolume);
    if (playWanted) w.play();
    if (start > 0) w.seekTo(start);
  });
  w.bind(SC.Widget.Events.PLAY, () => { if (active === w) emit('play'); });
  w.bind(SC.Widget.Events.PAUSE, () => { if (active === w) emit('pause'); });
  w.bind(SC.Widget.Events.PLAY_PROGRESS, d => {
    if (active !== w) return;
    state = {event: 'progress', pos: Math.max(0, Math.round(d.currentPosition || 0))};
  });
  w.bind(SC.Widget.Events.FINISH, () => { if (active === w) emit('finish'); });
  w.bind(SC.Widget.Events.ERROR, () => { if (active === w) emit('error'); });
};
window.__wavePause = () => { playWanted = false; if (active) active.pause(); };
window.__waveResume = () => { playWanted = true; if (active) active.play(); };
window.__waveStop = () => {
  playWanted = false;
  const old = active;
  active = null;
  if (old) old.pause();
  state = {event: 'idle', pos: 0};
  document.getElementById('sc').src = 'about:blank';
};
window.__waveSeek = ms => { if (active) active.seekTo(ms); };
window.__waveVolume = v => { wantVolume = v; if (active) active.setVolume(v); };
</script>''';

/// Plays tracks with encrypted SoundCloud streams through the official embed
/// on Windows; no Widevine library needed in the app.
class SoundcloudWebPlayer {
  SoundcloudWebPlayer({this.onEvent});

  void Function(WebAudioEvent event)? onEvent;
  Webview? _window;
  Future<Webview?>? _opening;
  Timer? _poll;
  String _lastEvent = '';
  int _lastPos = -1;

  Future<bool> play(String page, {Duration start = Duration.zero}) async {
    try {
      final window = await (_opening ??= _open());
      if (window == null) return false;
      final url = jsonEncode(page);
      final ok = await window.evaluateJavaScript(
        'window.__wavePlay($url, ${start.inMilliseconds}); true',
      );
      if (ok == null) return false;
      _lastEvent = 'loading';
      _lastPos = -1;
      _poll ??= Timer.periodic(
        const Duration(milliseconds: 350),
        (_) => _tick(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _tick() async {
    final window = _window;
    if (window == null) return;
    try {
      final raw = await window.evaluateJavaScript('window.__waveState()');
      if (raw == null) return;
      final text = raw.startsWith('"') ? jsonDecode(raw) as String : raw;
      final data = jsonDecode(text) as Map<String, dynamic>;
      final event = data['event'] as String;
      final pos = data['pos'] as int;
      if (event != _lastEvent || pos != _lastPos) {
        _lastEvent = event;
        _lastPos = pos;
        onEvent?.call((event: event, pos: pos));
      }
    } catch (_) {
      // The hidden window or its page could be gone; the engine tries next.
    }
  }

  Future<Webview?> _open() async {
    try {
      final available = await WebviewWindow.isWebviewAvailable();
      if (!available) return null;
      final window = await WebviewWindow.create(
        configuration: const CreateConfiguration(
          title: 'Waveform · SoundCloud',
        ),
      );
      final dir = Directory('${Directory.systemTemp.path}/waveform-player');
      dir.createSync(recursive: true);
      final file = File('${dir.path}/player.html')..writeAsStringSync(_html);
      window.launch(file.uri.toString(), triggerOnUrlRequestEvent: false);
      _window = window;
      await window.setWebviewWindowVisibility(false);
      for (var i = 0; i < 50; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        final ready = await window.evaluateJavaScript(
          'typeof window.__wavePlay',
        );
        if (ready == 'function' || ready == '"function"') return window;
      }
    } catch (_) {
      // Fall back to the regular audio path and its unavailable notice.
    }
    return null;
  }

  Future<void> stop() async {
    try {
      await _window?.evaluateJavaScript('window.__waveStop(); 0');
    } catch (_) {}
  }

  Future<void> pause() async {
    try {
      await _window?.evaluateJavaScript('window.__wavePause(); 0');
    } catch (_) {}
  }

  Future<void> resume() async {
    try {
      await _window?.evaluateJavaScript('window.__waveResume(); 0');
    } catch (_) {}
  }

  Future<void> seek(Duration position) async {
    try {
      await _window?.evaluateJavaScript(
        'window.__waveSeek(${position.inMilliseconds}); 0',
      );
    } catch (_) {}
  }

  Future<void> setVolume(double volume) async {
    try {
      await _window?.evaluateJavaScript(
        'window.__waveVolume(${(volume * 100).round()}); 0',
      );
    } catch (_) {}
  }

  void dispose() {
    _poll?.cancel();
    _poll = null;
    _window?.close();
    _window = null;
    _opening = null;
  }
}
