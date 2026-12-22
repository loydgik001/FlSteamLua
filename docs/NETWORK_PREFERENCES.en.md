# Network and download sources

[中文](NETWORK_PREFERENCES.md)

Name/cover scraping, public GitHub downloads and application updates are configured independently in application `settings.json`, without changing Steam login or cloud credentials.

## Names and images

`coverCdn` defaults to Xiaoheihe. Steam Store and Xiaoheihe support names and images; original URLs and Akamai/Cloudflare image nodes provide images only, with names handled according to source capability. Automatic mode follows image probing. Xiaoheihe prefers `name`/`name_en` matching the interface language.

Fetching game names/covers saves successful results to the library and retains previous data on failure. Details obtain descriptions, prices and DLC from Steam without replacing scraped names/images. `NetworkCoverImage` applies the selected image source with original-image fallback; search results do not wait for extra image resolution.

Source lists do not guarantee ongoing availability. Settings speed tests check name fields, images, latency and errors on the current network.

## Public GitHub downloads

`githubMirror` defaults to smart mode, while a fixed choice can select direct GitHub, a preset mirror or a custom mirror. Smart mode is active only when no Windows system proxy or active-routing VPN virtual adapter is detected and the public IP is in China. It concurrently probes direct GitHub, preset mirrors and a valid custom mirror, then uses the fastest source. During the same run, later requests reuse the best source; an actual download failure, or sustained initial throughput below about 64 KiB/s (measured with a 4-second, 256 KiB sample window), clears it so the next request probes again. Other network environments access the original GitHub URL directly.

Preset mirrors are `gh-proxy.com`, `ghfast.top`, `gh-proxy.org`, `github.moeyy.xyz`, `ghps.cc`, `gh.api.99988866.xyz` and `fastly.jsdelivr.net`. The jsDelivr `gh` route handles GitHub raw files only, not release assets; ordinary mirrors prepend their base to the original URL. Only anonymous HTTPS GET/HEAD requests for GitHub release and raw files can use mirrors, falling back to the original public URL when an actual download fails.

“Dart HTTP proxy” applies only to requests initiated by Dart `HttpClient` inside this app; it does not modify proxy settings for browsers, Steam or other processes. System mode reads the static Windows system proxy configuration, manual mode specifies one HTTP proxy, and direct mode bypasses proxies. These modes still apply to smart probes and actual GitHub downloads.

Queries, user information, Authorization, Cookie, unknown custom headers, nonstandard ports, POST and GitHub API requests remain direct. Mirrors do not handle Steam, business APIs or cloud credentials. The default application client and script HTTP host honor the setting; explicitly injected specialized clients retain their own policy.

## Application and kernel updates

Settings → About FlSteamLua → Update source selects Gitee or GitHub, defaulting to Gitee. Repositories are fixed to `LoyDgIk/FlSteamLua` and `loydgik001/FlSteamLua`; switching refreshes update results. Kernel and CloudRedirect sources have their own settings.

Gitee API, attachments and raw URLs remain original, bypass GitHub mirrors and do not silently switch platforms. Installing an application update requires SHA-256 metadata or a matching checksum attachment, even if the release API omits file size.
