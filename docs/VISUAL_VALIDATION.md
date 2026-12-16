# 按需视觉验证

[English](VISUAL_VALIDATION.en.md)

视觉验证用于确认源码无法合理判断的布局、裁剪、像素、动画时序或实际交互，也可用于明确的渲染验收。它不是每次界面修改的必做步骤；文案和简单样式通常由源码、生成诊断及相关检查确认。

## 选择验证方式

已有调试会话、一次聚焦的人工观察或已有隔离场景都可用于确认问题。动画可采样有代表性的中间帧。先复用已有方式，只有重要行为需要持续回归时才扩展或新增场景。

隔离场景适合可用受控数据和类型化回调表达的页面状态。真实悬浮、拖拽、读屏与操作系统焦点需直接观察，回调或静态截图不能建立这些结果。调试方式见[Windows 开发与调试](DEBUGGING.md)。

## 运行隔离场景

场景定义位于 `tool/visual_validation`，每个入口由同名 Dart 和 JSON 组成。JSON 的 `captures` 指定截图，`timeout_seconds` 指定运行超时。可先查看现有配置，再运行需要的单一场景：

```powershell
Get-ChildItem tool/visual_validation -Filter *.json
python scripts/validate-windows-ui.py --scenario library
```

运行器通过项目环境入口读取 `build.env` 并查找 Flutter，构建场景 Windows Release、复制运行目录并隐藏执行，最后在 `finally` 中尝试恢复 `lib/main.dart` 的正式 Release。与其他 Windows 构建串行运行，避免共享输出覆盖或锁定。

场景使用生产页面与共享组件，隔离配置、数据及网络依赖。类型化回调、ScrollPosition 和 Navigator 驱动状态，`RepaintBoundary.toImage` 捕获真实渲染；不例行注入桌面输入或抢焦点。

## 产物与环境

每次运行创建独立目录：

```text
.temp/visual-validation/<scenario>/<run>/
  build.log
  runtime.log
  restore.log
  receipt.json
  runtime/
  output/
    render-result.json
    *.png
    fixture/
```

进程的 TEMP、TMP、APPDATA 和 LOCALAPPDATA 指向隔离目录，`FLSTEAMLUA_VISUAL_OUTPUT` 指向 output。`FLSTEAMLUA_VISUAL_VALIDATION=1` 禁止窗口显示和激活；单实例互斥名只在复制的运行 EXE 中调整，不改用户实例。子进程环境不修改调用者环境。

## 查看结果

打开所生成截图，按待确认问题检查最终画面或中间帧，并结合 `render-result.json` 的断言和异常。布局可看遮挡、窄窗与大字号；动画看时序；异步状态比较前后位置；边缘和透明问题看相关像素。

`receipt.json` 记录构建、运行、捕获与正式构建恢复。任一步失败都会令该运行失败；进程终止失败时须先处理它再恢复构建。修正具体问题后只重跑受影响场景，无新变化不反复运行整套场景。

验证记录对应实际观察的页面与状态，并注明尚未覆盖的相关交互。源码与隔离测试只能确认各自范围，不能作为实际渲染或原生交互的观察结果。
