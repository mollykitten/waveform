# known limitations

- **drm-protected tracks (from distributors and labels) play only in the official macos build.** go+ tracks still need a go+ subscription. drm tracks are served as encrypted hls that `just_audio` can't decode; builds from source skip them as unavailable. windows and linux: not yet
- **macos first.** windows and linux build but i run them less
- **likes and reposts are best effort.** the api-v2 write endpoints aren't a stable contract. if one gets blocked (vpn, captcha) you'll see it in the ui but it may not recover
- **no play-history writes or comment likes.** i checked with curl: the write endpoints 404 and there's no per-user like flag on tracks or comments. so tracks you play in waveform show up in the app's own history (kept on this computer, the last 2000 sessions) but not in your history on soundcloud.com or in its apps, nor on another computer
- **lyrics depend on what LRCLIB has.** edits, remixes and sped up or slowed versions get plain text, because the timing of the original would be off. genius isn't built in: it has no timing and its site turns apps away, so the app only opens a search there in your browser
- **links work through clipboard and paste, not the os.** owning `https://soundcloud.com` would need universal links on soundcloud's own servers or hijacking all of `https`, so no. `waveform://` is registered on macos, windows and linux need it at the installer level
- **windows sign-in lags.** the webview2 sign-in page is heavy. the reliable way on windows is pasting your `oauth_token`, the login dialog walks you through it
- **no official oauth 2.1 + pkce.** soundcloud's app registration has been closed for years, the webview token flow stands in for it
- **media keys and now-playing on windows (smtc) and linux (mpris) are not yet verified on a real windows or linux machine.** they are only unit tested

what's planned: [roadmap](roadmap.md)
