# features

## the headline ones

- **keyboard first.** space plays, ⌘K finds anything, arrows seek, ⇧ + arrows skip. enter on a track page plays it. see [keyboard](keyboard.md)
- **gapless + crossfade 0-6 s.** two audio engines: the next track preloads on the idle `AudioPlayer` and swaps in on the last sample. crossfade is optional
- **media keys.** `audio_service` drives control center on macos, smtc on windows and mpris on linux. pause from your headphones, now-playing in the system widget. windows and linux are not yet verified on a real machine
- **your account.** you sign in on soundcloud's own page in a webview, the app never sees your password, only the session token, saved in the app's sandboxed support dir
- **last.fm.** off until you connect it. now-playing after 3 s, scrobble at 50 % played or 4 min
- **local stats.** top artists, genres and hours from your last 400 plays (`/me/play-history`), counted on your machine

## what works today

- **live soundcloud data** from the internal `api-v2`, no mocks in the shipping app
- **per-user login** through soundcloud's real sign-in page in an embedded webview. token goes to `getApplicationSupportDirectory()`
- **real hls playback** via [`just_audio`](https://pub.dev/packages/just_audio) (avplayer on macos). engine ops are serialized so volume, progress and play/pause never desync mid-transition. progressive fallback when hls fails. encrypted hls (`cbc-/ctr-encrypted-hls`, drm tracks from distributors and labels; go+ still needs a subscription) plays in the official macos build only; elsewhere it is skipped with a notice
- **true shuffle with history**, previous goes back to what actually played, no repeats inside a cycle
- **perceptual volume** (cubic taper), so the slider isn't all in the bottom 5 %
- **real waveforms everywhere**: lists, player, feed and track page show the same soundcloud waveform, cached, with a procedural shape while it loads
- **screens:** home, feed, my wave, library (likes / playlists / albums / following / history), search, track, lyrics, artist, playlist, settings, stats
- **the side column takes the colour of the cover** that is playing. can be turned off
- **light and dark theme**, follows the system or your choice
- **lyrics** that follow the song, word by word where the timing exists, in the colours of the cover. click a line to jump there. from [LRCLIB](https://lrclib.net), then genius, asked only when you open the page
- **stations** from any track or artist
- **liked / reposted state** synced across rows, player and track page, optimistic +1 with revert if the api says no
- **soundcloud links open in the app**: copy a `soundcloud.com/…` link and a toast offers to open it, or paste it into ⌘K. `waveform://` is registered on macos
- **queue panel** with drag-reorder, virtualized likes list (fine with hundreds of tracks)
- **tiles / list** in likes, library and search, remembered
- **hero transitions** on covers, skeleton loaders
- **window title** follows the track: `Waveform · {artist} - {title}`
- **reduced motion**, from the system or from settings
- **logs screen** at `/logs`, powered by [Talker](https://pub.dev/packages/talker_flutter)

![likes as a list with a waveform, plays, date liked and duration in every row](../screenshots/library.png)

what doesn't work: [limitations](limitations.md)
