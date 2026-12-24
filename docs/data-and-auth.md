# data and auth

- waveform talks to soundcloud's **undocumented `api-v2`**. the `client_id` gets scraped from soundcloud.com at runtime, nothing is shipped or hardcoded
- your personal stuff needs your own soundcloud login through the webview. the oauth token sits in a file in the app's sandboxed support dir, anonymous requests never carry it
- personal collections use `/users/{id}/…` because the `/me/…` versions 404 in api-v2
- lyrics come from [lrclib.net](https://lrclib.net). while the lyrics page is open it gets the title and artist of the playing track and nothing else, no account and no token. with the page closed nothing is sent, and what came back is kept in memory only. when lrclib has nothing, or when you ask for genius yourself, the official genius api gets the title and artist to find the page of the song, and the app reads the words from that page: one request for a track, without cookies or an account. builds without a genius token skip that and only open a genius search in a window

see also [limitations](limitations.md) for what this setup can't do
