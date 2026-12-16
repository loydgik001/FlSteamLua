[English](README.en.md)

<div align="center">

<img src="site/app-icon.png" alt="FlSteamLua" width="80" height="80" />

# FlSteamLua

**Windows 桌面游戏库伴侣**<br />
整理游戏、Lua 配置、存档与常用桌面工具。

[![Windows](https://img.shields.io/badge/platform-Windows%2010%20%2F%2011-0078D4?style=flat-square&logo=windows11&logoColor=white)](https://www.microsoft.com/windows)
[![Flutter](https://img.shields.io/badge/interface-Flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/logic-Dart-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev/)
[![Pages](https://github.com/loydgik001/FlSteamLua/actions/workflows/pages.yml/badge.svg?branch=master)](https://github.com/loydgik001/FlSteamLua/actions/workflows/pages.yml)
[![License](https://img.shields.io/badge/license-GPL--3.0-4051B5?style=flat-square)](LICENSE)

[快速预览](#quick-preview) · [快速开始](#quick-start) · [项目文档](docs/README.md) · [更新记录](CHANGELOG.md) · [社区](#community) · [支持项目](#support-project) · [应用介绍](https://loydgik001.github.io/FlSteamLua/)

</div>

## 项目简介

FlSteamLua 是面向 Windows 10/11 x64 的开源桌面应用。它把游戏库管理、Lua 文件、成就、云存档和常用工具放在同一套桌面界面中，方便按游戏查看和处理相关内容。

> [!NOTE]
> FlSteamLua 是独立社区项目，与 Valve / Steam 没有隶属关系。游戏购买、下载和安装由 Steam 处理；应用内功能会受游戏、账号和本机配置影响。

<a id="quick-preview"></a>

## 快速预览

<p align="center">
  <img src="site/assets/screenshots/library.png" alt="FlSteamLua 游戏库界面" width="960" />
</p>

## 主要功能

- **游戏库**：查看 Lua 库与 Steam 游戏库，搜索、收藏、导入、整理并启动游戏。
- **内容管理**：管理订阅、JavaScript 脚本和本地内容源；导入前预览清单与文件变化。
- **成就与存档**：查看和管理成就、统计值、存档备份与恢复，并连接远端存储。
- **版本与文件工具**：管理 OpenSteamTool 内核、Steam 客户端版本、游戏补丁与文件工具。
- **局域网传输**：在同一网络的设备间传输游戏相关文件，支持内容校验、差量传输和中断后继续。
- **桌面体验**：中英文界面、明暗主题、键盘导航、托盘和任务状态展示。

完整入口与使用边界见[功能概览](docs/FEATURES.md)。

<a id="quick-start"></a>

## 快速开始

从 [GitHub Releases](https://github.com/loydgik001/FlSteamLua/releases) 或 [Gitee Releases](https://gitee.com/LoyDgIk/FlSteamLua/releases) 下载 Windows 安装包或便携 ZIP。发行页同时提供源码包和 SHA-256 校验文件。

首次启动后按引导选择 Steam 目录、准备内核并配置内容源。已有配置可在设置中继续调整；文件位置与迁移方式见[数据管理](docs/DATA_MANAGEMENT.md)。

## 开发

项目使用固定版本的完整 Flutter SDK，通过本机 `build.env` 配置工具入口，未配置时自动查找。Git 保留 `build.env.example` 样例。SDK 版本、环境配置与调试步骤统一见[Windows 开发与调试](docs/DEBUGGING.md)。

配置好环境后，在仓库根目录启动调试：

```powershell
./scripts/debug-windows.ps1
```

界面包职责见 [UI 架构](docs/UI_ARCHITECTURE.md)，构建与发布步骤见[发布指南](docs/RELEASING.md)。

## 项目文档

[文档目录](docs/README.md)按使用、开发和上游来源组织；每份文档均提供中文和英文版本。[更新日志](CHANGELOG.md)记录版本变化。

<a id="community"></a>

## 社区

QQ 交流群：**745268752**。应用内也可从“设置 → 关于 FlSteamLua”查看反馈与支持入口。

友链：[linux.do](https://linux.do/) — 一个涵盖科技与生活领域的中文社区。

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

## 支持项目

如果 FlSteamLua 对你有帮助，欢迎加入社区交流，或通过以下方式支持项目维护 ☕

<p align="center">
  <img src="assets/support/wechat.png" alt="微信支持二维码" width="138" />&nbsp;
  <img src="assets/support/alipay.jpg" alt="支付宝支持二维码" width="138" />
</p>

<a id="license"></a>

## 许可证

本项目基于 [GPL-3.0](LICENSE) 开源。上游来源及第三方许可见[第三方声明](THIRD-PARTY-NOTICES.md)。
