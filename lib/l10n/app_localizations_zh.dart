// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get kernelResidualKeySteam => 'KeySteamTool / MoeGhost';

  @override
  String get kernelResidualKeySteamDescription =>
      'Steam 目录中的 wsock32.dll 注入入口（KeySteamTool / MoeGhost），会与当前内核冲突。';

  @override
  String get shortcutIconRefreshCache => '刷新图标缓存';

  @override
  String get shortcutIconCacheRefreshed => '已请求 Windows 刷新图标缓存';

  @override
  String get shortcutIconInvalidSource => '请选择存在的本地文件夹。';

  @override
  String get shortcutIconMetadataMissing => 'Steam 未提供有效的游戏图标。';

  @override
  String get shortcutIconChanged => '快捷方式已变化，请重新扫描。';

  @override
  String get shortcutIconInvalidSteamPath => '请先设置有效的 Steam 安装目录。';

  @override
  String get shortcutIconTitle => '空白图标修复';

  @override
  String get shortcutIconDescription => '补全游戏快捷方式的缺失图标';

  @override
  String get shortcutIconChooseFolder => '选择扫描文件夹';

  @override
  String get shortcutIconScan => '扫描快捷方式';

  @override
  String get shortcutIconRepair => '修复所选图标';

  @override
  String get shortcutIconInitial => '扫描文件夹中的 Steam 快捷方式';

  @override
  String get shortcutIconNoIssues => '没有需要修复的快捷方式';

  @override
  String get shortcutIconMissing => '图标缺失';

  @override
  String get shortcutIconInvalid => '图标无效';

  @override
  String shortcutIconSummary(String count, String skipped) {
    return '待修复 $count 项 · 已跳过 $skipped 项';
  }

  @override
  String shortcutIconComplete(String count, String failed) {
    return '已修复 $count 项，失败 $failed 项';
  }

  @override
  String get shortcutIconRefreshFailed => '图标已写入，但刷新系统图标缓存失败';

  @override
  String get customStatusTitle => '自定义状态';

  @override
  String get customStatusDescription => '自定义 Steam 好友列表中的游戏状态';

  @override
  String get customStatusConnect => '连接 Steam 账号';

  @override
  String get customStatusNonSteam => '非 Steam 游戏';

  @override
  String get customStatusOwnedApp => '已拥有的游戏';

  @override
  String get customStatusDisplayText => '显示文本';

  @override
  String get customStatusMode => '状态类型';

  @override
  String get customStatusStart => '上线并显示';

  @override
  String get customStatusUpdate => '更新状态';

  @override
  String get customStatusStop => '停止显示';

  @override
  String get customStatusActive => '状态已发送';

  @override
  String get customStatusInactive => '未显示';

  @override
  String get customStatusConnectFirst => '请先连接账号';

  @override
  String get customStatusSaveDraft => '保存草稿';

  @override
  String get customStatusDraftSaved => '草稿已保存';

  @override
  String get customStatusStarted => '状态已发送';

  @override
  String get customStatusStopped => '已停止显示自定义状态';

  @override
  String get customStatusHint =>
      '开始后，FlSteamLua 会在 Steam 好友中上线。若想保持隐身，可以只保存草稿。关闭面板会保留状态，停止显示或退出软件会让此会话下线。';

  @override
  String get customStatusInvalidApp => '请输入有效的 AppID';

  @override
  String get customStatusTextRequired => '请输入显示文本';

  @override
  String get customStatusPlayingElsewhere => '此账号正在其他会话中运行游戏，请先结束该游戏。';

  @override
  String get customStatusLoginRequired => '未找到可用的 Steam 登录，请先登录 Steam 客户端。';

  @override
  String get achievementOfflineReadOnly => '此项不支持离线编辑，请切换在线模式。';

  @override
  String get captionSteamRunning => 'Steam 正在运行，点击重启';

  @override
  String get captionSteamStopped => 'Steam 未运行，点击启动';

  @override
  String get captionSteamBusy => '正在操作 Steam…';

  @override
  String get captionSteamStatusFailed => '无法读取 Steam 运行状态';

  @override
  String get achievementOfflineMode => '离线编辑';

  @override
  String get achievementOnlineMode => '在线编辑';

  @override
  String get achievementOfflineSaved => '已写入本地成就文件，Steam 重新启动后可读取这些修改。';

  @override
  String get achievementSaveLocal => '保存到本地';

  @override
  String get achievementOfflineSaveHint => '将修改所选账号的本地成就文件，Steam 重新启动后读取。';

  @override
  String get achievementUnknownState => '状态未知';

  @override
  String get achievementUnknownValue => '数值未知';

  @override
  String get achievementOfflineLoadHint =>
      '请选择本地 Steam 账号。需要该游戏的成就定义；缺少状态文件时仅在保存后创建。';

  @override
  String get achievementSwitchDiscardHint => '切换游戏、编辑模式或账号将丢弃未保存的成就、时间和统计修改。';

  @override
  String get achievementEditTime => '编辑解锁时间';

  @override
  String get achievementUnlockTime => '解锁时间';

  @override
  String get achievementDate => '日期';

  @override
  String get achievementTime => '时间';

  @override
  String get achievementTimeFormatHint => '按本地时间填写 YYYY-MM-DD 和 HH:mm:ss。';

  @override
  String get achievementInvalidTime => '请输入有效的本地日期和时间。';

  @override
  String get achievementClearTime => '清除时间';

  @override
  String get achievementNoTime => '未记录时间';

  @override
  String get achievementDateFormat => 'YYYY-MM-DD';

  @override
  String get achievementTimeFormat => 'HH:mm:ss';

  @override
  String get customGroups => '分组';

  @override
  String get createGroup => '新建分组';

  @override
  String get groupName => '分组名称';

  @override
  String get groupNameTaken => '这个分组名称已被使用。';

  @override
  String get addToGroup => '加入分组';

  @override
  String get removeFromGroup => '移出分组';

  @override
  String get renameGroup => '重命名分组';

  @override
  String get deleteGroup => '删除分组';

  @override
  String deleteGroupConfirm(String name) {
    return '删除分组“$name”？';
  }

  @override
  String get likedGroup => '喜欢';

  @override
  String get emptyGroup => '分组为空';

  @override
  String logFilterCount(String label, int count) {
    return '$label $count';
  }

  @override
  String get liveActivities => '实况活动';

  @override
  String get taskPanelStyle => '任务中心样式';

  @override
  String get modalBackdrop => '弹层遮罩';

  @override
  String get modalBackdropBlurDescription => '打开任务中心、实况卡片和弹窗时，模糊后方内容。';

  @override
  String get stackedCards => '堆叠卡片';

  @override
  String get taskSidebar => '侧边栏';

  @override
  String get expandedActivityCount => '左上角展开数量';

  @override
  String liveActivityPosition(int position, int count) {
    return '第 $position 张，共 $count 张';
  }

  @override
  String activityProgress(int value) {
    return '$value%';
  }

  @override
  String get steamActive => 'Steam 正在运行';

  @override
  String get steamInactive => 'Steam 未运行';

  @override
  String get captionStatusChecking => '正在检查组件';

  @override
  String get captionStatusReadFailed => '组件状态读取失败';

  @override
  String captionKernelDetails(String status) {
    return '内核：$status';
  }

  @override
  String captionCloudDetails(String status) {
    return '云存档插件：$status';
  }

  @override
  String get v38Configuration => 'V38 补丁配置';

  @override
  String get v38SectionUserGeneral => '用户设置';

  @override
  String get v38SectionUserSaves => '存档设置';

  @override
  String get v38SectionAppGeneral => '游戏设置';

  @override
  String get v38SectionController => '控制器';

  @override
  String get onlineFixConfiguration => '联机补丁配置';

  @override
  String get onlineFixTranslateFields => '按软件语言显示字段';

  @override
  String get onlineFixShowRawFields => '显示原始字段名';

  @override
  String get onlineFixSectionMain => '基本设置';

  @override
  String get onlineFixSectionMisc => '其他设置';

  @override
  String get onlineFixSectionInterfaces => '接口功能';

  @override
  String get onlineFixSectionAchievements => '成就';

  @override
  String get onlineFixSectionDlc => 'DLC 内容';

  @override
  String get onlineFixSectionHashes => '哈希校验';

  @override
  String get onlineFixFieldRealAppId => '真实 AppID';

  @override
  String get onlineFixFieldFakeAppId => '伪装 AppID';

  @override
  String get onlineFixFieldBuildId => '构建 ID';

  @override
  String get onlineFixFieldInstallDir => '安装目录';

  @override
  String get onlineFixFieldUnlockAllDlc => '解锁全部 DLC';

  @override
  String get onlineFixFieldLanguage => '游戏语言';

  @override
  String get onlineFixFieldPurchaseUnixTime => '购买时间戳';

  @override
  String get onlineFixFieldEnableOverlay => '启用游戏内叠加界面';

  @override
  String get onlineFixFieldExtraProtection => '额外保护';

  @override
  String get onlineFixFieldPhotonIntegration => 'Photon 集成';

  @override
  String get onlineFixFieldEmulateTicket => '模拟票据';

  @override
  String get onlineFixFieldSteamRemotePlay => 'Steam 远程同乐';

  @override
  String get onlineFixInterfaceApps => '应用';

  @override
  String get onlineFixInterfaceUser => '用户';

  @override
  String get onlineFixInterfaceUtils => '工具';

  @override
  String get onlineFixInterfaceStorage => '存储';

  @override
  String get onlineFixInterfaceUserStats => '用户统计';

  @override
  String get onlineFixInterfaceFriends => '好友';

  @override
  String get onlineFixInterfaceUgc => '用户生成内容';

  @override
  String get onlineFixInterfaceInventory => '物品清单';

  @override
  String get onlineFixInterfaceAppTicket => '应用票据';

  @override
  String get onlineFixConfigurationSaved => '联机补丁配置已保存';

  @override
  String get onlineFixNoConfiguration => '未找到联机补丁配置';

  @override
  String get onlineFixNoConfigurationHint => '此安装项不包含 OnlineFix.ini。';

  @override
  String get patchLanguagePresets => '常用语言';

  @override
  String get onlineFixLanguageOverride => '指定游戏语言';

  @override
  String get patchDropArchives => '拖入补丁包';

  @override
  String get patchLanguageManual => '填写语言代码';

  @override
  String get patchLanguageSimplifiedChinese => '简体中文';

  @override
  String get patchLanguageTraditionalChinese => '繁体中文';

  @override
  String get patchLanguageEnglish => '英语';

  @override
  String get patchLanguageJapanese => '日语';

  @override
  String get patchLanguageKorean => '韩语';

  @override
  String get patchLanguageFrench => '法语';

  @override
  String get patchLanguageGerman => '德语';

  @override
  String get patchLanguageSpanish => '西班牙语';

  @override
  String get patchLanguageRussian => '俄语';

  @override
  String get patchLanguagePortuguese => '葡萄牙语';

  @override
  String get patchLanguageBrazilian => '葡萄牙语（巴西）';

  @override
  String get v38ConfigurationFile => '配置文件';

  @override
  String get v38UseCurrentAccount => '一键写入当前 Steam 账号';

  @override
  String get v38WriteAccountOnInstall => '写入当前 Steam 用户信息';

  @override
  String get v38AccountWriteHint =>
      '将昵称写入 configs.user.ini 的 account_name，将 SteamID64 写入 account_steamid。';

  @override
  String get v38AccountWritten => '已写入当前 Steam 用户信息';

  @override
  String get v38ConfigurationSaved => 'V38 补丁配置已保存';

  @override
  String get v38NoConfiguration => '未找到 V38 配置文件';

  @override
  String get v38NoConfigurationHint =>
      '此安装项不包含 configs.user.ini 或 configs.app.ini。';

  @override
  String get v38NoUserConfiguration => '此安装计划没有可写入的 configs.user.ini。';

  @override
  String cloudGameFiles(int count, String size) {
    return '$count 个文件 · $size';
  }

  @override
  String get cloudViewFiles => '查看文件';

  @override
  String get cloudCollapse => '收起';

  @override
  String get cloudCacheReset => '重置本地 CloudRedirect 缓存';

  @override
  String get cloudCacheResetDescription => '删除插件本地缓存，下次启动 Steam 时由供应商重新同步。';

  @override
  String get cloudCacheResetConfirm =>
      '将清除以下缓存目录，包括尚未上传的本地更改。插件配置、供应商仓库和云端文件保留，下次启动 Steam 时重新同步。';

  @override
  String get cloudCacheResetComplete => '本地缓存已重置，下次启动 Steam 时重新同步。';

  @override
  String get cloudCacheResetPathInvalid => '请先配置有效的 Steam 或核心目录。';

  @override
  String get cloudCacheResetPathChanged => '运行目录已更改，请重新确认缓存重置。';

  @override
  String get cloudCacheResetLinkedPath => '缓存路径包含链接，无法重置。';

  @override
  String get cloudCacheResetStorageOverlap => '缓存目录与存储文件夹重叠，无法重置。';

  @override
  String get languageName => '中文';

  @override
  String get quickStartBrand => 'FlSteamLua';

  @override
  String get quickStart => '快速开始';

  @override
  String get quickStartBasics => '语言与外观';

  @override
  String get quickStartConnection => 'Steam 与下载';

  @override
  String get quickStartComponents => '安装组件';

  @override
  String get quickStartContent => '内容与开始';

  @override
  String get setupTitle => '内核与插件';

  @override
  String get setupAll => '一键配置';

  @override
  String get setupAllConfirm =>
      '安装最新的 OpenSteamTool 内核与 CloudRedirect 插件并启用组件？插件支持时会将 Steam Cloud 760 设为同步目标，否则保留现有存储设置。替换内核前会备份现有文件。';

  @override
  String get setupSteam760Skipped => '插件不支持，已跳过';

  @override
  String setupProgress(int completed, int total) {
    return '已完成 $completed / $total 项';
  }

  @override
  String get setupCloudEnable => '启用云存档';

  @override
  String get setupAdvanced => '内核设置与维护';

  @override
  String get setupSteam => 'Steam';

  @override
  String get setupStorage => '存储';

  @override
  String get setupReady => '已配置';

  @override
  String get setupRunning => '正在处理';

  @override
  String get setupPending => '尚未配置';

  @override
  String get setupBusy => '初始化正在进行。';

  @override
  String get setupPrerequisiteRequired => '请先完成前面的初始化步骤。';

  @override
  String get setupStepIncomplete => '未确认这一步已完成，请查看状态后重试。';

  @override
  String get setupNoKernelRelease => '未找到可安装的内核版本。';

  @override
  String get steamPurification => '净化 Steam';

  @override
  String get steamPurificationDescription =>
      '清理客户端文件及工具残留，保留游戏、存档和 Lua，恢复已安装组件并重启 Steam 更新客户端。';

  @override
  String get steamPurificationConfirm =>
      '将关闭 Steam，直接删除安装目录中的客户端文件、其它工具及未受保护的自定义文件，不会备份。游戏、用户数据、账号记录、Lua 脚本和已配置的云存档目录会保留。随后恢复已安装的 OpenSteamTool 与 CloudRedirect 组件，允许 Steam 更新并重新启动。请确保网络能访问 Steam。是否继续？';

  @override
  String get steamPurificationStart => '净化';

  @override
  String get steamPurificationCleaning => '正在清理 Steam 客户端文件及工具残留';

  @override
  String get steamPurificationRestoring => '正在恢复已安装的内核与插件';

  @override
  String steamPurificationCompleted(int deleted, int skipped) {
    return '净化完成：删除 $deleted 项，跳过 $skipped 项。已启动 Steam 更新客户端。';
  }

  @override
  String get steamPurificationInvalidDirectory =>
      '请选择包含 steam.exe 的 Steam 安装目录，链接目录和系统根目录无法净化。';

  @override
  String get steamPurificationRestoreFailed =>
      '内核或插件恢复失败，尚未重新启动 Steam。请查看任务日志，再重新安装受影响的组件。';

  @override
  String get githubMirrorSmart => '智能（默认）';

  @override
  String get githubMirrorSmartDescription =>
      '仅当实际请求未使用代理（Dart 代理为直连，或系统模式下未检测到已启用的 Windows 系统代理）、未检测到 VPN 虚拟网卡，且当前公网 IP 位于中国时，才启用来源选择：并发探测直连、预置镜像和自定义镜像，选用速度最快的来源。后续下载优先复用上次最优来源；若实际下载失败或速度不佳则清空来源并重新探测。其他情况直接访问 GitHub（仍遵循上面的 Dart 代理设置）。';

  @override
  String get quickStartSkip => '跳过引导';

  @override
  String get quickStartBack => '上一步';

  @override
  String get quickStartNext => '下一步';

  @override
  String get quickStartEnter => '进入应用';

  @override
  String quickStartSources(int count) {
    return '已启用 $count 个已配置来源';
  }

  @override
  String quickStartStep(int current, int total) {
    return '$current / $total';
  }

  @override
  String get updateKeySubscriptions => '更新密钥订阅';

  @override
  String keyCacheUpdateDepotSummary(
    int total,
    int added,
    int removed,
    int changed,
  ) {
    return 'Depot 密钥：共 $total 条，新增 $added 条，移除 $removed 条，变更 $changed 条';
  }

  @override
  String keyCacheUpdateTokenSummary(
    int total,
    int added,
    int removed,
    int changed,
  ) {
    return '应用令牌：共 $total 条，新增 $added 条，移除 $removed 条，变更 $changed 条';
  }

  @override
  String keyCacheUpdateSkippedSummary(int depots, int tokens) {
    return '已跳过无效数据：Depot 密钥 $depots 条，应用令牌 $tokens 条';
  }

  @override
  String launch(String value1) {
    return '启动 $value1';
  }

  @override
  String stop(String value1) {
    return '关闭 $value1';
  }

  @override
  String get deleteLuaRecord => '删除 Lua？';

  @override
  String get onlyThisLuaFileWillBeDeletedTheGameStaysInstalled =>
      '仅删除此 Lua 文件，不会卸载游戏。';

  @override
  String get cancel => '取消';

  @override
  String get back => '返回';

  @override
  String get deleteLuaRecord2 => '删除 Lua';

  @override
  String get unfavorite => '取消收藏';

  @override
  String get favorite => '收藏';

  @override
  String get manage => '管理';

  @override
  String get manageSaves => '管理存档';

  @override
  String get manageAchievements => '管理成就';

  @override
  String get trainers => '修改器';

  @override
  String get onlineFixes => '联机补丁';

  @override
  String get dlcAnalysis => 'DLC 管理';

  @override
  String get keySubscriptionsOfflineLua => '获取 Lua / 清单';

  @override
  String get installOrRestorePatches => '补丁安装与还原';

  @override
  String get extractAccountGameData => '提取账号游戏资料';

  @override
  String get running => '运行中';

  @override
  String get installed => '已安装';

  @override
  String get luaConfigured => '已配置 Lua';

  @override
  String get luaDisabled => 'Lua 已停用';

  @override
  String get accountOwnsThisGame => '账号拥有';

  @override
  String get notOwnedByAccount => '账号未拥有';

  @override
  String get ownershipUnknown => '拥有状态未知';

  @override
  String get stopGame => '关闭游戏';

  @override
  String get play => '开始游玩';

  @override
  String get onlineLaunch => '联机启动';

  @override
  String get onlineLaunchOptions => '联机启动方式';

  @override
  String get onlineFixOnly => '联机启动（-onlinefix）';

  @override
  String get onlineFixWithRealAppId => '联机启动（-onlinefix -realappid）';

  @override
  String get otherLaunchMethods => '其他启动方式';

  @override
  String get gameLaunchModes => '启动方式';

  @override
  String get defaultGameLaunchMethod => '默认游戏启动方式';

  @override
  String get gameLaunchModeSteam => 'Steam 启动';

  @override
  String get gameLaunchModeSteamReady => 'Steam 就绪后启动程序';

  @override
  String get gameLaunchModeExecutableOnly => '仅启动程序';

  @override
  String get gameLaunchModeGoldbergLan => 'Goldberg 局域网联机';

  @override
  String get gameLaunchModeGoldbergLanDescription => '临时部署，游戏退出后还原';

  @override
  String get gameLaunchLanRestoreFailed =>
      '无法还原 Goldberg 临时补丁。请关闭游戏并检查文件后重试启动。';

  @override
  String get gameLaunchModeSteamDescription => '由 Steam 处理启动队列并传递其配置的启动参数。';

  @override
  String get gameLaunchModeSteamReadyDescription =>
      '启动 Steam，等待客户端就绪后再直接运行游戏程序。';

  @override
  String get gameLaunchModeExecutableOnlyDescription =>
      '不启动或检查 Steam，直接运行游戏程序。';

  @override
  String get steamNotReady => 'Steam 未在限定时间内完成启动或登录。';

  @override
  String get gameExecutableMissing => '未找到游戏可执行文件，无法直接启动。';

  @override
  String get gameLaunchInvalidExecutable => '游戏启动项中的可执行文件路径无效。';

  @override
  String get gameLaunchInvalidArguments => '游戏启动项中的启动参数格式无效。';

  @override
  String get installWithSteam => '在 Steam 中安装';

  @override
  String get getLuaManifests => '获取 Lua / 清单';

  @override
  String get addToLibrary => '添加到 Lua 库';

  @override
  String get openGameFolder => '打开游戏目录';

  @override
  String get playtime => '游玩时长';

  @override
  String playtimeHours(String hours) {
    return '$hours 小时';
  }

  @override
  String minutes(String playtimeMinutes) {
    return '$playtimeMinutes 分钟';
  }

  @override
  String get lastPlayed => '最近游玩';

  @override
  String get notRecorded => '尚无记录';

  @override
  String get diskSpace => '占用空间';

  @override
  String get storePrice => '商店价格';

  @override
  String get achievements => '成就';

  @override
  String get viewAndManageGameAchievements => '查看与管理游戏成就';

  @override
  String get cloudSaves => '云存档';

  @override
  String get backUpSyncAndRestoreProgress => '查看存档位置与备份记录';

  @override
  String get luaRecord => 'Lua 记录';

  @override
  String get enabledTakesEffectAfterRestartingSteam => '已启用，核心可自动重新加载';

  @override
  String get disabledFileIsPreserved => '已停用，保留文件';

  @override
  String get changeLuaState => '切换 Lua 状态';

  @override
  String get aboutThisGame => '关于这款游戏';

  @override
  String get steamStore => 'Steam 商店';

  @override
  String get gameArtwork => '艺术作品';

  @override
  String get gameArtworkHero => '背景';

  @override
  String get gameArtworkPortrait => '竖版封面';

  @override
  String get gameArtworkHeader => '横版封面';

  @override
  String get gameArtworkLogo => '游戏徽标';

  @override
  String get gameArtworkEmpty => '暂无游戏库艺术作品';

  @override
  String get gameLocalOverview => '概览';

  @override
  String get gameLocalVersions => '版本分支';

  @override
  String get gameLocalDepots => '仓库与清单';

  @override
  String get gameLocalApplication => '应用信息';

  @override
  String get gameLocalLatest => '最新构建';

  @override
  String get gameLocalInstalled => '本地构建';

  @override
  String get gameLocalBuild => '构建更新时间';

  @override
  String get gameLocalBranch => '分支';

  @override
  String get gameLocalUpdated => '分支更新时间';

  @override
  String get gameLocalInstalledManifest => '本地清单';

  @override
  String get gameLocalLatestManifest => '分支清单';

  @override
  String get gameLocalVersionMatches => '一致';

  @override
  String get gameLocalVersionDiffers => '有差异';

  @override
  String get gameLocalUpdateUnavailable => '此分支暂无公开构建';

  @override
  String gameLocalSharedDepot(int id) {
    return '共享自 AppID $id';
  }

  @override
  String gameLocalDlcDepot(int id) {
    return 'DLC $id';
  }

  @override
  String gameDepotId(int id) {
    return '仓库 $id';
  }

  @override
  String get gameLocalNoDepots => '暂无仓库信息';

  @override
  String get gameLocalMetadataError => '未能获取最新的 SteamCMD 数据';

  @override
  String get gameLocalDataUnavailable => '暂无游戏资料';

  @override
  String get gameLocalManifestError => '无法读取本地安装清单';

  @override
  String get gameLocalCached => '当前显示缓存数据';

  @override
  String get gameLocalLocation => '本地文件';

  @override
  String get gameLocalTargetBuild => '目标构建';

  @override
  String get gameLocalChangeNumber => '变更号';

  @override
  String get gameLocalBranchPassword => '需要密码';

  @override
  String get gameLocalNoBranches => '暂无公开分支';

  @override
  String get gameLocalComparison => '构建对比';

  @override
  String get gameLocalBranchList => '版本分支';

  @override
  String get gameLocalBranchMatch => '已是最新构建';

  @override
  String get gameLocalBranchDifferent => '构建不同';

  @override
  String get gameLocalSizeBreakdown => '已安装内容';

  @override
  String get gameLocalMain => '游戏本体';

  @override
  String get gameLocalOther => '其他';

  @override
  String gameLocalInstalledCount(int count) {
    return '已安装 $count 个仓库';
  }

  @override
  String gameLocalManifestMatch(int matched, int count) {
    return '可对比的 $count 份清单中有 $matched 份一致';
  }

  @override
  String get gameLocalPinnedManifest => 'Lua 固定清单';

  @override
  String get gameLocalPinsError => '未能读取 Lua 固定清单';

  @override
  String get gameLocalDownload => '下载大小';

  @override
  String get gameLocalDepotSize => '解压后大小';

  @override
  String get gameLocalCheckBranch => '查看清单';

  @override
  String get gameLocalOnly => '仅本地';

  @override
  String get gameLocalUnavailable => '未公开';

  @override
  String get gameLocalNoDlc => '暂无 DLC';

  @override
  String gameLocalDlcCount(int count) {
    return '$count 项扩展内容';
  }

  @override
  String get gameLocalShared => '共享仓库';

  @override
  String get gameSteamReviews => '好评率';

  @override
  String get gameSteamDeck => 'Steam Deck';

  @override
  String gameDeckSupport(String rating) {
    String _temp0 = intl.Intl.selectLogic(rating, {
      'verified': '完全兼容',
      'playable': '可玩',
      'unsupported': '不支持',
      'other': '尚未评估',
    });
    return '$_temp0';
  }

  @override
  String get gameIdCopied => 'AppID 已复制';

  @override
  String get storeAddGame => '入库';

  @override
  String get storeMediaPrevious => '上一个媒体';

  @override
  String get storeMediaNext => '下一个媒体';

  @override
  String get storePlayTrailer => '播放预告片';

  @override
  String get storePauseTrailer => '暂停';

  @override
  String get storeVideoFailed => '预告片播放失败';

  @override
  String get storeVideoVolume => '音量';

  @override
  String get storeMuteVideo => '静音';

  @override
  String get storeUnmuteVideo => '取消静音';

  @override
  String get storeVideoProgress => '播放进度';

  @override
  String get storeEdition => '版本与 DLC';

  @override
  String get storeEditionsAndDemos => '版本与试玩';

  @override
  String get storeSpecsAndLanguages => '配置与语言';

  @override
  String get storeContentAndLegal => '分级与声明';

  @override
  String get storeLanguageName => '语言';

  @override
  String get storeDetailsUnavailable => '暂时无法获取此应用的 Steam 商店详情。';

  @override
  String get storePublisher => '发行商';

  @override
  String get storeDemo => '试玩版';

  @override
  String get storePackages => '购买选项';

  @override
  String storePackageId(int id) {
    return '软件包 $id';
  }

  @override
  String storeDiscount(int percent) {
    return '-$percent%';
  }

  @override
  String storeDlcCount(int count) {
    return 'DLC（$count）';
  }

  @override
  String get storeDlcNamesUnavailable => '暂时无法获取 DLC 名称，仍可通过 AppID 查看详情。';

  @override
  String get storeFeatures => '功能';

  @override
  String get storeFullController => '完全支持控制器';

  @override
  String get storePartialController => '部分支持控制器';

  @override
  String get storeSystemRequirements => '系统需求';

  @override
  String get storeMinimum => '最低配置';

  @override
  String get storeRecommended => '推荐配置';

  @override
  String get storeRecommendations => 'Steam 推荐数';

  @override
  String get storeReviews => '媒体评测';

  @override
  String get storeMetacritic => 'Metacritic';

  @override
  String storeAchievementCount(int count) {
    return '成就（$count）';
  }

  @override
  String get storeContentNotes => '内容描述';

  @override
  String get storeRatings => '年龄分级';

  @override
  String storeRequiredAge(int age) {
    return '$age 岁以上';
  }

  @override
  String get storeDrm => '第三方 DRM';

  @override
  String get storeThirdPartyAccount => '第三方账号';

  @override
  String get storeLegalNotice => '法律声明';

  @override
  String get storeWebsite => '官方网站';

  @override
  String get storeSupportWebsite => '支持网站';

  @override
  String get storeSupportEmail => '支持邮箱';

  @override
  String get storeTrailer => '预告片';

  @override
  String get libraryLocalizedNames => '各语言名称';

  @override
  String get libraryInterface => '界面';

  @override
  String get libraryFullAudio => '完整配音';

  @override
  String get librarySubtitles => '字幕';

  @override
  String get libraryLaunchOptions => '启动项';

  @override
  String get libraryCloudSettings => 'Steam 云存档（UFS）';

  @override
  String get libraryCloudQuota => '存储空间上限';

  @override
  String get libraryCloudMaxFiles => '文件数量上限';

  @override
  String get libraryCloudRecursive => '包含子目录';

  @override
  String get libraryCloudFlat => '仅当前目录';

  @override
  String libraryCloudRoot(String root) {
    return '根目录 · $root';
  }

  @override
  String libraryReleaseState(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'released': '已发行',
      'prerelease': '尚未发行',
      'unavailable': '不可用',
      'other': '$state',
    });
    return '$_temp0';
  }

  @override
  String librarySteamLanguage(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'arabic': '阿拉伯语',
      'brazilian': '巴西葡萄牙语',
      'bulgarian': '保加利亚语',
      'czech': '捷克语',
      'danish': '丹麦语',
      'dutch': '荷兰语',
      'english': '英语',
      'finnish': '芬兰语',
      'french': '法语',
      'german': '德语',
      'greek': '希腊语',
      'hungarian': '匈牙利语',
      'indonesian': '印度尼西亚语',
      'italian': '意大利语',
      'japanese': '日语',
      'koreana': '韩语',
      'latam': '拉丁美洲西班牙语',
      'norwegian': '挪威语',
      'polish': '波兰语',
      'portuguese': '葡萄牙语',
      'romanian': '罗马尼亚语',
      'russian': '俄语',
      'schinese': '简体中文',
      'spanish': '西班牙语',
      'swedish': '瑞典语',
      'tchinese': '繁体中文',
      'thai': '泰语',
      'turkish': '土耳其语',
      'ukrainian': '乌克兰语',
      'vietnamese': '越南语',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get retry => '重试';

  @override
  String get developer => '开发商';

  @override
  String get released => '发行日期';

  @override
  String get selectDlcManifestsToRetrieveThisDoesNotPurchaseOrInstallDlc =>
      '选择要获取的 DLC 清单；不会自动购买或安装。';

  @override
  String get loadDlcNames => '加载 DLC 名称';

  @override
  String get clearSelection => '清空选择';

  @override
  String getSelected(String selectedDlcCount) {
    return '获取所选 ($selectedDlcCount)';
  }

  @override
  String get importLuaAndManifests => '导入 Lua 与清单';

  @override
  String get importResults => '导入结果';

  @override
  String completedSkippedFailed(
    String writtenCount,
    String skippedCount,
    String errorsCount,
  ) {
    return '完成 $writtenCount · 跳过 $skippedCount · 失败 $errorsCount';
  }

  @override
  String get completed => '已完成';

  @override
  String get existingFilesLeftUnchanged => '文件已存在，未覆盖';

  @override
  String get errors => '失败详情';

  @override
  String get close => '关闭';

  @override
  String get backUpAndReimportWithOverwrite => '备份并覆盖重新导入';

  @override
  String get fetchGameNamesAndCovers => '获取游戏名称与封面';

  @override
  String get chooseALuaAndManifestFolder => '选择 Lua 与清单目录';

  @override
  String get exportLuaToFolder => '导出 Lua 到目录';

  @override
  String get exportLua => '导出 Lua';

  @override
  String get exportResults => '导出结果';

  @override
  String get enableSelectedLua => '批量启用 Lua';

  @override
  String get disableSelectedLua => '批量禁用 Lua';

  @override
  String get deleteLua => '删除 Lua';

  @override
  String deleteLuaFiles(String targetsCount) {
    return '删除 $targetsCount 个 Lua 文件？';
  }

  @override
  String onlySelectedLuaFilesWillBeDeletedSteamGamesAndSavesAreKept(
    String value1,
  ) {
    return '仅删除选中的 Lua 文件，Steam 游戏与存档不受影响。\n\n$value1';
  }

  @override
  String get gameDetails => '游戏详情';

  @override
  String get editLua => '编辑 Lua';

  @override
  String get disableLua => '禁用 Lua';

  @override
  String get enableLua => '启用 Lua';

  @override
  String get openLuaFolder => '打开 Lua 目录';

  @override
  String get pinLatestPublicVersion => '固定最新公开版本';

  @override
  String get pinInstalledVersion => '固定当前已安装版本';

  @override
  String get unpinVersion => '解除版本固定';

  @override
  String get dlcManagementAndAnalysis => 'DLC 管理与分析';

  @override
  String get manageGameSaves => '管理游戏存档';

  @override
  String get editAchievements => '编辑游戏成就';

  @override
  String get manageGamePatches => '管理游戏补丁';

  @override
  String get copyAppid => '复制 AppID';

  @override
  String get updateManifestPins => '更新版本固定';

  @override
  String get launchGame => '启动游戏';

  @override
  String manage2(String value1) {
    return '管理 $value1';
  }

  @override
  String min(String playtimeMinutes) {
    return '$playtimeMinutes 分钟';
  }

  @override
  String get luaEnabled => 'Lua 已启用';

  @override
  String get luaDisabled2 => 'Lua 已禁用';

  @override
  String get game => '游戏';

  @override
  String get status => '状态';

  @override
  String get luaFile => 'Lua 文件';

  @override
  String selected(String selectedCount, String gamesCount) {
    return '已选择 $selectedCount / $gamesCount';
  }

  @override
  String get selectAllFiltered => '全选筛选结果';

  @override
  String get clearSelection2 => '清除选择';

  @override
  String get enableSelected => '批量启用';

  @override
  String get disableSelected => '批量禁用';

  @override
  String get export => '导出';

  @override
  String get library => '库';

  @override
  String get manageLuaConfigurationsAndInstalledGames => '管理 Lua 配置，也管理已安装的游戏。';

  @override
  String get import => '导入';

  @override
  String get importFilesOrArchives => '导入文件或压缩包';

  @override
  String get importFolder => '导入目录';

  @override
  String get luaLibrary => 'Lua 库';

  @override
  String get gameLibraries => '游戏库';

  @override
  String get lua => 'Lua';

  @override
  String get manifests => '清单';

  @override
  String get steamGames => 'Steam 游戏库';

  @override
  String get searchGameNamesOrAppid => '搜索游戏名称或 AppID';

  @override
  String get gameNameOrAppId => '游戏名或 AppID';

  @override
  String get directContentEntry => '直接获取内容';

  @override
  String get appIdOrStoreLink => 'AppID 或 Steam 商店链接';

  @override
  String get invalidDirectAppId =>
      '请输入纯数字 AppID，或 store.steampowered.com/app 链接。';

  @override
  String appIdFallback(String appId) {
    return 'AppID $appId';
  }

  @override
  String get rescan => '重新扫描';

  @override
  String get view => '视图';

  @override
  String get style => '风格';

  @override
  String get gridView => '卡片视图';

  @override
  String get coverView => '封面视图';

  @override
  String get listView => '列表视图';

  @override
  String get tableView => '表格视图';

  @override
  String get libraryItemSize => '尺寸';

  @override
  String get small => '小';

  @override
  String get medium => '中';

  @override
  String get large => '大';

  @override
  String get sort => '排序';

  @override
  String get filter => '筛选';

  @override
  String get nameAscending => '名称升序';

  @override
  String get nameDescending => '名称降序';

  @override
  String get recentlyPlayed => '最近游玩';

  @override
  String get libraryActions => '库操作';

  @override
  String get refreshGameInformation => '刷新游戏信息';

  @override
  String get disableSteamOfflineMode => '关闭 Steam 离线模式';

  @override
  String get enableSteamOfflineMode => '开启 Steam 离线模式';

  @override
  String get all => '全部';

  @override
  String get enabled => '已启用';

  @override
  String get disabled => '已禁用';

  @override
  String get favorites => '收藏';

  @override
  String get done => '完成';

  @override
  String get select => '批量管理';

  @override
  String informationCouldNotBeLoadedForGamesLocalRecordsAreKept(
    String metadataErrorsCount,
  ) {
    return '$metadataErrorsCount 款游戏的信息获取失败，已保留本地记录。';
  }

  @override
  String get libraryDetails => '库提示';

  @override
  String get details => '详情';

  @override
  String get descriptionLabel => '描述';

  @override
  String get connectYourSteamLibrary => '连接你的 Steam 游戏库';

  @override
  String
  get chooseYourSteamInstallationToReadLuaConfigurationsAndInstalledGames =>
      '选择 Steam 安装目录，读取 Lua 配置和已安装游戏。';

  @override
  String get chooseSteamFolder => '选择 Steam 目录';

  @override
  String get noMatchingLuaConfigurations => '没有符合条件的 Lua';

  @override
  String get noMatchingInstalledGames => '没有符合条件的已安装游戏';

  @override
  String get noSearchResults => '没有匹配结果';

  @override
  String get dropLuaFilesManifestsOrArchivesHereOrChangeTheFilter =>
      '将 Lua、清单或压缩包拖到这里导入，也可以更换筛选条件。';

  @override
  String
  get installedGamesAreReadFromSteamAppmanifestFilesLuaConfigurationsAreInTheFirstTab =>
      '读取 Steam appmanifest 安装记录；Lua 配置位于第一个标签页。';

  @override
  String get importLua => '导入 Lua';

  @override
  String get chooseASteamFolderFirst => '先选择 Steam 目录';

  @override
  String get dropToImportLuaManifestsOrArchives => '松开以导入 Lua、清单、压缩包或授权文件';

  @override
  String get owned => '账号拥有';

  @override
  String get tasks => '任务';

  @override
  String get clearCompleted => '清除已结束任务';

  @override
  String get allClear => '没有正在处理的任务';

  @override
  String get downloadsImportsAndBackupsWillAppearHere => '下载、导入和备份的进度会显示在这里。';

  @override
  String get cancelling => '正在取消…';

  @override
  String get showLogs => '查看日志';

  @override
  String get start => '启动';

  @override
  String get stop2 => '关闭';

  @override
  String linkedTrainer(String Stop, String appId) {
    return '$Stop关联修改器 · $appId';
  }

  @override
  String get discardPendingChanges => '放弃待保存的修改？';

  @override
  String
  get reloadingOrSwitchingGamesDiscardsUnsavedAchievementAndStatisticChanges =>
      '重新读取或切换游戏会清除尚未保存的成就和统计修改。';

  @override
  String get keepEditing => '继续编辑';

  @override
  String get discardAndContinue => '放弃并继续';

  @override
  String chooseAGameToManageAchievementsAndStatisticsGames(
    String allGamesCount,
  ) {
    return '选择游戏，管理成就与统计。共 $allGamesCount 款游戏';
  }

  @override
  String get searchGamesOrAppid => '搜索游戏或 AppID';

  @override
  String get appidAscending => 'AppID 升序';

  @override
  String get appidDescending => 'AppID 降序';

  @override
  String continueEditing(String value1) {
    return '继续编辑 $value1';
  }

  @override
  String get pendingChanges => '项待保存';

  @override
  String get yourLibraryHasNoGamesYet => '游戏库中还没有游戏';

  @override
  String get noMatchingGames => '没有匹配的游戏';

  @override
  String saveChanges(String count) {
    return '保存 $count 项修改';
  }

  @override
  String get unlock => '解锁';

  @override
  String get lock => '锁定';

  @override
  String get saveToSteam => '提交到 Steam';

  @override
  String get savedAndConfirmedByReadingBackFromSteam =>
      '修改已保存，并从 Steam 重新读取确认。';

  @override
  String get integerValue => '整数值';

  @override
  String get value => '数值';

  @override
  String get enterAValidValueInRange => '请输入范围内的有效数值';

  @override
  String get stageChange => '加入待保存';

  @override
  String get chooseAGame => '选择游戏';

  @override
  String get reload => '重新读取';

  @override
  String get unlocked => '已解锁';

  @override
  String get couldNotLoadAchievements => '未能读取成就';

  @override
  String get startSteamSignInThenSelectReload => '请启动 Steam 并登录，再点击“重新读取”。';

  @override
  String get statistics => '统计';

  @override
  String get searchAchievements => '搜索成就';

  @override
  String get unlocked2 => '已解锁';

  @override
  String get locked => '未解锁';

  @override
  String get pending => '待保存';

  @override
  String get unlockAll => '全部解锁';

  @override
  String get lockAll => '全部锁定';

  @override
  String get invert => '反选';

  @override
  String get noMatchingAchievements => '没有匹配的成就';

  @override
  String get thisAchievementIsManagedByTheGameServer => '此成就由游戏服务器管理';

  @override
  String get hiddenAchievement => '隐藏成就';

  @override
  String get searchStatisticNameOrId => '搜索统计名称或 ID';

  @override
  String get noReadableLocalStatisticsForThisGame => '该游戏没有可读取的本地统计';

  @override
  String get noMatchingStatistics => '没有匹配的统计';

  @override
  String get editStatistic => '修改统计';

  @override
  String changesPending(String value1) {
    return '$value1 项修改待保存';
  }

  @override
  String get changesAreSubmittedToSteamWhenSaved => '修改会在保存后提交到 Steam';

  @override
  String get discard => '放弃修改';

  @override
  String get saveChanges2 => '保存修改';

  @override
  String get loadCloudSaves => '读取云存档';

  @override
  String get completed2 => '操作完成';

  @override
  String get localFolder => '本地目录';

  @override
  String get configureLocalRedirectionAndRemoteStorageSeparately =>
      '本地重定向与远端备份分别配置，随时查看实际状态。';

  @override
  String get refresh => '刷新';

  @override
  String get refreshCloudSaves => '刷新云存档';

  @override
  String get localSaveRedirection => '存档重定向';

  @override
  String get enabledRestartSteamAfterChanges => '配置已启用；修改后需重启 Steam';

  @override
  String get disabledEnablingDownloadsAndVerifiesTheCloudredirectDll =>
      '已关闭；启用时下载并校验 CloudRedirect DLL';

  @override
  String get enableSaveRedirection => '启用存档重定向';

  @override
  String
  get downloadCloudredirectAndUpdateSteamFilesAndKernelConfigurationRestartSteamAfterwards =>
      '将下载 CloudRedirect 原生库并写入 Steam 目录和内核配置。完成后请重启 Steam。';

  @override
  String get configureRedirection => '设置存档重定向';

  @override
  String get localSaveFolder => '文件夹提供方目录';

  @override
  String get remoteStorage => '远端存储';

  @override
  String get configured => '已配置';

  @override
  String get remoteSyncIsNotConfigured => '未配置远端存储';

  @override
  String get configure => '配置';

  @override
  String get testCloudConnection => '测试云端连接';

  @override
  String get testConnection => '测试连接';

  @override
  String get connectCloudAccount => '连接云端账户';

  @override
  String get authorize => '登录授权';

  @override
  String get disconnectAccount => '断开远端账户';

  @override
  String get removeLocalCredentialsRemoteSavesRemain => '删除本机登录凭据，不删除远端存档。';

  @override
  String get disconnectAccount2 => '断开账户';

  @override
  String get disconnect => '断开连接';

  @override
  String get gameSaves => '游戏存档';

  @override
  String get backups => '备份记录';

  @override
  String get dataManagement => '数据管理';

  @override
  String get storageUsage => '存储占用';

  @override
  String get storageLocations => '存储位置';

  @override
  String get storageLocationsDescription =>
      '点击对应项目打开目录；Lua 目录仍由 Steam 与游戏文件设置管理。';

  @override
  String get storageBasePath => '基本路径';

  @override
  String get storageBasePathDescription =>
      '应用数据、缓存、下载、备份和日志统一保存在基本路径下。更改路径会创建数据迁移任务。';

  @override
  String get storageMigrationCleanupFailed => '基本路径已更新，但迁移收尾未完成。请查看任务日志。';

  @override
  String storageMigrationProgress(String file, String current, String total) {
    return '$file · $current/$total';
  }

  @override
  String get appCache => '缓存';

  @override
  String get logs => '日志';

  @override
  String get appData => '应用数据';

  @override
  String get lanTransferCache => '传输暂存';

  @override
  String get cleanup => '清理';

  @override
  String get clearCache => '清理缓存';

  @override
  String get clearCacheDescription => '移除封面、元数据缓存、密钥缓存和局域网传输分块。';

  @override
  String get clearCacheConfirmation => '清理所有缓存文件？备份、下载、设置和存档不会被删除。';

  @override
  String get clearingCache => '正在清理缓存文件';

  @override
  String get cacheCleared => '缓存已清理';

  @override
  String get scanningStorage => '正在计算存储占用';

  @override
  String get changeStorageFolder => '更改目录';

  @override
  String get chooseStorageFolder => '选择存储目录';

  @override
  String get storageChangeBlockedByTasks => '请等待正在运行的任务结束后再操作。';

  @override
  String get chooseSeparateStorageFolder => '请选择不与任何存储目录重叠的文件夹。';

  @override
  String get chooseEmptyStorageFolder => '请选择空的目标文件夹。';

  @override
  String moveStorageData(String name) {
    return '迁移$name';
  }

  @override
  String get moveStorageDataDescription => '现有文件会先复制到新目录，成功后再从旧目录删除。';

  @override
  String get preparingStorageFolder => '正在准备存储目录';

  @override
  String get storageFolderUpdated => '存储目录已更新';

  @override
  String get restoreDefault => '恢复默认目录';

  @override
  String get noRedirectedSavesFound => '尚未发现重定向存档';

  @override
  String
  get chooseAFolderOrConnectRemoteStoragePlayAGameWithRedirectionEnabledToCreateSaves =>
      '先配置目录或连接远端。启用重定向后，运行游戏产生的存档会显示在这里。';

  @override
  String get remote => '远端';

  @override
  String get local => '本地';

  @override
  String get files => '个文件';

  @override
  String get openFolder => '打开目录';

  @override
  String get backUpThisGame => '备份所选存档位置';

  @override
  String get downloadToFolder => '导出原始仓库';

  @override
  String get uploadToRemote => '复制文件夹仓库到远端';

  @override
  String get previewDeletion => '删除预览';

  @override
  String get confirm => '确认';

  @override
  String get chooseSaveFolder => '选择新的存档目录';

  @override
  String get changeSaveFolder => '更换存档目录';

  @override
  String
  get closeSteamAndAllGamesThenChooseAnEmptyFolderCurrentSavesWillBeCopiedToTheNewFolderAnd =>
      '请先退出 Steam 和所有游戏，并选择空目录。当前目录中的存档将复制到新目录，原文件保留；不会覆盖目标目录中的已有文件。完成后请重启 Steam。';

  @override
  String get setSaveFolder => '设置存档目录';

  @override
  String get backUpSaves => '备份存档';

  @override
  String get downloadSaves => '导出存档仓库';

  @override
  String get uploadSaves => '复制存档仓库';

  @override
  String get remoteFilesWithTheSameNamesWillBeReplacedCloseTheGameFirst =>
      '同名远端文件会被覆盖，请确认游戏已退出。';

  @override
  String get prepareDeletionPreview => '读取删除预览';

  @override
  String get deleteThisGameSSaves => '删除所选账号与位置的存档';

  @override
  String get aCompleteBackupIsCreatedBeforeDeleting => '将先备份以下所选位置，再删除：';

  @override
  String get backupLocation => '备份位置';

  @override
  String get saveBackups => '备份记录';

  @override
  String get noBackupsYet => '尚无备份';

  @override
  String get restoreBackup => '恢复备份';

  @override
  String
  get restoreToTheCurrentConfiguredLocationsExistingLocalSavesArePreservedInAPreRestoreBack =>
      '恢复到当前配置的位置。本地现有文件会先保留到恢复前备份，远端同名文件会被覆盖。请先退出游戏。';

  @override
  String get restoreSaves => '恢复存档';

  @override
  String get restore => '恢复';

  @override
  String get configureStorage => '配置存储';

  @override
  String get provider => '存储类型';

  @override
  String get saveThenChooseAuthorizeToSignInUsingYourBrowser =>
      '保存后点击“登录授权”，在系统浏览器完成登录。';

  @override
  String get authentication => '认证方式';

  @override
  String
  get usesTheWindowsCredentialsEnteredBelowDomainUsernameOrUsernameDomain =>
      '使用下方填写的 Windows 账号和密码，可填写 域\\用户名 或 用户名@域。';

  @override
  String get allowHttpCredentialsAndSavesAreSentWithoutEncryption =>
      '允许 HTTP（凭据和存档不加密传输）';

  @override
  String get skipTlsCertificateValidationUnsafeTrustedSelfHostedServersOnly =>
      '跳过 TLS 证书验证（不安全，仅用于受信任的自建服务）';

  @override
  String get signRequestPayload => '签名请求正文';

  @override
  String get save => '保存';

  @override
  String get saveCloudConfiguration => '保存云端配置';

  @override
  String get operationCompleted => '操作完成';

  @override
  String get operationCancelled => '操作已取消';

  @override
  String get continueLabel => '继续';

  @override
  String get importKernelPackage => '导入内核包';

  @override
  String get switchKernel => '切换内核';

  @override
  String currentKernelFilesWillBeBackedUpBeforeInstallingCloseSteamFirst(
    String displayName,
  ) {
    return '安装 $displayName 前会先补齐当前 Steam 签名，备份并替换旧内核入口，同时备份并清理已知的不兼容注入文件。请先退出 Steam。';
  }

  @override
  String kernelSignaturesUnavailable(String build, String files, String error) {
    return '无法为 Steam 构建 $build 准备内核签名。缺少：$files。$error。本次未安装内核。';
  }

  @override
  String get kernelSignatureFallbackUnavailable => '本地生成也没有写出全部所需签名';

  @override
  String get noInstalledKernelFilesFound => '未发现已安装的内核文件。';

  @override
  String get uninstallKernel => '卸载内核';

  @override
  String get onlyTheseFilesWillBeRemovedAfterSavingABackupCloseSteamFirst =>
      '仅移除以下文件，移除前会保存备份。请先退出 Steam。';

  @override
  String get noOtherKernelFilesFound => '未发现其他内核残留。';

  @override
  String get cleanOtherKernels => '清理其他内核';

  @override
  String
  get selectFilesToRemoveTheyWillBeBackedUpLuaFoldersAndSteamCfgArePreserved =>
      '选择要移除的文件。会先备份，不会删除 Lua 目录或 steam.cfg。';

  @override
  String get backUpAndRemove => '备份并移除';

  @override
  String get kernelManagement => '内核管理';

  @override
  String get coreAndPlugins => '内核与核心插件';

  @override
  String get installationMode => '安装方式';

  @override
  String get installationLocation => '安装位置';

  @override
  String get kernelInstallationDirectory => '内核安装目录';

  @override
  String get steamDirectoryInstallation => 'Steam 目录安装';

  @override
  String get steamDirectoryInstallationDescription =>
      '把内核、配置和插件写入 Steam 安装目录，并保持当前的启动方式。';

  @override
  String get flSteamLuaDirectoryInstallation => 'FlSteamLua 专用目录安装';

  @override
  String get flSteamLuaDirectoryInstallationDescription =>
      '把内核、配置和插件移出 Steam，统一安装到 FlSteamLua 本地应用数据目录下的 ost 子目录。';

  @override
  String get dedicatedLaunch => '专用启动';

  @override
  String get dedicatedLaunchRequired =>
      '专用目录模式必须从 FlSteamLua 或专用快捷方式启动 Steam；直接运行 steam.exe 不会加载内核与插件。';

  @override
  String get createKernelLaunchShortcut => '创建 Steam 启动快捷方式';

  @override
  String get createKernelLaunchShortcutDescription =>
      '在桌面创建快捷方式；以后可通过它直接按专用目录模式启动 Steam。';

  @override
  String kernelLaunchShortcutCreated(String path) {
    return '已创建启动快捷方式：$path';
  }

  @override
  String get kernelInstallationChanged => '安装方式已切换';

  @override
  String get flSteamLuaDedicatedLaunch => 'FlSteamLua 专用启动';

  @override
  String get flSteamLuaDedicatedLaunchDescription =>
      'FlSteamLua 会以挂起状态启动 Steam，并从专用目录注入 OpenSteamTool，不使用 dwmapi.dll 或 version.dll 作为加载入口。';

  @override
  String get downloadsAndNetwork => '下载与网络';

  @override
  String get cloudRedirectPlugin => 'CloudRedirect 云存档插件';

  @override
  String get cloudRedirectUpdateAvailable => 'CloudRedirect 有新版本';

  @override
  String cloudRedirectVersion(String version) {
    return '最新版本：$version';
  }

  @override
  String get pluginManagement => '插件管理';

  @override
  String get cloudPluginOverview => '插件概览';

  @override
  String get installOrUpdatePlugin => '安装或更新插件';

  @override
  String get cloudRedirectPluginDescription =>
      '由 OpenSteamTool 在 Steam 进程内加载，为入库游戏重定向云存档。';

  @override
  String get openSteamtoolCore => 'OpenSteamTool 内核';

  @override
  String get actions => '操作';

  @override
  String get path => '路径';

  @override
  String get removeCloudRedirectPlugin => '卸载 CloudRedirect 插件';

  @override
  String get removeCloudRedirectPluginDescription =>
      '停用内核集成，备份并从 Steam 目录移除 CloudRedirect DLL。';

  @override
  String
  get officialAndLocalKernelPackagesAreCachedForOfflineSwitchingCloseSteamBeforeChangingIts =>
      '仓库版本和自备内核统一保存在本地仓库，可离线切换。修改 Steam 文件前请先退出 Steam。';

  @override
  String get currentKernel => '当前内核';

  @override
  String get unknownVersion => '版本未知';

  @override
  String get noKernelInstalled => '尚未安装内核';

  @override
  String get disabled2 => '已停用';

  @override
  String get selectYourSteamFolderInSettingsFirst => '请先在设置中选择 Steam 目录。';

  @override
  String get bothInjectionEntriesAreActiveSelectOneEntry =>
      '检测到两个入口同时激活，请重新选择一个入口。';

  @override
  String get enableKernel => '启用内核';

  @override
  String get disableKernel => '停用内核';

  @override
  String get kernelFilesWillBeRenamedAfterSavingABackupCloseSteamFirst =>
      '将调整内核文件名。请先退出 Steam，现状会自动备份。';

  @override
  String get disable => '停用';

  @override
  String get enable => '启用';

  @override
  String get entryDwmapi => '入口：dwmapi';

  @override
  String get entryVersion => '入口：version';

  @override
  String get changeInjectionEntry => '更换注入入口';

  @override
  String get onlyTheSelectedEntryWillRemainActiveCloseSteamFirst =>
      '将启用所选主入口并停用其他主入口，备用入口保持当前状态。请先退出 Steam。';

  @override
  String get fetchSteamSignatures => '下载适配数据';

  @override
  String get uninstall => '卸载';

  @override
  String get availablePackages => '可用内核包';

  @override
  String get importZip => '导入 ZIP';

  @override
  String get refreshKernelReleases => '刷新内核版本';

  @override
  String get refreshToLoadOfficialReleasesOrImportALocalKernelZip =>
      '点击刷新获取当前仓库版本，或导入自备 ZIP 内核包。';

  @override
  String get active => '当前';

  @override
  String get local2 => '本地包';

  @override
  String get official => '官方包';

  @override
  String get cached => '已缓存';

  @override
  String get notDownloaded => '未下载';

  @override
  String get downloadOnly => '仅下载';

  @override
  String get downloadKernel => '下载内核';

  @override
  String get switchLabel => '切换';

  @override
  String get deleteCache => '删除缓存';

  @override
  String deleteTheCachedPackageBackupsArePreserved(String displayName) {
    return '删除 $displayName 的本地缓存？切换备份会保留。';
  }

  @override
  String get switchAndRecoveryBackups => '切换与恢复备份';

  @override
  String get kernelOperationBackups => '内核操作备份';

  @override
  String get operationBackupRecovery => '操作备份恢复';

  @override
  String get recoverLuaAndImports => 'Lua 编辑与导入文件';

  @override
  String get recoverKernelCleanupAndMigration => '内核清理与安装目录迁移';

  @override
  String get recoverCloudPluginAndMigration => '云插件与存档迁移';

  @override
  String get kernelBackupRetention => '备份保留数量';

  @override
  String kernelBackupKeepCount(int count) {
    return '保留最近 $count 份';
  }

  @override
  String get kernelBackupRetentionDescription =>
      '操作成功后清理超额备份。失败或中断操作的备份额外保留，需手动删除。';

  @override
  String get kernelBackupRetentionSaved => '保留数量已保存，下次内核操作成功后清理超额备份。';

  @override
  String get kernelBackupPrune => '清理超额备份';

  @override
  String kernelBackupPruneConfirmation(int count) {
    return '保留最近 $count 份普通备份，并删除更早的备份？受保护的恢复备份会继续保留。';
  }

  @override
  String kernelBackupPruned(int count) {
    return '已清理 $count 份超额备份。';
  }

  @override
  String get kernelBackupDeleteConfirmation => '永久删除这份备份？删除后将无法使用它恢复。';

  @override
  String get kernelBackupProtected => '受保护的恢复备份';

  @override
  String kernelBackupCleanupFailed(String error) {
    return '内核操作已完成，但旧备份清理失败：$error';
  }

  @override
  String get aRecoverableSnapshotIsSavedBeforeSwitchingOrUninstalling =>
      '切换或卸载前会自动保存可恢复的快照。';

  @override
  String get restoreKernelBackup => '恢复内核备份';

  @override
  String
  get restoreTheseFilesAndRemoveKernelFilesAbsentFromThisSnapshotCloseSteamFirst =>
      '将恢复这些文件，并移除快照中不存在的内核文件。请先退出 Steam。';

  @override
  String get repository => '本地仓库';

  @override
  String get luaSavedTheOriginalWasBackedUp => 'Lua 已保存，原文件已备份。';

  @override
  String get discardUnsavedChanges => '放弃未保存的修改？';

  @override
  String get theseChangesHaveNotBeenSavedToTheLuaFile => 'Lua 文件尚未写入这些修改。';

  @override
  String get enabled2 => '启用';

  @override
  String get commented => '注释';

  @override
  String manifestPinsSaveToApply(String changed, String commented) {
    return '已$commented $changed 行版本固定，保存后生效。';
  }

  @override
  String get enablePins => '启用版本固定';

  @override
  String get disablePins => '解除版本固定';

  @override
  String ctrlSToSaveOriginalBackedUpBeforeSavingLines(String value1) {
    return 'Ctrl+S 保存 · 保存前自动备份 · $value1 行';
  }

  @override
  String get directGithub => 'GitHub 直连';

  @override
  String get testCoverSources => '测试刮削来源';

  @override
  String get testGithubDownloadSources => '测试 GitHub 下载来源';

  @override
  String get testCancelled => '测试已取消';

  @override
  String get networkAndDownloadSources => '网络与下载来源';

  @override
  String get proxySettings => '代理设置';

  @override
  String get dartHttpProxy => 'Dart HTTP 代理';

  @override
  String get followWindowsProxy => '跟随 Windows 系统代理';

  @override
  String get manualProxy => '手动代理';

  @override
  String get directConnection => '不使用代理（直连）';

  @override
  String get proxyUrl => '代理地址';

  @override
  String get proxyUrlHint => '支持 http:// 或 https://，例如 http://127.0.0.1:7890。';

  @override
  String get proxySettingsDescription =>
      '仅作用于本应用内由 Dart HttpClient 发起的网络请求；浏览器、Steam 及其他进程使用各自的代理设置。系统模式读取当前 Windows 代理配置，手动模式指定一个 HTTP 代理，直连模式绕过代理。';

  @override
  String
  get chooseCoverAndPublicDownloadSourcesForYourConnectionTestsShowCurrentResultsWithoutCha =>
      '按当前网络选择封面和公开下载来源。测速只显示本次结果，不会自动更改偏好。';

  @override
  String get scrapeSource => '刮削来源';

  @override
  String get preferredSource => '首选来源';

  @override
  String get scrapeSourceDescription =>
      '用于库名称与图片。仅图片来源使用 Steam 获取名称；自动模式按实际来源处理。';

  @override
  String get scrapeNamesAndImages => '名称、图片';

  @override
  String get scrapeImagesOnly => '仅图片';

  @override
  String scrapeSourceCapabilities(String source, String capabilities) {
    return '$source · $capabilities';
  }

  @override
  String scrapeNameUnavailable(String source) {
    return '$source 未返回游戏名称';
  }

  @override
  String get githubDownloads => 'GitHub 下载';

  @override
  String get preferredPublicDownloadSource => '首选公开下载来源';

  @override
  String get customGithubMirror => '自定义 GitHub 镜像';

  @override
  String get githubMirrorHint => 'https://mirror.example.com';

  @override
  String get directDefault => '直连（默认）';

  @override
  String
  get mirrorsApplyOnlyToAnonymousPublicGithubFileDownloadsSignInApiTokenAndCredentialBearin =>
      '镜像仅用于匿名的 GitHub 公开文件下载，登录、API、令牌和带凭证的请求不会经过镜像（仍遵循上面的 Dart 代理设置）。选择镜像意味着由该服务处理这些公开下载请求。';

  @override
  String get testPublicDownloadSources => '测试公开下载来源';

  @override
  String
  get testingSourcesViewOrCancelTheOperationInGlobalTasksNavigationKeepsItRunning =>
      '测试正在进行，可在全局任务中查看或取消。切换页面不会中断测试。';

  @override
  String get failed => '失败';

  @override
  String get gameManagement2 => '游戏管理工具';

  @override
  String get patchSettings => '补丁工具';

  @override
  String get patchSettingsDescription => '校验游戏文件、管理 Goldberg 并下载网络补丁。';

  @override
  String get patchTools => '补丁工具';

  @override
  String get patchToolsDescription => '校验游戏文件、下载网络补丁，并在绑定游戏的补丁清单中安装或卸载。';

  @override
  String get gamePatchDownload => '游戏补丁下载';

  @override
  String get gamePatchDownloadDescription => '下载网络补丁归档，随后在补丁管理页中安装或卸载。';

  @override
  String get goldbergEmulator => 'Goldberg 模拟器';

  @override
  String get goldbergSettings => 'Goldberg 设置';

  @override
  String get goldbergDescription => '为此游戏下载、部署并配置 Goldberg 模拟器。';

  @override
  String get goldbergSettingsFooter => '仅提供标准化的 Goldberg 部署；其他补丁包保持手动处理。';

  @override
  String get authorizationTicketDescription => '导入并校验 TXT 或 CW 票据文件';

  @override
  String get matchingLua => '对应 Lua';

  @override
  String get matchingLuaFound => '已找到此游戏对应的 Lua 文件。';

  @override
  String get matchingLuaMissing => '未找到对应 Lua 文件，仍可继续应用票据。';

  @override
  String get networkSource => '网络来源';

  @override
  String get selectedPatch => '已选择';

  @override
  String get loadPatches => '加载补丁表';

  @override
  String patchSourceLoaded(String count) {
    return '已加载 $count 个补丁选项。';
  }

  @override
  String get choosePatchType => '请先选择补丁类型。';

  @override
  String get patchType => '补丁类型';

  @override
  String get noPatchesAvailable => '暂无可用补丁';

  @override
  String get noPatchesAvailableDescription => '当前网络补丁表中没有此游戏的记录。';

  @override
  String downloadingPatch(String label) {
    return '正在下载 $label';
  }

  @override
  String get downloadPatch => '下载补丁';

  @override
  String patchDownloadComplete(String files, String size, String path) {
    return '已下载 $files 个文件（$size）到 $path。';
  }

  @override
  String patchDownloadFailed(String error) {
    return '补丁下载失败：$error';
  }

  @override
  String get patchExtracted => '补丁已解压';

  @override
  String virtualMachinePatch(String buildId) {
    return '虚拟机（BuildID: $buildId）';
  }

  @override
  String get v38Patch => 'V38 补丁';

  @override
  String get onlinePatch => '联机补丁（fix）';

  @override
  String get offlinePatch => '本地文件补丁';

  @override
  String get vbsPatch => 'VBS 补丁';

  @override
  String get vnsScript => 'VNS 脚本';

  @override
  String get configurationScripts => '配置脚本';

  @override
  String configurationScriptLabel(String label) {
    return '$label · 配置脚本';
  }

  @override
  String get vbsConfigurationScript => 'VBS';

  @override
  String get vnsConfigurationScript => 'VNS';

  @override
  String get virtualMachinePrerequisite => '使用虚拟机补丁前需要运行的前置配置。';

  @override
  String get configurationScriptDescription => '游戏启动前的配置脚本，不作为普通补丁安装。';

  @override
  String patchManifestVersion(String count) {
    return '补丁接口提供 $count 组清单版本';
  }

  @override
  String get lockPatchVersion => '锁定补丁版本';

  @override
  String patchManifestLockConfirmation(String gameName, String changes) {
    return '确认将“$gameName”的补丁清单版本锁定到 Lua 配置吗？这会修改该游戏的 Lua 文件。\n\n$changes';
  }

  @override
  String patchManifestLockChange(
    String depotId,
    String currentVersion,
    String targetVersion,
  ) {
    return 'Depot $depotId：当前锁定 $currentVersion → 即将锁定 $targetVersion';
  }

  @override
  String get manifestVersionNotLocked => '未锁定';

  @override
  String get patchManifestLockUnavailable => '需要对应 Lua 文件才能锁定清单版本。';

  @override
  String get lockVersion => '锁定版本';

  @override
  String get lockingPatchVersion => '正在写入补丁接口提供的清单版本';

  @override
  String get patchVersionLocked => '已将补丁清单版本写入 Lua 文件。';

  @override
  String get downloadedPatches => '已下载补丁';

  @override
  String get downloadedPatchesDescription => '为已绑定游戏安装或卸载下载的补丁归档。';

  @override
  String get install => '安装';

  @override
  String get installPatch => '安装补丁';

  @override
  String get patchInstallComplete => '补丁已安装，被替换的原版文件已备份。';

  @override
  String get patchPackage => '补丁包';

  @override
  String patchFileCount(String count) {
    return '$count 个文件';
  }

  @override
  String get installedPatchState => '已安装';

  @override
  String get patchConflictTitle => '可能存在冲突';

  @override
  String patchConflictWarning(String count) {
    return '有 $count 个文件已被当前补丁清单中的补丁修改，安装此归档可能覆盖现有修改。';
  }

  @override
  String get patchWillReplaceFiles => '将备份并替换的文件';

  @override
  String get noFilesWillBeReplaced => '不会替换现有游戏文件。';

  @override
  String get patchWillAddFiles => '将新增的文件';

  @override
  String get noFilesWillBeAdded => '此补丁不会新增文件。';

  @override
  String andMoreFiles(String count) {
    return '另有 $count 个文件';
  }

  @override
  String get uninstallPatch => '卸载补丁';

  @override
  String get uninstallPatchConfirmation => '恢复补丁清单记录的原始文件，并删除此补丁新增的文件？';

  @override
  String get patchUninstallComplete => '补丁已卸载，记录的原版文件已恢复。';

  @override
  String get patchArchiveUnavailable => '已下载的补丁归档已不存在。';

  @override
  String get gameVersionUnavailable =>
      '无法从 appmanifest 读取 Steam Build ID，未记录游戏版本时不会安全修改补丁文件。';

  @override
  String gameBuildVersion(String version) {
    return 'Steam 构建 $version';
  }

  @override
  String get gameVersionMismatchShort => '备份已不适用于当前游戏版本';

  @override
  String get patchVersionChangedBeforeInstall =>
      '安装已有补丁后游戏版本已经变化。请先卸载旧补丁并在 Steam 中校验游戏文件，再安装其他补丁。';

  @override
  String get patchBackupInvalidatedTitle => '游戏版本已变化';

  @override
  String patchBackupInvalidatedMessage(String installed, String current) {
    return '补丁安装时的构建为 $installed，当前构建为 $current。旧版本原版备份已失效，因此 FlSteamLua 只删除了此补丁新增的文件，现有游戏文件保持不变。请前往 Steam 校验游戏文件以恢复当前版本的原版文件。';
  }

  @override
  String get bindGame => '绑定游戏';

  @override
  String boundGame(String game, String appId) {
    return '$game · AppID $appId';
  }

  @override
  String get bindGameToManagePatches => '绑定游戏后管理补丁';

  @override
  String get bindGameToManagePatchesDescription =>
      '补丁安装、冲突检查、原版备份和卸载记录都归属于一个已安装游戏。';

  @override
  String get gameDirectoryRequiredForPatchManager => '需要游戏目录';

  @override
  String get gameDirectoryRequiredForPatchManagerDescription =>
      '此游戏没有本地安装目录，无法安装或卸载补丁文件。';

  @override
  String get installedPatches => '已安装补丁';

  @override
  String get noInstalledPatches => '当前补丁管理器没有已安装的补丁。';

  @override
  String installedAtLabel(String date) {
    return '$date 安装';
  }

  @override
  String get patchArchives => '已下载归档';

  @override
  String get noDownloadedPatches => '暂无已下载补丁';

  @override
  String get noDownloadedPatchesDescription => '拖入补丁包，或点击导入文件包。';

  @override
  String get gameDirectoryUnavailable => '游戏目录不可用。';

  @override
  String get emulatorNotDownloaded => '尚未缓存 Goldberg 发行版。';

  @override
  String currentEmulatorVersion(String version) {
    return '当前缓存版本：$version';
  }

  @override
  String get goldbergDeployDescription =>
      '用缓存的 Goldberg 构建替换此游戏中已有的 Steam API DLL。';

  @override
  String get connectionAndIdentity => '连接与身份';

  @override
  String get steamId => 'SteamID';

  @override
  String get dlcIds => 'DLC ID';

  @override
  String get depotIds => '仓库 ID';

  @override
  String get steamInterfaces => 'Steam 接口';

  @override
  String get steamInput => 'Steam Input';

  @override
  String get contentConfiguration => '内容配置';

  @override
  String get behavior => '行为';

  @override
  String get configurationActions => '配置操作';

  @override
  String get jsonDefinitions => 'JSON 定义';

  @override
  String get luaExtraction => 'Lua 提取';

  @override
  String get extractionStageWaiting => '等待提取';

  @override
  String get extractionStageConnecting => '连接 Steam';

  @override
  String get extractionStageReading => '读取 Steam 数据';

  @override
  String get extractionStageExtracting => '整理提取内容';

  @override
  String get extractionStageWriting => '写入文件夹';

  @override
  String get extractionOutputFolder => '输出文件夹';

  @override
  String get luaExtractionAppIdsHint => '输入一个或多个 AppID…';

  @override
  String get luaExtractionDescription => '提取游戏的 Lua 和清单';

  @override
  String get luaExtractionBatchHint =>
      '支持批量提取，使用空格、逗号或换行分隔多个 AppID。选择本地游戏会将其加入清单。';

  @override
  String get luaExtractionManagedOutput =>
      '提取文件由软件统一管理。进度和日志请在任务中查看，完成后从顶栏的提取历史管理文件。';

  @override
  String get luaExtractionAccountHint =>
      '默认使用当前账号。提取账号独立连接，可选择本机记住的账号，也可登录其他账号，无需切换 Steam 客户端。';

  @override
  String luaExtractionDefaultAccount(String accountName) {
    return '当前 · $accountName';
  }

  @override
  String get luaExtractionCredentialsRequired => '请输入账号名和密码。';

  @override
  String luaExtractionSignInRequired(String accountName) {
    return '请在提取页面登录账号 $accountName，然后重试任务。';
  }

  @override
  String luaExtractionQueued(int count) {
    return '已加入 $count 个提取任务，可继续提取其他游戏。';
  }

  @override
  String luaExtractionWaiting(String appId) {
    return '等待提取 AppID $appId';
  }

  @override
  String luaExtractionUsingAccount(String accountName) {
    return '连接提取账号 $accountName';
  }

  @override
  String luaExtractionQueryingApp(String appId) {
    return '查询 Steam 游戏 $appId';
  }

  @override
  String luaExtractionRequestingKey(String id) {
    return '获取仓库密钥 $id';
  }

  @override
  String luaExtractionDownloadingManifest(String id) {
    return '下载仓库 $id 的清单';
  }

  @override
  String luaExtractionManifestCode(String id) {
    return '获取仓库 $id 的清单请求码';
  }

  @override
  String get luaExtractionContentServer => '选择 Steam 内容服务器';

  @override
  String luaExtractionCdnAuthorization(String id) {
    return '获取仓库 $id 的 CDN 授权';
  }

  @override
  String luaExtractionDlcWarning(String id, String error) {
    return 'DLC $id：$error';
  }

  @override
  String luaExtractionDepotWarning(String id, String error) {
    return '仓库 $id：$error';
  }

  @override
  String luaExtractionManifestWarning(String id, String error) {
    return '清单 $id：$error';
  }

  @override
  String get luaExtractionNoKeys => '该账号未返回可访问的仓库密钥，请确认账号拥有此游戏。';

  @override
  String luaExtractionCompletedWithWarnings(
    String keys,
    String manifests,
    int count,
  ) {
    return '$keys 个仓库密钥 · $manifests 个清单 · $count 项未完成';
  }

  @override
  String get luaExtractionHistory => '提取历史';

  @override
  String get luaExtractionHistoryEmpty => '暂无提取历史';

  @override
  String get luaExtractionHistoryEmptyHint =>
      '提取完成后会显示在这里，可分享 Lua、分享完整 ZIP、重新提取或删除文件。';

  @override
  String get luaExtractionShareLua => '分享 Lua';

  @override
  String get luaExtractionShareZip => '分享完整 ZIP';

  @override
  String get luaExtractionShared => '已分享提取文件';

  @override
  String get luaExtractionShareUnavailable => '当前系统未提供文件分享，可打开提取目录获取文件。';

  @override
  String luaExtractionDeleteConfirmation(int count) {
    return '删除 $count 条提取记录及其保存的文件？';
  }

  @override
  String luaExtractionDeleted(int count) {
    return '已删除 $count 条提取记录';
  }

  @override
  String denuvoExtractionTask(String name) {
    return '提取票据 · $name';
  }

  @override
  String denuvoExtractionWaiting(String name) {
    return '等待提取 $name 的票据';
  }

  @override
  String denuvoExtractionReading(String name) {
    return '从本机 Steam 读取 $name 的票据';
  }

  @override
  String get denuvoExtractionSaving => '保存票据和提取记录';

  @override
  String denuvoExtractionSaved(String name) {
    return '$name 的票据已保存到提取历史';
  }

  @override
  String get denuvoExtractionValidityNotice =>
      'ETicket 获取后立即开始 30 分钟有效期；重新导出不会获取新的 Steam 凭据，也不会重置计时。';

  @override
  String get denuvoExtractionQueued => '票据提取已加入任务，可继续提取其他游戏。';

  @override
  String get denuvoExtractionManagedOutput =>
      '票据文件由软件统一管理。进度与日志在任务中查看，完成后从顶栏的提取历史管理文件。';

  @override
  String get denuvoExtractionHistory => '票据提取历史';

  @override
  String get denuvoExtractionHistoryEmpty => '暂无票据提取历史';

  @override
  String get denuvoExtractionShared => '已分享票据文件';

  @override
  String get denuvoExtractionExported => '已导出票据文件';

  @override
  String denuvoExtractionDeleteConfirmation(int count) {
    return '删除 $count 条票据提取记录及其保存的文件？';
  }

  @override
  String get denuvoShareTxt => '分享 TXT 票据';

  @override
  String get denuvoShareCw => '分享 CW 票据';

  @override
  String denuvoExtractionRecordedAt(String time) {
    return '提取时间 · $time';
  }

  @override
  String denuvoCwExportedAt(String time) {
    return '最近 CW 导出 · $time';
  }

  @override
  String get denuvoDeleteExpiredRecords => '删除 ETicket 已过期的记录';

  @override
  String get denuvoTicketExtraction => 'D 加密票据提取';

  @override
  String get denuvoTicketExtractionDescription =>
      '从本机已登录的 Steam 用户提取 AppTicket 和 ETicket。账号必须真实拥有该游戏。';

  @override
  String get denuvoTicketExtractionSummary => '从 Steam 提取游戏授权票据';

  @override
  String get steamLoginRequired => '请先登录 Steam 再提取 Lua 内容。';

  @override
  String get useLocalSteamLogin => '使用本机 Steam 登录';

  @override
  String get useLocalSteamLoginDescription =>
      '从 local.vdf 读取本机已登录的 Steam 账号，无需重新输入密码。';

  @override
  String get localSteamLoginUnavailable =>
      '未找到可用的本机 Steam 登录。请启动并登录 Steam，或使用下方手动登录。';

  @override
  String get realOwnershipRequiredNotice =>
      '必须真实拥有：仅对你本人已购买的游戏使用提取功能。本应用不校验购买记录。';

  @override
  String get notSignedIn => '未登录';

  @override
  String get luaLoginDescription => '提取时会尝试使用本机 Steam 会话，也可打开账号页登录。';

  @override
  String get appIdForExtraction => '游戏 AppID';

  @override
  String get outputDirectory => '输出目录';

  @override
  String get useDefaultOutputDirectory => '使用应用下载目录';

  @override
  String get extractionTarget => '提取目标';

  @override
  String get extractionOptions => '提取选项';

  @override
  String get copyAchievements => '附带本地成就缓存';

  @override
  String get extractionResult => '提取结果';

  @override
  String extractingLua(String appId) {
    return '正在提取 AppID $appId 的 Lua';
  }

  @override
  String get extractLua => '提取 Lua';

  @override
  String luaExtractionComplete(String keys, String manifests) {
    return '$keys 个仓库密钥 · $manifests 个清单';
  }

  @override
  String get ownershipRequired => '当前 Steam 账号并未真实拥有此游戏。';

  @override
  String get steamMustBeRunningAndSignedIn => '请先启动 Steam，并登录真实拥有该游戏的账号。';

  @override
  String get outputDirectoryDoesNotExist => '输出目录不存在。';

  @override
  String get ticketExtractionFileHeader => '由 FlSteamLua 提取，请在票据过期前使用。';

  @override
  String ticketExtractionComplete(String path) {
    return '票据已写入 $path';
  }

  @override
  String get ticketExtractionOptions => '票据选项';

  @override
  String get extractDenuvoTicket => '提取票据';

  @override
  String get openAuthorizationPage => '打开授权页面';

  @override
  String get patchesRestore => '补丁与还原';

  @override
  String get tickets => '授权资料';

  @override
  String get gameDirectory => '游戏目录';

  @override
  String get selectGameDirectory => '选择游戏目录';

  @override
  String get choose => '选择';

  @override
  String get patchInstallation => '补丁安装';

  @override
  String
  get previewFilesBeforeInstallationOriginalsAreBackedUpAndLaterChangesAreCheckedBeforeRest =>
      '先预览文件，覆盖前自动备份。还原时检查补丁安装后被修改的文件。';

  @override
  String get choosePatchArchive => '选择补丁包';

  @override
  String get inspectExecutable => '检查可执行文件';

  @override
  String
  get downloadTheUpstreamWindowsReleaseOnDemandDeploymentReplacesExistingSteamApiDllsAndCre =>
      '按需下载上游 Windows 发行版。部署只替换已存在的 Steam API DLL，并生成可还原备份；配置在下一个标签页。';

  @override
  String get downloadUpdateEmulator => '下载/更新模拟器';

  @override
  String get deployGoldberg => '部署 Goldberg';

  @override
  String
  get replaceSteamApiDllsInThisGameDirectoryOriginalFilesWillBeSavedInApplicationBackups =>
      '将替换游戏目录中的 Steam API DLL，原文件保存在应用备份目录。继续？';

  @override
  String get deployToThisGame => '部署到此游戏';

  @override
  String get patchBackups => '补丁备份';

  @override
  String get noPatchBackupsForThisGame => '此游戏暂无补丁备份。';

  @override
  String get restored => '已还原';

  @override
  String get available => '可还原';

  @override
  String get restore2 => '还原';

  @override
  String get inspectPatchArchive => '检查补丁包';

  @override
  String get thisArchiveContainsManifestsOnlyImportItFromTheLibrary =>
      '该压缩包仅含清单，请使用库的导入功能。';

  @override
  String get restorePatchBackup => '还原补丁备份';

  @override
  String get restorePatch => '还原补丁';

  @override
  String get fileHasChanged => '文件已发生变化';

  @override
  String
  get theseFilesWereModifiedAfterPatchInstallationReplaceThemWithTheOriginalBackupsAnyway =>
      '这些文件在安装补丁后被修改。仍然使用安装前备份覆盖？';

  @override
  String get inspectPeExecutable => '检查 PE 文件';

  @override
  String
  get aBindSectionWasFoundAutomaticUnpackingIsNotIncludedTheOriginalSteamlessCodeDeclaresCc =>
      '检测到 .bind 节。自动脱壳当前未提供：原 Steamless 源码声明 CC BY-NC-ND 4.0，不能直接改作并随本 GPL 项目分发。未修改此文件。';

  @override
  String get noBindSectionFoundThisDoesNotIdentifyOtherProtectionTypes =>
      '未检测到 .bind 节；此结果不判断其他保护类型。';

  @override
  String get downloadGoldberg => '下载 Goldberg';

  @override
  String get downloadEmulator => '下载模拟器';

  @override
  String get emulatorConfiguration => '模拟器配置';

  @override
  String
  get unknownIniKeysArePreservedInputIsValidatedAndConfigurationFilesAreBackedUpBeforeSavin =>
      '保留原 INI 中未识别的键。保存前验证输入，并备份配置文件。';

  @override
  String get accountName => '账号名';

  @override
  String get applicationTicketBase64 => '应用票据（Base64）';

  @override
  String get languageCode => '语言代码';

  @override
  String get listenPort => '监听端口';

  @override
  String get localSavePath => '本地存档路径';

  @override
  String get supportedLanguages => '支持的语言';

  @override
  String get customBroadcasts => '自定义广播地址';

  @override
  String get disableNetworking => '关闭网络';

  @override
  String get offlineMode => '离线模式';

  @override
  String get allDlc => '全部 DLC';

  @override
  String get emulatedCloudSaves => '模拟云存档目录';

  @override
  String get createCloudDirectory => '自动创建云目录';

  @override
  String get experimentalOverlay => '实验性 Overlay';

  @override
  String get saveGoldbergConfiguration => '保存 Goldberg 配置';

  @override
  String get saveConfiguration => '保存配置';

  @override
  String get achievementsStatsItemsJson => '成就/统计/物品 JSON';

  @override
  String get exportZip => '导出 ZIP';

  @override
  String get importConfigurationZip => '导入配置 ZIP';

  @override
  String get reload2 => '重新载入';

  @override
  String get editJsonDefinitions => '编辑 JSON 定义';

  @override
  String get applyToDraft => '应用到编辑副本';

  @override
  String get exportConfiguration => '导出配置';

  @override
  String get exportGoldbergConfiguration => '导出 Goldberg 配置';

  @override
  String get importConfiguration => '导入配置';

  @override
  String get existingConfigurationWillBeBackedUpBeforeReplacementContinue =>
      '覆盖已有配置前将生成备份。继续？';

  @override
  String get importGoldbergConfiguration => '导入 Goldberg 配置';

  @override
  String get authorizationTickets => '授权';

  @override
  String get authorizationInformation => '授权信息';

  @override
  String get noActiveAuthorization => '尚未导入授权文件。';

  @override
  String get ticketWarnings => '注意事项';

  @override
  String get ticketTools => '票据工具';

  @override
  String get ticketExport => '导出';

  @override
  String get ticketRecovery => '凭据回滚';

  @override
  String get useAuthorization => '使用授权';

  @override
  String get ticketRecords => '记录';

  @override
  String get ticketRecordApplied => '已使用';

  @override
  String ticketRecordSummary(String time, String source, String appId) {
    return '$time · $source · AppID $appId';
  }

  @override
  String ticketRecordOwner(String steamId) {
    return '授权账号 $steamId';
  }

  @override
  String get ticketRecordWriteFailed => '授权已完成，但使用记录写入失败。';

  @override
  String get ticketRecordLoadFailed => '授权记录无法读取，记录文件可能已损坏。';

  @override
  String get ticketSourceText => 'FlSteamLua TXT';

  @override
  String get denuvoAuthorization => 'D 加密授权';

  @override
  String get denuvoAuthorizationDescription =>
      '提取、导入并管理 AppTicket、ETicket 与使用记录，支持 TXT/CW 票据文件；授权身份由用户明确选择。';

  @override
  String
  get importedTicketsTxtFilesAreCheckedForAppidAndPayloadLengthsLocalBackupsUseCurrentUserW =>
      '导入 TXT 或 CW 票据文件后校验 AppID、授权身份和票据长度。应用时会自动加密备份将被替换的凭据；只有点击写入时才修改 Steam 注册表。';

  @override
  String get importTicketFile => '导入票据文件';

  @override
  String get importOneTicketFileAtATime => '请一次只导入一个票据文件。';

  @override
  String get dropAuthorizationTicketFile => '松开以导入授权文件';

  @override
  String get ticketFileTypeUnsupported => '仅支持导入 TXT 或 CW 票据文件。';

  @override
  String get applyToSteam => '写入 Steam';

  @override
  String get exportPlaintextFile => '导出明文文件';

  @override
  String get validateTicketFile => '校验授权资料';

  @override
  String get applySteamTicket => '应用票据';

  @override
  String get applyTicket => '写入票据';

  @override
  String get exportPlaintextTicket => '导出明文授权';

  @override
  String get exportTicket => '导出授权资料';

  @override
  String get configureTheReleaseRepositoryForThisFlutterApplicationFirst =>
      '请先设置此 Flutter 应用的发布仓库。';

  @override
  String get checkApplicationUpdates => '检查应用更新';

  @override
  String get setStartupRegistration => '设置开机启动';

  @override
  String get setSteamOfflineMode => '设置 Steam 离线模式';

  @override
  String get selectTheSteamFolderFirst => '请先选择 Steam 安装目录。';

  @override
  String get setFriendPresence => '设置好友广播';

  @override
  String get backgroundAndStartupPreferences => '后台与启动';

  @override
  String get refreshStartupState => '刷新启动状态';

  @override
  String get refreshSteamState => '刷新 Steam 状态';

  @override
  String get automaticTasks => '自动任务';

  @override
  String get refreshTheLibraryAutomatically => '自动刷新游戏库';

  @override
  String
  get watchManifestsAndLuaFilesAndScanAtTheSelectedIntervalRefreshManuallyFromTheLibraryWhe =>
      '观察清单与 Lua 变化，并按间隔检查。关闭后可在游戏库手动刷新。';

  @override
  String get refreshInterval => '刷新间隔';

  @override
  String seconds(String seconds) {
    return '$seconds 秒';
  }

  @override
  String get checkForApplicationUpdatesAutomatically => '自动检查应用更新';

  @override
  String
  get checkAtStartupAndEvery24HoursUsingTheConfiguredFlutterApplicationReleaseRepository =>
      '仅在所选间隔到期后检查，并使用固定的 Flutter 应用发布仓库。';

  @override
  String get applicationUpdateCheckInterval => '应用更新检测间隔';

  @override
  String get checkForKernelUpdatesAutomatically => '自动检查内核更新';

  @override
  String get kernelUpdateCheckInterval => '内核更新检测间隔';

  @override
  String get checkForCloudPluginUpdatesAutomatically => '自动检查云存档插件更新';

  @override
  String get cloudPluginUpdateCheckInterval => '云存档插件更新检测间隔';

  @override
  String get checkCloudPluginUpdate => '检查云存档插件更新';

  @override
  String cloudPluginUpdateNotification(String version) {
    return '云存档插件 $version 可更新';
  }

  @override
  String get everyHour => '每小时';

  @override
  String get everyDay => '每天';

  @override
  String everyHours(String hours) {
    return '每 $hours 小时';
  }

  @override
  String everyDays(String days) {
    return '每 $days 天';
  }

  @override
  String get updateKeySubscriptionsAutomatically => '自动更新数据库源';

  @override
  String
  get whenEnabledCheckEnabledSubscriptionsHourlyAndDownloadUpdatesWhenTheirSourceIntervalIs =>
      '开启后每小时检查已启用密钥订阅的到期时间，并按来源间隔联网更新。';

  @override
  String newVersion(String version) {
    return '发现新版本 $version';
  }

  @override
  String get viewReleaseNotesAndDownloadsInSettings => '返回设置查看发布说明与下载。';

  @override
  String get startup => '启动';

  @override
  String get steamState => 'Steam 状态';

  @override
  String get launchFlsteamluaAtSignIn => '开机启动 FlSteamLua';

  @override
  String get rememberLastTab => '启动时恢复上次的标签页';

  @override
  String get readTheCurrentStateWithTheRefreshButton => '点击右上角刷新按钮读取当前状态。';

  @override
  String get startWhenTheCurrentUserSignsInToWindows => '当前用户登录 Windows 后启动。';

  @override
  String get broadcastPlayStatusToFriends => 'Lua 游戏好友广播';

  @override
  String
  get allowTheKernelToShowPlayStatusToSteamFriendsThroughSpacewarDisableToHideTheseBroadcas =>
      '允许内核以 Spacewar 向 Steam 好友显示游玩状态；关闭后隐藏这类广播。';

  @override
  String get broadcastStateHasNotBeenReadYet => '广播状态尚未读取。';

  @override
  String get steamOfflineMode => 'Steam 离线模式';

  @override
  String
  get setOfflineOptionsForTheMostRecentAccountAppliesOnTheNextSteamLaunchWithoutRestartingS =>
      '设置最近登录账号的离线选项，下次启动 Steam 生效。不会自动关闭或重启 Steam。';

  @override
  String get noRecentSteamAccountWasReadSignInToSteamThenRefreshTheState =>
      '未读取到最近登录账号。请先登录 Steam，再刷新状态。';

  @override
  String lastBackgroundTaskFailure(String backgroundError) {
    return '上次后台任务失败：$backgroundError';
  }

  @override
  String get steamGuardVerification => 'Steam Guard 验证';

  @override
  String get enterTheCodeFromYourEmail => '请输入邮件中的验证码。';

  @override
  String get enterYourSteamMobileAuthenticatorCode => '请输入 Steam 手机令牌验证码。';

  @override
  String get approveThisSignInInTheSteamMobileAppThenContinue =>
      '请在 Steam 手机应用中批准本次登录，然后继续。';

  @override
  String get code => '验证码';

  @override
  String get signInToSteam => '登录 Steam';

  @override
  String get enterAValidAppid => '请输入有效的 AppID';

  @override
  String get selectTheExportFolder => '选择提取文件的保存目录';

  @override
  String extractGame(String id) {
    return '提取游戏 $id';
  }

  @override
  String get depotKeys => '已提取密钥';

  @override
  String get savedManifests => '已保存清单';

  @override
  String get itemsNotCompleted => '以下项目未完成';

  @override
  String get filesSaved => '文件已保存';

  @override
  String get steamAccountExtraction => 'Steam 账号与提取';

  @override
  String
  get connectToSteamToExportManifestsAccessibleToThisAccountYourPasswordIsUsedOnlyForSignIn =>
      '连接 Steam 以获取当前账号可访问的游戏清单。密码仅用于本次登录。';

  @override
  String get connectedToSteam => '已连接 Steam';

  @override
  String get signOut => '退出登录';

  @override
  String get signOutAndForgetSession => '退出并清除登录信息';

  @override
  String get accountName2 => '账号名称';

  @override
  String get password => '密码';

  @override
  String get signIn => '登录';

  @override
  String get restoreSteamSession => '恢复 Steam 会话';

  @override
  String get useSavedSession => '使用已保存的登录信息';

  @override
  String get exportLuaManifests => '提取 Lua 与清单';

  @override
  String get includeAccessibleDlc => '包含可访问的 DLC';

  @override
  String get downloadManifestFiles => '下载清单文件';

  @override
  String get pinCurrentPublicManifestVersions => '固定当前公开清单版本';

  @override
  String get chooseFolderExport => '选择目录并提取';

  @override
  String get store => '商店';

  @override
  String get storeDlcLabel => 'DLC';

  @override
  String get viewBaseGame => '查看主体游戏';

  @override
  String get baseGameUnavailable => 'Steam 未提供此 DLC 对应的主体游戏信息。';

  @override
  String get dlcAddRedirectedToBaseGame => 'DLC 需通过主体游戏入库，已打开主体游戏。';

  @override
  String get discoverGamesPurchaseAndInstallThroughSteam =>
      '发现游戏，在 Steam 购买或安装。';

  @override
  String get searchGameTitles => '搜索游戏名称';

  @override
  String get showAdultContent => '显示成人内容';

  @override
  String get hideAdultContent => '隐藏成人内容';

  @override
  String get storeRegion => '商店地区';

  @override
  String get regionChinaMainland => '中国大陆';

  @override
  String get regionHongKong => '中国香港';

  @override
  String get regionTaiwan => '中国台湾';

  @override
  String get regionUnitedStates => '美国';

  @override
  String get regionJapan => '日本';

  @override
  String get regionSouthKorea => '韩国';

  @override
  String get regionSingapore => '新加坡';

  @override
  String get regionUnitedKingdom => '英国';

  @override
  String get regionGermany => '德国';

  @override
  String get regionFrance => '法国';

  @override
  String get regionCanada => '加拿大';

  @override
  String get regionAustralia => '澳大利亚';

  @override
  String get regionBrazil => '巴西';

  @override
  String get regionRussia => '俄罗斯';

  @override
  String get regionArgentina => '阿根廷';

  @override
  String get search => '搜索';

  @override
  String get popular => '热门游戏';

  @override
  String get newReleases => '最新发售';

  @override
  String get specials => '特惠';

  @override
  String get comingSoon => '即将发售';

  @override
  String get noMatchingGames2 => '没有找到相关游戏';

  @override
  String get storeUnavailable => '暂时无法连接商店';

  @override
  String get reload3 => '重新加载';

  @override
  String ofGames(String itemsCount, String total) {
    return '已展示 $itemsCount / $total 款';
  }

  @override
  String get loadMore => '加载更多';

  @override
  String get allResultsLoaded => '已展示所有结果';

  @override
  String get viewStorePrice => '查看商店价格';

  @override
  String get viewFixFiles => '查看补丁';

  @override
  String get fixFiles => '补丁目录';

  @override
  String get downloadOnlineFix => '下载联机补丁';

  @override
  String get downloaded => '已下载';

  @override
  String get archivePasswordOnlineFixMe => '解压密码：online-fix.me';

  @override
  String get copyPassword => '复制密码';

  @override
  String get instructionsOriginalText => '使用说明（原文）';

  @override
  String get showMore => '展开';

  @override
  String get showLess => '收起';

  @override
  String get filesAndInstructionsAreSavedInASeparateFolderForEachGame =>
      '下载文件和使用说明保存在独立的游戏目录。';

  @override
  String get sourcePage => '来源页面';

  @override
  String get parentFolder => '上级目录';

  @override
  String get cancelDownload => '取消下载';

  @override
  String get download => '下载';

  @override
  String get noFixFilesAreAvailableInThisDirectory => '此目录暂无补丁文件。';

  @override
  String get noMatchingOnlineFixes => '没有匹配的联机补丁';

  @override
  String get noOnlineFixesAvailable => '暂时没有可用的联机补丁';

  @override
  String get searchAGameForFixFilesAndInstructions => '搜索游戏，查看补丁与使用说明';

  @override
  String get sourceOnlineFixMe => '来源：online-fix.me';

  @override
  String get onlineFixPatchSource => '联机补丁（OnlineFix）';

  @override
  String get fixActions => '补丁操作';

  @override
  String get backToResults => '返回搜索结果';

  @override
  String get searchOnlineFixes => '搜索联机补丁';

  @override
  String get patchDownloadAndInstall => '下载并安装';

  @override
  String get spacewar480Multiplayer => '480 联机';

  @override
  String
  get withAKernelThatSupportsOst480MultiplayerLaunchOptionsMapTheGameToSpacewarBothPlayersM =>
      '使用 OST 内核的 480 联机功能时，通过启动参数将当前游戏映射到 Spacewar。双方均需使用相同的联机方式。';

  @override
  String get setup => '启用步骤';

  @override
  String
  get message1RightClickTheGameInSteamAndOpenProperties2AddTheOptionBelowToLaunchOptions3St =>
      '1. 在 Steam 库中右键游戏，打开“属性”。\n2. 在“启动选项”中填入下面的参数。\n3. 启动游戏。需要恢复时删除该参数。';

  @override
  String get copyLaunchOption => '复制启动参数';

  @override
  String
  get requiresACompatibleKernelAndLobbyBasedGameOnlyOneSuchGameCanRunAtATime =>
      '仅适用于支持该参数的内核和大厅匹配游戏；同一时间只能运行一个此类游戏。';

  @override
  String get downloads => '下载目录';

  @override
  String get spacewar480 => '480 联机';

  @override
  String get previousPage => '上一页';

  @override
  String get nextPage => '下一页';

  @override
  String get goToPage => '跳转到指定页';

  @override
  String get pageNumber => '页码';

  @override
  String pageOutOfRange(int totalPages) {
    return '请输入 1 到 $totalPages 之间的页码';
  }

  @override
  String get downloadTrainer => '下载修改器';

  @override
  String get thisArchiveIsAvailableForDirectDownload => '此归档可直接下载。';

  @override
  String get addGameBinding => '添加游戏绑定';

  @override
  String get editGameBinding => '编辑游戏绑定';

  @override
  String get chooseFromLibrary => '从游戏库选择';

  @override
  String get enterAValidAppid2 => '输入有效 AppID';

  @override
  String get gameName => '游戏名称';

  @override
  String get enterTheGameName => '填写游戏名称';

  @override
  String get gameExecutable => '游戏程序';

  @override
  String get chooseGameExecutable => '选择游戏程序';

  @override
  String get trainerExecutable => '修改器程序';

  @override
  String get chooseTrainerExecutable => '选择修改器程序';

  @override
  String get useADownloadedTrainer => '使用已下载修改器';

  @override
  String get startAndStopWithTheGame => '随游戏启动和结束';

  @override
  String get deleteTrainer => '删除修改器';

  @override
  String get associatedGameBindingsWillAlsoBeRemoved => '相关游戏绑定也会移除。';

  @override
  String get delete => '删除';

  @override
  String get searchGameNames => '搜索游戏名称，支持中文';

  @override
  String get clear => '清空';

  @override
  String get recentUpdates => '最近更新';

  @override
  String get allTrainers => '全部修改器';

  @override
  String get archive => '旧版归档';

  @override
  String get trainers2 => '个修改器';

  @override
  String get loadingFling => '正在读取 FLiNG…';

  @override
  String get noMatchingTrainers => '没有匹配的修改器';

  @override
  String get downloadAgain => '再次下载';

  @override
  String get myTrainers => '我的修改器';

  @override
  String get downloadFolder => '下载目录';

  @override
  String get noDownloadedTrainers => '尚未下载修改器';

  @override
  String get downloadFromBrowseThenOpenArchivesToExtractAndBindAnExecutable =>
      '在“浏览”中下载，压缩包可先打开解压再绑定程序。';

  @override
  String get stop3 => '停止';

  @override
  String get open => '打开';

  @override
  String get manageTrainer => '管理修改器';

  @override
  String get bindToGame => '绑定游戏';

  @override
  String get openContainingFolder => '打开所在目录';

  @override
  String get createDesktopShortcut => '创建桌面快捷方式';

  @override
  String get gameAndTrainerBindings => '游戏与修改器联动';

  @override
  String get addBinding => '添加绑定';

  @override
  String get bindALocalTrainerToAGame => '为游戏绑定一个本地修改器';

  @override
  String get enabledTrainersStartAndStopWithTheDetectedGameProcess =>
      '启用后，修改器随已识别的游戏进程启动与结束。';

  @override
  String get launch2 => '启动';

  @override
  String get editBinding => '编辑绑定';

  @override
  String get removeBinding => '解绑';

  @override
  String get browse => '浏览';

  @override
  String get gameBindings => '游戏绑定';

  @override
  String get operationFailed => '操作未完成';

  @override
  String get startupConfiguration => '启动配置';

  @override
  String get databaseSourceConfigurationIncompatible => '数据库源配置不兼容';

  @override
  String get databaseSourceConfigurationIncompatibleDescription =>
      '数据库源配置与当前版本不兼容，无法加载数据库源。移除 key-cache-subscriptions.json 后将恢复内置源，自定义来源和参数需要重新配置。';

  @override
  String get databaseSourceConfigurationKeep => '暂不处理';

  @override
  String get databaseSourceConfigurationRemove => '移除旧配置';

  @override
  String get databaseSourceConfigurationRemoved => '已移除旧配置，内置数据库源已恢复。';

  @override
  String get appStarting => '正在启动 FlSteamLua…';

  @override
  String get startupFailed => 'FlSteamLua 启动失败';

  @override
  String startupConfigurationIncomplete(String count) {
    return '启动时有 $count 项配置未能完成，可查看详情。';
  }

  @override
  String get chooseOutputFolder => '选择输出目录';

  @override
  String get luaVdfConversion => 'Lua / VDF 转换';

  @override
  String get writesNewFilesWithoutOverwritingLuaToVdfRequiresAnAppid =>
      '输出到新文件；已有文件不会覆盖。Lua 转 VDF 时需要 AppID。';

  @override
  String get appidOptional => 'AppID（可选）';

  @override
  String get includeManifestPinsWhenConvertingVdf => 'VDF 转 Lua 时包含固定版本';

  @override
  String get convert => '转换';

  @override
  String get convertFiles => '转换文件';

  @override
  String get chooseSourceFolder => '选择源目录';

  @override
  String get batchConversion => '批量转换';

  @override
  String get pinGameVersion => '固定游戏版本';

  @override
  String get addDlcAppids => '添加 DLC AppID';

  @override
  String get dlcAppidsSeparatedBySpacesCommasOrNewlines =>
      '输入以空格、逗号或换行分隔的 DLC AppID';

  @override
  String get addToLua => '添加到 Lua';

  @override
  String get addDlc => '添加 DLC';

  @override
  String get environmentDiagnostics => '环境诊断';

  @override
  String get manifestMonitorAndDownloadRepair => '清单监听与下载修复';

  @override
  String
  get watchNewSteamContentLogRequestsAndDownloadManifestsFromCodeProvidersAndSteamCdnIntoDe =>
      '监听 Steam content_log 新请求，通过请求码 + Steam CDN 或所选清单文件内容源下载到 depotcache。任务在切页后继续。';

  @override
  String get noLogEntriesYet => '尚无监听记录';

  @override
  String get stopMonitoring => '停止监听';

  @override
  String get startMonitoring => '开始监听';

  @override
  String get tools => '工具中心';

  @override
  String get convertLuaVdfAndAcfFilesToASeparateOutputFolder =>
      '转换 Lua、VDF 和 ACF 文件或文件夹';

  @override
  String get convertAFolder => '批量转换目录';

  @override
  String get processAllSupportedFilesInAFolder => '处理目录中的全部可转换文件';

  @override
  String get manifestMonitoring => '清单请求监听';

  @override
  String get fetchMissingManifestsRequestedBySteam => '为 Steam 下载补充缺失清单';

  @override
  String get appendDlcEntriesWithoutDuplicatingExistingRecords =>
      '追加 DLC 记录，保留已存在的内容';

  @override
  String get gameTools => '游戏工具';

  @override
  String get gamePatchesToolDescription => '获取和管理在线及离线补丁';

  @override
  String get searchDownloadAndBindTrainers => '搜索、下载并绑定游戏修改器';

  @override
  String get findOnlineFixesAndDownloadFiles => '检索联机补丁并下载文件';

  @override
  String get openTool => '打开相关工具';

  @override
  String get maintenance => '维护';

  @override
  String get diagnostics => '环境诊断';

  @override
  String get steamPathClientAndDataDirectories => 'Steam 路径、客户端及数据目录';

  @override
  String get openLogFolder => '打开日志目录';

  @override
  String get logFolder => '日志目录';

  @override
  String get openBackupFolder => '打开备份目录';

  @override
  String get backupFolder => '备份目录';

  @override
  String get openFlsteamlua => '打开 FlSteamLua';

  @override
  String get quit => '退出';

  @override
  String get collapseSidebar => '收起侧边栏';

  @override
  String get expandSidebar => '展开侧边栏';

  @override
  String get contentSources => '内容源';

  @override
  String get allSources => '全部';

  @override
  String get luaSources => 'Lua';

  @override
  String get manifestSources => '清单';

  @override
  String get enabledSources => '已启用';

  @override
  String get failedSources => '异常';

  @override
  String get databaseSource => '数据库源';

  @override
  String get databaseDetails => '数据库详情';

  @override
  String get databaseRecordCount => '记录总数';

  @override
  String databaseRecordUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '条记录',
    );
    return '$_temp0';
  }

  @override
  String get databaseCollectionCount => '集合数量';

  @override
  String get databaseValueDataSize => '记录值大小';

  @override
  String get databaseCollections => '集合';

  @override
  String databaseCollectionSummary(int recordCount, String valueSize) {
    final intl.NumberFormat recordCountNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recordCountString = recordCountNumberFormat.format(
      recordCount,
    );

    return '$recordCountString 条记录 · 记录值 $valueSize';
  }

  @override
  String get databaseRecentUpdate => '最近一次更新';

  @override
  String get databaseAddedRecords => '新增';

  @override
  String get databaseRemovedRecords => '移除';

  @override
  String get databaseChangedRecords => '变更';

  @override
  String get databaseSkippedRecords => '跳过';

  @override
  String get databaseUpdateStatisticsScope => '统计为最近一次更新的 Depot 密钥与 App 令牌变化。';

  @override
  String get databaseNoUpdateStatistics => '尚无更新统计';

  @override
  String get databaseNoCollections => '尚无集合记录';

  @override
  String get databaseNotUpdatedDescription => '此来源尚未保存数据库记录，更新来源后可刷新查看。';

  @override
  String get databaseLastUpdated => '更新时间';

  @override
  String get databaseRevision => '数据库修订号';

  @override
  String get databaseManualUpdates => '仅手动更新';

  @override
  String get databaseStatus => '数据库状态';

  @override
  String get sourceType => '类型';

  @override
  String get sourceOrigin => '脚本来源';

  @override
  String get builtInSource => '内置';

  @override
  String get databaseSharedFile => '共享数据库文件';

  @override
  String get databaseSharedFileSize => '共享文件大小';

  @override
  String get databaseEncryption => '数据库加密';

  @override
  String get databaseSqlCipher => 'SQLCipher';

  @override
  String get databaseSharedFileDescription =>
      '文件大小属于所有来源共用的主数据库文件，不含 WAL 文件。记录值大小仅统计当前来源的 JSON 值，不含记录键和数据库开销。';

  @override
  String get databaseDepotKeys => 'Depot 密钥';

  @override
  String get databaseAppTokens => 'App 令牌';

  @override
  String get querySource => '在线查询源';

  @override
  String get manifestIds => '清单 ID';

  @override
  String get manifestFiles => '清单文件';

  @override
  String get addContentSource => '添加内容源';

  @override
  String get newContentSource => '新建内容源';

  @override
  String get newDatabaseSource => '空白数据库源';

  @override
  String get newQuerySource => '空白在线查询源';

  @override
  String get createSourceFromTemplate => '从模板创建';

  @override
  String get databaseTemplate => '数据库模板';

  @override
  String get repositoryContentSource => 'GitHub 仓库查询';

  @override
  String get importScriptSource => '从本地 JS 文件导入';

  @override
  String get importScriptFromUrl => '从 URL 导入';

  @override
  String get importLocalContent => '本地导入';

  @override
  String get editSource => '编辑';

  @override
  String get editScript => '编辑脚本';

  @override
  String get configureSource => '配置源';

  @override
  String get validateScript => '校验脚本';

  @override
  String get restoreBuiltInScript => '恢复内置脚本';

  @override
  String get openScriptFolder => '打开脚本目录';

  @override
  String get scriptSaved => '脚本已保存';

  @override
  String get scriptIsValid => '脚本语法与元数据有效';

  @override
  String get theseScriptChangesHaveNotBeenSaved => '脚本修改尚未保存。';

  @override
  String get testSource => '测试';

  @override
  String get updateSource => '更新';

  @override
  String get enableSource => '启用';

  @override
  String get disableSource => '停用';

  @override
  String get deleteSource => '删除';

  @override
  String get deleteSourceConfirm => '删除内容源及其本地配置？';

  @override
  String get sourceConfigurationRequired => '需要配置';

  @override
  String get sourceConfigured => '已配置';

  @override
  String get sourceNotTested => '已配置，尚未测试';

  @override
  String get sourceNeverUpdated => '尚未更新';

  @override
  String get noContentSources => '尚未添加内容源';

  @override
  String get contentImport => '添加到 Lua 库';

  @override
  String get contentImportDlcSelection => '选择要包含的 DLC';

  @override
  String get contentImportDlcValidationFailed => '所选 DLC 内容不完整。';

  @override
  String contentImportDlcInvalidAppIds(String ids) {
    return '无法附加或内容缺失的 DLC：$ids';
  }

  @override
  String contentImportDlcInvalidDepotIds(String ids) {
    return '缺失或不匹配的仓库密钥对应 Depot：$ids';
  }

  @override
  String get contentImportDlcReconfirm => '已清除失效选项，请重新确认 DLC 选择后预览。';

  @override
  String contentImportDlcSelectionSummary(int selected, int total) {
    return '已选 $selected/$total 项';
  }

  @override
  String get contentImportLuaStructure => 'Lua 结构';

  @override
  String get contentImportRawLua => '查看 Lua 原文';

  @override
  String get contentImportAppRecords => '应用记录';

  @override
  String get contentImportFiles => '待写入文件';

  @override
  String get contentImportLuaFile => 'Lua 文件';

  @override
  String contentImportFilesCount(int count) {
    return '$count 个文件';
  }

  @override
  String contentImportAppIdLabel(int appId) {
    return 'AppID $appId';
  }

  @override
  String get contentImportTargetApp => '目标游戏';

  @override
  String get contentImportDlcRecords => 'DLC';

  @override
  String get contentImportOtherAppRecords => '其他或未分类 AppID';

  @override
  String get contentImportKeyPresent => '密钥已配置';

  @override
  String get contentImportKeyAbsent => '未检测到密钥';

  @override
  String get contentImportNoKeyValue => '未提供字面仓库密钥';

  @override
  String contentImportTokenRecordInfo(int appId) {
    return 'AppID $appId · 令牌内容已隐藏';
  }

  @override
  String get contentImportTokenRecords => '访问令牌记录';

  @override
  String get contentImportManifestPins => 'Lua 中的清单版本';

  @override
  String get contentImportStoreComparison => 'Steam 商店 DLC 对比';

  @override
  String get contentImportStoreMissingDlc => '商店列表中有、Lua 未列出';

  @override
  String get contentImportStoreDlcUnavailable =>
      '未获取到 Steam 商店 DLC 列表，无法比较；其他 AppID 暂无法分类';

  @override
  String get contentImportNoStoreMissingDlc => '商店列表中的 DLC 均已在 Lua 中列出';

  @override
  String get contentImportManifestCache => '清单缓存';

  @override
  String contentImportManifestBuildId(int buildId) {
    return 'Build ID $buildId';
  }

  @override
  String get contentImportManifestCacheNote =>
      'Steam 的 depotcache 是客户端共享缓存。已存在同名文件只表示该缓存路径已有文件，缓存本身不会记录它最初属于哪个游戏。';

  @override
  String get contentImportCacheMatches => '目标路径已有相同内容';

  @override
  String get contentImportCacheConflict => '目标路径已有不同内容';

  @override
  String get contentImportCacheWillWrite => '将写入此缓存文件';

  @override
  String contentImportManifestIdentity(int depotId, String manifestId) {
    return 'Depot $depotId · Manifest $manifestId';
  }

  @override
  String contentImportLuaCommandCount(int count) {
    return '解析到 $count 条支持的 Lua 指令';
  }

  @override
  String get luaContentSource => 'Lua 内容源';

  @override
  String get manifestContentSource => '清单来源（可选）';

  @override
  String get noManifestSource => '不指定，由 Steam 或内核获取';

  @override
  String get previewContent => '预览内容';

  @override
  String get importContent => '确认入库';

  @override
  String get contentImportComplete => '入库完成';

  @override
  String get contentImportReplace => '替换已有文件并备份';

  @override
  String get configureContentSources => '管理内容源';

  @override
  String get sourceName => '名称';

  @override
  String get depotKeysUrl => '仓库密钥 JSON URL';

  @override
  String get appTokensUrl => '访问令牌 JSON URL';

  @override
  String get dynamicSubscriptionSource => '数据库脚本';

  @override
  String get dynamicSubscriptionScriptNotConfigured => '未配置';

  @override
  String get dynamicSubscriptionScriptDescription => '下方配置来自脚本的 @param 定义。';

  @override
  String get invalidSubscriptionScript =>
      '脚本需要有效元数据、@type database 声明，以及 update(ctx)、query(ctx) 和 download(ctx) 三个入口。';

  @override
  String get sourceUpdateInterval => '更新间隔（小时）';

  @override
  String get sourceEnabled => '启用此内容源';

  @override
  String get requiredField => '必填';

  @override
  String get invalidUrl => '请输入 HTTP 或 HTTPS URL';

  @override
  String get invalidUpdateInterval => '请输入 0–8760 之间的整数。';

  @override
  String get sourceTestSucceeded => '测试成功';

  @override
  String get sourceTestFailed => '测试失败';

  @override
  String get sourceUpdateComplete => '已更新';

  @override
  String get includeDlc => '包含 DLC';

  @override
  String get pinManifestVersions => '固定清单版本';

  @override
  String get refreshContentMetadata => '在线准备仓库信息';

  @override
  String get contentImportNoLuaSource => '请先添加或启用提供 Lua 的内容源';

  @override
  String get originalCoverUrl => '原始封面地址';

  @override
  String get steamStoreApi => 'Steam 商店接口';

  @override
  String get heyboxApi => '小黑盒接口';

  @override
  String get akamaiMain => 'Akamai 主节点';

  @override
  String get akamaiBackup => 'Akamai 备用';

  @override
  String get cloudflareCdn => 'Cloudflare CDN';

  @override
  String get akamaiPortrait => 'Akamai 竖版大图';

  @override
  String get contentImportNoLocalLua =>
      '未找到包含有效 addappid 的 Lua 配置。仅有清单文件不能新增入库。';

  @override
  String get contentImportPerGame => '每个游戏独立提交。失败项会单独列出，不会撤销已成功入库的其他游戏。';

  @override
  String get settings => '设置';

  @override
  String get tools2 => '工具';

  @override
  String get downloadManageTrainers => '修改器下载与管理';

  @override
  String get addLuaFromAContentSource => '从内容源添加 Lua';

  @override
  String get accountExtraction => '账号与提取';

  @override
  String get patchesLicenses => '补丁与授权管理';

  @override
  String get manageAchievements2 => '成就管理';

  @override
  String get dashboard => '面板主页';

  @override
  String get showPanel => '显示面板';

  @override
  String get hidePanel => '隐藏面板';

  @override
  String get accountExtraction2 => '账号登录与提取';

  @override
  String get steamAccount => 'Steam 账号';

  @override
  String get accountManagement => '账号管理';

  @override
  String get steamAccounts => 'Steam 账号';

  @override
  String get addSteamAccount => '添加 Steam 账号';

  @override
  String get addSteamAccountDescription =>
      '调起 Steam 自己的登录流程；FlSteamLua 不会索取 Steam 密码。';

  @override
  String get currentSteamAccount => '当前账号';

  @override
  String get switchSteamAccount => '切换账号';

  @override
  String get steamWillRestartToSwitchAccount => 'Steam 将重启并切换到该账号。';

  @override
  String get steamWillOpenItsOwnLogin => '将调起 Steam 自己的登录流程，请在那里登录后返回并刷新账号列表。';

  @override
  String get noSteamAccounts => '未找到 Steam 账号';

  @override
  String get noSteamAccountsDescription => '请启动并登录 Steam，然后刷新此页面。';

  @override
  String get searchSteamAccounts => '搜索昵称、账号或 Steam ID';

  @override
  String get launchSteamOnline => '在线启动 Steam';

  @override
  String get launchSteamOffline => '离线启动 Steam';

  @override
  String get openSteamAccountUserdata => '打开 userdata 文件夹';

  @override
  String get copySteamId64 => '复制 SteamID64';

  @override
  String get copySteamId3 => '复制 SteamID3（数字）';

  @override
  String get steamAccountIdCopied => 'Steam 账号 ID 已复制';

  @override
  String get removeSteamAccount => '移除账号';

  @override
  String removeSteamAccountConfirm(String name) {
    return '移除“$name”的已保存账号记录？userdata 文件和游戏存档将保留。';
  }

  @override
  String get steamAccountRemoved => '账号已移除';

  @override
  String get chooseAFolder => '选择文件夹';

  @override
  String get chooseTheSteamInstallationFolderContainingSteamExe =>
      '请选择包含 steam.exe 的 Steam 安装目录。';

  @override
  String get theLuaFolderDoesNotExistChooseAnExistingFolder =>
      'Lua 文件夹不存在，请先选择已有文件夹。';

  @override
  String get refreshGameLibrary => '刷新游戏库';

  @override
  String get pathsSavedAndGameLibraryRefreshed => '路径已保存，游戏库已刷新。';

  @override
  String get useOwnerRepositoryForExampleYournameFlsteamlua =>
      '填写 owner/repository 格式，例如 yourname/FlSteamLua。';

  @override
  String get theFlsteamluaReleaseRepositoryIsNotConfigured =>
      '尚未设置 FlSteamLua 发布仓库。';

  @override
  String get youAreUsingTheLatestPublishedVersion => '当前已是最新发布版本。';

  @override
  String get noReleaseNotesWereProvided => '此版本没有发布说明。';

  @override
  String get later => '稍后';

  @override
  String get releasePage => '发布页面';

  @override
  String get downloadUpdate => '下载更新';

  @override
  String get updateLatestInstalled => '已安装最新版';

  @override
  String get updateReinstall => '下载并重新安装';

  @override
  String updateLatestVersion(String version) {
    return '最新版本：$version';
  }

  @override
  String updateCurrentVersion(String version) {
    return '已安装版本：$version';
  }

  @override
  String get downloadApplicationUpdate => '下载应用更新';

  @override
  String updateDownloaded(String path) {
    return '更新已下载：$path';
  }

  @override
  String get updateReadyTitle => '更新已准备就绪';

  @override
  String get updateReadyDescription =>
      '更新文件已通过校验。下一步将关闭 FlSteamLua 并立即运行安装程序，是否继续？';

  @override
  String get installUpdateNow => '立即安装';

  @override
  String get openFolder2 => '打开文件夹';

  @override
  String get makeYourGameCompanionFeelAtHome => '让游戏工具按你的习惯工作。';

  @override
  String get steamClientSettings => 'Steam 客户端';

  @override
  String get steamInstallationFolder => 'Steam 安装目录';

  @override
  String get theFolderContainingSteamExe => '包含 steam.exe 的文件夹';

  @override
  String get luaFolder => 'Lua 文件夹';

  @override
  String get saveAndRefreshLibrary => '保存并刷新游戏库';

  @override
  String get appearanceAndInteraction => '外观与交互';

  @override
  String get theme => '主题';

  @override
  String get followTheSystemOrChooseALightOrDarkAppearance =>
      '跟随系统，或固定浅色、深色外观。';

  @override
  String get system => '系统';

  @override
  String get light => '浅色';

  @override
  String get dark => '深色';

  @override
  String get switchToLightTheme => '切换为浅色主题';

  @override
  String get switchToDarkTheme => '切换为深色主题';

  @override
  String get displayLanguage => '显示语言';

  @override
  String get appliesImmediatelyWithoutRestarting => '应用界面立即切换，无需重启。';

  @override
  String get expandedSidebar => '展开侧边栏';

  @override
  String get showDestinationLabelsAlongsideIcons => '同时显示功能名称与图标。';

  @override
  String get keepRunningInTheTray => '关闭窗口后留在托盘';

  @override
  String get keepBackgroundTasksRunningQuitFromTheTrayMenu =>
      '后台任务继续运行；从托盘菜单退出。';

  @override
  String get closeSteamToContinue => '需要关闭 Steam';

  @override
  String get closeSteamToContinueDescription =>
      '此更改会写入 Steam 文件。继续前需要关闭 Steam 及其游戏进程。';

  @override
  String get closeAndContinue => '关闭并继续';

  @override
  String get steamClient => 'Steam 客户端';

  @override
  String get steamClientRunning => '运行中';

  @override
  String get steamClientNotRunning => '未运行';

  @override
  String get steamClientChecking => '检测中…';

  @override
  String get steamUpdateControl => 'Steam 更新控制';

  @override
  String get steamUpdateControlDescription => '管理 Steam 客户端的更新行为，全局生效。';

  @override
  String get disableSteamUpdateCheck => '禁用 Steam 检查更新';

  @override
  String get disableSteamForcedUpdate => '禁用 Steam 强制更新';

  @override
  String get notEnabled => '未启用';

  @override
  String get startSteam => '启动 Steam';

  @override
  String get stopSteam => '关闭 Steam';

  @override
  String get restartSteam => '重启 Steam';

  @override
  String get downloadsKernelAndAccount => '下载、内核与账号';

  @override
  String get kernelManager => '内核管理';

  @override
  String get downloadImportOrSwitchKernelsAndRestoreBackups =>
      '下载、导入、切换内核，或恢复已有备份。';

  @override
  String get steamAccountAndExtraction => 'Steam 账号与提取';

  @override
  String get signInVerifySteamGuardAndExtractLicensedContent =>
      '登录、Steam Guard 验证与已授权内容提取。';

  @override
  String get chooseCoverAndGithubDownloadSourcesAndTestTheirLatency =>
      '选择封面与 GitHub 下载来源，并测试实际延迟。';

  @override
  String get applicationUpdates => '应用更新';

  @override
  String get flsteamluaReleaseRepository => 'FlSteamLua 发布仓库';

  @override
  String get useTheReleaseRepositoryForThisFlutterApplication =>
      '仅填写此 Flutter 应用的发布仓库。';

  @override
  String get saveRepository => '保存仓库';

  @override
  String get checkForUpdates => '检查更新';

  @override
  String viewNewVersion(String value1) {
    return '查看新版本 $value1';
  }

  @override
  String get aboutFlsteamlua => '关于 FlSteamLua';

  @override
  String get anOpenSourceDesktopCompanionForYourLibraryAchievementsAndSaves =>
      '专注游戏库、成就与存档的开源桌面工具。';

  @override
  String get projectThanks => '项目感谢';

  @override
  String
  get uiComponentsAndMotionAreAdaptedFromFlclashFeaturesAreBasedOnFluentSteamLuaAndReimplem =>
      '界面组件与动效改编自 FlClash；功能基于 Fluent-Steam-Lua，以 Flutter 和 Dart 重新实现。';

  @override
  String get openSourceLicenses => '开源许可';

  @override
  String get searchLicenseComponents => '搜索组件';

  @override
  String licenseNoticeCount(int count) {
    return '$count 份许可声明';
  }

  @override
  String get noLicenseComponents => '未找到许可组件';

  @override
  String get browseFolders => '浏览文件夹';

  @override
  String get stopGame2 => '停止游戏';

  @override
  String get updateSubscriptionCaches => '更新密钥订阅缓存';

  @override
  String get refreshLibrary => '刷新游戏库';

  @override
  String enabled3(String enabledLua) {
    return '$enabledLua 个已启用';
  }

  @override
  String get manageLua => '管理 Lua';

  @override
  String get steamLibrary => 'Steam 游戏库';

  @override
  String running2(String runningCount) {
    return '$runningCount 个运行中';
  }

  @override
  String get steamIsNotConnected => '尚未连接 Steam';

  @override
  String get openLibrary => '打开游戏库';

  @override
  String get kernel => '内核';

  @override
  String get couldNotReadKernel => '读取失败';

  @override
  String get detectingKernel => '正在检测';

  @override
  String get notInstalled => '未安装';

  @override
  String get manageKernel => '内核管理';

  @override
  String enabled4(String enabledSources) {
    return '$enabledSources 个已启用';
  }

  @override
  String get someSourcesNeedConfigurationOrTesting => '有来源需要配置或检查';

  @override
  String get manageSources => '管理来源';

  @override
  String get updateCaches => '更新缓存';

  @override
  String get running3 => '正在处理';

  @override
  String get viewTasks => '查看任务';

  @override
  String get activeTasks => '进行中的任务';

  @override
  String get continuePlaying => '继续游戏';

  @override
  String get allGames => '全部游戏';

  @override
  String get cancelling2 => '正在取消';

  @override
  String get cancelTask => '取消任务';

  @override
  String get enterAValidAppid3 => '请输入有效 AppID。';

  @override
  String dlcAnalysis2(String appId) {
    return 'DLC 管理：$appId';
  }

  @override
  String get dlcDepotStructure => 'DLC 仓库结构';

  @override
  String get allDlcStructures => '全部结构';

  @override
  String get confirmDlcAdditions => '确认追加 DLC 配置';

  @override
  String
  get theExistingLuaWillBeBackedUpOnlyTheSelectedLinesBelowAreAppendedExistingScriptsKeysAn =>
      '将备份当前 Lua，并且仅追加以下选中内容。原有脚本、密钥和版本固定记录都会保留。';

  @override
  String get backUpAndAppend => '备份并追加';

  @override
  String saveDlcSuggestions(String appId) {
    return '保存 DLC 建议：$appId';
  }

  @override
  String appendedLinesAnalyzeAgainToVerifyTheCurrentConfiguration(
    String count,
  ) {
    return '已追加 $count 行；重新分析可核对结果。';
  }

  @override
  String get queryFailedUnknown => '查询失败 / 未知';

  @override
  String get noIndependentDepot => '无独立仓库';

  @override
  String get singleDepot => '单仓库';

  @override
  String get multipleDepots => '多个子仓库';

  @override
  String get inTheMainGame => '主游戏内仓库';

  @override
  String
  get compareSteamDepotMetadataWithTheCurrentLuaAndTheContentSourceSelectedForThisAnalysisP =>
      '对照 Steam 仓库信息、当前 Lua 和本次选择的内容源。先预览，再决定追加哪些 DLC 配置。';

  @override
  String get contentSourceOptional => '内容源（可选）';

  @override
  String get doNotUseAContentSourceCache => '不使用内容源缓存';

  @override
  String get contentSourceSubscriptionOptional => '密钥订阅（可选）';

  @override
  String get doNotUseASubscriptionCache => '不使用密钥订阅缓存';

  @override
  String get existingLuaFile => '现有 Lua 文件';

  @override
  String get leaveEmptyToSearchTheConfiguredLuaFolderOrSelectADisabledLuaFile =>
      '留空时查找已配置的 Lua 目录；也可以手动选择已停用的 Lua。';

  @override
  String get chooseLua => '选择 Lua';

  @override
  String get analyzeDlc => '刷新 DLC';

  @override
  String get previewDlcChanges => '预览 Lua 变更';

  @override
  String mainDepotsDlcReferencedByLua(String mainDepotCount, String value2) {
    return '主游戏仓库 $mainDepotCount · Lua 中涉及 $value2 个 DLC。';
  }

  @override
  String get allLayouts => '全部类型';

  @override
  String get steamReturnedNoDlcForThisGame => 'Steam 未返回该游戏的 DLC。';

  @override
  String get referenced => '已涉及';

  @override
  String get notConfigured => '未配置';

  @override
  String luaSuggestedLines(String value1, String suggestionsCount) {
    return 'Lua $value1 · 建议 $suggestionsCount 行';
  }

  @override
  String missingKeysSkipped(String join) {
    return '缺少密钥，已跳过：$join';
  }

  @override
  String get selectedAdditions => '选中内容预览';

  @override
  String get noLinesSelected => '没有选中可追加的行。';

  @override
  String get copySuggestions => '复制建议';

  @override
  String get previewAndAppendToLua => '预览并追加到 Lua';

  @override
  String get free => '免费';

  @override
  String get pinWindow => '窗口置顶';

  @override
  String get unpinWindow => '取消窗口置顶';

  @override
  String get minimizeWindow => '最小化';

  @override
  String get maximizeWindow => '最大化';

  @override
  String get restoreWindow => '还原';

  @override
  String get closeWindow => '关闭';

  @override
  String get layout => '布局';

  @override
  String get comfortable => '宽松';

  @override
  String get standard => '标准';

  @override
  String get compact => '紧凑';

  @override
  String get themeMode => '主题模式';

  @override
  String get themeColor => '主题色彩';

  @override
  String get pureBlackMode => '纯黑模式';

  @override
  String get pureBlack => '纯黑';

  @override
  String get colorStyle => '配色风格';

  @override
  String get vivid => '鲜明';

  @override
  String get tinted => '柔和着色';

  @override
  String get soft => '柔和';

  @override
  String get monochrome => '单色';

  @override
  String get navigationBarStyle => '侧栏样式';

  @override
  String get floating => '悬浮';

  @override
  String get docked => '固定';

  @override
  String get tabAnimation => '页面切换';

  @override
  String get slide => '滑动';

  @override
  String get fade => '淡入';

  @override
  String get liquidGlass => '液态玻璃';

  @override
  String get none => '无';

  @override
  String get ultra => '增强';

  @override
  String get sidebar => '侧栏';

  @override
  String get backgroundBlur => '背景模糊';

  @override
  String get sidebarBlurDesc => '悬浮侧栏会模糊窗口后方的内容。';

  @override
  String get fontFamily => '字体';

  @override
  String get defaultText => '默认';

  @override
  String get textScale => '文本缩放';

  @override
  String get followSystem => '跟随系统';

  @override
  String get custom => '自定义';

  @override
  String get textScalePreview => '应用内的文字将按此大小显示。';

  @override
  String get customColor => '自定义颜色';

  @override
  String get reset => '重置';

  @override
  String get resetTip => '恢复默认的 FlClash 风格外观？';

  @override
  String get backgroundStyle => '背景样式';

  @override
  String get grid => '网格';

  @override
  String get spectrum => '光谱';

  @override
  String get sliders => '滑块';

  @override
  String get hue => '色相';

  @override
  String get saturation => '饱和度';

  @override
  String get brightness => '亮度';

  @override
  String get hex => '十六进制';

  @override
  String get color => '颜色';

  @override
  String get opacity => '不透明度';

  @override
  String get edit => '编辑';

  @override
  String get installedFonts => '已安装字体';

  @override
  String get deleteColorTip => '删除这个自定义颜色？';

  @override
  String get generalGroup => '常规';

  @override
  String get general => '通用';

  @override
  String get other => '其他';

  @override
  String get add => '添加';

  @override
  String get auto => '自动';

  @override
  String get tip => '提示';

  @override
  String get basicInfo => '基本信息';

  @override
  String get cloudConnection => '连接';

  @override
  String get credentials => '凭据';

  @override
  String get advanced => '高级';

  @override
  String get url => '地址';

  @override
  String get endpoint => '端点';

  @override
  String get region => '区域';

  @override
  String get bucket => '存储桶';

  @override
  String get accountId => '账户 ID';

  @override
  String get accessKeyId => '访问密钥 ID';

  @override
  String get secretAccessKey => '秘密访问密钥';

  @override
  String get keyPrefix => '键前缀';

  @override
  String get extraHeaders => '额外请求头';

  @override
  String get timeoutSeconds => '超时（秒）';

  @override
  String get optional => '可选';

  @override
  String get showPassword => '显示密码';

  @override
  String get hidePassword => '隐藏密码';

  @override
  String sourceDefinitionNotFound(Object sourceId) {
    return '未找到源定义：$sourceId';
  }

  @override
  String get kernelOverview => '内核概览';

  @override
  String get kernelStateHealthy => '运行正常';

  @override
  String get kernelStateDisabled => '已停用';

  @override
  String get kernelStateMissingEntry => '缺少注入入口';

  @override
  String get kernelStateConflict => '注入入口冲突';

  @override
  String get kernelStateNotInstalled => '未安装';

  @override
  String get kernelVersion => '版本';

  @override
  String kernelUpdateAvailable(Object version) {
    return '发现新版本 $version';
  }

  @override
  String get kernelUpToDate => '已是最新版本';

  @override
  String get checkKernelUpdate => '检查内核更新';

  @override
  String get installOrUpdateKernel => '安装、更新或修复内核';

  @override
  String get installAndRuntime => '安装与运行';

  @override
  String get repositorySubscription => 'GitHub 仓库订阅';

  @override
  String get localKernelPackage => '本地内核包';

  @override
  String get kernelRepository => '内核仓库';

  @override
  String get kernelRepositoryHint =>
      'GitHub 的 owner/repository 或 GitHub / Gitee 仓库地址';

  @override
  String get appUpdateSource => '应用更新来源';

  @override
  String get giteeSource => 'Gitee';

  @override
  String get githubSource => 'GitHub';

  @override
  String get repositoryPackage => '仓库版本';

  @override
  String get repositoryShortcuts => '仓库快捷填入';

  @override
  String get repositoryShortcutsDescription => '选择快捷项填入上方仓库地址，保存后切换内核来源。';

  @override
  String get repositorySelfMaintained => 'FlSteamLua 自维护 · Gitee';

  @override
  String get repositoryCommunityActive => '持续维护的社区分支';

  @override
  String get repositoryOfficialArchived => '官方仓库 · 已停止维护';

  @override
  String get fillRepository => '填入';

  @override
  String get repositoryMainline => '主线仓库';

  @override
  String get repositoryFork => '分支仓库';

  @override
  String get repositoryArchived => '已归档仓库';

  @override
  String get defaultBranch => '默认分支';

  @override
  String get lastPush => '最后提交';

  @override
  String get kernelLocalNoUpdates => '本地内核包不检查更新';

  @override
  String get releaseAnnouncement => '更新公告';

  @override
  String get manifestSettings => '清单请求码配置';

  @override
  String get manifestProvider => '清单服务器';

  @override
  String get manifestModeBuiltIn => '内置服务器';

  @override
  String get manifestModeCustom => '自定义服务器（经本应用）';

  @override
  String get manifestModeLocalProxy => '本地代理';

  @override
  String get manifestUrlTemplate => '清单服务器地址';

  @override
  String get manifestHeader => '请求头';

  @override
  String get manifestFormat => '数据格式';

  @override
  String get manifestFailover => '服务器失败时自动回退';

  @override
  String get manifestRequestCodes => '清单请求码';

  @override
  String get noManifestCodeSources => '没有可提供清单请求码的已启用内容源';

  @override
  String get selectAtLeastOneManifestCodeSource => '请至少选择一个清单请求码来源';

  @override
  String get manifestLocalProxyDescription =>
      '从所选脚本源获取当前 DepotID/GID 的请求码，需保持本应用运行。脚本失败时核心仍可尝试内置源。';

  @override
  String get manifestCustomHint =>
      '地址须含 gid 或 manifestId 占位符，可使用 appId、depotId。需保持本应用运行；失败时核心可尝试内置源。';

  @override
  String get steamClientDataChannel => 'Steam 版本适配';

  @override
  String get steamCompatibilityDataSource => '数据来源';

  @override
  String get steamCompatibilityActions => '适配数据';

  @override
  String get steamCompatibilityDetectVersion => '识别 Steam 版本';

  @override
  String get steamCompatibilityDownloadDescription =>
      '从已保存的数据来源下载适配当前 Steam 版本的配置。';

  @override
  String get channelRepository => '数据仓库';

  @override
  String get channelName => 'Git 分支';

  @override
  String get channelFormat => '仓库格式';

  @override
  String get channelFormatBranch => 'pattern / ipc 独立分支';

  @override
  String get channelFormatDirectory => '同一分支下的 pattern / ipc 目录';

  @override
  String get defaultRepository => '默认';

  @override
  String get customRepository => '自定义仓库';

  @override
  String get localTemporaryBuild => '本地生成适配数据';

  @override
  String get localTemporaryBuildDescription =>
      '在线数据不可用时，可扫描本机 Steam 文件尝试生成适配配置；未知版本可能无法完整匹配。';

  @override
  String get localBuildTitle => '本地生成适配数据';

  @override
  String get localBuildIdleDescription => '读取本机 Steam 文件，为当前版本生成适配数据。';

  @override
  String get localBuildSteamDlls => 'Steam DLL';

  @override
  String localBuildDllLocated(String name, String size, String path) {
    return '$name · $size · $path';
  }

  @override
  String localBuildHashComputed(String name, String sha) {
    return '$name SHA256 · $sha';
  }

  @override
  String localBuildPatternScan(String component) {
    return '正在解析 $component 签名';
  }

  @override
  String localBuildHookResolved(String name, String rva, String bytes) {
    return '$name → $rva · $bytes 字节签名';
  }

  @override
  String localBuildHookMissing(String name) {
    return '$name · 没有唯一匹配';
  }

  @override
  String localBuildComponentWritten(
    String component,
    String resolved,
    String total,
  ) {
    return '$component · 已写入 $resolved/$total';
  }

  @override
  String localBuildComponentRejected(
    String component,
    String resolved,
    String total,
  ) {
    return '$component · $resolved/$total，未覆盖原文件';
  }

  @override
  String localBuildIpcWrapper(String name, String rva) {
    return '$name · wrapper $rva';
  }

  @override
  String localBuildIpcVtable(String name, String rva) {
    return '$name · vtable $rva';
  }

  @override
  String localBuildCompleted(String written, String total) {
    return '已写入 $written/$total 个文件';
  }

  @override
  String get localBuildStart => '开始生成';

  @override
  String get localBuildRestart => '重新生成';

  @override
  String get localBuildLog => '构建日志';

  @override
  String get localBuildCloseSteam => '开始本地构建前请先退出 Steam。';

  @override
  String get kernelEntryDwmapiDescription => '兼容性优先，推荐日常使用';

  @override
  String get kernelEntryVersionDescription => '适用于需要首载隔离的场景';

  @override
  String get kernelActions => '内核操作';

  @override
  String get kernelResidualScan => '扫描内核残留';

  @override
  String get kernelResidualScanDescription => '只读扫描已知内核文件和目录，确认后才会备份清理';

  @override
  String get kernelUpdateCheckOnStartup => '启动时检查内核更新';

  @override
  String get kernelUpdateCheckOnStartupDescription => '当前仓库出现安装内核的新版本时进行提示';

  @override
  String get kernelLatest => '最新';

  @override
  String get kernelScanTitle => '内核残留';

  @override
  String kernelScanSummary(Object cleanable, Object count, Object size) {
    return '发现 $count 项，可清理 $cleanable 项，共 $size';
  }

  @override
  String get kernelResidualOpenSteamTool => 'OpenSteamTool';

  @override
  String get kernelResidualOpenSteamToolDescription =>
      'OpenSteamTool 内核本体、配置或缓存数据';

  @override
  String get kernelResidualSteamTools => 'SteamTools';

  @override
  String get kernelResidualSteamToolsDescription => 'SteamTools 注入 DLL 或插件数据';

  @override
  String get kernelResidualTbBiao => 'TB / BIAO';

  @override
  String get kernelResidualTbBiaoDescription => 'TB / BIAO 或 GreenLuma 注入文件';

  @override
  String get kernelResidualSteamConfig => 'Steam 配置';

  @override
  String get kernelResidualSteamConfigDescription =>
      '可能关闭自动更新或改变 Steam 启动行为的配置';

  @override
  String get kernelResidualInfo => '信息';

  @override
  String get kernelResidualWarning => '警告';

  @override
  String get kernelResidualHigh => '高风险';

  @override
  String get kernelResidualCanClean => '可清理';

  @override
  String get kernelResidualReportOnly => '仅报告';

  @override
  String get kernelResidualDirectory => '目录';

  @override
  String get kernelResidualFile => '文件';

  @override
  String get kernelResidualBackupAndClean => '备份并清理';

  @override
  String get kernelResidualRescan => '重新扫描';

  @override
  String get kernelResidualNoResults => '未发现已知内核残留';

  @override
  String get kernelResidualSelectCleanable => '选择可清理项';

  @override
  String kernelResidualCleanupCompleted(Object count) {
    return '已备份并清理 $count 项残留';
  }

  @override
  String kernelResidualCleanupPartial(Object deleted, Object failed) {
    return '已清理 $deleted 项，失败 $failed 项';
  }

  @override
  String get kernelTomlPreviewTitle => '下载适配数据';

  @override
  String get kernelBuildId => '构建 ID';

  @override
  String get kernelClientSha => 'steamclient64 SHA256';

  @override
  String get kernelUiSha => 'steamui SHA256';

  @override
  String get kernelTomlFiles => '将下载以下适配文件';

  @override
  String get kernelStartFetch => '开始下载';

  @override
  String get kernelTomlResults => '适配数据下载结果';

  @override
  String get kernelTomlReady => '已下载';

  @override
  String get kernelTomlNoUpstream => '上游暂无';

  @override
  String get kernelTomlFailed => '下载失败';

  @override
  String get kernelNoUpdate => '没有可用更新';

  @override
  String get injectionEntry => '注入入口';

  @override
  String get primaryInjectionEntry => '主注入入口';

  @override
  String get backupInjectionEntry => 'xinput1_4.dll 备用入口';

  @override
  String get selectAnOutputFolder => '请选择输出文件夹。';

  @override
  String get chooseFilesToConvert => '请至少选择一个要转换的文件。';

  @override
  String get noSupportedFilesFound => '没有找到受支持的 Lua、VDF 或 ACF 文件。';

  @override
  String convertedFileCount(String count) {
    return '已转换 $count 个文件。';
  }

  @override
  String get conversionOptions => '转换参数';

  @override
  String fileCount(String count) {
    return '已选择 $count 个文件';
  }

  @override
  String get noFilesSelected => '尚未选择文件';

  @override
  String get chooseLuaVdfOrAcfFiles => '选择 Lua、VDF 或 ACF 文件；已存在的输出文件不会被覆盖。';

  @override
  String get chooseFiles => '选择文件';

  @override
  String get notSelected => '尚未选择';

  @override
  String get monitorRunning => '正在监控 Steam 内容请求';

  @override
  String get monitorStopped => '清单监控已停止';

  @override
  String get activityLog => '活动日志';

  @override
  String get enterValidDlcAppIds => '请输入一个或多个有效的 DLC AppID。';

  @override
  String addedDlcCount(String count) {
    return '已添加 $count 个 DLC 条目。';
  }

  @override
  String get removeDlc => '移除 DLC 条目';

  @override
  String removedDlcEntry(String appId) {
    return '已移除 AppID $appId。';
  }

  @override
  String get luaEntries => 'Lua 条目';

  @override
  String diagnosticsSummary(String passed, String total) {
    return '$passed/$total 项检查通过';
  }

  @override
  String get missing => '缺失';

  @override
  String get noDiagnosticsFound => '没有可用的诊断项。';

  @override
  String get diagnosticsFooter => '诊断只读取已配置路径，不会修改 Steam 文件。';

  @override
  String get applicationFolders => '应用目录';

  @override
  String get applicationFoldersFooter => '日志与备份都保存在应用数据目录中；打开目录不会修改其中内容。';

  @override
  String get openLogsAndBackups => '打开日志与备份目录';

  @override
  String get luaDlcCurrentTitle => '当前 Lua';

  @override
  String get luaDlcSteamCmdSource => 'SteamCMD';

  @override
  String get luaDlcSharedDepot => '共用本体内容';

  @override
  String luaDlcUnusedSeparateDepots(String ids) {
    return '未使用独立仓库：$ids';
  }

  @override
  String get luaDlcSeparateDepotUnused => '独立仓库未使用';

  @override
  String get luaDlcDepotUnknown => '仓库待确认';

  @override
  String luaDlcSeparateDepots(String ids) {
    return '独立仓库：$ids';
  }

  @override
  String get luaDlcSeparateNeedsKeySource => '独立仓库：请选择带有对应密钥的内容源';

  @override
  String luaDlcMissingDepotKeys(String ids) {
    return '缺少仓库密钥：$ids';
  }

  @override
  String luaDlcMissingKeyCount(int count) {
    return '缺少 $count 个密钥';
  }

  @override
  String get contentImportDepotRecords => '仓库记录';

  @override
  String get contentImportSteamCmdComparison => 'SteamCMD DLC 对照';

  @override
  String get contentImportSteamCmdMissingDlc => 'SteamCMD 已列出，Lua 中未配置';

  @override
  String get contentImportSteamCmdDlcUnavailable =>
      'SteamCMD 元数据暂不可用，DLC 与仓库分类尚未完成';

  @override
  String get contentImportNoSteamCmdMissingDlc => 'SteamCMD 列出的 DLC 均已配置到 Lua';

  @override
  String luaDlcSourceLabel(String source) {
    return 'DLC 来源：$source';
  }

  @override
  String get luaDlcNoFile => '此游戏在 Lua 库中没有 Lua 文件。';

  @override
  String get luaDlcCurrentEmpty => '当前 Lua 文件中没有 DLC AppID。';

  @override
  String get luaDlcSourceEmpty => '所选来源没有 DLC 条目。';

  @override
  String get luaDlcSourceChanged => 'Lua 文件已更改，请重新加载后再编辑 DLC。';

  @override
  String get luaDlcHasKey => '已带密钥';

  @override
  String get luaDlcAppIdOnly => '仅 AppID';

  @override
  String get luaDlcApplySourceAgain => '已在 Lua 中，点击使用此来源覆盖';

  @override
  String get luaDlcAddAll => '一键追加';

  @override
  String get luaDlcSupplementKeys => '补充密钥';

  @override
  String get luaDlcKeyLookupComplete => '已完成查询，可用密钥已匹配到 DLC。';

  @override
  String get luaDlcNoChanges => '没有需要保存的 DLC 变更。';

  @override
  String get luaDlcDraftUpdated => 'DLC 修改尚未保存，点击保存后写入 Lua 文件。';

  @override
  String get luaDlcUnsavedTitle => '保存 DLC 修改？';

  @override
  String get luaDlcSaveAndLeave => '保存并退出';

  @override
  String get luaDlcSaveAndReload => '保存并重新加载';

  @override
  String get managePatchesAndLicenses => '应用补丁并管理许可配置。';

  @override
  String get kernelDownloadsAndNetwork => '内核、下载与网络';

  @override
  String get conversionResults => '转换结果';

  @override
  String get versionLabel => '版本';

  @override
  String get platformLabel => '平台';

  @override
  String get updatedLabel => '更新日期';

  @override
  String get fileSizeLabel => '大小';

  @override
  String get sourceLabel => '来源';

  @override
  String get destinationLabel => '目标位置';

  @override
  String get actionsLabel => '操作';

  @override
  String get lanTransfer => '局域网传输';

  @override
  String get lanTransferDescription => '在局域网内传输游戏和相关文件';

  @override
  String get allowLanTransfers => '允许向此设备传输';

  @override
  String get allowLanTransfersDescription => 'FlSteamLua 打开或驻留托盘时保持加密接收服务运行。';

  @override
  String lanTransferTask(String game) {
    return '传输 $game';
  }

  @override
  String get lanNearbyDevices => '附近设备';

  @override
  String get lanNearbyDevicesDescription =>
      '同一专用网络内的设备会自动出现。未知设备仍需在接收端确认后才能写入文件。';

  @override
  String get lanNoDevices => '没有发现接收设备';

  @override
  String get lanNoDevicesDescription => '在另一台电脑开启接收，或手动添加它的 IP 地址。';

  @override
  String get lanAddDevice => '添加设备';

  @override
  String get lanDeviceAddress => '设备地址';

  @override
  String get lanDeviceAddressHint => '192.168.1.20';

  @override
  String get lanConnectDevice => '连接';

  @override
  String get lanManualDevice => '手动地址';

  @override
  String get lanTrusted => '已信任';

  @override
  String get lanUntrusted => '需要确认';

  @override
  String get lanSendGame => '发送游戏';

  @override
  String get lanChooseDevice => '接收设备';

  @override
  String get lanSendToLan => '局域网发送';

  @override
  String get lanReceiveTransfer => '接收传输';

  @override
  String lanIncomingTransferTitle(String game) {
    return '接收 $game';
  }

  @override
  String lanTransferFromDevice(String device) {
    return '来自 $device';
  }

  @override
  String get lanAccept => '接受';

  @override
  String get lanReject => '拒绝';

  @override
  String get lanRememberDevice => '信任此设备';

  @override
  String get lanAcceptAndRemember => '接受并信任';

  @override
  String get lanContentToTransfer => '传输内容';

  @override
  String get lanOfficialFiles => '官方游戏文件';

  @override
  String get lanModifiedFiles => '已修改的游戏文件';

  @override
  String get lanExtraFiles => '附加文件与 Mod';

  @override
  String get lanLuaAndManifests => 'Lua 与清单';

  @override
  String get lanDepotManifests => '仓库清单';

  @override
  String get lanExtrasWarning => '附加文件可能包含 Mod、补丁或游戏目录内的存档，只选择接收方真正需要的文件。';

  @override
  String get lanNoManifestWarning => '没有找到本地仓库清单，无法自动识别官方文件，所有游戏文件都需要手动选择。';

  @override
  String get lanNetworkSpeed => '网络';

  @override
  String get lanDiskWriteSpeed => '磁盘写入';

  @override
  String get lanDownloadProgress => '正在下载数据';

  @override
  String get lanUploadProgress => '正在发送数据';

  @override
  String get lanInstallProgress => '正在写入文件';

  @override
  String lanNetworkTransferred(String bytes) {
    return '实际网络传输：$bytes';
  }

  @override
  String get lanPeakSpeed => '峰值';

  @override
  String get lanProgress => '正在传输游戏数据';

  @override
  String get lanRemainingTime => '预计剩余时间';

  @override
  String get lanPause => '暂停传输';

  @override
  String get lanPaused => '已暂停';

  @override
  String get lanResume => '恢复传输';

  @override
  String get lanRetryTransfer => '重试传输';

  @override
  String get lanCancelTransfer => '取消传输';

  @override
  String get lanWaitingApproval => '等待接收方确认';

  @override
  String get lanWaitingSteam => '等待关闭 Steam 后安装';

  @override
  String get lanWaitingSteamNotice =>
      '文件已接收并校验完成。请在这台电脑上退出 Steam（包括托盘），随后会自动安装。发送方已完成任务，无需继续等待。';

  @override
  String get lanSendCompleted => '发送已完成';

  @override
  String get lanSendCompletedNotice =>
      '接收方已收齐并校验文件。后续安装将在接收方独立进行，你可以退出 FlSteamLua。';

  @override
  String get lanCompleted => '已完成';

  @override
  String get lanFailed => '失败';

  @override
  String get lanActiveTransfer => '当前传输';

  @override
  String get lanRecentTransfers => '最近传输';

  @override
  String get lanHistoryEmpty => '完成的传输会显示在这里。';

  @override
  String get lanClearHistory => '清除记录';

  @override
  String get lanRemoveHistoryRecord => '移除此记录';

  @override
  String get lanDestinationLibrary => '目标 Steam 库';

  @override
  String get lanSteamRestartNotice => 'FlSteamLua 会立即识别游戏；Steam 需要重启后刷新已安装列表。';

  @override
  String get lanForgetDevice => '忘记设备';

  @override
  String get lanDeviceFingerprint => '设备指纹';

  @override
  String get lanReceiveDisabled => '接收已关闭';

  @override
  String get lanReceiveEnabled => '正在等待接收';

  @override
  String get lanTransferSettings => '此电脑';

  @override
  String get lanConnectionSettings => '传输设置';

  @override
  String get lanDeviceName => '设备名称';

  @override
  String get lanDeviceNameRequired => '设备名称不能为空。';

  @override
  String get lanNetworkSettings => '网络设置';

  @override
  String get lanListenPort => '监听端口 (TCP)';

  @override
  String get lanDiscoveryPort => '发现端口 (UDP)';

  @override
  String get lanMulticastAddress => '组播地址';

  @override
  String get lanPortInvalid => '端口必须是 1 到 65535 之间的整数。';

  @override
  String get lanMulticastInvalid =>
      '请输入 IPv4 组播地址（224.0.0.0 至 239.255.255.255）。';

  @override
  String get lanNetworkSettingsDescription =>
      '局域网内设备需要使用相同的发现端口和组播地址。更改网络设置前，请结束所有传输。';

  @override
  String get lanNetworkSettingsBusy => '当前有未结束的传输，暂时无法更改网络设置。请先完成或取消这些传输。';

  @override
  String get lanTransferOptions => '传输选项';

  @override
  String get lanParallelStreams => '并行传输数';

  @override
  String get lanParallelStreamsDescription =>
      '增加并行传输数可提高吞吐量，也可能增加磁盘压力。更改对新任务生效。';

  @override
  String get lanAutoAcceptTrusted => '自动接收可信设备';

  @override
  String get lanAutoAcceptTrustedDescription =>
      '自动接收已记住设备的新传输，其他设备仍需确认。更改对新任务生效。';

  @override
  String get lanReportEnabled => '输出传输报告';

  @override
  String get lanReportEnabledDescription =>
      '立即控制额外的传输计时和性能探针；阶段及周期报告仅显示在任务日志，不生成报告文件。关闭后立即停止额外诊断采样。';

  @override
  String get lanNoLibrary => '没有找到可写的 Steam 库。';

  @override
  String get lanDiskUsage => '磁盘活动';

  @override
  String get lanGameFiles => '游戏文件';

  @override
  String get lanPreparing => '正在准备文件';

  @override
  String lanCalculatingFileDifferences(Object file) {
    return '正在计算文件差异：$file';
  }

  @override
  String get lanPatchedCandidateHint => '准备阶段只标记明显大小差异；开始传输后才计算实际摘要。';

  @override
  String get lanFileSizeDiffers => '文件大小不同';

  @override
  String get lanContentDiffers => '内容可能不同';

  @override
  String get lanPatchedFiles => '补丁文件';

  @override
  String get lanVerifying => '正在校验文件';

  @override
  String get lanCommitting => '正在安装游戏';

  @override
  String get lanCancelled => '已取消';

  @override
  String get lanSelectDestinationDescription => '选择一个已注册且空间充足的 Steam 库。';

  @override
  String get lanNoSelectedFiles => '没有选择文件';

  @override
  String get lanRefreshDevices => '刷新设备';

  @override
  String get lanChunkProgress => '块进度';

  @override
  String get lanCachedChunks => '缓存命中块';

  @override
  String get lanChunkCache => '传输暂存';

  @override
  String get lanChunkCacheDescription => '保留未完成的游戏传输数据，供断点续传使用。';

  @override
  String get lanClearChunkCache => '清理传输暂存';

  @override
  String get lanClearChunkCacheConfirmation => '清理未完成的传输数据？清理后恢复这些任务需要重新传输。';

  @override
  String get lanChunkCacheCleared => '传输暂存已清理。';

  @override
  String get lanManualAddressInvalid => '请输入有效的 IPv4 地址或主机名。';

  @override
  String get more => '更多';

  @override
  String get screenshots => '游戏截图';

  @override
  String get previewImage => '预览图片';

  @override
  String get previousImage => '上一张';

  @override
  String get nextImage => '下一张';

  @override
  String get selectAll => '全选';

  @override
  String get contentPreview => '内容预览';

  @override
  String get updateChangelog => '更新日志';

  @override
  String get versionPinned => '版本已固定';

  @override
  String get clearDownloadedManifests => '清除 Steam 清单缓存';

  @override
  String clearDownloadedManifestsDescription(String game) {
    return '清除“$game”在各个 Steam 库 depotcache 中的全部相关清单文件？Lua 配置不会被修改。';
  }

  @override
  String downloadedManifestsCleared(String count) {
    return '已清除 $count 个 Steam 清单文件。';
  }

  @override
  String get noDownloadedManifests => 'Steam depotcache 中没有找到此游戏的清单文件。';

  @override
  String get luaDirectories => 'Lua 目录';

  @override
  String get addLuaDirectory => '添加 Lua 目录';

  @override
  String get luaDirectoryAlreadyAdded => '此目录已在列表中。';

  @override
  String get defaultLuaWriteDirectory => '默认写入';

  @override
  String get luaDirectoriesSaved => 'Lua 目录已保存到内核配置，游戏库已刷新。';

  @override
  String get coreLuaDirectory => '固定目录';

  @override
  String get remove => '移除';

  @override
  String get configurationEnabled => '配置已启用';

  @override
  String get cloudPluginCache => '插件中转缓存';

  @override
  String get cloudFolderRepository => '文件夹仓库';

  @override
  String get cloudRepositoryGroup => '仓库';

  @override
  String get cloudLastSaved => '上次存档';

  @override
  String get cloudConfigurationSavedRestart => '配置已保存，下次启动 Steam 时生效。';

  @override
  String get cloudConfigurationRestartDescription => '此设置在 Steam 启动时加载。';

  @override
  String get cloudMetadataSync => '成就与时长同步';

  @override
  String get cloudSyncAchievements => '同步成就与统计';

  @override
  String get cloudAchievementSyncMode => '成就上传格式';

  @override
  String get cloudAchievementSyncJson => 'JSON（默认）';

  @override
  String get cloudAchievementSyncBinary => '二进制（stats.bin）';

  @override
  String get cloudAchievementSyncJsonDescription =>
      'JSON 将成就与统计保存在账户汇总中，不携带完整成就定义。';

  @override
  String get cloudAchievementSyncBinaryDescription =>
      '二进制按游戏将成就、统计及已有定义保存到 stats.bin；源电脑缺失的定义无法随之同步。';

  @override
  String get cloudAchievementSyncModeDescription =>
      '重启 Steam 后用于此后的上传，下载按各游戏云端记录的格式读取。两种格式都会合并已解锁成就；游玩时长仍保存在账户 JSON 中，按设备合并。尚未重新上传的游戏保持不变；二进制上传成功后，会替换该游戏在 JSON 中的成就记录。';

  @override
  String get cloudAchievementSyncModeInvalid => '成就同步格式无效，应为 json 或 binary。';

  @override
  String get cloudSyncPlaytime => '同步游玩时长';

  @override
  String get cloudRepositoryDescription =>
      '这里管理 CloudRedirect 仓库与缓存。导出保留哈希对象及元数据；游戏存档恢复由 Steam 内的插件同步完成。';

  @override
  String get manifestConfigurationSaved =>
      '清单请求码配置已保存。重启 Steam 应用脚本切换；自定义与本地代理模式需保持本应用运行。';

  @override
  String get kernelChannelDescription => '保存后，内核自动获取和手动下载将使用此数据来源。已有缓存继续使用。';

  @override
  String get onlineFixRealAppIdDescription =>
      '支线内核可在黑屏或加载异常时尝试保留真实 AppID；需要 Spacewar AppID 的游戏继续使用上方参数。';

  @override
  String get luaPresenceDescription =>
      '控制 Lua 游戏的好友广播，不改变 Steam 全局隐私。需要支持 presence 配置的支线内核；停更主线不支持此项。';

  @override
  String get customLuaDirectories => '自定义目录';

  @override
  String get noCustomLuaDirectories => '暂无自定义目录';

  @override
  String get luaDirectoriesSort => '目录排序';

  @override
  String get currentSteamLoginAccount => '当前 Steam 登录账号';

  @override
  String get ticketOwnerAccount => '票据所属账号';

  @override
  String get cachedAuthorizationIdentity => '此游戏缓存的授权身份';

  @override
  String get ticketCwMetadata => 'CW 格式信息';

  @override
  String get ticketSourceFormat => '授权文件格式';

  @override
  String ticketSourceCw(String version) {
    return 'CloudRedirect CW $version';
  }

  @override
  String get ticketValidity => 'ETicket 有效期';

  @override
  String ticketTimeRange(String created, String expires) {
    return '$created 起 · $expires 到期';
  }

  @override
  String ticketRemaining(String time) {
    return 'ETicket 剩余 $time';
  }

  @override
  String get ticketRemainingLabel => 'ETicket 剩余有效期';

  @override
  String get ticketExpiredLabel => 'ETicket 已过期';

  @override
  String ticketExpired(String expires) {
    return '该 ETicket 已于 $expires 到期。票据仍可导入，但能否完成授权需要实际启动游戏验证。';
  }

  @override
  String get ticketCwDecryptFailed => '无法解密 CW 文件。文件可能已损坏或使用了不兼容的加密格式。';

  @override
  String get ticketCwUnsupportedVersion => '不支持此 CW 文件的版本。';

  @override
  String get ticketCwInvalidFile => 'CW 文件格式无效，缺少或无法校验 AppID、SteamID 与票据数据。';

  @override
  String get exportCwTicket => '导出为 CW 文件';

  @override
  String get ticketExportFormat => '提取文件格式';

  @override
  String get ticketFormatTxt => 'TXT 明文';

  @override
  String get ticketFormatCw => 'CW 加密';

  @override
  String get ticketExtractionFormatDescription =>
      'TXT 便于查看；CW 使用 AES-256 加密，供兼容工具导入。获取 ETicket 后立即开始计时，有效期为 30 分钟。';

  @override
  String get ticketIdentityNotSet => '未设置';

  @override
  String get ticketAccountUnavailable => '未登录或暂无法读取';

  @override
  String get applyTicketPreserveIdentity => '应用票据，保留现有身份';

  @override
  String get ticketIdentityAction => '授权身份处理';

  @override
  String get ticketIdentityPreserve => '保留现有缓存身份';

  @override
  String get ticketIdentityPreserveDescription => '只替换两张票据，不修改注册表中的 SteamID。';

  @override
  String syncAuthorizationIdentity(String steamId) {
    return '同时将授权身份设为 $steamId';
  }

  @override
  String get ticketIdentityClear => '清除缓存授权身份';

  @override
  String get ticketIdentityClearDescription =>
      '删除注册表中的 SteamID，让内核根据本次票据确定身份。这可能影响按 SteamID 分目录的存档。';

  @override
  String get ticketIdentitySaveWarning => '修改授权身份可能影响按 SteamID 分目录的游戏存档。';

  @override
  String get ticketCachedIdentityWarning =>
      '缓存授权身份与票据所属账号不一致。保留现有身份可能影响授权；是否完成授权需要实际启动游戏验证。';

  @override
  String get ticketIdentityWarningLabel => '身份差异';

  @override
  String get ticketApplyBackupDescription =>
      '应用前加密备份旧 AppTicket、ETicket 和 SteamID。默认只替换两张票据。';

  @override
  String get ticketWrittenVerified => '票据已写入并校验';

  @override
  String get restorePreApplyCredentials => '恢复操作前凭据';

  @override
  String get ticketRestoreCompleteSet =>
      '恢复此备份中的两张票据和 SteamID；原本不存在的值会删除。关联 Lua 也会恢复，当前凭据另存为加密备份。';

  @override
  String get ticketCredentialsRestored => '应用前凭据已整组恢复并校验';

  @override
  String get ticketLuaCleanup => 'Lua 中待移除的票据语句';

  @override
  String ticketLuaRemovalCount(String count) {
    return '发现 $count 条旧票据语句';
  }

  @override
  String get ticketLuaCleanupDescription => '本次确认将先备份 Lua，再移除以上语句，避免核心热加载旧票据。';

  @override
  String get ticketStopSteamForLua => '为避免 Lua 热加载覆盖凭据，确认后将先退出 Steam；完成后可手动重启。';

  @override
  String get ticketPreviewChanged => '凭据已在预览后改变，请重新确认。';

  @override
  String get ticketLuaChanged => 'Lua 已在预览或备份后改变，未覆盖当前文件。请重新检查。';

  @override
  String get ticketInvalidBackup => '凭据备份格式无效。';

  @override
  String get ticketWriteNotVerified => '凭据读回校验失败，已尝试恢复原值。';

  @override
  String get ticketRollbackIncomplete => '操作失败且未能完整回滚，请使用加密备份恢复整组凭据与 Lua。';

  @override
  String get ticketOperationBusy => '另一项凭据操作尚未完成。';

  @override
  String get ticketLuaManualCleanup =>
      'Lua 中票据调用不是可直接移除的独立语句，请先在 Lua 编辑器处理后再应用。';

  @override
  String get copyAchievementsHint => '只复制本地缓存文件，不会迁移已解锁的成就。';

  @override
  String get lanRememberDeviceHint => '记住此设备，每次接收前仍会确认安装位置。';

  @override
  String get noInstalledGamesToTransfer => '没有可传输的已安装游戏';

  @override
  String get installGameBeforeTransfer => '先安装游戏，再刷新游戏库。';

  @override
  String get noAdditionalFiles => '没有附加文件';

  @override
  String sourceNeedsConfiguration(String name) {
    return '$name · 未配置';
  }

  @override
  String get configureManifestSource => '配置所选清单来源';

  @override
  String sourceTestPassed(String name) {
    return '$name 测试通过。';
  }

  @override
  String get fileWillBeBackedUpAndReplaced => '将备份并替换';

  @override
  String get fileExistsChooseReplace => '文件已存在，请确认是否备份并替换';

  @override
  String luaImportReady(String game) {
    return '已将“$game”的配置写入 Lua 库，可前往 Steam 安装。';
  }

  @override
  String get httpsUrlRequired => '请输入有效的 HTTPS 地址。';

  @override
  String get subscriptionAutoUpdateScope => '适用于所有数据库源，按各自的更新间隔执行。';

  @override
  String get subscriptionIntervalDescription => '间隔为 0 时仅手动更新。自动更新需要开启上方开关。';

  @override
  String get sourceOutputType => '获取内容';

  @override
  String get sourceArchiveOutput => '清单压缩包';

  @override
  String get sourceCredentialHint => '前往来源网站登录，在账号设置中获取此凭据。';

  @override
  String get sourceOutputHint => 'Lua 获取配置文本；清单压缩包获取来源提供的文件包。';

  @override
  String get sourceProviderHint => '选择该服务使用的清单来源。';

  @override
  String get sourceGameNameHint => '仅用于来源服务记录，可以留空。';

  @override
  String get sourceDepotManifestHint =>
      'Depot ID 与 Manifest ID 配套填写；留空时尝试按游戏获取。';

  @override
  String get openSourceWebsite => '打开来源网站';

  @override
  String get luaDirectoryRemoved => '已移除目录配置，目录内的文件保留。';

  @override
  String get undo => '撤销';

  @override
  String get bearerToken => '访问令牌';

  @override
  String fillRequiredFields(String fields) {
    return '请填写：$fields。';
  }

  @override
  String get cloudAddressInvalid => '请输入完整的 HTTPS 地址；使用 HTTP 时需开启“允许 HTTP”。';

  @override
  String get cloudTimeoutInvalid => '超时应为 0–300 秒。';

  @override
  String get connectionFailedRetry => '连接未完成，请检查网络后重试。';

  @override
  String get repositoryRequestRateLimited => '仓库请求已达到访问频率上限，请稍后重试。';

  @override
  String get fileOperationFailedHint => '文件操作未完成，请检查目录权限、磁盘空间及文件占用。';

  @override
  String get remoteCredentialsRejected => '远端拒绝访问，请检查账号凭据和目录权限。';

  @override
  String get remoteLocationMissing => '远端位置不存在，请检查配置的地址或目录。';

  @override
  String get remoteOperationFailedHint => '远端操作未完成，请检查连接或查看详情。';

  @override
  String get invalidInputHint => '内容格式不正确，请检查填写项或导入文件。';

  @override
  String get operationFailedDetails => '操作未完成，可查看详情了解原因。';

  @override
  String get steamLocalSave => 'Steam 本地存档';

  @override
  String selectBackupProvider(String provider) {
    return '此备份包含 $provider 的远端数据，请先切换到该存储类型。';
  }

  @override
  String get steamUpdateChecks => 'Steam 更新检查';

  @override
  String get steamForcedUpdates => 'Steam 强制更新';

  @override
  String get blockedSetting => '已阻止';

  @override
  String get allowedSetting => '已允许';

  @override
  String get confirmApplyTickets => '确认应用票据';

  @override
  String get reviewExtractedTickets => '查看并应用此票据';

  @override
  String get extractTrainerBeforeBinding => '压缩包需先解压，再选择修改器程序绑定游戏。';

  @override
  String get testAndUpdateSubscription => '测试并更新密钥订阅';

  @override
  String get cloudOperationBusy => '请等待当前存档操作完成。';

  @override
  String get cloudInvalidBackup => '备份记录无效。';

  @override
  String get cloudBackupChecksumFailed => '备份校验失败，未写入存档。';

  @override
  String get cloudPinnedBackup => '请先取消固定再删除备份。';

  @override
  String get cloudInvalidRetention => '保留数量和容量必须为非负整数。';

  @override
  String get cloudBackupTargetUnknown => '此备份缺少存储身份，不能恢复到远程仓库。';

  @override
  String get cloudBackupTargetChanged => '存储位置或账号已变化，请重新选择并检查目标。';

  @override
  String get cloudSyncActiveOnly => '先将此存储设为同步目标，才能拉取到插件缓存。';

  @override
  String get cloudSteamMustStop => '请关闭 Steam 和游戏后继续。';

  @override
  String get cloudInstallPluginFirst => '请先安装 CloudRedirect 插件。';

  @override
  String get cloudSyncMetadataMissing => '仓库缺少有效的同步元数据。';

  @override
  String get cloudSyncNotVerified => '核心未确认同步完成。已保留操作前备份，请检查任务记录。';

  @override
  String get cloudCurrentStorage => '当前核心配置';

  @override
  String get cloudFolderAbsolute => '请选择绝对路径的存档目录。';

  @override
  String get cloudCredentialsRequired => '请填写所选认证方式需要的凭据。';

  @override
  String get cloudUnknownStorage => '存储类型无效。';

  @override
  String get cloudProviderUnavailable => '不可用';

  @override
  String get cloudSwitchProviderHint => '该提供商不可用，请切换到可用的提供商后再启用存档重定向。';

  @override
  String get cloudSwitchProviderHintShort => '当前提供商不可用，请切换存储。';

  @override
  String get cloudStorageUnavailableHint => '存储类型无效，请切换存储。';

  @override
  String get cloud760UnavailableHint => '插件不支持 Steam 760，请更新插件或切换存储。';

  @override
  String get cloudAuthorizeFirst => '请先在此表单中登录授权。';

  @override
  String get cloudAccountLookupFailed => '无法读取授权账号身份。';

  @override
  String get cloudWriteProbeFailed => '测试文件回读校验失败。';

  @override
  String get cloudStorageNameRequired => '请输入存储名称。';

  @override
  String get cloudActiveStorageDelete => '当前同步目标不能删除，请先切换目标。';

  @override
  String get cloudDisableBeforeDisconnect => '请先停用重定向，再断开当前目标。';

  @override
  String get cloudStorages => '存储管理';

  @override
  String get cloudAddStorage => '添加存储';

  @override
  String get cloudStorageName => '存储名称';

  @override
  String get cloudActivate => '设为同步目标';

  @override
  String cloudActivateConfirm(String name) {
    return '将“$name”设为同步目标？下次启动 Steam 时生效。';
  }

  @override
  String get cloudActiveTarget => '同步目标';

  @override
  String get cloudBrowse => '浏览存档';

  @override
  String get cloudBrowsing => '正在浏览';

  @override
  String get cloudDuplicate => '复制配置';

  @override
  String get cloudSortStorages => '存储排序';

  @override
  String get cloudStorageSaved => '存储已保存';

  @override
  String get cloudStorageRemoved => '移除本地配置及凭据，远程文件保留。';

  @override
  String get cloudStorageActivated => '同步目标已更新；下次 Steam 启动时生效。';

  @override
  String get cloudTestRead => '测试读取';

  @override
  String get cloudTestWrite => '测试写入与清理';

  @override
  String get cloudTestWriteHint => '会创建临时测试文件，回读校验后删除。';

  @override
  String get cloudReadVerified => '读取已验证';

  @override
  String get cloudWriteVerified => '读写已验证';

  @override
  String get cloudNotTested => '尚未测试';

  @override
  String get cloudDiscardDraft => '放弃未保存的更改？';

  @override
  String get cloudPendingRestart => '待 Steam 重启';

  @override
  String get cloudCoreMissing => '核心或加载入口未就绪';

  @override
  String get cloudNotRuntimeVerified => '尚未验证运行状态';

  @override
  String get cloudLastChecked => '最近检查';

  @override
  String get cloudAllAccounts => '全部账号';

  @override
  String get cloudAccountFilter => '账号筛选';

  @override
  String get cloudLocationFilter => '位置筛选';

  @override
  String get cloudAllLocations => '全部位置';

  @override
  String get cloudDetails => '存档详情';

  @override
  String get cloudLoadFiles => '查看文件清单';

  @override
  String get cloudPull => '拉取到插件缓存';

  @override
  String get cloudPullHint => '由 CloudRedirect 拉取所选游戏；先备份现有缓存。完成后仍需启动游戏验证读取。';

  @override
  String get cloudSyncVerified => '核心同步已完成，缓存元数据已校验';

  @override
  String get cloudCompare => '比较本地与远端清单';

  @override
  String get cloudLocalOnly => '仅本地';

  @override
  String get cloudRemoteOnly => '仅远程';

  @override
  String get cloudChangedFiles => '内容不同';

  @override
  String get cloudManifestEqual => '文件内容一致';

  @override
  String get cloudCompareHint => '按文件内容与大小比较，忽略修改时间差异。';

  @override
  String get cloudExportRepository => '导出仓库副本';

  @override
  String get cloudExportHint => '导出哈希对象与元数据，目标目录必须为空。';

  @override
  String get cloudPreOperationBackup => '操作前自动备份';

  @override
  String get cloudConfirmOperation => '确认存档操作';

  @override
  String get cloudStopAndContinue => '关闭 Steam 并继续';

  @override
  String get cloudBackupDetails => '备份详情';

  @override
  String get cloudBackupNote => '备注';

  @override
  String get cloudBackupPinned => '固定保留';

  @override
  String get cloudVerifyBackup => '校验备份';

  @override
  String get cloudBackupVerified => '备份校验通过';

  @override
  String get cloudRetention => '清理备份';

  @override
  String get cloudRetentionCount => '每游戏保留份数';

  @override
  String get cloudRetentionSize => '每游戏容量上限（MiB）';

  @override
  String get cloudRetentionHint => '0 表示不限；固定备份不参与清理。确认清单后才删除。';

  @override
  String get cloudNothingToClean => '没有待清理的备份';

  @override
  String get cloudBackupManual => '手动备份';

  @override
  String get cloudBackupBeforeDelete => '删除前';

  @override
  String get cloudBackupBeforeRestore => '恢复前';

  @override
  String get cloudBackupBeforeUpload => '上传前';

  @override
  String get cloudBackupBeforeSync => '拉取前';

  @override
  String get cloudDestination => '目标位置';

  @override
  String get cloudRepositoryCopy => '复制到同步目标';

  @override
  String get cloudGameAccount => '游戏 / 账号';

  @override
  String get cloudTargetChangedDuringOperation => '操作期间目标发生变化，已停止。';

  @override
  String get cloudExportNotEmpty => '请选择空目录；现有文件未被覆盖。';

  @override
  String get cloudNoRestoreTargets => '备份没有可恢复的位置。';

  @override
  String get cloudRestartForSettings => '设置已保存，运行状态需在 Steam 重启后确认。';

  @override
  String get cloudLoadFailed => '云存档加载失败';

  @override
  String get cloudDisconnectConfirm => '移除此存储的本地授权凭据；远程文件保留。';

  @override
  String get cloudNoFiles => '没有文件';

  @override
  String get steamVersionTitle => 'Steam 版本管理';

  @override
  String get steamVersionDescription => '下载、安装和回退 Steam 客户端';

  @override
  String get steamVersionBusy => '请等待当前版本操作完成。';

  @override
  String get steamVersionInvalidCatalog => '版本清单无效或不完整。';

  @override
  String get steamVersionManifestMismatch => '清单的架构或版本与请求不符。';

  @override
  String get steamVersionInvalidFilter => '日期使用 YYYYMMDD，起始日期不能晚于结束日期。';

  @override
  String steamVersionDownloading(String file) {
    return '正在下载并校验 $file';
  }

  @override
  String steamVersionDownloadProgress(
    String file,
    String received,
    String total,
  ) {
    return '$file · $received/$total 字节';
  }

  @override
  String get steamVersionRangeInvalid => '服务器返回的续传范围不匹配。';

  @override
  String get steamVersionChecksumFailed => '文件大小或 SHA-256 校验失败。';

  @override
  String steamVersionPackageInvalid(String file) {
    return '包缺失或校验失败：$file';
  }

  @override
  String get steamVersionSameImport => '该目录已在版本下载库中。';

  @override
  String get steamVersionStaging => '正在临时目录安装并核对版本';

  @override
  String get steamVersionInstallUnverified => '未能确认目标版本安装完成；未应用到 Steam。';

  @override
  String get steamVersionLinkedPath => '版本文件中包含不支持的链接。';

  @override
  String steamVersionApplying(String current, String total) {
    return '正在应用客户端文件 $current/$total';
  }

  @override
  String get steamVersionTargetRequired =>
      '请选择含 steam.exe 的 Steam 目录，或用于全新安装的空目录。';

  @override
  String get steamVersionInvalidBackup => '客户端备份无效。';

  @override
  String get steamVersionBackupTargetChanged => '此备份属于其他 Steam 目录。';

  @override
  String get steamVersionLatest => '同步官方最新';

  @override
  String get steamVersionHistory => '更新历史索引';

  @override
  String get steamVersionImport => '导入已下载版本';

  @override
  String get steamVersionCurrent => '当前客户端';

  @override
  String get steamVersionUnknown => '尚未识别版本';

  @override
  String get steamVersionTarget => '安装目录';

  @override
  String get steamVersionEmpty => '没有已缓存的版本';

  @override
  String get steamVersionOfficial => '官方 CDN';

  @override
  String get steamVersionArchive => 'Wayback 存档';

  @override
  String get steamVersionLocal => '本地导入';

  @override
  String get steamVersionPackages => '客户端包';

  @override
  String get steamVersionReady => '已下载';

  @override
  String steamVersionPartial(String current, String total) {
    return '已下载 $current/$total 个包';
  }

  @override
  String get steamVersionDownload => '下载并校验';

  @override
  String get steamVersionVerify => '重新校验下载';

  @override
  String get steamVersionInstall => '安装此版本';

  @override
  String get steamVersionInstallHint =>
      '先在临时目录完成离线安装；替换前备份客户端文件，失败时恢复。游戏、账号配置、Lua 和插件保留。更新行为沿用“设置 → Steam 更新控制”。';

  @override
  String get steamVersionInstalled => '客户端文件已应用并核对版本；请启动 Steam 验证运行。';

  @override
  String get steamVersionDeleteDownload => '删除本地下载包，保留版本目录记录和客户端备份。';

  @override
  String get steamVersionBackups => '客户端备份';

  @override
  String get steamVersionRestoreHint => '恢复该次操作前的客户端文件；先备份当前状态。';

  @override
  String get steamVersionArchitecture => '客户端架构';

  @override
  String get steamVersionStartDate => '起始日期';

  @override
  String get steamVersionEndDate => '结束日期';

  @override
  String get steamVersionHistoryLimit => '最多获取清单数';

  @override
  String get steamVersionHistoryHint => '历史文件可能未被完整存档；只有所有包通过校验后才能安装。';

  @override
  String get steamVersionRefreshLocal => '刷新本机状态';

  @override
  String get steamVersionStartSteam => '启动 Steam';

  @override
  String get steamVersionDetails => '版本详情';

  @override
  String get steamVersionDownloadedVerified => '所有客户端包已通过校验';

  @override
  String get steamVersionStopSteam => '关闭 Steam 后继续安装';

  @override
  String get steamVersionBackupBefore => '操作前自动备份客户端文件';

  @override
  String get steamVersionWaybackSettings => 'Wayback 与缓存';

  @override
  String get steamVersionWaybackAddress => 'Wayback 地址';

  @override
  String get steamVersionWaybackHint =>
      '默认使用 web.archive.org，可填写自定义 Wayback 地址。';

  @override
  String get steamVersionWaybackInvalid => '请输入不含账号信息、查询参数的完整 HTTPS 地址。';

  @override
  String steamVersionCacheHit(String stamp) {
    return '复用历史清单缓存：$stamp';
  }

  @override
  String steamVersionCacheSaved(String stamp) {
    return '历史清单已缓存：$stamp';
  }

  @override
  String get steamVersionCacheHint =>
      '内置目录提供首次可选版本。刷新版本库会发现新增版本；历史索引缓存 24 小时，选中版本的包清单按需获取并保存。';

  @override
  String get steamVersionForceHistory => '强制刷新历史索引';

  @override
  String get steamVersionWaybackDefault => '恢复默认地址';

  @override
  String get steamVersionRefreshCatalog => '刷新版本库';

  @override
  String get steamVersionBuiltin => '内置版本目录';

  @override
  String get steamVersionManifestPending => '待获取清单';

  @override
  String get steamVersionLoadManifest => '获取版本清单';

  @override
  String steamVersionSnapshot(String date) {
    return '历史快照 $date';
  }

  @override
  String get supportAuthor => '支持作者';

  @override
  String get supportAuthorThanks => '请作者喝杯咖啡，感谢你对 FlSteamLua 的支持。';

  @override
  String get feedbackGroup => '加入反馈群';

  @override
  String get feedbackGroupHint => '在 QQ 中搜索此群号，加入交流并反馈问题。';

  @override
  String get copyGroupNumber => '复制群号';

  @override
  String get groupNumberCopied => '群号已复制';

  @override
  String get wechatPay => '微信支付';

  @override
  String get alipay => '支付宝';

  @override
  String get availableUpdates => '可用更新';

  @override
  String applicationUpdateAvailable(String version) {
    return 'FlSteamLua $version 可更新';
  }

  @override
  String kernelUpdateNotification(String version) {
    return '内核 $version 可更新';
  }

  @override
  String get viewChangelogHistory => '查看历史更新日志';

  @override
  String get gamePatches => '游戏补丁';

  @override
  String get acquirePatches => '获取补丁';

  @override
  String get localPatches => '本地补丁';

  @override
  String get launchPatches => '启动补丁';

  @override
  String get patchCatalogSource => '补丁目录';

  @override
  String get patchSource => '补丁来源';

  @override
  String get patchRelatedTools => '相关工具';

  @override
  String get patchUnbound => '待绑定';

  @override
  String patchBindConfirmation(String patch, String game, String appId) {
    return '将“$patch”绑定至 $game（AppID $appId）？请先核对来源说明。';
  }

  @override
  String get patchImport => '导入文件包';

  @override
  String get patchRemoveDownload => '删除下载';

  @override
  String get patchRemoveDownloadConfirmation => '删除这份托管下载文件？已安装文件及其恢复快照将保留。';

  @override
  String get patchNotDirectlyInstallable => '可下载和管理此文件，当前不能直接安装。';

  @override
  String get patchNoGameDownloads => '选择游戏以浏览对应补丁目录。本地及待绑定文件仍可在“本地补丁”中管理。';

  @override
  String get patchCatalogFailed => '补丁目录加载失败。';

  @override
  String get patchTargetBuild => '补丁目标 Build';

  @override
  String get patchUnknownCompatibility => '兼容性未知，请确认文件包适用于此游戏。';

  @override
  String get patchArchiveRoot => '包内根目录';

  @override
  String get patchArchiveRootHint => '留空时保留包内层级；联机补丁会根据现有游戏文件匹配安装位置。';

  @override
  String get patchInstallOptions => '安装选项';

  @override
  String get patchPreview => '预览文件变更';

  @override
  String patchPathMapping(String source, String target) {
    return '$source → $target';
  }

  @override
  String get patchPackageRoot => '文件包根目录';

  @override
  String get patchWillRemoveFiles => '将删除的文件';

  @override
  String get patchWillRestoreFiles => '将恢复的文件';

  @override
  String get patchWillReapplyFiles => '将重放的其他补丁文件';

  @override
  String get patchWillPreserveFiles => '将保留的已修改文件';

  @override
  String get patchAffectedInstallations => '受影响的已安装补丁';

  @override
  String get patchRestoreIncomplete =>
      '部分文件因原件备份缺失、文件被修改或游戏 Build 变化而保留。如需恢复原文件，请使用游戏文件校验。';

  @override
  String get patchRecoveryRequired => '补丁恢复未完成';

  @override
  String get patchRecoveryRetry => '重试恢复';

  @override
  String get patchAlreadyInstalled => '此文件包版本已安装。';

  @override
  String get patchTargetChanged => '目标游戏已变化，请重新生成安装预览。';

  @override
  String patchDownloadedForGame(String game, String appId) {
    return '$game · AppID $appId';
  }

  @override
  String get patchOnlineFixBindingNotice => '安装前请核对所选游戏名、AppID 和补丁版本。';

  @override
  String get goldbergDeploymentTargets => 'Goldberg 部署位置';

  @override
  String get goldbergConfigurationLocation => '配置位置';

  @override
  String get goldbergRestoreConfiguration => '还原配置';

  @override
  String get goldbergRestoreConfigurationConfirm =>
      '将配置文件还原到使用 FlSteamLua 编辑前的状态？';

  @override
  String goldbergDeployedVersion(String version) {
    return '已部署：$version';
  }

  @override
  String goldbergCachedVersion(String version) {
    return '已下载：$version';
  }

  @override
  String get goldbergSelectTarget => '选择要配置的 Steam API 所在目录。';

  @override
  String get goldbergNoDeployment => '尚未部署到此游戏';

  @override
  String get goldbergPreviewDeployment => '预览部署';

  @override
  String get goldbergNoApiFiles => '游戏目录中未找到 Steam API DLL。';

  @override
  String get goldbergInvalidIds => '请输入正整数 DLC 或 Depot ID，并用逗号或空格分隔。';

  @override
  String get goldbergInvalidJsonDefinitions =>
      'achievements 和 stats 必须是数组，items 和 default_items 必须是 JSON 对象。';

  @override
  String get patchOnlineFixSource => 'OnlineFix';

  @override
  String get cloudPluginRepository => '更新仓库';

  @override
  String get cloudPluginUpstream => '上游原版';

  @override
  String get cloudPluginCommunity => '支持 760 的改版';

  @override
  String get cloudPluginRepositoryHint =>
      'GitHub owner/repository 或 GitHub/Gitee HTTPS 地址';

  @override
  String get cloudPluginSource => '安装来源';

  @override
  String get cloudPluginHash => 'SHA256';

  @override
  String get cloudPluginReplace => '替换已安装的插件？';

  @override
  String cloudGameLabel(int appId) {
    return 'App $appId';
  }

  @override
  String cloudStatsSummary(String playtime, int unlocked, int total) {
    return '$playtime · $unlocked/$total 成就';
  }

  @override
  String cloudStatsRecentPlaytime(String playtime) {
    return '近两周：$playtime';
  }

  @override
  String cloudStatsAchievementsCount(int count) {
    return '成就（$count）';
  }

  @override
  String cloudStatsValuesCount(int count) {
    return '统计（$count）';
  }

  @override
  String get cloudStatsEmptyHint => '此存储尚未找到 CloudRedirect 上传的时长、成就或统计记录。';

  @override
  String get cloudStatsLoadFailed => '无法读取云端统计';

  @override
  String get cloudStatsNoAchievements => '云端尚未记录此游戏的成就';

  @override
  String get cloudStatsNoValues => '云端尚未记录此游戏的统计值';

  @override
  String get cloudRemoteStats => '云端统计';

  @override
  String get cloudRemoteMigration => '跨存储迁移';

  @override
  String get cloudMigrationScanning => '正在扫描来源游戏';

  @override
  String get cloudMigrationPreparing => '正在准备迁移预览';

  @override
  String get cloudMigrationChooseStorage => '选择存储';

  @override
  String get cloudMigrationSwap => '交换来源与目标';

  @override
  String get cloudMigrationStart => '开始迁移';

  @override
  String get cloudMigrationComplete => '迁移完成';

  @override
  String get cloudMigrationPartial => '迁移完成，部分文件失败';

  @override
  String get cloudMigrationPreserveSource => '保留来源数据。迁移完成后，由你选择是否启用目标存储。';

  @override
  String get cloudMigrationBack => '返回游戏选择';

  @override
  String get cloudMigrationNeedStorages => '请先配置至少两个存储';

  @override
  String get cloudMigrationNoSourceData => '来源存储中没有找到游戏数据';

  @override
  String get cloudMigrationScanFailed => '无法扫描来源游戏';

  @override
  String cloudMigrationProgressCount(int done, int total) {
    return '已处理 $done / $total 个文件';
  }

  @override
  String cloudMigrationTransfer(String size, String speed) {
    return '已传输 $size · $speed/秒';
  }

  @override
  String cloudMigrationEta(int seconds) {
    return '预计剩余 $seconds 秒';
  }

  @override
  String cloudMigrationPreviewSummary(int count, String size) {
    return '$count 个文件 · $size';
  }

  @override
  String get cloudRemoteAccount => '账号';

  @override
  String get cloudRemoteUnlockTime => '解锁时间';

  @override
  String get cloudRemoteFailed => '失败';

  @override
  String get cloudRemoteSource => '来源存储';

  @override
  String get cloudRemoteDestination => '目标存储';

  @override
  String get cloudRemotePreview => '预览';

  @override
  String get cloudRemoteConflicts => '冲突';

  @override
  String get cloudRemoteSameContent => '内容相同';

  @override
  String get cloudRemoteCopying => '正在复制';

  @override
  String get cloudRemoteActivateDestination => '启用目标存储';

  @override
  String get cloudRemoteRetryFailed => '重试失败项';

  @override
  String get cloudRemoteBackup => '冲突备份';

  @override
  String get cloudRemoteStatsEmpty => '暂无云端统计';

  @override
  String get cloudRemoteFilesToCopy => '待复制文件';

  @override
  String get cloudRemoteConflictsNeedReview => '覆盖前会备份冲突文件';

  @override
  String get cloudRemoteProgress => '迁移进度';

  @override
  String get cloud760Mode => 'Steam Cloud 760';

  @override
  String get cloud760StorageDescription => 'AppID 760 文件由当前登录的 Steam 账号管理。';

  @override
  String get cloud760OAuthUnavailable => 'Steam 760 使用当前登录的 Steam 账号。';

  @override
  String get cloud760DirectManagement => '请使用 Steam 760 文件管理页操作此存储。';

  @override
  String get cloud760AccountChanged => 'Steam 登录账号已更改，请刷新存档列表后再继续。';

  @override
  String get cloud760Title => 'Steam Cloud 760 文件';

  @override
  String get cloud760Connect => '连接／刷新';

  @override
  String get cloud760Search => '搜索游戏、AppID 或文件路径';

  @override
  String get cloud760OtherFiles => '其他文件';

  @override
  String get cloud760GameFilter => '按游戏筛选';

  @override
  String get cloud760AllGames => '全部文件';

  @override
  String cloud760Game(int appId) {
    return 'AppID $appId';
  }

  @override
  String get cloud760ClearGame => '按游戏清理';

  @override
  String get cloud760ClearAll => '清理全部 760 文件';

  @override
  String get cloud760DeleteSelected => '删除选中文件';

  @override
  String get cloud760Target => 'Steam Cloud AppID';

  @override
  String get cloud760FileDetails => '文件详情';

  @override
  String get cloud760Persisted => '已保存到云端';

  @override
  String get cloud760Yes => '是';

  @override
  String get cloud760No => '否';

  @override
  String get cloud760SharedQuota => 'AppID 760 共享配额';

  @override
  String cloud760QuotaUsage(String used, String total) {
    return '已用 $used／$total';
  }

  @override
  String cloud760Selection(int selected, int total) {
    return '已选 $selected／当前显示 $total 个文件';
  }

  @override
  String get cloud760InventoryHint =>
      '文件清单与配额来自 Steam 云端，所有游戏命名空间共用 AppID 760 配额。';

  @override
  String get cloud760DeleteWarning => '这些文件将从 Steam 云端删除，请确认所选文件。此操作无法撤销。';

  @override
  String get cloud760ClearAllWarning =>
      '将删除 Steam 云端的全部 AppID 760 文件，包括截图、旧格式文件和 st/<AppID>/ 以外的文件。此操作无法撤销。';

  @override
  String get cloud760Accepted => '已删除';

  @override
  String get cloud760AcceptedHint => '成功条目已由 Steam 云端确认删除。刷新清单可查看最新文件。';

  @override
  String cloud760DeleteResult(int accepted, int failed) {
    return '已删除 $accepted 项 · 失败 $failed 项';
  }

  @override
  String get cloud760DeletionResults => '删除结果';

  @override
  String get cloud760OpenConsole => '打开 Steam 控制台';

  @override
  String get cloud760CopyCommand => '复制 cloud_sync_up 760';

  @override
  String get cloud760CommandCopied => '已复制 cloud_sync_up 760';

  @override
  String get cloud760ConsoleFailed => '无法打开 Steam 控制台。';

  @override
  String get cloud760SteamRequired => '连接 AppID 760 前，请启动 Steam 并登录。';

  @override
  String get cloud760Unsupported => '当前安装的 CloudRedirect 插件不支持 Steam 760 同步。';

  @override
  String get cloud760Connecting => '正在连接 Steam Cloud 760';

  @override
  String cloud760OperationFailed(String error) {
    return 'Steam Cloud 760 操作失败：$error';
  }

  @override
  String get cloudParentalSettings => '家庭设置';

  @override
  String get cloudUploadBuffer => 'Google Drive 上传缓冲（MiB）';

  @override
  String get cloudUploadBufferHint =>
      '随当前 Google Drive 存储保存，可设置 24–64 MiB。启用此存储并重启 Steam 后生效，调高可能导致大型存档上传失败。';

  @override
  String get cloudParentalBypass => '调整家庭游戏时长限制';

  @override
  String get cloudParentalIgnore => '忽略家庭游戏时长计数';

  @override
  String get cloudUploadBufferInvalid => '请输入 24 到 64 MiB 的 Google Drive 上传缓冲。';

  @override
  String get cloudChangeNumber => '同步变更号';

  @override
  String get cloudRootTokens => 'Root Token';

  @override
  String get cloudFileTokens => '文件 Token';

  @override
  String get cloudRecoveryTitle => '云存档与插件恢复';

  @override
  String get cloudMigrationBackups => '迁移覆盖备份';

  @override
  String get cloudPluginBackups => '插件恢复备份';

  @override
  String get cloudRecoveryEmpty => '暂无恢复备份';

  @override
  String get cloudRecoveryRemoveFile => '恢复为不存在（删除当前文件）';

  @override
  String get cloudMigrationRecoveryScope =>
      '仅恢复下列文件到备份记录的存储目标，不删除其他迁移文件。当前内容会先备份，可从此列表撤销恢复。';

  @override
  String get cloudPluginRecoveryScope =>
      '恢复插件文件、对应安装记录及启用状态。当前存储方案和凭据保持不变；恢复前会保存当前插件状态。';

  @override
  String get cloudRecoveryLegacyPlugin =>
      '这份旧 DLL 备份没有原始安装路径和版本记录。确认将它恢复到下方当前插件路径？恢复后将清除旧安装记录并保持插件禁用，请检查后再启用。';

  @override
  String get kernelRecoveryHistory => '内核数据恢复';

  @override
  String get kernelRecoveryResidual => '残留清理备份';

  @override
  String get kernelRecoveryInstallation => '安装目录覆盖备份';

  @override
  String get kernelRecoveryBeforeRestore => '恢复前备份';

  @override
  String get kernelRecoveryRestore => '恢复内核数据';

  @override
  String get kernelRecoveryChooseTarget => '选择恢复目标';

  @override
  String get kernelRecoveryOldBackup => '这份旧备份没有记录原目录。请明确选择目标，再核对恢复文件。';

  @override
  String get kernelRecoveryConfirmation =>
      '恢复将替换以下文件或目录，先保存当前内容以便撤销。Steam 必须退出。安装目录备份只恢复所列数据，不切换安装方式。';

  @override
  String get kernelRecoveryAffectedFiles => '将恢复或替换的路径';

  @override
  String get kernelRecoveryInvalidBackup => '备份内容或路径无效，无法恢复。';

  @override
  String get kernelRecoveryTargetMismatch =>
      '备份目标与当前 Steam 或内核安装目录不匹配，请先确认安装目录。';

  @override
  String get kernelRecoveryTargetChanged => '备份或目标文件在预览后发生变化，请重新预览。';

  @override
  String get kernelRecoveryEmpty => '这份备份没有可恢复的文件。';

  @override
  String get fileRecoveryTitle => 'Lua 与导入文件备份';

  @override
  String get fileRecoveryEmpty => '暂无内容备份';

  @override
  String get fileRecoveryChooseTarget => '选择恢复位置';

  @override
  String get fileRecoveryMissingTarget => '恢复前请明确选择原文件位置';

  @override
  String get fileRecoverySource => '备份文件';

  @override
  String get fileRecoveryTarget => '恢复位置';

  @override
  String get fileRecoveryRestore => '恢复文件备份';

  @override
  String get fileRecoveryRestored => '文件已恢复，游戏库已刷新。';

  @override
  String get fileRecoveryRestoreConfirmation =>
      '将备份恢复到下方位置？覆盖前会备份当前文件，操作时需关闭 Steam。';

  @override
  String get fileRecoveryLuaEdit => '编辑 Lua 前';

  @override
  String get fileRecoveryContentImport => '导入内容前';

  @override
  String get fileRecoveryBeforeRestore => '恢复前';

  @override
  String get fileRecoveryLuaTools => '修改 Lua 内容前';

  @override
  String get fileRecoveryDlcAnalysis => '添加 DLC 前';

  @override
  String get fileRecoveryLegacy => '未记录原始位置';

  @override
  String get openSteamConsole => '打开 Steam 控制台';

  @override
  String get copyLuaDownloadCommands => '复制下载指令';

  @override
  String get luaDownloadCommandsCopied => '下载指令已复制，可粘贴到 Steam 控制台执行。';

  @override
  String get luaDownloadCommandsUnavailable => '当前 Lua 没有有效的清单版本，无法生成下载指令。';

  @override
  String get validateGameFiles => '验证游戏文件';

  @override
  String gameValidationConfirmation(String gameName) {
    return '请求 Steam 验证 $gameName 的游戏文件。Steam 会按当前生效的清单检查文件并下载所需内容，必要时也会下载共享运行库。验证与下载进度请在 Steam 中查看。';
  }

  @override
  String gameValidationRequested(String gameName) {
    return '已请求 Steam 验证 $gameName 的游戏文件，请在 Steam 中查看进度。';
  }

  @override
  String gameValidationExitFirst(String gameName) {
    return '$gameName 正在运行，请先退出游戏，再验证游戏文件。';
  }

  @override
  String gameValidationNotInstalled(String gameName) {
    return '未找到 $gameName 的本地安装，无法验证游戏文件。';
  }

  @override
  String luaValidationRequested(String gameName) {
    return '$gameName 的 Lua 已写入，已请求 Steam 按当前清单验证游戏文件。请在 Steam 中查看进度。';
  }

  @override
  String luaValidationSkippedRunning(String gameName) {
    return '$gameName 的 Lua 已写入。游戏正在运行，请退出后在游戏右键菜单选择“验证游戏文件”。';
  }

  @override
  String luaValidationSkippedKernelUnavailable(String gameName) {
    return '$gameName 的 Lua 已写入。内核未启用，未自动验证；启用内核后可在游戏右键菜单选择“验证游戏文件”。';
  }

  @override
  String luaValidationFailed(String gameName) {
    return '$gameName 的 Lua 已写入，但未能请求 Steam 验证。可在游戏右键菜单选择“验证游戏文件”重试。';
  }

  @override
  String get patchExecutableFiles => '可执行文件';

  @override
  String get patchExecutableSelectionHint => '勾选使用补丁中的 EXE，取消勾选保留当前文件。';

  @override
  String patchExecutableSizes(String currentSize, String patchSize) {
    return '当前：$currentSize · 补丁：$patchSize';
  }

  @override
  String get patchExecutableMissing => '无本地文件';

  @override
  String get patchExecutablePreserved => '保留当前文件';

  @override
  String get patchExecutableDeploy => '使用补丁文件';

  @override
  String get patchExecutableSkipped => '不部署该文件';

  @override
  String get patchOtherFilesSummary => '其他文件';

  @override
  String get patchManageFiles => '管理文件';

  @override
  String get patchRepairInstall => '修复安装';

  @override
  String patchInstallSummary(String written, String preserved) {
    return '已写入 $written 个文件，保留 $preserved 个文件。';
  }

  @override
  String get patchFileStatePatched => '与补丁一致';

  @override
  String get patchFileStateOriginal => '与安装前一致';

  @override
  String get patchFileStateModified => '外部修改';

  @override
  String get patchFileStateMissing => '文件缺失';

  @override
  String get patchFileStatePreserved => '用户选择保留';

  @override
  String get patchFileStateOverridden => '由其他补丁接管';

  @override
  String get patchRestoreFile => '恢复安装前状态';

  @override
  String get patchReapplyFile => '重新应用补丁文件';

  @override
  String patchRestoreFileConfirmation(String path) {
    return '恢复“$path”安装前的内容；补丁新增文件将移除。如有下层补丁，将恢复其内容。后续重装会保留此选择。';
  }

  @override
  String patchReapplyFileConfirmation(String path) {
    return '使用已保存的补丁文件覆盖“$path”当前内容，并取消对此文件的保留。';
  }

  @override
  String get patchFileChanged => '文件及安装记录已更新。';

  @override
  String get patchNoManagedFiles => '没有可管理的文件';

  @override
  String get patchFilesInspectFailed => '无法检查补丁文件';

  @override
  String get sourceEnterVerificationCode => '请先输入验证码。';

  @override
  String get sourceAuthorizationSucceeded => '内容源授权成功。';

  @override
  String get sourceRefreshVerification => '刷新验证码链接';

  @override
  String get sourceAuthorized => '已授权';

  @override
  String get sourceAuthorizationRequired => '需要授权';

  @override
  String sourceAuthorizationExpiresAt(String time) {
    return '有效期至 $time';
  }

  @override
  String get sourceVerificationHint => '扫码获取验证码后，在下方输入。验证码过期后，请刷新链接并重新获取。';

  @override
  String get sourceOpenVerification => '打开验证链接';

  @override
  String get sourceVerificationCode => '验证码';

  @override
  String get sourceVerificationCodeHint => '输入或粘贴验证码';

  @override
  String get sourceVerificationUnavailable => '无法加载验证链接';

  @override
  String get sourceApiKey => 'API 密钥';

  @override
  String get sourceApiKeyHint => '输入或粘贴 API 密钥';

  @override
  String get sourceCookieLabel => 'Cookie';

  @override
  String get sourceCookieHint => '输入或粘贴网站请求的完整 Cookie';

  @override
  String get sourceOpenAuthorizationWebsite => '打开授权网站';

  @override
  String get sourceBrowserAuthorize => '在浏览器中授权';

  @override
  String get sourceBrowserAuthorizationHint =>
      '在浏览器中登录并授权此内容源。完成后返回此处，应用会自动接收授权结果。';

  @override
  String get sourceBrowserAuthorizationWaiting => '正在等待浏览器授权…';

  @override
  String sourceBrowserPortUnavailable(int port) {
    return '本地授权端口 $port 不可用，请关闭占用该端口的应用后重试。';
  }

  @override
  String get sourceBrowserOpenFailed => '无法打开浏览器，请检查默认浏览器设置后重试。';

  @override
  String get sourceBrowserAuthorizationTimedOut => '浏览器授权已超时，请重试并在浏览器中完成登录。';

  @override
  String get chooseLocalGame => '选择本地游戏';

  @override
  String get noLocalGamesForPicker => '暂无 Lua 库游戏或本地已安装游戏';

  @override
  String get dashboardEditPanels => '自定义仪表盘';

  @override
  String get dashboardChooseGame => '从游戏库选择游戏开始游玩';

  @override
  String get dashboardNoActiveTasks => '暂无进行中的任务';

  @override
  String dashboardAppId(String id) {
    return 'AppID $id';
  }

  @override
  String dashboardSourceErrors(int count) {
    return '$count 个异常';
  }

  @override
  String dashboardSourcesPending(int count) {
    return '$count 个待配置';
  }

  @override
  String get dashboardEnableCloud => '启用云存档';

  @override
  String get dashboardDisableCloud => '停用云存档';

  @override
  String get openSteamDb => '打开 SteamDB';

  @override
  String get openTicketRegistry => '打开票据注册表';

  @override
  String get openSteamStore => '打开 Steam 商店';

  @override
  String get clearTicketAuthorization => '清除票据';

  @override
  String get ticketClearDescription =>
      '清除当前游戏下列票据值及 Lua 旧票据语句。操作前会加密备份，可在“授权票据 → 工具 → 恢复操作前凭据”中恢复。';

  @override
  String get ticketNothingToClear => '当前游戏没有可清除的票据或缓存身份。';

  @override
  String get ticketCleared => '票据已清除，可在授权页面恢复操作前凭据。';

  @override
  String get logsTitle => '日志';

  @override
  String get logsDescription => '查看软件、内核和云存档插件日志';

  @override
  String get logsApplication => '软件';

  @override
  String get logsTrace => '跟踪';

  @override
  String get logsDebug => '调试';

  @override
  String get logsInfo => '信息';

  @override
  String get logsWarning => '警告';

  @override
  String get logsError => '错误';

  @override
  String get logsUnspecified => '未标注';

  @override
  String get logsCopied => '已复制日志';

  @override
  String get logsExportShare => '导出或分享日志';

  @override
  String get logsExport => '导出日志';

  @override
  String get logsShare => '分享日志';

  @override
  String get logsExported => '日志已导出';

  @override
  String get logsShared => '日志已分享';

  @override
  String get logsShareText => 'FlSteamLua 日志';

  @override
  String get logsDetail => '日志详情';

  @override
  String get logsTime => '时间';

  @override
  String get logsSource => '来源';

  @override
  String get logsLevel => '级别';

  @override
  String get logsModule => '模块';

  @override
  String get logsMessage => '内容';

  @override
  String get logsFile => '日志文件';

  @override
  String get logsFilter => '筛选来源与级别';

  @override
  String get logsPause => '暂停跟随';

  @override
  String get logsFollow => '跟随最新';

  @override
  String get logsCopyVisible => '复制筛选结果';

  @override
  String get logsClearView => '清空显示';

  @override
  String get logsCapture => '捕获应用日志';

  @override
  String get logsSearch => '搜索日志内容或模块';

  @override
  String get logsEmpty => '暂无日志';

  @override
  String get logsEmptyDescription => '软件运行事件以及已有的内核、云存档插件日志会显示在这里。';

  @override
  String get logsNoMatches => '没有匹配的日志';

  @override
  String get manifestMonitorDefaultInterface => '请求码 + Steam CDN';

  @override
  String get manifestMonitorDownloadInterface => '下载接口';

  @override
  String get manifestMonitorSourceUnavailable => '所选内容源不可用，请重新选择。';

  @override
  String manifestMonitorTargetMissing(int depotId, String manifestId) {
    return '内容源没有返回仓库 $depotId 的清单 $manifestId。';
  }

  @override
  String get luaStructureMissingDlc => '未配置 DLC';

  @override
  String get luaStructureNoRecords => '无记录';

  @override
  String get editorDevelopmentGuide => '开发说明';

  @override
  String get editorRedo => '重做';

  @override
  String get editorFontSize => '字号';

  @override
  String get editorFontLarge => '大';

  @override
  String get editorFontExtraLarge => '特大';

  @override
  String get editorLineWrap => '自动换行';

  @override
  String get editorReplace => '替换';

  @override
  String get editorReplaceAll => '全部替换';

  @override
  String get editorPreviousMatch => '上一个匹配';

  @override
  String get editorNextMatch => '下一个匹配';

  @override
  String get editorMatchCase => '区分大小写';

  @override
  String get editorRegex => '正则表达式';

  @override
  String editorStatus(int line, int column, int lines) {
    return '第 $line 行，第 $column 列 · 共 $lines 行';
  }

  @override
  String get ksLuaConversion => 'KS 转 Lua';

  @override
  String get ksLuaConversionDescription => '将 KS 文件转换为 Lua';

  @override
  String get conversionInput => '待转换文件';

  @override
  String get conversionAddFiles => '添加文件';

  @override
  String get conversionAddFolder => '添加文件夹';

  @override
  String get conversionDropFiles => '拖入文件或文件夹';

  @override
  String get conversionKsHint => '仅接收 .ks 文件，文件夹包含子目录。';

  @override
  String get conversionLuaVdfHint => '支持 .lua、.vdf、.acf，按文件类型自动转换。';

  @override
  String get conversionOpenOutput => '打开输出目录';

  @override
  String get conversionAutoAppId => '自动识别';

  @override
  String get conversionKeepManifests => 'VDF 转 Lua 时保留清单版本';

  @override
  String get conversionPreserveSources => '保留源文件，不覆盖已有输出。';

  @override
  String get conversionOutputExists => '输出文件已存在，请更换目录或移走同名文件。';

  @override
  String get conversionSourceEqualsOutput => '输出位置与源文件相同，请选择其他目录。';

  @override
  String get conversionInvalidContent => '文件内容无法转换。';

  @override
  String get conversionDecryptFailed => '解密或校验失败，未生成输出文件。';

  @override
  String conversionSaved(String path) {
    return '已保存 · $path';
  }

  @override
  String conversionSummary(String succeeded, String failed) {
    return '成功 $succeeded 项 · 失败 $failed 项';
  }

  @override
  String get conversionChooseFolder => '选择目录';

  @override
  String get conversionDeleteKs => '删除原 KS 文件';

  @override
  String get conversionForceOverwrite => '强制覆盖';

  @override
  String get conversionSourceDeleteFailed => 'Lua 已保存，但原 KS 文件未能删除。';

  @override
  String get libraryExternalLinks => '外部链接';

  @override
  String get steamStoreIntegration => 'Steam 扩展';

  @override
  String get storeIntegrationEnable => '启用 Windows flsteamlua:// 链接';

  @override
  String get storeIntegrationEnableDescription =>
      '为浏览器中的 flsteamlua:// 链接注册处理程序。';

  @override
  String get storeIntegrationExtensionFiles => '扩展文件';

  @override
  String get storeIntegrationFilesReady => '文件就绪';

  @override
  String get storeIntegrationFilesMissing => '文件缺失';

  @override
  String get storeIntegrationMissingHint => '请重新安装最新版 FlSteamLua。';

  @override
  String get storeIntegrationSetup => '在 Steam 中安装';

  @override
  String get storeIntegrationOpenSteam => '打开 Steam 商店';

  @override
  String get storeIntegrationNewTabHint =>
      '在 Steam 商店右键游戏封面或链接，选择「在新选项卡中打开链接」。';

  @override
  String get storeIntegrationNewTabSummary => '右键游戏并在新标签页打开。';

  @override
  String get storeIntegrationCopyAddress => '复制扩展管理页地址';

  @override
  String get storeIntegrationAddressHint =>
      '将 chrome://extensions/ 粘贴到 Steam 新标签页地址栏，启用或检查 FlSteamLua 扩展。';

  @override
  String get storeIntegrationAddressSummary => '复制地址后粘贴到 Steam 标签页。';

  @override
  String get storeIntegrationOpenFolder => '打开扩展文件夹';

  @override
  String get storeIntegrationLoadHint =>
      '开启「开发者模式」，将 steam-store 文件夹拖入扩展页，或选择「加载已解压的扩展」。';

  @override
  String get storeIntegrationRefreshHint =>
      'Steam 扩展启用后刷新游戏页，购买区上方会出现「添加到 FlSteamLua」。点击后由本机消息宿主打开导入预览。';

  @override
  String get storeIntegrationTest => '测试原生唤起 FlSteamLua';

  @override
  String get storeIntegrationTestHint => '测试本机宿主能否打开 Portal 2 导入预览。';

  @override
  String get storeIntegrationTestDetail =>
      '本机测试只验证宿主和 FlSteamLua。Steam 是否支持 Native Messaging，需在 Steam 商店页实际点击扩展按钮验证。';

  @override
  String get storeIntegrationTestPassed => '原生宿主已成功唤起 FlSteamLua';

  @override
  String get storeIntegrationAddressCopied => '已复制扩展管理页地址';

  @override
  String get storeIntegrationOpenFailed => '无法打开指定的应用或文件夹。';

  @override
  String get storeIntegrationInstallSteam => '一键安装到 Steam';

  @override
  String get storeIntegrationUpdateSteam => '重新安装 / 更新 Steam 扩展';

  @override
  String get storeIntegrationSteamInstallHint =>
      '安装签名扩展并登记本机消息宿主；随后到 Steam 扩展页启用。';

  @override
  String get storeIntegrationSteamInstallSummary => '登记扩展和本机消息宿主。';

  @override
  String get storeIntegrationSteamRegistered => '已登记';

  @override
  String get storeIntegrationNotRegistered => '未登记';

  @override
  String get storeIntegrationSteamEnableHint =>
      '在 Steam 商店右键游戏并选择「在新选项卡中打开链接」。在地址栏输入 chrome://extensions/ 并启用 FlSteamLua，然后刷新游戏页。点击「添加到 FlSteamLua」会通过本机消息宿主打开导入预览。若扩展列表未更新，请完全退出并重启 Steam。更新已安装的扩展后，无需再次启用。';

  @override
  String get storeIntegrationGuide => 'Steam 扩展安装指南';

  @override
  String get storeIntegrationGuideStep1 => '1. 在新标签页打开游戏';

  @override
  String get storeIntegrationGuideStep2 => '2. 打开扩展程序页面';

  @override
  String get storeIntegrationGuideStep3 => '3. 启用 FlSteamLua 扩展';

  @override
  String get storeIntegrationUpdateDoesNotNeedReenable => '更新已安装的扩展后，无需再次启用。';

  @override
  String get storeIntegrationBrowserSetup => '安装到浏览器';

  @override
  String get storeIntegrationBrowser => '目标浏览器';

  @override
  String get storeIntegrationEdge => 'Microsoft Edge';

  @override
  String get storeIntegrationChrome => 'Google Chrome';

  @override
  String get storeIntegrationInstallBrowser => '准备并打开浏览器安装';

  @override
  String get storeIntegrationBrowserInstallHint =>
      '开启开发者模式，选择「加载已解压的扩展」，粘贴已复制的目录并加载。完成后刷新 Steam 游戏页。';

  @override
  String get storeIntegrationBrowserInstallSummary => '准备扩展文件并打开管理页。';

  @override
  String get storeIntegrationBrowserPrepared => '文件已准备';

  @override
  String get storeIntegrationNotPrepared => '未准备';

  @override
  String get storeIntegrationBrowserMissing => '未找到所选浏览器，请先安装该浏览器。';

  @override
  String get storeIntegrationUninstall => '卸载管理';

  @override
  String get storeIntegrationUninstallSteam => '卸载 Steam 扩展';

  @override
  String get storeIntegrationUninstallSteamHint =>
      '移除 Steam 扩展登记、本机消息宿主及部署文件。浏览器中手动加载的副本需在扩展管理页另行移除。';

  @override
  String get storeIntegrationUninstallBrowser => '在浏览器中卸载';

  @override
  String get storeIntegrationUninstallBrowserHint =>
      '打开所选浏览器的扩展管理页并移除 FlSteamLua；多个配置文件需分别处理。';

  @override
  String get storeIntegrationRemoveBrowserFiles => '清理所选浏览器的扩展文件';

  @override
  String get storeIntegrationRemoveBrowserFilesHint =>
      '先在浏览器中移除扩展，再清理本地文件。仍加载此目录的配置文件会显示扩展错误。';

  @override
  String get familySharing => '家庭共享';

  @override
  String get familyShareDescription =>
      '启用家庭共享同时玩后，名单中的共享游戏不会占用出借方的运行名额。好友将看不到你在玩这些游戏，联机、加入链接和游戏时长统计可能受影响。仅对已写入 Lua 且当前账号确实有访问权的共享游戏生效，自购游戏不受影响。空名单等同关闭；关闭开关会保留名单。配置保存后由内核热重载，正在运行的游戏需等下一次状态上报。';

  @override
  String get familyShareEnabled => '启用家庭共享同时玩';

  @override
  String get familyShareAllowlist => '启用名单';

  @override
  String get familyShareEmpty => '启用名单为空';

  @override
  String get familyShareEmptyDescription => '添加需要同时游玩的共享游戏，再开启家庭共享同时玩。';

  @override
  String get familyShareAdd => '添加游戏';

  @override
  String get familyShareAddByAppId => '输入 AppID 添加';

  @override
  String get familyShareInvalidAppId => '请输入 1–16777215 的 AppID，480 不支持此功能。';

  @override
  String get familyShareAlreadyAdded => '该游戏已在启用名单中。';

  @override
  String familyShareKernelRequired(String version) {
    return '需要 $version 或更高版本内核，当前名单仅可查看。';
  }

  @override
  String familyShareRemove(String name) {
    return '从名单移除 $name';
  }

  @override
  String familySharingRequiresKernel(String version) {
    return '请先安装或更新至 OpenSteamTool $version 或更高版本。';
  }

  @override
  String get familySharingInvalidConfig =>
      '家庭共享配置格式错误，请检查 opensteamtool.toml 中的 family_share 配置。';

  @override
  String scrapeProviderFailed(String source, String error) {
    return '$source获取游戏信息失败：$error';
  }

  @override
  String scrapeInvalidResponse(String source) {
    return '$source返回的游戏信息格式无效。';
  }

  @override
  String get lanQueued => '等待传输';

  @override
  String get lanChooseDevices => '接收设备';

  @override
  String lanSelectedDevices(int count) {
    return '已选择 $count 台设备';
  }

  @override
  String lanBatchTitle(String game, int count) {
    return '$game · $count 台设备';
  }

  @override
  String lanBatchSummary(
    int completed,
    int active,
    int failed,
    int rejected,
    int cancelled,
  ) {
    return '$completed 已收齐 · $active 进行中 · $failed 失败 · $rejected 拒绝 · $cancelled 取消';
  }

  @override
  String get lanBatchDevices => '设备传输';

  @override
  String get lanBatchTotalSpeed => '总网络速率';

  @override
  String get lanPauseBatch => '全部暂停';

  @override
  String get lanResumeBatch => '继续暂停的设备';

  @override
  String get lanCancelBatch => '取消未完成传输';

  @override
  String get lanRetryFailedDevices => '重试失败或拒绝的设备';

  @override
  String get lanBatchDetails => '查看全部设备';

  @override
  String get lanDeviceDetails => '查看设备传输';

  @override
  String lanBatchActionError(String device, String error) {
    return '$device：$error';
  }

  @override
  String get lanCompressionEnabled => '压缩可压缩数据';

  @override
  String get lanCompressionDescription => '可选。对易压缩文件减少网络传输量，同时增加 CPU 开销。';

  @override
  String get lanRejected => '已拒绝';

  @override
  String get kernelProgressMigratingFiles => '正在迁移内核文件';

  @override
  String get kernelProgressBackingUpInactiveData => '正在备份未启用安装的数据';

  @override
  String kernelProgressFetchingRepository(String repository) {
    return '正在获取内核仓库 $repository';
  }

  @override
  String kernelProgressDownloading(String version) {
    return '正在下载 $version';
  }

  @override
  String kernelProgressInstalling(String packageName) {
    return '正在安装 $packageName';
  }

  @override
  String kernelProgressBackingUpItem(String name) {
    return '正在备份 $name';
  }

  @override
  String kernelProgressRemovingItem(String name) {
    return '正在移除 $name';
  }

  @override
  String kernelProgressFetchingFile(String path) {
    return '正在获取 $path';
  }

  @override
  String get kernelProgressDownloadingSignatures => '正在下载 Steam 特征数据';

  @override
  String get kernelProgressBuildingSignatures => '正在生成缺失的 Steam 特征数据';

  @override
  String kernelProgressRemovingConflict(String name) {
    return '正在移除冲突文件 $name';
  }

  @override
  String manifestMonitorTaskTitle(int depotId) {
    return '清单 $depotId';
  }

  @override
  String get manifestProgressResolvingCode => '正在解析清单请求码';

  @override
  String manifestProgressDownloading(String host) {
    return '正在从 $host 下载清单';
  }

  @override
  String get onlineFix666PatchSource => 'OnlineFix666';

  @override
  String get cloudDriveLinks => '网盘链接';

  @override
  String get onlineFix666CloudDriveHint => '在浏览器中打开来源网站的网盘链接。';

  @override
  String get openCloudDrive => '打开网盘';

  @override
  String cloudDriveAccessCode(String code) {
    return '提取码：$code';
  }

  @override
  String get copyCloudDriveAccessCode => '复制提取码';

  @override
  String get noCloudDriveLinks => '暂无网盘链接';

  @override
  String get offlinePatchTitle => '离线补丁';

  @override
  String get offlinePatchDescription => '部署 Goldberg 并编辑游戏的实际配置';

  @override
  String get offlinePatchToolMissing => '尚未下载 Goldberg';

  @override
  String get offlinePatchToolMissingDescription =>
      '从 GitHub 历史发布中选择版本，安装后配置并运行。';

  @override
  String get offlinePatchNoReleases => '没有可安装的 Windows 发布包';

  @override
  String get offlinePatchPrerelease => '预发布';

  @override
  String get offlinePatchInstalled => '已安装';

  @override
  String get offlinePatchReleaseNotes => '发布说明';

  @override
  String get offlinePatchTarget => '目标游戏';

  @override
  String get offlinePatchAppId => 'Steam AppID';

  @override
  String get offlinePatchRestore => '恢复原始文件';

  @override
  String get offlinePatchRestoreConfirm => '将从 .bak 备份还原原文件，并移除本应用部署的补丁文件。';

  @override
  String get offlinePatchGameLanguage => '游戏语言';

  @override
  String get offlinePatchComplete => '操作已完成';

  @override
  String get offlinePatchInvalidConfiguration => '请检查配置项的填写内容。';

  @override
  String offlinePatchPackageSize(String size) {
    return '$size MiB';
  }

  @override
  String get offlinePatchBusy => '请等待当前工具操作完成。';

  @override
  String get offlinePatchInvalidRelease => '发布信息不完整，请刷新后重试。';

  @override
  String get offlinePatchInvalidArchive => '发布包缺少必需文件或包含无效程序。';

  @override
  String get offlinePatchUnsupportedRelease => '此版本没有可用的 Windows 发布包。';

  @override
  String get offlinePatchDownloadFailed => '无法获取 GitHub 发布，请检查网络后重试。';

  @override
  String get offlinePatchToolFailed => '工具执行失败，请查看任务日志。';

  @override
  String get offlinePatchInstallationInvalid => '工具安装不完整，请重新安装所选版本。';

  @override
  String get offlinePatchOpenFailed => '无法打开文件夹。';

  @override
  String get offlinePatchInvalidDirectory => '请选择存在的游戏目录。';

  @override
  String get spacewarLanguage => '联机语言';

  @override
  String get spacewarLanguageHint =>
      '此设置作用于使用 AppID 480 联机的游戏。修改时需退出 Steam，重新启动后生效。';

  @override
  String get spacewarLanguageUnavailable => '安装 Spacewar 后可切换联机语言。';

  @override
  String get spacewarLanguageSaved => '语言已保存，重新启动 Steam 后生效。';

  @override
  String get installSpacewar => '安装 Spacewar';

  @override
  String get goldbergCategoryMain => '主配置';

  @override
  String get goldbergCategoryUser => '玩家与存档';

  @override
  String get goldbergCategoryApp => '游戏与 DLC';

  @override
  String get goldbergCategoryOverlay => '游戏覆盖层';

  @override
  String get goldbergCategoryAchievements => '成就';

  @override
  String get goldbergCategoryStats => '统计';

  @override
  String get goldbergCategoryItems => '物品库存';

  @override
  String get goldbergCategoryMods => '创意工坊';

  @override
  String get goldbergCategoryLeaderboards => '排行榜';

  @override
  String get goldbergCategoryController => '控制器';

  @override
  String get goldbergCategoryNetwork => '网络与联机';

  @override
  String get goldbergCategoryMetadata => '其他设置';

  @override
  String get goldbergSectionMainGeneral => '通用';

  @override
  String get goldbergSectionMainStats => '统计';

  @override
  String get goldbergSectionMainConnectivity => '网络连接';

  @override
  String get goldbergSectionMainMisc => '其他';

  @override
  String get goldbergSectionAppPaths => '游戏路径';

  @override
  String get goldbergSectionCloudGeneral => '云存档设置';

  @override
  String get goldbergSectionCloudWindows => 'Windows 云存档路径';

  @override
  String get goldbergSectionCloudLinux => 'Linux 云存档路径';

  @override
  String get goldbergSectionOverlayGeneral => '覆盖层行为';

  @override
  String get goldbergSectionOverlayHotkeys => '覆盖层快捷键';

  @override
  String get goldbergSectionOverlayAppearance => '覆盖层外观';

  @override
  String goldbergNamedSection(String name) {
    return '$name';
  }

  @override
  String goldbergNamedSetting(String name) {
    return '$name';
  }

  @override
  String get goldbergFieldIpCountry => '上报的国家代码';

  @override
  String get goldbergFieldAltSteamId => '备用 SteamID';

  @override
  String get goldbergFieldAltSteamIdCount => '切换 SteamID 前的调用次数';

  @override
  String get goldbergFieldSavesFolderName => '存档目录名称';

  @override
  String get goldbergFieldEnableAccountAvatar => '启用账号头像';

  @override
  String get goldbergChooseAccountAvatar => '选择账号头像';

  @override
  String get goldbergAvatarUnavailable =>
      '此 Steam 账号暂无本机头像，请先登录 Steam 并等待头像加载。';

  @override
  String get goldbergAvatarInvalidImage => '账号头像不是受支持的 PNG 或 JPEG 图片，或图片过大。';

  @override
  String get goldbergFieldSteamDeck => '模拟 Steam Deck';

  @override
  String get goldbergFieldSteamHardwareType => 'Steam 硬件类型';

  @override
  String get goldbergFieldSteamHardwareDefaultConfig => '硬件默认配置';

  @override
  String get goldbergFieldIsUnderProton => '模拟在 Proton 下运行';

  @override
  String get goldbergFieldBranchName => '当前分支';

  @override
  String get goldbergFieldIsBetaBranch => '报告为测试分支';

  @override
  String get goldbergFieldControllerType => '控制器类型';

  @override
  String get goldbergFieldCreateSpecificCloudDirs => '创建已配置的云存档目录';

  @override
  String get goldbergFieldOverlayHotkey => '显示或隐藏覆盖层';

  @override
  String get goldbergManagerSearchFiles => '搜索文件';

  @override
  String get goldbergManagerVisualMode => '可视化';

  @override
  String get goldbergManagerTextMode => '文本';

  @override
  String get goldbergManagerSave => '保存';

  @override
  String get goldbergManagerClose => '关闭';

  @override
  String get goldbergManagerUnsaved => '未保存';

  @override
  String get goldbergManagerLoading => '正在加载设置…';

  @override
  String get goldbergManagerNoFiles => '没有设置文件';

  @override
  String get goldbergManagerNoSearchResults => '没有匹配的设置文件';

  @override
  String get goldbergManagerAdd => '添加';

  @override
  String get goldbergManagerDelete => '删除';

  @override
  String get goldbergManagerAddEntry => '添加条目';

  @override
  String get goldbergManagerInvalidText => '此设置的文本格式无效。';

  @override
  String get goldbergManagerKey => '键';

  @override
  String get goldbergManagerValue => '值';

  @override
  String get goldbergManagerId => 'ID';

  @override
  String get goldbergManagerSection => '分区';

  @override
  String get goldbergManagerLineEditor => '逐行编辑';

  @override
  String get goldbergManagerSaved => '配置已保存';

  @override
  String get goldbergManagerDiscardMessage => '有未保存的更改。关闭前要放弃这些更改吗？';

  @override
  String get goldbergManagerLoadFailed => '无法加载配置';

  @override
  String get goldbergManagerEntries => '条目';

  @override
  String goldbergManagerEntry(int index) {
    return '条目 $index';
  }

  @override
  String get goldbergManagerKeyRequired => '此键不能为空。';

  @override
  String get goldbergManagerInvalidJsonValue => '请输入有效的 JSON 值。';

  @override
  String get goldbergManagerSelectLocalAccount => '选择本机 Steam 账号';

  @override
  String get goldbergGetTicket => '获取加密应用票据';

  @override
  String get goldbergTicketFromRegistry => '从注册表查找';

  @override
  String get goldbergFillTicket => '填入票据';

  @override
  String goldbergTicketNotFound(int appId) {
    return '注册表中没有 AppID $appId 的加密应用票据。';
  }

  @override
  String goldbergTicketAppIdMismatch(int expected, int actual) {
    return '授权文件的 AppID 为 $actual，当前游戏为 $expected。';
  }

  @override
  String get goldbergManagerFillCurrentAppId => '填入当前游戏 AppID';

  @override
  String get goldbergManagerUseConfiguredToolLanguage => '使用补丁工具已选语言';

  @override
  String get goldbergManagerUseGameLanguage => '使用此 Steam 游戏已选语言';

  @override
  String goldbergConfigField(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'new_app_ticket': '生成新版应用票据',
      'gc_token': '加入 Game Coordinator 令牌',
      'block_unknown_clients': '阻止未知客户端',
      'steam_deck': '模拟 Steam Deck',
      'steam_hardware_type': 'Steam 硬件类型',
      'steam_hardware_default_config': '硬件默认配置',
      'is_under_proton': '模拟在 Proton 下运行',
      'enable_account_avatar': '启用账号头像',
      'enable_voice_chat': '启用语音聊天',
      'immediate_gameserver_stats': '立即同步服务器统计',
      'matchmaking_server_list_actual_type': '返回实际服务器列表类型',
      'matchmaking_server_details_via_source_query': '通过 Source 查询服务器详情',
      'crash_printer_location': '崩溃日志路径',
      'disable_leaderboards_create_unknown': '禁止自动创建未知排行榜',
      'allow_unknown_stats': '允许未知统计项',
      'stat_achievement_progress_functionality': '跟踪关联的统计成就进度',
      'save_only_higher_stat_achievement_progress': '仅保存更高的成就进度',
      'paginated_achievements_icons': '每批加载的成就图标数',
      'record_playtime': '记录游戏时长',
      'pause_total_when_unfocused': '失焦时暂停总时长',
      'pause_session_when_unfocused': '失焦时暂停本次时长',
      'disable_lan_only': '允许外部网络请求',
      'disable_networking': '禁用 Steam 网络功能',
      'listen_port': '监听端口',
      'offline': '模拟 Steam 离线模式',
      'disable_sharing_stats_with_gameserver': '禁止向游戏服务器共享统计',
      'disable_source_query': '禁用 Source 服务器查询',
      'share_leaderboards_over_network': '通过网络共享排行榜',
      'disable_lobby_creation': '禁止创建大厅',
      'download_steamhttp_requests': '下载 Steam HTTP 请求响应',
      'achievements_bypass': '始终接受成就更新',
      'force_steamhttp_success': '强制 Steam HTTP 请求成功',
      'disable_steamoverlaygameid_env_var': '不设置 SteamOverlayGameId 环境变量',
      'enable_steam_preowned_ids': '启用预置已拥有 AppID',
      'steam_game_stats_reports_dir': '游戏统计报告目录',
      'free_weekend': '模拟免费周末账号',
      'use_32bit_inventory_item_ids': '使用 32 位库存物品 ID',
      'account_name': '账号名称',
      'account_steamid': '账号 SteamID64',
      'language': '游戏语言',
      'ip_country': '上报的国家代码',
      'ticket': '加密应用票据',
      'alt_steamid': '备用 SteamID',
      'alt_steamid_count': '切换备用 SteamID 前的调用次数',
      'local_save_path': '本地存档路径',
      'saves_folder_name': '存档文件夹名称',
      'is_beta_branch': '报告为测试分支',
      'branch_name': '当前分支',
      'unlock_all': '解锁所有 DLC',
      'steam_input': '启用 Steam Input',
      'type': '类型',
      'create_default_dir': '创建默认云存档目录',
      'create_specific_dirs': '创建已配置的云存档目录',
      'enable_experimental_overlay': '启用实验性覆盖层',
      'hook_delay_sec': '渲染器 Hook 延迟（秒）',
      'renderer_detector_timeout_sec': '渲染器检测超时（秒）',
      'disable_achievement_notification': '禁用成就通知',
      'disable_friend_notification': '禁用好友通知',
      'disable_achievement_progress': '禁用成就进度通知',
      'disable_warning_any': '禁用所有覆盖层警告',
      'disable_warning_bad_appid': '禁用错误 AppID 警告',
      'disable_warning_local_save': '禁用本地存档警告',
      'upload_achievements_icons_to_gpu': '将成就图标上传到 GPU',
      'fps_averaging_window': 'FPS 平均帧数窗口',
      'overlay_always_show_user_info': '始终显示用户信息',
      'overlay_always_show_fps': '始终显示 FPS',
      'overlay_always_show_frametime': '始终显示帧时间',
      'overlay_always_show_playtime': '始终显示游戏时长',
      'enable_screenshot': '启用截图功能',
      'show_button_user_info': '显示用户信息按钮',
      'show_button_achievements': '显示成就按钮',
      'show_button_test_achievement': '显示测试成就按钮',
      'show_button_copy_id': '显示复制 ID 按钮',
      'show_button_screenshots': '显示截图按钮',
      'show_button_history': '显示通知历史按钮',
      'show_button_settings': '显示设置按钮',
      'show_checkbox_fps': '显示 FPS 开关',
      'show_checkbox_frametime': '显示帧时间开关',
      'show_checkbox_playtime': '显示游戏时长开关',
      'key_combo': '覆盖层快捷键',
      'screenshot_combo': '截图快捷键',
      'Font_Override': '自定义字体文件',
      'Font_Override_Achievement_Title': '成就标题字体',
      'Font_Override_Achievement_Description': '成就描述字体',
      'Font_Size': '字体大小',
      'Font_Size_FPS': 'FPS 字体大小',
      'Font_Size_Achievement_Title': '成就标题字体大小',
      'Font_Size_Achievement_Description': '成就描述字体大小',
      'Font_Achievement_Title_Bold': '成就标题加粗',
      'Icon_Size': '图标大小',
      'Font_Glyph_Extra_Spacing_x': '字体水平字间距',
      'Font_Glyph_Extra_Spacing_y': '字体垂直字间距',
      'Notification_R': '通知背景红色分量',
      'Notification_G': '通知背景绿色分量',
      'Notification_B': '通知背景蓝色分量',
      'Notification_A': '通知背景透明度',
      'Notification_Rounding': '通知圆角',
      'Notification_Margin_x': '通知水平边距',
      'Notification_Margin_y': '通知垂直边距',
      'Notification_Animation': '通知动画时长',
      'Notification_Duration_Progress': '进度通知时长',
      'Notification_Duration_Achievement': '成就通知时长',
      'Notification_Duration_Invitation': '邀请通知时长',
      'Notification_Duration_Chat': '聊天通知时长',
      'Notification_Duration_Screenshot': '截图通知时长',
      'Achievement_Notification_Delay': '成就通知延迟',
      'Achievement_Unlock_Datetime_Format': '成就解锁时间格式',
      'Screenshot_Datetime_Format': '截图时间格式',
      'Show_Notification_History': '显示通知历史',
      'Show_Achievement_List': '显示成就列表',
      'Unlocked_Expanded': '默认展开已解锁成就',
      'Locked_Expanded': '默认展开未解锁成就',
      'Show_Playtime_In_User_Info': '在用户信息中显示游戏时长',
      'Background_R': '覆盖层背景红色分量',
      'Background_G': '覆盖层背景绿色分量',
      'Background_B': '覆盖层背景蓝色分量',
      'Background_A': '覆盖层背景透明度',
      'Element_R': '界面元素红色分量',
      'Element_G': '界面元素绿色分量',
      'Element_B': '界面元素蓝色分量',
      'Element_A': '界面元素透明度',
      'ElementHovered_R': '悬停元素红色分量',
      'ElementHovered_G': '悬停元素绿色分量',
      'ElementHovered_B': '悬停元素蓝色分量',
      'ElementHovered_A': '悬停元素透明度',
      'ElementActive_R': '激活元素红色分量',
      'ElementActive_G': '激活元素绿色分量',
      'ElementActive_B': '激活元素蓝色分量',
      'ElementActive_A': '激活元素透明度',
      'PosAchievement': '成就通知位置',
      'PosInvitation': '邀请通知位置',
      'PosChatMsg': '聊天通知位置',
      'Stats_Background_R': '统计面板背景红色分量',
      'Stats_Background_G': '统计面板背景绿色分量',
      'Stats_Background_B': '统计面板背景蓝色分量',
      'Stats_Background_A': '统计面板背景透明度',
      'Stats_Text_R': '统计文字红色分量',
      'Stats_Text_G': '统计文字绿色分量',
      'Stats_Text_B': '统计文字蓝色分量',
      'Stats_Text_A': '统计文字透明度',
      'Stats_Pos_x': '统计面板水平位置',
      'Stats_Pos_y': '统计面板垂直位置',
      'name': '名称',
      'displayName': '显示名称',
      'description': '说明',
      'hidden': '隐藏',
      'icon': '图标路径',
      'icongray': '未解锁图标路径',
      'unlock_percentage': '全球解锁率',
      'default': '默认值',
      'global': '全局值',
      'build_id': '版本 ID',
      'protected': '受密码保护的分支',
      'time_updated': '上次更新时间',
      'quantity': '数量',
      'definition': '物品定义',
      'title': '标题',
      'primary_filename': '主文件名',
      'preview_filename': '预览文件名',
      'gc_profile': 'Game Coordinator 配置',
      'gc_version': 'Game Coordinator 版本',
      'other': '$field',
    });
    return '$_temp0';
  }

  @override
  String get jsonEditorKey => '键';

  @override
  String get jsonEditorType => '类型';

  @override
  String get jsonEditorObject => '对象';

  @override
  String get jsonEditorArray => '数组';

  @override
  String get jsonEditorString => '文本';

  @override
  String get jsonEditorNumber => '数字';

  @override
  String get jsonEditorBoolean => '布尔值';

  @override
  String get jsonEditorNull => '空值';

  @override
  String get jsonEditorDuplicateKey => '此键已存在。';

  @override
  String get goldbergLeaderboardSortMethod => '排序方式';

  @override
  String get goldbergLeaderboardDisplayType => '显示类型';

  @override
  String get goldbergClanTag => '群组标签';

  @override
  String goldbergDocumentName(String document) {
    String _temp0 = intl.Intl.selectLogic(document, {
      'main': '主配置',
      'user': '玩家身份与存档',
      'app': '应用与 DLC',
      'overlay': '覆盖层与通知',
      'achievements': '成就定义',
      'stats': '统计数据',
      'items': '物品定义',
      'default_items': '初始库存',
      'leaderboards': '排行榜',
      'mods': '创意工坊模组',
      'branches': '游戏分支',
      'gc': '游戏协调器',
      'broadcasts': '广播目标地址',
      'invites': '自动接受邀请',
      'depots': '已安装内容库',
      'installed_apps': '已安装应用',
      'keys': '产品密钥',
      'groups': '已加入的 Steam 群组',
      'clans': '群组名称与标签',
      'languages': '支持的语言',
      'appid': '游戏 AppID',
      'interfaces': 'Steam 接口版本',
      'game_controls': '游戏操作映射',
      'menu_controls': '菜单操作映射',
      'controller': '控制器动作映射',
      'other': '其他配置',
    });
    return '$_temp0';
  }

  @override
  String goldbergDocumentSummary(String document) {
    String _temp0 = intl.Intl.selectLogic(document, {
      'main': '设置身份票据、网络联机、统计行为和游戏兼容选项。',
      'user': '设置游戏读取的昵称、SteamID64、语言和存档位置。',
      'app': '设置当前分支、DLC、Steam Input 和云存档目录。',
      'overlay': '设置实验性游戏内覆盖层、通知、快捷键和外观。',
      'achievements': '定义游戏内部成就名称、显示文本和成就图标。',
      'stats': '定义游戏可读取和更新的统计项、类型、初始值和全局值。',
      'items': '按物品定义 ID 配置名称、类型和游戏需要的其他属性。',
      'default_items': '为库存实例指定物品定义和初始数量。',
      'leaderboards': '定义排行榜名称、排序方式和分数显示形式。',
      'mods': '按创意工坊文件 ID 提供模组标题、文件和预览图信息。',
      'branches': '列出游戏可查询的分支及对应构建信息。',
      'gc': '指定游戏协调器配置档案及版本。',
      'broadcasts': '为局域网发现指定额外的广播 IP 或域名。',
      'invites': '指定会自动接受其游戏或大厅邀请的 SteamID64。',
      'depots': '向游戏报告已安装的 Depot ID，部分游戏用它识别 DLC。',
      'installed_apps': '向游戏报告此列表中的 AppID 已安装；这不会安装任何游戏。',
      'keys': '提供游戏请求的 CD 密钥或购买凭证密钥。',
      'groups': '向游戏报告已加入的 Steam 群组 ID。',
      'clans': '配置群组 ID、名称和游戏内显示的群组标签。',
      'languages': '限制游戏可用的 Steam API 语言代码；第一项也是语言回退值。',
      'appid': '指定此游戏使用的 Steam AppID。',
      'interfaces': '记录原始 Steam API 使用的接口版本名称。',
      'game_controls': '为游戏操作集绑定按钮、摇杆和扳机。',
      'menu_controls': '为菜单操作集绑定导航、确认、返回等动作。',
      'controller': '配置本游戏的其他控制器操作集。',
      'other': '编辑此游戏的附加配置。',
    });
    return '$_temp0';
  }

  @override
  String goldbergDocumentFormat(String format) {
    String _temp0 = intl.Intl.selectLogic(format, {
      'ini':
          'INI：使用 [分区] 和 键=值；布尔值 1=启用、0=禁用。数字直接填写，只保留需要覆盖的配置。以 # 或 ; 开头的行是注释。',
      'achievements': 'JSON 数组：每项是一个成就对象；name 是游戏内部名称。icon 和 icongray 使用相对于 steam_settings 的图标路径；unlock_percentage 为 0–100。保持原始字段类型。',
      'stats': 'JSON 数组：每项包含 name、type、default 和 global。type 使用 int、float 或 avgrate；默认值和全局值应与统计类型相符。',
      'items': 'JSON 对象：键是物品定义 ID，值是物品属性对象。物品 ID 和属性必须与游戏匹配，未认识的属性应保留。',
      'default_items': 'JSON 对象：键是库存实例 ID；definition 指向物品定义 ID，quantity 是初始数量。它与物品定义是两份不同配置。',
      'mods': 'JSON 对象：键为创意工坊文件 ID。primary_filename 指向 steam_settings/mods/该ID 下的文件，preview_filename 指向 steam_settings/mod_images/该ID 下的图片。',
      'branches': 'JSON 数组：每项描述一个分支，可包含 name、description、protected、build_id 和 time_updated。应用配置中的 branch_name 必须与这里的 name 对应。',
      'gc': 'JSON 对象：gc_profile 是配置档案名称，gc_version 是版本数字；请使用当前游戏适用的值。',
      'leaderboards': '每行 NAME=sort=display。sort：0=无、1=升序、2=降序；display：0=无、1=数字、2=秒、3=毫秒。名称应与游戏查询的内部排行榜名称一致。',
      'broadcasts': '每行一个 IP 地址或域名，不使用 键=值；填写模拟器应发送发现广播的目标。',
      'invites': '每行一个 SteamID64。文件存在但为空时会自动接受任何人的邀请；列出 ID 后，只自动接受这些人的邀请，其他邀请仍通过覆盖层显示。',
      'depots': '每行一个十进制 Depot ID，不使用 AppID 或内容清单 Manifest ID 代替。',
      'installed_apps':
          '每行一个十进制 AppID。4294967295 不允许使用。删除该文件与保存空文件的语义不同；空文件表示一个空列表。',
      'keys': '每行 AppID=产品密钥。以 # 开头的行是注释，空行会被忽略；不要把账号密码写在这里。',
      'groups': '每行一个 Steam 群组的 64 位 ID，不填写玩家 SteamID64、群组网址、名称或标签。',
      'clans': '每行依次填写群组 ID、名称、标签，用制表符分隔；可视化编辑会生成相应分隔符。群组 ID 必须是真实有效的 64 位 ID。',
      'languages': '每行一个 Steam API 语言码，如 english、schinese、japanese。玩家语言应包含在此列表中；否则模拟器会使用第一项。',
      'appid': '文件仅包含一个十进制 AppID，可在末尾换行；不要填写游戏名称或商店网址。',
      'interfaces':
          '每行一个原始 DLL 中的接口版本标识，如 SteamClient015。应从原始游戏 DLL 生成，不能通过更改数字猜测版本。',
      'controller': '每行 动作名=按钮名；多个按钮用逗号分隔。摇杆或扳机可用 动作名=模拟输入名=输入模式。动作名和操作集文件名需与游戏一致，当前支持 XInput 控制器。',
      'text': '纯文本配置；按此游戏或当前工具版本要求逐行填写，保留已有行的含义。',
      'json': '使用有效的 JSON 对象或数组，文本使用双引号，不添加注释或末尾多余逗号。保留已有字段和值类型。',
      'other': '纯文本配置；按此游戏或当前工具版本要求逐行填写，保留已有行的含义。',
    });
    return '$_temp0';
  }

  @override
  String goldbergFieldDescription(String field) {
    String _temp0 = intl.Intl.selectLogic(field, {
      'new_app_ticket': '生成新版认证票据；非常旧的游戏可能需要关闭。',
      'gc_token': '在新版认证票据中加入 Game Coordinator 令牌。',
      'block_unknown_clients': '游戏服务器只接受正常 Steam 客户端和已知模拟器的连接。',
      'steam_deck': '旧版 Steam Deck 模拟开关；此选项已弃用，优先使用 Steam 硬件类型。',
      'steam_hardware_type':
          '0=普通设备，1=Steam Deck，2=Steam Machine，3=Steam Frame。此值仅影响向游戏报告的硬件类型。',
      'steam_hardware_default_config': '0=自动或未指定；1/2/3/4=低/中/高/最高预设；5/6/7=Deck/Machine/Frame。未指定时模拟器可按设备类型选择。',
      'is_under_proton': '让游戏认为当前运行在 Proton 环境中。',
      'enable_account_avatar': '启用账号头像功能；还需提供账号头像图片。',
      'enable_voice_chat': '启用实验性语音聊天；包内说明指出它可能增加占用、降低性能或造成崩溃。',
      'immediate_gameserver_stats': '立即同步玩家统计与成就，替代等待下一次回调；包内说明不推荐启用。',
      'matchmaking_server_list_actual_type':
          '返回游戏请求的真实服务器列表类型，而不是一律返回局域网类型；包内说明指出可能破坏部分游戏。',
      'matchmaking_server_details_via_source_query':
          '通过实际 Source 查询获取匹配服务器详情，替代本地广播数据；包内说明指出可能破坏部分游戏。',
      'crash_printer_location': '基础崩溃日志输出文件；相对路径从模拟器 DLL 所在目录计算，留空时不指定输出。',
      'disable_leaderboards_create_unknown': '关闭查询未知排行榜时自动创建并返回成功的默认行为。',
      'allow_unknown_stats': '允许保存未在统计定义中声明的统计项；关闭时这些读写请求会被拒绝。',
      'stat_achievement_progress_functionality':
          '统计项关联成就时，更新进度文件和覆盖层通知；高频统计更新时可关闭以减少写盘和通知。',
      'save_only_higher_stat_achievement_progress':
          '仅保存更高的关联成就进度，避免反复写入较低值；不改变统计值本身。',
      'paginated_achievements_icons':
          '每次回调加载的成就图标数；每个成就含锁定和解锁两张。-1=禁用图标加载，0=按需加载；过大会拖慢启动。',
      'record_playtime': '在当前游戏的 GSE 存档目录记录 playtime.txt，每分钟更新，重新启动后继续累计。',
      'pause_total_when_unfocused': '窗口失去焦点时暂停累计总游戏时长。',
      'pause_session_when_unfocused': '窗口失去焦点时暂停本次会话的游戏时长。',
      'disable_lan_only': '仅用于 Windows 实验版：不拦截系统网络 API，允许外部网络请求。',
      'disable_networking': '停用 Steam 网络接口、大厅等功能；不会阻止游戏直接调用系统网络。',
      'listen_port': 'UDP/TCP 监听端口，范围 0–65535，默认 47584；联机玩家应使用相同端口。',
      'offline': '向游戏报告 Steam 处于离线模式，主要影响 BLoggedOn 返回值；不会自动断开系统网络。',
      'disable_sharing_stats_with_gameserver':
          '不向游戏服务器共享统计或成就，同时禁用 ISteamGameServerStats。',
      'disable_source_query': '不向服务器浏览器发送游戏服务器详情；仅对游戏服务器有效。',
      'share_leaderboards_over_network': '与同一网络、同一游戏的其他玩家共享排行榜分数；同步不一定完整。',
      'disable_lobby_creation': '阻止游戏通过 Steam 匹配接口创建大厅。',
      'download_steamhttp_requests': '将 Steam HTTP 接口的外部响应下载到 steam_settings/http；需允许外网且保持 Steam 网络启用，不支持游戏直接调用系统 HTTP。',
      'achievements_bypass': '让设置成就的接口始终返回成功，用于特定游戏的兼容问题。',
      'force_steamhttp_success': '让 Steam HTTP 发送接口始终返回成功，用于特定游戏的兼容问题。',
      'disable_steamoverlaygameid_env_var':
          '不写入 SteamOverlayGameId 环境变量；可用于非 Steam 游戏的 Steam Input 兼容。',
      'enable_steam_preowned_ids':
          '加入模拟器预置的已拥有应用和 DLC ID；部分 Source 游戏会使用这些 ID。',
      'steam_game_stats_reports_dir':
          '将 ISteamGameStats 报告写入此目录；留空时不写入，目录必须可写。相对路径以 DLL 目录为基准。',
      'free_weekend': '让游戏将玩家识别为免费周末玩家，可能影响该游戏的奖励或成就逻辑。',
      'use_32bit_inventory_item_ids': '只生成 32 位库存实例 ID，用于不正确处理 64 位 ID 的旧版游戏。',
      'account_name': '向游戏报告的玩家昵称，可从本机 Steam 账号快捷选择。',
      'account_steamid':
          '向游戏报告的 SteamID64；填写十进制数字，可从本机账号选择。无效值会被模拟器忽略并生成其他 ID。',
      'ticket': 'Base64 编码的加密应用票据，直接粘贴编码内容，不添加引号或换行。',
      'alt_steamid': '用于加密存档的备用 SteamID；只在确实需要旧存档身份时填写。',
      'alt_steamid_count': '接口被调用达到此次数后，模拟器会切换为备用 SteamID。',
      'language': '填写 Steam API 语言代码，且应包含在支持语言列表中，如 english 或 schinese。',
      'ip_country': '游戏查询位置时返回的 ISO 两位国家代码，如 US、CN。',
      'local_save_path': '覆盖全局存档与设置位置；可用绝对路径或相对于模拟器 DLL 的路径，填写后忽略全局设置目录。',
      'saves_folder_name': '全局存档基础目录名称；仅在未设置本地存档路径时有效。',
      'is_beta_branch': '让游戏认为当前使用测试分支，而不是默认的正式分支。',
      'branch_name': '当前分支名称必须也存在于游戏分支定义中；不存在时模拟器使用 public。',
      'unlock_all':
          '1=向游戏报告所有 DLC 已解锁；0=仅报告下方列出的 DLC。某些游戏会检查隐藏或虚构 DLC，应按游戏需要选择。',
      'steam_input':
          '开启 Steam Input；controller 目录存在操作集时也会自动启用，当前仅支持 XInput 控制器。',
      'controller_type':
          '向 Steam Input 报告的控制器型号；选择 Xbox、PlayStation 或 Switch 类型标识。',
      'create_default_dir': '启动时创建 Steam userdata 下当前账号与 AppID 的默认云存档目录。',
      'create_specific_dirs': '启动时创建当前系统分区中列出的云存档目录；适合要求目录预先存在的游戏。',
      'dlc_entry': '键填写十进制 DLC AppID，值填写 DLC 名称；每个 DLC 一条，不使用示例 ID。',
      'app_path':
          '键为应用或 DLC AppID，值为安装目录。相对路径以 Steam API DLL 所在目录为基准；留空可显式报告空路径。',
      'cloud_path': '键使用 dir1、dir2 等；值为启动时需创建的目录。可在示例中查看云目录变量的双冒号写法。',
      'enable_experimental_overlay': '启用游戏内实验性覆盖层；需要相应模拟器构建，可能导致崩溃。',
      'hook_delay_sec': '尝试检测和挂接 DirectX、OpenGL 等渲染器前等待的秒数。',
      'renderer_detector_timeout_sec': '渲染器检测的超时时间，单位为秒。',
      'disable_achievement_notification': '不显示成就解锁通知；不改变成就状态。',
      'disable_friend_notification': '不显示好友邀请和聊天消息通知。',
      'disable_achievement_progress': '不显示成就进度通知；不改变成就或统计进度。',
      'disable_warning_any': '隐藏覆盖层中的全部警告提示。',
      'disable_warning_bad_appid': '隐藏覆盖层中的 AppID 异常警告。',
      'disable_warning_local_save': '隐藏覆盖层中的本地存档配置警告。',
      'upload_achievements_icons_to_gpu':
          '将成就图标上传到 GPU 以供显示；关闭可避开持续上传失败导致的掉帧，但覆盖层不再显示图标。',
      'fps_averaging_window': '计算平均 FPS 和帧时间的帧数，最小为 1；越大越平稳，但短时变化越不明显。',
      'overlay_always_show_user_info': '持续显示用户信息，即使覆盖层主窗口未展开。',
      'overlay_always_show_fps': '持续显示 FPS，而不必打开覆盖层主窗口。',
      'overlay_always_show_frametime': '持续显示帧时间，而不必打开覆盖层主窗口。',
      'overlay_always_show_playtime': '持续显示游戏时长，而不必打开覆盖层主窗口。',
      'enable_screenshot': '开启截图快捷键；关闭后截图图库和固定图片功能仍可用。',
      'overlay_button': '控制覆盖层中对应按钮或复选框是否显示；1=显示，0=隐藏。',
      'key_combo': '显示或隐藏覆盖层的组合键，用 + 连接，如 shift + tab。',
      'screenshot_combo': '截图组合键，与覆盖层快捷键使用相同语法，如 f12。',
      'font_file': '自定义 TrueType 字体；可填写绝对路径。相对路径先在本游戏 steam_settings/fonts 查找，再在全局字体目录查找；留空使用默认字体。',
      'font_size': '覆盖层全局字号；内置字体推荐使用 16 的倍数。',
      'independent_font_size': '独立字号；小于或等于 0 时使用覆盖层全局字号。',
      'font_achievement_title_bold': '为成就标题使用粗体，不影响成就说明文字。',
      'icon_size': '加载成就图标时使用的尺寸，同时影响覆盖层图标和相关接口返回的图片。',
      'glyph_spacing': '字体字符的额外水平或垂直间距。',
      'color': '对应颜色的红、绿、蓝或透明度分量，通常填写 0–1；透明度 0=完全透明，1=不透明。',
      'active_color': '激活状态界面元素的颜色分量；包内默认 -1 表示保留默认配置，其余使用 0–1。',
      'notification_rounding': '通知背景的圆角大小。',
      'notification_margin': '通知与相邻边缘的水平或垂直距离。',
      'notification_animation': '通知动画时长，单位为秒；0=关闭动画。',
      'notification_duration': '对应类型通知保留的时长，单位为秒。',
      'achievement_notification_delay': '两次成就通知之间的最短秒数；0=立即显示所有成就通知。',
      'datetime_format': '使用 strftime 日期时间格式；输出最多 79 个字符，超过时模拟器使用内置格式。',
      'show_notification_history': '打开覆盖层时默认显示通知历史面板。',
      'show_achievement_list': '打开覆盖层时默认显示成就列表窗口。',
      'unlocked_expanded': '打开成就列表时默认展开已解锁部分。',
      'locked_expanded': '打开成就列表时默认展开未解锁部分。',
      'show_playtime_in_user_info': '在用户信息中显示游戏时长；还需在主配置启用时长记录。',
      'notification_position':
          '通知显示位置；top/bot 表示上/下，left/center/right 表示左/中/右。',
      'stats_pos_x': 'FPS 面板横向位置，0–1；0=左，1=右。',
      'stats_pos_y': 'FPS 面板纵向位置，0–1；0=上，1=下。',
      'other': '',
    });
    return '$_temp0';
  }

  @override
  String get goldbergFormatHelpTitle => '格式与编写说明';

  @override
  String get goldbergFormatHelpAction => '格式与编写说明';

  @override
  String get goldbergExampleTitle => '格式示例';

  @override
  String get goldbergFieldKeyLabel => '配置键';

  @override
  String get goldbergFormatHelpExampleNote =>
      '示例仅用于说明格式；其中 ID、名称和路径应换成当前游戏的实际值，不会自动写入配置。';

  @override
  String get offlinePatchInstallTitle => '安装离线补丁';

  @override
  String get offlinePatchDeploy => '部署';

  @override
  String get offlinePatchBasicSettings => '基础配置';

  @override
  String get offlinePatchBuildMode => '部署方式';

  @override
  String get offlinePatchBuildSingle => '单机 · 标准 Steam API';

  @override
  String get offlinePatchBuildLan => '局域网联机 · Steam API';

  @override
  String get offlinePatchBuildOnlineFix => '局域网联机 · OnlineFix 兼容';

  @override
  String get offlinePatchBuildOnlineFixHelp =>
      '允许联机补丁访问外网完成登录，并启用 GBE 局域网功能和覆盖层，供支持 Steam 邀请接口的游戏邀请局域网好友。';

  @override
  String get offlinePatchBuildClient => '局域网联机 · SteamClient 注入';

  @override
  String get offlinePatchGameExecutable => '游戏主程序';

  @override
  String get offlinePatchSteamSavePath => '使用 Steam 存档路径';

  @override
  String get offlinePatchSteamSaveUnavailable => '选择本机 Steam 账号和游戏后可用。';

  @override
  String get offlinePatchSteamless => 'Steamless 脱壳';

  @override
  String get offlinePatchUnpackAction => '手动脱壳';

  @override
  String get offlinePatchUtilities => '补丁工具';

  @override
  String get offlinePatchGoldbergPackages => 'Goldberg 版本';

  @override
  String get offlinePatchSteamlessPackages => 'Steamless 版本';

  @override
  String get offlinePatchRedeploy => '重新部署';

  @override
  String get offlinePatchUnsupportedFeature => '当前安装的是单机补丁，此项不可编辑。';

  @override
  String get offlinePatchSteamApiMissing => '所选目录中没有找到 Steam API DLL。';

  @override
  String get offlinePatchExecutableRequired => '请先选择游戏主程序。';

  @override
  String get offlinePatchInvalidExecutable => '请选择游戏目录中的有效 Windows 主程序。';

  @override
  String get offlinePatchInvalidPe => '文件不是受支持的 Windows x86 或 x64 程序。';

  @override
  String get offlinePatchInvalidBackup => '无法读取备份记录，请查看详细信息。';

  @override
  String get offlinePatchInvalidUnpackedOutput =>
      'Steamless 没有生成有效的脱壳程序，原文件已保留。';

  @override
  String get offlinePatchSourceChanged => '运行期间原程序发生变化，请重新选择后再试。';

  @override
  String get goldbergGenerateInfo => '一键生成配置信息';

  @override
  String get goldbergGeneratingInfo => '正在生成…';

  @override
  String get goldbergGenerationLeavePageWarning => '离开此页面将中断生成。';

  @override
  String get goldbergGenerateHint =>
      '按 AppID 获取可用资料，不保证全部获取。现有配置优先保留，生成内容先合并到草稿，点击保存后写入当前配置目录。';

  @override
  String get goldbergGenerateApplication => '语言、Depot 与分支';

  @override
  String get goldbergGenerateLocalConfiguration => '本机游戏配置';

  @override
  String get goldbergGenerateInterfaces => 'Steam 接口版本';

  @override
  String goldbergGenerateTaskTitle(String game) {
    return '生成配置 · $game';
  }

  @override
  String goldbergGenerateProgress(String phase, int completed, int total) {
    return '$phase · $completed/$total';
  }

  @override
  String get goldbergGenerateDlc => 'DLC 资料';

  @override
  String get goldbergGenerateSchema => '成就与统计定义';

  @override
  String get goldbergGenerateInventory => '物品定义';

  @override
  String get goldbergGenerateControllers => '手柄配置';

  @override
  String get goldbergGenerateImages => '成就图标';

  @override
  String get goldbergGenerateComplete => '资料获取完成';

  @override
  String get goldbergGeneratePartial => '已获取部分资料';

  @override
  String goldbergGenerateStaged(int count) {
    return '$count 个文件待保存';
  }

  @override
  String goldbergGenerateCount(int count) {
    return '$count 项';
  }

  @override
  String get goldbergGenerateCached => '使用本机缓存中的游戏定义。';

  @override
  String get goldbergGenerateInvalidData => '返回资料无法解析，已有配置已保留。';

  @override
  String get goldbergGenerateUnavailable => '未能获取，可能需要 Steam 登录权限或游戏未提供此类资料。';

  @override
  String get goldbergGenerateStatusComplete => '已获取';

  @override
  String get goldbergGenerateStatusPartial => '部分获取';

  @override
  String get goldbergGenerateStatusUnavailable => '未获取';

  @override
  String get goldbergGenerateStatusEmpty => '无资料';

  @override
  String get steamlessConfigurationTitle => 'Steamless 脱壳配置';

  @override
  String get steamlessKeepBind => '保留 .bind 节';

  @override
  String get steamlessKeepBindHelp => '保留程序中的 .bind 节，默认开启。';

  @override
  String get steamlessKeepStub => '保留 DOS stub';

  @override
  String get steamlessKeepStubHelp => '保留原程序的 DOS stub 数据。';

  @override
  String get steamlessRealign => '节重对齐';

  @override
  String get steamlessRealignHelp => '重新对齐脱壳后程序的节布局。';

  @override
  String get steamlessRecalculateChecksum => '重算校验和';

  @override
  String get steamlessRecalculateChecksumHelp => '重新计算脱壳后程序的 PE 文件校验和。';

  @override
  String get steamlessExperimental => '实验性功能';

  @override
  String get steamlessExperimentalHelp => '启用当前 Steamless 版本提供的实验性处理。';

  @override
  String get steamlessStartUnpack => '开始脱壳';

  @override
  String get uiCopy => '复制';

  @override
  String get uiCut => '剪切';

  @override
  String get uiPaste => '粘贴';

  @override
  String get steamExitRequestFailed => '无法请求 Steam 正常退出。';

  @override
  String get steamExitTimedOut => 'Steam 未能在超时时间内退出。';

  @override
  String get steamUpdateCheckBlocked => '请先在上方允许 Steam 更新检查和强制更新，再触发更新。';

  @override
  String get triggerSteamUpdate => '触发 Steam 更新检查';

  @override
  String get triggerSteamUpdateHint => '正常退出 Steam 后触发客户端更新检查，并重新启动 Steam。';

  @override
  String get triggerSteamUpdateDescription =>
      'Steam 将正常退出并重新启动，以检查客户端更新。请先允许上方两个 Steam 更新选项。';

  @override
  String get steamUpdateTriggered => 'Steam 已重新启动，已请求更新检查。';

  @override
  String get checkSteamSignaturesAtStartup => '启动时检查 Steam 签名更新';

  @override
  String get checkSteamSignatureUpdates => '检查 Steam 签名更新';

  @override
  String get updateSteamSignatures => '更新 Steam 签名';

  @override
  String steamSignatureUpdateAvailable(String build) {
    return 'Steam 签名可更新 · $build';
  }

  @override
  String steamSignatureUpdateFiles(int count) {
    return '$count 个签名文件待更新';
  }

  @override
  String steamSignaturesUpdated(int count) {
    return '已更新 $count 个 Steam 签名文件，重新启动 Steam 后生效。';
  }

  @override
  String get steamSignatureUpdateChanged => 'Steam 版本或签名来源已改变，请重新检查签名更新。';

  @override
  String get deleteSteamSignatures => '删除 Steam 签名';

  @override
  String get deleteSteamSignaturesDescription =>
      '清空已缓存的签名，下次启动 Steam 时由内核从已保存的数据来源重新获取。';

  @override
  String get deleteSteamSignaturesConfirmation =>
      '将先退出 Steam，再删除当前内核安装目录中的 Steam 签名文件。下次启动 Steam 时，内核会从已保存的数据来源重新获取签名。';

  @override
  String steamSignaturesDeleted(int count) {
    return '已删除 $count 个 Steam 签名文件，下次启动 Steam 时由内核重新获取。';
  }

  @override
  String get mpPickPorts => '选择端口';

  @override
  String get mpPickSinglePort => '选择端口';

  @override
  String get mpPickerManual => '手动添加';

  @override
  String get mpPickerProtocol => '协议';

  @override
  String get mpPickerAddress => '本机或局域网地址';

  @override
  String get mpPickerAddressInvalid => '请输入本机地址、局域网 IPv4 或可解析到局域网的主机名。';

  @override
  String get mpPickerMap => '映射到其他端口';

  @override
  String get mpPickerExposed => '映射端口';

  @override
  String get mpPickerConflict => '同一协议的映射端口重复，请移除冲突项或更换映射端口。';

  @override
  String get mpPickerLimit => '最多可跟踪 32 个程序。';

  @override
  String get mpPickerOnePort => '只能共享一个端口。选择新端口或跟踪程序会替换当前选择。';

  @override
  String get mpPickerUnsupported => '请在「已选择」中移除协议不受支持的端口。';

  @override
  String get mpPickerInvalid => '已保存的端口设置无效，请重新选择。';

  @override
  String get mpPickerProcesses => '本机进程';

  @override
  String get mpPickerSearch => '搜索进程名或端口';

  @override
  String get mpPickerHideTemporary => '隐藏临时端口';

  @override
  String mpPickerBackground(int count) {
    return '显示后台服务（$count）';
  }

  @override
  String get mpPickerAddAll => '添加该进程的所有可见端口';

  @override
  String get mpPickerTrack => '跟踪';

  @override
  String get mpPickerTrackHelp => '跟踪会按程序完整路径查找监听端口。列表筛选仅影响显示。';

  @override
  String get mpPickerExclude => '跟踪时排除的端口';

  @override
  String get mpPickerExcludeInvalid => '请用英文逗号分隔端口或范围，例如 80,443,9000-9010。';

  @override
  String get mpPickerNoPorts => '未找到符合条件的监听端口';

  @override
  String get mpPickerScanFailed => '读取本机监听端口失败，请刷新重试。';

  @override
  String get mpTitle => '游戏联机';

  @override
  String get mpSummary => '创建或加入房间，和好友共享游戏端口或虚拟局域网。';

  @override
  String get mpMethod => '联机方式';

  @override
  String get mpHost => '创建房间';

  @override
  String get mpJoin => '加入房间';

  @override
  String get mpLeave => '退出房间';

  @override
  String get mpEnd => '关闭房间';

  @override
  String get mpOpening => '正在连接…';

  @override
  String get mpHosting => '房间已创建';

  @override
  String get mpJoined => '已加入房间';

  @override
  String get mpStopping => '正在停止…';

  @override
  String get mpAddress => '游戏地址';

  @override
  String get mpLanLocal => '本机虚拟地址';

  @override
  String get mpLanDevices => '局域网设备';

  @override
  String get mpCode => '邀请码';

  @override
  String get mpCopy => '复制';

  @override
  String get mpCopied => '已复制';

  @override
  String mpPeers(int count) {
    return '已连接玩家：$count';
  }

  @override
  String get mpSettings => '联机设置';

  @override
  String get mpPickPng => '选择 PNG 图片';

  @override
  String get mpImagePathInvalid => '请选择 PNG 图片，文件路径最多 4096 字节。';

  @override
  String get mpPorts => '游戏端口';

  @override
  String get mpPortsRequired => '请至少选择一个可共享的端口。';

  @override
  String mpPortsLimit(int count) {
    return '此插件最多共享 $count 个端口。请手动选择端口或调整跟踪规则。';
  }

  @override
  String get mpPortsFixed => '创建房间后，共享端口将锁定。';

  @override
  String get mpPrimaryConflict => '该服务或映射端口已用作主端口。请选择其他端口。';

  @override
  String get mpPrimaryFixed => '创建房间后，主端口将锁定。进入房间后可添加额外端口。';

  @override
  String get mpWaitingForPort => '请等待游戏打开端口，或手动选择端口。';

  @override
  String mpResolvedPorts(int count) {
    return '已匹配 $count 个端口';
  }

  @override
  String mpPortCount(int ports, int apps) {
    return '手动添加 $ports 个端口，跟踪 $apps 个程序';
  }

  @override
  String get mpShared => '共享中的端口';

  @override
  String get mpSharedFixed => '已锁定的共享端口';

  @override
  String get mpWaiting => '等待游戏打开端口';

  @override
  String get mpNoSharedPorts => '尚未共享端口';

  @override
  String get mpWaitingForHost => '等待房主共享端口';

  @override
  String get mpLocal => '本机端口';

  @override
  String get mpPluginFolder => '打开联机插件目录';

  @override
  String get mpMissing => '未找到联机插件';

  @override
  String get mpInvalid => '无法加载这些插件，请检查清单、可执行文件和重复的插件 ID。';

  @override
  String get mpConfigError => '请检查必填项和配置值。';

  @override
  String get mpRuntimeError => '联机核心无法启动，请检查安装文件。';

  @override
  String get mpProtocolError => '插件返回了无效数据。';

  @override
  String get mpLaunchError => '联机插件无法启动或意外退出。';

  @override
  String get mpDisconnected => '与房间的连接已断开。';

  @override
  String get mpTimeout => '连接超时，请重试。';

  @override
  String get mpBindError => '无法绑定本机游戏端口，请检查端口占用。';

  @override
  String get mpInviteError => '邀请码无效或与当前联机方式不匹配。';

  @override
  String get mpPortError => '请检查端口规则，端口范围为 1–65535。';

  @override
  String get mpClearHistoryMessage => '将移除所有联机记录，已保存的房间预设仍可使用。';

  @override
  String mpError(String code) {
    return '联机操作失败（$code）';
  }

  @override
  String get mpFriends => '邀请好友';

  @override
  String get mpNoFriends => '暂无好友';

  @override
  String get mpNoOnlineFriends => '暂无在线好友';

  @override
  String get mpFriendOnline => '在线';

  @override
  String get mpFriendOffline => '离线';

  @override
  String get mpHideOffline => '隐藏离线好友';

  @override
  String get mpShowOffline => '显示离线好友';

  @override
  String get mpSendInvite => '发送邀请码';

  @override
  String get mpSent => '已发送';

  @override
  String get mpSendFailed => '发送失败，请重试。';

  @override
  String get mpAccount => '联机账号';

  @override
  String get mpPlayerProfile => '玩家资料';

  @override
  String get mpSignedIn => '已登录';

  @override
  String get mpCheckingAccount => '正在检查登录状态';

  @override
  String get mpAccountUnknown => '登录状态未知';

  @override
  String get mpPlayerNameInvalid => '请填写有效昵称，长度最多 256 字节。';

  @override
  String get mpCheck => '检查登录状态';

  @override
  String get mpSignedOut => '尚未登录';

  @override
  String get mpLoginWait => '请在浏览器中完成授权';

  @override
  String get mpLoginOpen => '打开授权页面';

  @override
  String get mpLoginError => '无法打开授权页面。';

  @override
  String get mpSaved => '联机配置已保存';

  @override
  String get mpSaveError => '无法保存联机配置。';

  @override
  String get mpRefresh => '刷新插件';

  @override
  String get mpTrackExecutable => '选择要跟踪的游戏程序';

  @override
  String get mpPluginHint => '将插件文件夹放入联机插件目录后刷新列表。仅运行信任的插件。';

  @override
  String get mpTracking => '跟踪的程序';

  @override
  String get mpRefreshAccount => '刷新账号';

  @override
  String mpPickerSelected(int count) {
    return '已选择（$count）';
  }

  @override
  String mpPickerProcessInfo(int pid, String memory) {
    return 'PID $pid · $memory';
  }

  @override
  String mpPickerMappedTo(int port) {
    return '映射到端口 $port';
  }

  @override
  String mpPickerTracking(String name) {
    return '跟踪 · $name';
  }

  @override
  String get mpShowCode => '显示邀请码';

  @override
  String get mpHideCode => '隐藏邀请码';

  @override
  String get mpPluginManager => '联机插件管理';

  @override
  String get mpBuiltinPlugins => '内置插件';

  @override
  String get mpExternalPlugins => '外置插件';

  @override
  String get mpNoExternalPlugins => '尚未安装外置插件';

  @override
  String get mpInstallPlugin => '安装插件';

  @override
  String get mpDropPlugin => '将插件 ZIP 包或插件文件夹拖到这里安装';

  @override
  String get mpPluginId => '插件 ID';

  @override
  String get mpPluginEntry => '入口';

  @override
  String get mpReleaseTag => '发布标签';

  @override
  String get mpInstallGithub => '从 GitHub 安装';

  @override
  String get mpInstallGithubHint => '输入仓库链接，从最新正式版下载 Windows x64 插件包。';

  @override
  String get mpInstallZip => '选择 ZIP 压缩包';

  @override
  String get mpInstallDirectory => '选择插件文件夹';

  @override
  String get mpInstallDirectoryHint => '选择包含 plugin.toml 的文件夹。';

  @override
  String get mpInstallTrust => '插件可以在本机运行程序。请核对来源，仅安装信任的插件。';

  @override
  String get mpUpdatePlugin => '更新插件';

  @override
  String get mpUpdateWarning => '这将替换该插件目录中的所有文件。';

  @override
  String get mpUninstallPlugin => '卸载插件';

  @override
  String get mpUninstallWarning => '将删除下方插件目录及其中的所有文件。';

  @override
  String get mpInstalled => '联机插件已安装';

  @override
  String get mpUpdated => '联机插件已更新';

  @override
  String get mpUninstalled => '联机插件已卸载';

  @override
  String get mpPluginCurrent => '插件已是最新版本';

  @override
  String get mpInvalidRepo => '请输入有效的 GitHub 仓库链接。';

  @override
  String get mpReleaseMissing =>
      '最新正式版中未找到唯一匹配的 Windows x64 ZIP 插件包。请手动下载后从本地安装。';

  @override
  String get mpDownloadFailed => '无法获取插件版本或下载插件包，请检查仓库链接和网络连接。';

  @override
  String get mpGithubRateLimited =>
      'GitHub 请求次数已达上限。请稍后重试，或从仓库的 Releases 下载 Windows x64 ZIP 包，拖到插件管理页安装。';

  @override
  String get mpPackageInvalid => '插件包无效，请检查 plugin.toml、语言文件和插件入口。';

  @override
  String get mpPluginConflict => '插件 ID 或目录冲突，无法替换。请检查插件来源和安装目录。';

  @override
  String get mpPluginLocked => '联机任务进行中，结束后可管理插件。';

  @override
  String get mpEmptyRoom => '可以先开房，进入大厅后再共享端口。';

  @override
  String get mpBrowse => '浏览大厅';

  @override
  String get mpRecent => '最近联机';

  @override
  String get mpAllHistory => '联机历史';

  @override
  String get mpNoHistory => '还没有联机记录';

  @override
  String get mpNoHistoryHint => '成功创建或加入的房间会出现在这里。';

  @override
  String get mpRejoin => '再次加入';

  @override
  String get mpRehost => '再次创建';

  @override
  String get mpRemember => '记录联机历史';

  @override
  String get mpPreferences => '联机偏好';

  @override
  String get mpConnection => '连接设置';

  @override
  String get mpLobbySettings => '大厅设置';

  @override
  String get mpMembers => '房间成员';

  @override
  String get mpOwner => '房主';

  @override
  String get mpMemberDetails => '成员资料';

  @override
  String get mpMemberCanChat => '支持房间聊天';

  @override
  String get mpMemberNoChat => '不支持房间聊天';

  @override
  String get mpGuest => '访客';

  @override
  String get mpSelf => '我';

  @override
  String get mpMemberGone => '该成员已离开房间。';

  @override
  String get mpMemberId => '成员 ID';

  @override
  String get mpOpenProfile => '查看个人资料';

  @override
  String get mpPluginVersion => '插件版本';

  @override
  String get mpKick => '移出房间';

  @override
  String get mpBan => '封禁';

  @override
  String get mpUnban => '解除封禁';

  @override
  String get mpBanList => '封禁名单';

  @override
  String get mpBanListEmpty => '本房间还没有封禁任何成员';

  @override
  String mpConfirmKick(String name) {
    return '移出「$name」后，对方仍可重新加入房间。';
  }

  @override
  String mpConfirmBan(String name) {
    return '封禁「$name」将立即移出该成员。本次房间关闭或解除封禁前，该身份无法再次加入。';
  }

  @override
  String get mpKicked => '房主已将你移出房间。';

  @override
  String get mpBanned => '房主已禁止你加入本房间。';

  @override
  String get mpLinkRoute => '链路类型';

  @override
  String get mpLinkDirect => 'P2P 直连';

  @override
  String get mpLinkRelay => '中继';

  @override
  String get mpLinkViaHost => '经房主转发';

  @override
  String get mpLinkUnknown => '链路未知';

  @override
  String get mpLinkPing => '传输层 Ping';

  @override
  String get mpEndToEnd => '端到端往返延迟';

  @override
  String get mpProbeAll => '测试与所有成员的延迟';

  @override
  String get mpProbe => '测试延迟';

  @override
  String get mpProbing => '测试中…';

  @override
  String get mpProbeTimeout => '测试超时';

  @override
  String mpPingMs(int ms) {
    return 'Ping $ms ms';
  }

  @override
  String mpProbeMs(int ms) {
    return '端到端 $ms ms';
  }

  @override
  String get mpLinkLocal => '接收质量';

  @override
  String get mpLinkRemote => '发送质量';

  @override
  String mpLinkMs(int ms) {
    return '$ms 毫秒';
  }

  @override
  String mpLinkQuality(int value) {
    return '$value%';
  }

  @override
  String get mpChat => '房间聊天';

  @override
  String get mpMessage => '输入消息';

  @override
  String get mpSend => '发送';

  @override
  String get mpChatStart => '和房间里的玩家打个招呼吧';

  @override
  String get mpLongMessage => '消息过长，请缩短后发送。';

  @override
  String get mpEmptyLobby => '暂无可加入的大厅';

  @override
  String get mpFriendsRooms => '好友房间';

  @override
  String get mpPublicRooms => '全部大厅';

  @override
  String get mpRoomSearch => '搜索房间或房主';

  @override
  String get mpLocked => '需要密码';

  @override
  String get mpFull => '已满';

  @override
  String get mpPickGame => '选择游戏';

  @override
  String get mpNoGame => '暂不选择游戏';

  @override
  String get mpRoomUnavailable => '插件已停用或尚未安装。';

  @override
  String get mpJoinHint => '粘贴好友发来的邀请码';

  @override
  String get mpEditPorts => '配置端口';

  @override
  String get mpExtraPorts => '额外端口';

  @override
  String get mpEditExtraPorts => '配置额外端口';

  @override
  String get mpHistoryDisabled => '联机历史已关闭';

  @override
  String get mpClearHistory => '清空联机历史';

  @override
  String get mpPreset => '房间预设';

  @override
  String get mpPresetName => '预设名称';

  @override
  String get mpNoneEnabled => '启用联机插件后即可开始';

  @override
  String get mpInviteNeeded => '请填写本次房间的邀请码。';

  @override
  String get mpStatusBar => '显示顶部联机状态';

  @override
  String get mpReturnRoom => '返回房间';

  @override
  String get mpCoreSettings => '核心设置';

  @override
  String get mpVirtualLan => '虚拟局域网';

  @override
  String get mpAdapter => '虚拟网卡';

  @override
  String get mpAdapterHint => 'MTU、子网、游戏发现与防火墙';

  @override
  String get mpAdapterShared => '使用此网卡的联机方式共用这些设置，下次联机时生效。';

  @override
  String mpAdapterMtu(int mtu) {
    return '插件推荐的 MTU 为 $mtu 字节。';
  }

  @override
  String get mpAdapterPorts => '请用英文逗号分隔 1–65535 的端口或范围，可加 tcp: 或 udp: 前缀。';

  @override
  String get mpNoRelays => '暂无可用的中转节点';

  @override
  String get mpPluginSettings => '插件设置';

  @override
  String get mpJoinCode => '邀请码加入';

  @override
  String get mpRoomSettings => '房间设置';

  @override
  String get mpRememberRoom => '记住上次房间配置';

  @override
  String get mpRememberPorts => '记住端口选择';

  @override
  String get mpRememberAll => '手动端口和跟踪程序';

  @override
  String get mpRememberManual => '仅手动端口';

  @override
  String get mpRememberTracked => '仅跟踪程序';

  @override
  String get mpRememberNone => '每次重新选择';

  @override
  String get mpLibraryTrack => '自动跟踪所选游戏';

  @override
  String get mpTrackMissing => '暂未找到游戏程序，可在端口选择器中手动指定。';

  @override
  String get mpCheckingRelease => '正在查询插件版本';

  @override
  String get mpCheckingPackage => '正在检查插件包';

  @override
  String get mpConfirmInstall => '等待安装确认';

  @override
  String get mpSessionEnded => '联机已结束';

  @override
  String get mpEndBeforeMaintenance => '请先退出联机房间，再继续操作。';

  @override
  String get mpCopyInvite => '复制邀请码';

  @override
  String mpPortChanges(int count) {
    return '已共享 $count 个端口';
  }

  @override
  String get mpTrackSeconds => '跟踪间隔（秒）';

  @override
  String get mpExcludeTCP => '排除 TCP 端口';

  @override
  String get mpExcludeUDP => '排除 UDP 端口';

  @override
  String get mpTrackNote => '全局排除只影响程序跟踪，手动选择的端口仍会共享。';

  @override
  String get mpTrackSettings => '端口跟踪';

  @override
  String get mpAvatars => '显示玩家头像';

  @override
  String get mpInterface => '界面与历史';

  @override
  String get mpAppearance => '房间外观';

  @override
  String get mpRoomBackground => '房间背景';

  @override
  String get mpGameArt => '游戏海报';

  @override
  String get mpGameArtHint => '自动使用所选游戏的海报，缺图时显示星轨。';

  @override
  String get mpOrbit => '星轨';

  @override
  String get mpSunset => '暮潮';

  @override
  String get mpPeaks => '青岚';

  @override
  String get mpNameplate => '我的名片';

  @override
  String get mpFrame => '头像框';

  @override
  String get mpRing => '光环';

  @override
  String get mpStarlight => '星芒';

  @override
  String get mpNameColor => '昵称与头像框颜色';

  @override
  String get mpLocalAppearance => '外观仅在本机显示。';

  @override
  String get mpNextRoom => '跟踪和记忆设置从下次建房生效。';

  @override
  String get mpHideLocked => '隐藏加密房间';

  @override
  String get mpHideFull => '隐藏已满房间';

  @override
  String get mpNoMatches => '没有匹配的房间';

  @override
  String get mpNoPing => '暂未测得';

  @override
  String get mpMeasure => '测量中转延迟';

  @override
  String get mpWaitingApproval => '等待批准';

  @override
  String get mpApprove => '批准';

  @override
  String get mpRemap => '更改本地端口';

  @override
  String get mpRevoke => '撤销';

  @override
  String get mpLocalPort => '本地端口';

  @override
  String get mpRangeError => '请检查数值范围。';

  @override
  String get mpRoomPluginInfo => '插件连接设置将在下次联机时生效。';

  @override
  String get mpRoomPassword => '输入房间密码';

  @override
  String get mpAnonymous => '匿名模式';

  @override
  String get mpMemberDivider => '调整成员列表宽度';

  @override
  String get mpPortsDivider => '调整端口区域高度';
}
