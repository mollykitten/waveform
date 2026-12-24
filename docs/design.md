# design

quiet neutral pages, one coloured column. the side column takes its colour from the cover of the playing track, everything else stays put. dark and light, follows the system unless you pick one in settings

## colour

read colours through `context.colors` ([`wave_colors.dart`](../lib/app/theme/wave_colors.dart)), never as literals

| role | dark | light | for |
|---|---|---|---|
| `bg` | `#1B1D1F` | `#FFFFFF` | page |
| `surface` | `#25282B` | `#F1F2F4` | fields, panels, the playing row |
| `surface2` | `#30343A` | `#E3E6E9` | hovered, selected, menus |
| `line` | `#373B40` | `#DFE2E5` | dividers between large areas |
| `textHi` / `textMid` | `#F2F3F4` / `#A9AFB5` | `#17191B` / `#5B6269` | text |
| `wave` / `waveLow` | `#6D747B` / `#4A5056` | `#818A93` / `#CFD4D9` | waveforms: buffered / not loaded or just a picture |
| `accent` | `#FF5500` | `#F04E00` | playing now, the main action, the active tab, keyboard focus |

**cover colour.** [`lib/core/cover/`](../lib/core/cover/) takes the hue of the cover and sets lightness and chroma itself in oklch, so contrast doesn't depend on the picture. wrap a part of the app in `CoverTone` and the same roles inside it come out in the cover's colours. only the side column, my wave, lyrics and onboarding do that. pages don't change colour

## type

geologica, bundled, one variable file. styles come from `context.type`: `display` 46, `title` 30, `section` 18, `body` and `bodyStrong` 14, `small` and `numbers` 13. nothing below 13. `numbers` has tabular figures, use it for timers, counts and columns

## shape and spacing

[`WaveShape`](../lib/app/theme/wave_shape.dart): radius 3 small cover, 5 cover in a grid, 6 control or row, 8 panel. round things are avatars and play buttons. 24 page padding, 28 between sections

icons are phosphor, through `WaveIcons`

## motion

every duration and curve is in [`WaveMotion`](../lib/app/theme/wave_motion.dart): 120 ms press and hover, 140 to 280 for things that open or swap, 400 for colour. enter with `easeOut`, move with `easeInOut`. between screens the old one leaves before the new one shows, because pages have no background of their own. things you trigger from the keyboard don't animate. with reduced motion on, movement goes away and fades stay short

## ui kit

buttons, chips, menus, tabs, rows, dialogs, empty states, skeletons and toasts live in [`lib/shared/ui/`](../lib/shared/ui/), import `ui.dart`. screens put these together and don't draw their own. a test fails on raw gestures, inks, material buttons and colour literals in screens. see every part in every state at `/kit` in a debug build

## logo

the logo is five bars, the same shape as `lib/shared/widgets/wave_logo.dart`. in the app icon the first three are orange and the last two grey, like a track you're halfway through. svg logos live in [`assets/brand/`](../assets/brand/). the icon, favicons and the share card all come out of one script, so change the mark there and rerun it:

```bash
python3 tool/brand/make_icons.py
dart run flutter_launcher_icons
```

## landing page

plain static html in [`site/`](../site/), no build step. it lives at [wavefor.mx](https://wavefor.mx) on cloudflare: `npx wrangler deploy -c tool/site/wrangler.jsonc` from the repo root

the framed pictures in the readme come from `python3 tool/brand/make_showcase.py`, and the share card from `python3 tool/brand/make_icons.py og`. rerun both after new screenshots
