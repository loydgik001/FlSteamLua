[中文](README.md)

<div align="center">

<img src="site/app-icon.png" alt="FlSteamLua" width="80" height="80" />

# FlSteamLua

**A Windows desktop game-library companion**<br />
Organize games, Lua configurations, saves and desktop tools.

[![Windows](https://img.shields.io/badge/platform-Windows%2010%20%2F%2011-0078D4?style=flat-square&logo=windows11&logoColor=white)](https://www.microsoft.com/windows)
[![Flutter](https://img.shields.io/badge/interface-Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/logic-Dart-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev/)
[![Pages](https://github.com/loydgik001/FlSteamLua/actions/workflows/pages.yml/badge.svg?branch=master)](https://github.com/loydgik001/FlSteamLua/actions/workflows/pages.yml)
[![License](https://img.shields.io/badge/license-GPL--3.0-4051B5?style=flat-square)](LICENSE)

[Preview](#quick-preview) · [Getting started](#quick-start) · [Documentation](docs/README.en.md) · [Changelog](CHANGELOG.md) · [Community](#community) · [Support](#support-project) · [Website](https://loydgik001.github.io/FlSteamLua/)

</div>

## About

FlSteamLua is an open-source desktop application for Windows 10/11 x64. It brings game-library management, Lua files, achievements, cloud saves and tools into one interface, with related content organized by game.

> [!NOTE]
> FlSteamLua is an independent community project with no affiliation to Valve / Steam. Steam handles game purchases, downloads and installation. Application features depend on the game, account and local setup.

<a id="quick-preview"></a>

## Preview

<p align="center">
  <img src="site/assets/screenshots/library.png" alt="FlSteamLua game library" width="960" />
</p>

## Features

- **Game libraries:** browse Lua and Steam libraries, search, favorite, import, organize and launch games.
- **Content management:** configure subscriptions, JavaScript scripts and local sources; preview manifests and file changes before importing.
- **Achievements and saves:** manage achievements, statistics, save backups and restoration, and connect remote storage.
- **Versions and file tools:** manage OpenSteamTool kernels, Steam client versions, game patches and file tools.
- **LAN transfer:** transfer game-related files between devices on the same network, with content verification, delta transfer and resumption.
- **Desktop integration:** Chinese and English interfaces, light and dark themes, keyboard navigation, a tray icon and task status.

See the [feature overview](docs/FEATURES.en.md) for all entry points and their operating limits.

<a id="quick-start"></a>

## Getting started

Download a Windows installer or portable ZIP from [GitHub Releases](https://github.com/loydgik001/FlSteamLua/releases) or [Gitee Releases](https://gitee.com/LoyDgIk/FlSteamLua/releases). Each release also provides a source archive and SHA-256 files.

On first launch, follow the guide to select your Steam directory, prepare the kernel and configure content sources. You can adjust existing configuration in Settings. See [data management](docs/DATA_MANAGEMENT.en.md) for file locations and migration.

## Development

The project uses a pinned complete Flutter SDK. Local `build.env` configures tool entry points, with automatic discovery when omitted; Git retains the `build.env.example` template. SDK versions, setup and debugging are documented in [Windows development and debugging](docs/DEBUGGING.en.md).

After setting up the environment, start debugging from the repository root:

```powershell
./scripts/debug-windows.ps1
```

See [UI architecture](docs/UI_ARCHITECTURE.en.md) for package responsibilities and the [release guide](docs/RELEASING.en.md) for building and publishing.

## Documentation

The [documentation index](docs/README.en.md) groups usage, development and upstream references. Each document has Chinese and English versions. The [changelog](CHANGELOG.md) records release changes.

<a id="community"></a>

## Community

QQ group: **745268752**. Feedback and support are also available under Settings → About FlSteamLua.

Community link: [linux.do](https://linux.do/) — a Chinese community covering technology and everyday life.

<a id="star-history"></a>

## Star History

<a href="https://www.star-history.com/?repos=loydgik001%2Fflsteamlua&type=date&legend=top-right">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=loydgik001/flsteamlua&type=date&theme=dark&legend=top-left" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=loydgik001/flsteamlua&type=date&legend=top-left" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=loydgik001/flsteamlua&type=date&legend=top-left" />
 </picture>
</a>

<a id="support-project"></a>

## Support

If FlSteamLua is useful to you, you are welcome to join the community or support project maintenance ☕

<p align="center">
  <img src="assets/support/wechat.png" alt="WeChat support QR code" width="138" />&nbsp;
  <img src="assets/support/alipay.jpg" alt="Alipay support QR code" width="138" />
</p>

<a id="license"></a>

## License

FlSteamLua is licensed under [GPL-3.0](LICENSE). See [third-party notices](THIRD-PARTY-NOTICES.en.md) for upstream sources and licenses.
