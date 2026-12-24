# UI 上游组件与本地适配

[English](UPSTREAM_COMPONENTS.en.md)

本文记录 UI 源码的固定基线、应用扩展和必要的本地差异，供维护与上游同步使用。包职责见 [UI 架构](UI_ARCHITECTURE.md)，其他来源及许可见[上游来源](UPSTREAMS.md)。

## 固定源码基线

| 来源 | 修订 | 用途 |
| --- | --- | --- |
| [concord-net/FlClash](https://github.com/concord-net/FlClash) v0.9.6 | `dc3f620159197a3bfeb99f6d70185266d314de42` | 实况活动、分组切换、日志筛选和仪表盘波浪进度条。 |
| v0.9.6 的 `plugins/prism_ui` | `be311026e8951345a39a9152559aa924fd9dc021` | 增量同步分段控件、透镜与玻璃渲染。 |
| FlClash v0.9.5 | `deba70d80d2af509171f9c6465de9d14719f0399` | 其余桌面页面与组件组合参考。 |
| v0.9.5 的 `plugins/prism_ui` | `cae9a43572bddb9b20b9350ef7fde3f434a758c7` | `packages/prism_ui` 整包引入时的基线。 |
| 早期 FlClash 呈现适配 | `7fd417fb9a9a277c6a9339a8ac87f907df7c25f7` | Flapp 部分表单、记录、图标、反馈和主题扩展的来源；对应文件头保留来源。 |

Prism 和从 FlClash 改编的文件保留 GPL-3.0 版权与 SPDX 声明。上游基线与文件自身的说明共同确定源码来源，不以旧迁移清单代替当前代码。

## 应用扩展映射

| 应用能力 | 本地位置 | 来源或扩展原因 |
| --- | --- | --- |
| 页面工具栏、搜索、表单与侧栏组合 | `packages/flapp_ui/lib/scaffold.dart`、`toolbar_search.dart`、`form_page.dart`、`form_row.dart`、`side_sheet.dart` | FlClash scaffold、搜索和表单模式；保留应用标签、操作组与导航接口。 |
| 记录与表格 | `record.dart`、`record_table.dart` | FlClash 记录表呈现，移除其业务 provider，接收游戏或日志数据。 |
| 日志级别与计数 | `lib/features/logs/logs_page.dart` | 沿用 FlClash v0.9.6 的 `ConditionFilterRow` 布局，用 Prism `SegmentedControl` 或窄窗口菜单切换级别。 |
| 分组切换与管理 | `lib/app/presentation/group_tabs.dart`、`collection_groups.dart` | 改编自 FlClash 的 `lib/views/proxies/group_tabs.dart`，用于内容源和游戏库筛选。库的批量管理 AppBar 提供新建分组及批量加入、移出分组，一次保存所选游戏的成员关系。 |
| 分组列表交界 | `packages/flapp_ui/lib/scaffold.dart`、`edge_fade.dart` | 分组条下方列表使用共用透明渐变，并预留同等高度，首张卡片完整显示，滚动内容平滑淡出。 |
| 实况胶囊与卡片 | `lib/app/live_activities.dart`、`packages/flapp_ui/lib/live_activity_deck.dart` | 改编自 FlClash 的 `lib/views/dashboard/widgets/live_status*.dart` 和 `lib/ui/percent_ring.dart`，由应用提供状态与任务操作。 |
| 任务中心 | `lib/app/task_panel.dart`、`packages/flapp_ui/lib/stacked_card_list.dart` | 悬浮列表在顶部渐隐、底部缩放叠放，并按绘制位置处理点击。已结束任务可横向滑走，进行中任务回弹。主题设置通过预览选择行切换为侧边栏，共用任务记录和操作。 |
| 弹层背景模糊 | `packages/flapp_ui/lib/modal_backdrop.dart` | 沿用侧栏的背景模糊强度，跟随弹层动画。Prism 原有遮罩继续负责点击关闭和语义，主题设置控制模糊效果。 |
| 任务卡片侧滑 | `packages/flapp_ui/lib/swipe_dismissible_card.dart` | 卡片拖动时拉伸，进行中任务以弹簧位移和形变回弹，已结束任务移出后收起间距。全窗口渐隐层允许卡片移出列表列宽，滚动条的鼠标区域限于任务列，列外点击由原有遮罩处理。 |
| 仪表盘进度 | `packages/flapp_ui/lib/wavy_progress.dart` | 改编自 FlClash 的 `lib/views/dashboard/widgets/profiles.dart`，显示已知进度。容量分布直接使用 Prism `ProportionBar`。 |
| 仪表盘、主题预览与过渡 | `dashboard_card.dart`、`theme_preview.dart`、`theme_transition.dart` | FlClash dashboard、MiniScreen 和主题过渡；适配桌面窗口与应用生命周期。 |
| 代码编辑与文档 | `code_editor.dart`、`code_forge_presentation.dart`、`markdown.dart` | FlClash EditorView 与官方 CodeForge；Prism 未提供 Markdown 和完整编辑器宿主呈现。 |
| 固定表面操作按钮 | `action_button.dart` | 组合 Prism 按钮与表面，满足无法容纳弹性绘制的工具栏或内容槽。 |
| 状态、图片、进度与业务选择器 | Flapp 对应扩展及 `lib/app/presentation`、`lib/features` | 共享控件接收业务数据，Steam、存档和传输操作仍由应用服务负责。 |

CodeForge 使用官方 `9.10.0` Dart 实现，MIT 原始声明与资源保留在 `third_party/code_forge`。编辑器宿主接口、上下文菜单、焦点与呈现适配详见[本地补丁](../third_party/code_forge/PATCHES.md)，不引入 FlClash fork 的 Rust 运行时。

## Prism 本地差异

以下文件均位于 `packages/prism_ui`。分段控件 `lib/segmented_control.dart`、`lib/segmented_control_boxes.dart`、`lib/lens_content.dart` 及其依赖的 `lib/liquid_glass.dart`、`lib/liquid_glass_capture.dart`、`shaders/liquid_glass.frag` 采用 v0.9.6 对应的 Prism 修订。`lib/dialog.dart` 和 `lib/popup.dart` 按该版接口将阴影和边缘参数传给玻璃形状。其余组件沿用 v0.9.5 对应的 Prism 基线。

`lib/navigation_dock.dart` 的镜片呈现接入新版 `LensContent`、`LensGlass` 和内容亮度接口，传入浮动表面颜色供玻璃边缘采样使用。导航布局和按压逻辑继续沿用既有实现。

| 文件或组 | 差异与原因 |
| --- | --- |
| `lib/app.dart` | 增加 `themeTransitionBuilder`，让应用接入桌面生命周期感知的主题过渡，同时保留 Prism 默认实现。 |
| `lib/collapsible_section.dart` | 折叠标题可选择计数与标签样式，支持不同业务分组。 |
| `lib/context_menu.dart`、`lib/popup.dart` | 透传菜单可见项上限，子菜单展开时同步更新定位尺寸，适配长游戏菜单和屏幕边缘。账号快捷菜单通过可选固定底部操作与右键子菜单接口，保留左键操作并让账号列表独立滚动。 |
| `lib/scroll.dart` | 为桌面滚动条保留稳定内容通道；显式包装器管理自己的控制器，避免重复自动滚动条。 |
| `lib/dialog.dart`、`lib/form_sheet.dart`、`lib/side_sheet.dart` | 共享 sheet 滚动条度量；对话框兼顾正文内边距和减少动画设置。 |
| `lib/theme_data.dart`、`lib/dialog.dart`、`lib/side_sheet.dart`、`lib/snap_sheet.dart` | 主题可传入遮罩背景构建器，在原有遮罩外组合应用背景模糊，供弹窗、表单、侧栏和实况卡组共用。 |
| `lib/scaffold.dart`、`lib/context.dart` | 紧凑弹窗的 AppBar 与正文预留使用同一工具栏高度，正文也计入自定义工具栏高度。Flapp 表单为分组和纯文本分别选择顶部间距。媒体页可用 `ScaffoldBar.transparentBackground` 让头图透过工具栏，同时保留窗口按钮避让和加载进度。 |
| `lib/navigation_bar.dart`、`lib/sidebar.dart` | 扩展选中表面、页脚和减少动画选项，支持桌面侧栏组合。 |
| `lib/motion.dart`、`lib/page_transition.dart` | SpringCurve 支持初速度，提供用于保留导航栈的 CardPageTransition。 |
| `lib/navigator.dart`、`lib/paged_sheet.dart` | 支持页面覆盖快照及卡片、淡入或无动画的嵌套 sheet 路由。 |
| `lib/null_status.dart` | 可传入搜索空态，空态可嵌入现有滚动区域，避免额外 viewport。 |
| `lib/text_field.dart` | 按目标平台决定光标淡入动画，避免桌面输入沿用移动端行为。 |
| `lib/common_button.dart` | 按钮禁用时先清除按压状态，避免子控件同步时在构建阶段重复通知。 |
| `lib/liquid_glass.dart` | 首个 raster 帧后共享加载 shader；加载期间沿用 Prism frost 呈现。 |
| `shaders/liquid_glass.frag` | GLES 合并 frost 采样循环，保留采样点和权重；捕获背景显式使用 mip-0，降低编译与重复采样成本。 |
| `lib/press_sparkle.dart`、`lib/liquid_glass.dart`、`lib/liquid_glass_capture.dart` | 保留与 shader 对应的位置式 uniform 顺序，仅在 `setFloat` 调用处处理 SDK 弃用提示。 |

Windows 语义节点映射属于应用桌面边界，说明见 [UI 架构](UI_ARCHITECTURE.md)。

## 维护方式

本地参考 checkout 位于 Git common directory 下的 `references/FlClash`，可在普通 checkout 和 worktree 中统一解析：

```powershell
$referenceRoot = Join-Path (git rev-parse --path-format=absolute --git-common-dir).Trim() 'references/FlClash'
$prismReference = Join-Path $referenceRoot 'plugins/prism_ui'
```

同步上游时，对照固定修订与本地差异，保留仍有应用需求的接口和原始许可。源码版本变更后同时更新本表与相关文件说明。各业务页面的功能说明分别保留在对应使用文档中。
