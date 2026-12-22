# 网络与下载来源

[English](NETWORK_PREFERENCES.en.md)

名称/封面刮削、GitHub 公开下载和应用更新分别设置。配置保存在应用 `settings.json`，不修改 Steam 登录或云存储凭据。

## 名称与图片

`coverCdn` 默认选择小黑盒。Steam 商店与小黑盒支持名称和图片；原始地址、Akamai/Cloudflare 图片节点只提供图片，名称仍按来源能力处理。自动模式沿用图片探测结果。小黑盒名称优先使用与界面语言对应的 `name`/`name_en`。

“获取游戏名称与封面”成功后保存到库，失败保留原结果。详情从 Steam 获取介绍、价格和 DLC，不覆盖已刮削名称和图片。展示用 `NetworkCoverImage` 应用所选图片来源并保留原图回退；搜索结果不等待额外图片解析。

来源列表不保证服务持续可达。设置页测速按当前网络检查名称字段、图片、延迟和错误。

## GitHub 公开下载

`githubMirror` 默认使用智能模式，也可固定选择 GitHub 直连、预置镜像或自定义镜像。仅当未检测到 Windows 系统代理或承载活动路由的 VPN 虚拟网卡，且当前公网 IP 位于中国时，智能模式才并发探测 GitHub 直连、预置镜像和有效的自定义镜像，并选用耗时最短的来源。下载期间会记录最优来源，后续请求优先复用；若实际下载失败，或初始传输持续低于约 64 KiB/s（以 4 秒、256 KiB 采样窗口计），则清除记录并在下次请求重新并发探测。其他网络环境下直接访问原始 GitHub 地址。

预置镜像包括 `gh-proxy.com`、`ghfast.top`、`gh-proxy.org`、`github.moeyy.xyz`、`ghps.cc`、`gh.api.99988866.xyz` 和 `fastly.jsdelivr.net`。后者的 `gh` 规则只支持 GitHub raw 文件，不处理 release 资产；其他普通镜像将原始地址追加在镜像地址之后。仅匿名 HTTPS GET/HEAD 的 GitHub release 和 raw 文件可重写到镜像，实际下载失败时回到原公开地址。

“Dart HTTP 代理”只作用于本应用内由 Dart `HttpClient` 发起的请求，不修改浏览器、Steam 或其他进程的代理设置。系统模式读取 Windows 静态系统代理配置，手动模式指定单个 HTTP 代理，直连模式绕过代理；这些模式仍会套用于智能探测和实际 GitHub 下载。

带查询、用户信息、Authorization、Cookie、未知自定义头、非标准端口、POST 以及 GitHub API 请求保持直连。镜像不处理 Steam、业务 API 或云凭据。应用默认网络客户端和脚本 HTTP 宿主遵守设置，明确注入的专用客户端保持自己的策略。

## 应用更新与内核

“设置 → 关于 FlSteamLua → 应用更新来源”选择 Gitee 或 GitHub，默认 Gitee。仓库固定为 `LoyDgIk/FlSteamLua` 与 `loydgik001/FlSteamLua`；切换后重新获取更新结果。内核和 CloudRedirect 来源在各自页面设置。

Gitee API、附件和 raw 使用原地址，不参与 GitHub 镜像，也不自动切换平台。应用安装更新需要对应 SHA-256 元数据或同名校验附件，即使发行接口未提供文件大小。
