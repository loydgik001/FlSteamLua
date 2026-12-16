# UI 架构

[English](UI_ARCHITECTURE.en.md)

FlSteamLua 的界面由 Prism UI、Flapp UI 和应用页面组成。本文说明各层职责、组件选择与桌面集成；源码来源及本地差异见[上游组件与适配](UPSTREAM_COMPONENTS.md)。

## 包与依赖

```mermaid
flowchart LR
    App[应用页面与业务流程] --> Prism[packages/prism_ui]
    App --> Flapp[packages/flapp_ui]
    Flapp --> Prism
```

| 位置 | 职责 |
| --- | --- |
| `packages/prism_ui` | 完整引入的通用界面库，提供控件、布局、动画、主题、字体、形状与表面。 |
| `packages/flapp_ui` | Prism 尚未提供的呈现能力，以及应用需要的界面扩展。 |
| `lib/app`、`lib/features` | 页面组合、业务状态、设置、持久化、任务与导航意图。 |
| `lib/platform/desktop` | Windows 窗口、生命周期、无障碍与原生集成。 |

页面直接使用 Prism 已有能力，只有缺少相应能力时才使用 Flapp。Flapp 可以组合 Prism，但不转发整个 Prism 接口，也不依赖应用服务或应用生成的本地化代码。应用 `lib/` 不直接引入 Material 或 Cupertino；确有缺失能力时，Flapp 可在扩展内部使用必要的 SDK 实现。

## 组件、主题与文本

Prism 提供 `AppTextStyle`、`AppShape`、`AppCorner`、`AppRadius` 和 `SurfaceLevel`。页面沿用这些类型及其语义颜色，不维护另一套通用尺寸、圆角和表面定义。资源与许可证保留在所属包中。

应用文本来自 `lib/l10n/app_zh.arb` 和 `app_en.arb`，页面通过生成的 `AppLocalizations` 读取。Flapp 接收所需标签、数据与回调；Prism 通用标签使用其自身的本地化接口。

共享 scaffold 负责工具栏、搜索和正文起始间距。侧栏的每个主入口保留自己的导航栈；二级页面在来源页面的 Navigator 中打开，托盘等全局入口才使用根 Navigator。表单和侧栏沿用共享路由的尺寸、遮罩、焦点与关闭行为。

## 受限空间中的按钮

Prism 弹性按钮按下或拖动时会绘制到静止边界之外。父布局需要为位移和拉伸留出空间，并考虑相邻控件与祖先裁剪。

确实无法提供空间的操作可使用 Flapp 的 `ActionButton`。它组合 Prism 固定表面按钮并保留按下、焦点、禁用和回调语义。页面可通过 `AppScaffold.actionGroupBuilder` 选择 `ActionButtonGroup`；其他操作组继续使用默认的 Prism 呈现。`SideSheetScaffold` 不提供这个选项。

## 任务与活动卡片

`TaskCenter` 负责执行、进度、取消、重试和任务历史。`TaskActivity` 是纯 Dart 的活动标记接口；任务持有业务描述对象，任务中心只维护正在展示的活动集合。

`LiveActivityCard` 和 `LiveActivityDeck` 提供卡片布局、翻页和前排可见性，应用的 `LiveActivityBar` 连接任务标题、进度消息与取消操作。`TaskActivityPresenter<A>` 接收对应类型的活动描述，提供图标和动画；应用组合入口在 `app/task_activity_registry.dart` 注册这些实现。

通用进度展示位于 `features/tasks`，提取阶段、描述对象和 Steam 到文件夹的动画位于 `features/tools/extraction`。协议层报告自己的类型化提取阶段，由提取服务映射到业务活动状态。新增业务在所属目录实现描述对象与呈现接口，并在应用入口注册；业务阶段由真实操作更新，动画时钟只控制视觉运动。

## 状态与生命周期

UI 包渲染明确传入的状态并调用回调，应用服务负责文件、网络、Steam 与原生操作。动画保持时间属于呈现状态，不能代替真实成功、失败或取消结果。关闭页面只移除观察关系，不自动结束已被业务服务接受的任务。

应用缓存按外观输入构建的主题，通过 `PrismApp.themeTransitionBuilder` 接入生命周期感知的主题过渡。后台隐藏、减少动画设置和恢复由应用桌面层协调；Prism 默认主题过渡仍可独立使用。

Windows 使用 `FlSteamLuaBinding` 与 `WindowsSemanticsUpdateBuilder` 处理单视图语义更新。移动或重新出现的子树获得新的原生节点 ID，相关父子引用同步更新；原生动作在分发前映射回仍有效的 Flutter 节点。这个边界适配不改变组件的标签、动作、形状和绘制实现。

## 开发检查

通用控件测试位于 `packages/prism_ui/test`，界面扩展测试位于 `packages/flapp_ui/test`，应用组合测试位于根 `test`。各包从自身目录分析和测试，按核心行为和实际影响选择范围。命令见[Windows 开发与调试](DEBUGGING.md)。

文案和可从源码确认的简单样式不需要例行截图。实际布局、裁剪、动画时序或原生交互需要观察时，可进行[按需视觉验证](VISUAL_VALIDATION.md)。
