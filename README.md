<p align="center">
  <img src="assets/brand/icon-256.png" alt="waveform app icon: five bars, three orange, two grey" width="128" />
</p>

<h1 align="center">waveform</h1>

<p align="center">a keyboard-first soundcloud client for desktop<br/>flutter, macos / windows / linux<br/><a href="https://wavefor.mx"><b>wavefor.mx</b></a></p>

<p align="center">
  <a href="https://github.com/mollykitten/waveform/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/mollykitten/waveform/actions/workflows/ci.yml/badge.svg?branch=main" /></a>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white" />
  <img alt="Platforms" src="https://img.shields.io/badge/Platform-macOS%20%7C%20Windows%20%7C%20Linux-lightgrey" />
  <img alt="Version" src="https://img.shields.io/badge/version-0.6.1-FF5500" />
  <a href="https://t.me/waveformsc"><img alt="Telegram" src="https://img.shields.io/badge/Telegram-waveform-26A5E4?logo=telegram&logoColor=white" /></a>
</p>

<p align="center">
  <img src="screenshots/showcase/hero.png" alt="two waveform windows: the home screen in the light theme behind, and in front a track page with a wide waveform, comment avatars, the cover, comments with timecodes and a sidebar tinted by the cover" width="100%" />
</p>

web soundcloud is fine, tabs are not

desktop clients for it either don't exist or they're electron wrapped around the website. so i made a real native one, closer to canonical soundcloud than other unofficial clients but darker and quieter, and you can run it for hours without touching the trackpad

> **v0.6.0:** new design and a light theme
>
> every screen is redone. the side column holds the player and takes its colour from the cover that's playing, pages stay quiet, and there's a light theme that follows the system. my wave is a full-window ribbon with one button
>
> also: media keys and now-playing on windows and linux, a heatmap of when you listen, similar artists and top tracks on artist pages, filter and sorting in likes, and soundcloud's short-lived tokens renew in the background
>
> daily-driver loop works on macos, windows and linux build too but i test them less. the api is unofficial so rough edges stay. everything else in [`CHANGELOG.md`](CHANGELOG.md)

<p align="center">
  <img src="screenshots/showcase/my-wave.png" alt="my wave screen: a pause button inside a flowing ribbon, the playing track below, everything tinted by its cover" width="100%" />
</p>

### lyrics, even for the underground stuff

<p align="center">
  <img src="screenshots/showcase/lyrics.png" alt="two lyrics pages: a violet one in the light theme behind, and in front a brown one where the words of the current line light up one by one. each takes its colour from the cover" width="100%" />
</p>

press `T` on anything that's playing. the words follow the song and light up one by one where the timing exists, on a page in the colour of the cover. click a line to jump there

spotify can't show lyrics for a track it doesn't have. soundcloud is full of those, uploaded by the artist under names like these:

| on soundcloud | what waveform looks for |
|---|---|
| `(FREE DL) DJ SLON x MC Ветка - ночной автобус [VIP mix]` | ночной автобус, by dj slon or mc ветка |
| `ᴛёʍный ᴨᴩинц,tewiq` · `Project_1(FFM FREESTYLE) +tewiq` | project_1, by тёмный принц or tewiq |
| `phreshboyswag` · `inspire (ss3bby & xaviersobased) *video in desc*` | inspire, by phreshboyswag |

- **[lrclib](https://lrclib.net) first**, for the timing. i tried 28 tracks by four underground artists: 25 had lyrics, 24 of them timed
- **genius next**, when lrclib has nothing or has the wrong words. those come without timing, shown right in the app
- **timed for a longer or shorter upload?** the words still follow, and two arrows move them by half a second until they fit. the app remembers it for that track

new on `main`, it ships with the next release. what gets sent where is in [data and auth](docs/data-and-auth.md)

### how my wave works

open **discover** in the top bar and press **play my wave** (you need to be signed in). each batch mixes three sources:

- **related** (half): tracks related to what you're playing, your newest likes and recent plays, ranked by a small local graph that learns from what you finish, skip and dislike
- **your stream** (a quarter): fresh uploads and reposts from people you follow
- **co-likers** (a quarter): people who liked the same tracks as you, and what else they liked. a background job, cached for a day, never stores their ids

tracks you can't play are dropped before they reach the queue, and the wave keeps going after the batch ends. thumbs down skips and teaches it, stop my wave hands the player back. details and the pilots behind it in [docs/my-wave.md](docs/my-wave.md)

## what you get

- **keyboard first.** space plays, ⌘K finds anything, arrows seek, ⇧ + arrows skip. enter on a track page plays it
- **gapless + crossfade 0-6 s.** the next track preloads on a second engine and swaps in on the last sample
- **media keys.** control center on macos, smtc on windows, mpris on linux. windows and linux are new and not checked on real hardware, see [limitations](docs/limitations.md)
- **lyrics.** timed, word by word where it exists, and found for tracks with messy names too, see [above](#lyrics-even-for-the-underground-stuff)
- **my wave.** a nonstop queue of real soundcloud tracks picked on your device, see [above](#how-my-wave-works)
- **audio output.** pick a core audio device or airplay from the player, macos only. see [audio output](docs/audio-output.md)
- **your account.** you sign in on soundcloud's own page in a webview, the app never sees your password
- **last.fm.** off until you connect it
- **local stats.** top artists, genres and hours from your last 400 plays, counted on your machine

<p align="center">
  <img src="screenshots/showcase/palette.png" alt="⌘K palette over the dimmed app with an action, tracks, people and playlists for the typed text" width="100%" />
</p>

<p align="center">
  <img src="screenshots/showcase/tour.png" alt="four screens: likes as a list with a waveform in every row, a playlist with the queue open, listening stats with a heatmap, and the home screen in the light theme" width="100%" />
</p>

## install

builds are attached to every [github release](https://github.com/mollykitten/waveform/releases/latest), and [wavefor.mx](https://wavefor.mx) points at the latest one. test builds and news go to telegram first: **[t.me/waveformsc](https://t.me/waveformsc)**

- **macos** (12+): grab the `.dmg`, drag into applications. signed and notarized
- **windows:** grab the `-setup.exe` (per-user, no admin rights, start menu entry, uninstaller; updates itself). smartscreen asks once (no ev cert yet). a portable `.zip` is there too
- **linux:** grab the `.AppImage`, `chmod +x`, run it (or use the `.tar.gz` and `./waveform_app`)
- **nix:** try it with `nix run github:mollykitten/waveform`, or add the flake to your inputs and install `pkgs.waveform` via `overlays.default`

then sign in via settings → account. details in [docs/install.md](docs/install.md)

## docs

| | |
|---|---|
| [keyboard](docs/keyboard.md) | the daily loop and every shortcut |
| [usage](docs/usage.md) | how i use it |
| [features](docs/features.md) | what works today |
| [data and auth](docs/data-and-auth.md) | api-v2, sign-in, token storage |
| [limitations](docs/limitations.md) | drm, best-effort writes, platform gaps |
| [roadmap](docs/roadmap.md) | what's next |
| [design](docs/design.md) | palette, type, logo |
| [development](docs/development.md) | stack, layout, running from source |
| [releasing](docs/releasing.md) | ci secrets and cutting a tag |

## disclaimer

this is an **unofficial** client, **not affiliated with, endorsed by or connected to soundcloud**. it uses an undocumented internal api, and using that api may be against soundcloud's terms of service. it's for educational and personal use: use your own account, at your own risk. soundcloud, the soundcloud logo and related marks are trademarks of their owners

## license

[MIT](LICENSE)

the vendored [`third_party/desktop_webview_window`](third_party/desktop_webview_window) keeps its own [apache-2.0 license](third_party/desktop_webview_window/LICENSE). the license covers this code only and gives no rights to soundcloud's api, content or trademarks
