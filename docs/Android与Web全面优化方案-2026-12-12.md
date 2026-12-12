# Android 与 Web 全面优化方案（2026-12-12）

承接《下一步优化方案-2026-08-26》：那份方案的 P0（详情页按字分片）与 P1 稳定性项已完成，
本轮处理它留下的「发布与跨端验收闭环」「可访问性」两条，以及本次扫描新发现的两端问题。

## 结论

本轮做四块事，按收益排序：

1. **Web 渲染器本地化**：release 构建仍从 `www.gstatic.com` 加载 CanvasKit，墙内直连存在打不开的风险。
2. **两端共有的渲染性能**：笔顺动画播放时整页 60 Hz 重建，笔顺表缩略图每帧重绘。
3. **Android 外观与系统行为**：应用名、图标、启动页、状态栏、预测性返回、签名接线、TTS 语言回退。
4. **Web 外观与加载体验**：加载占位页、标题/描述/清单/图标、字体预加载、标签页标题。

不改变应用的功能范围、交互和数据。

## 已确认的决策

| 议题 | 决定 |
| --- | --- |
| Android 端验证方式 | 照做，在 Mac（公司机）上构建和真机验证。Windows 无 Android SDK。 |
| 桌面/网站图标 | 沿用应用内 logo（圆形米字格 +「笔」字）。 |
| Web 离线缓存 | 不加 Service Worker，靠浏览器缓存和服务器缓存头。 |
| 应用名 | 汉字笔画（网页标题、安装名称、Android 桌面名称统一）。 |

## 本次扫描依据

环境：Flutter 3.47.1 stable / Dart 3.13.1（`E:\flutter\bin\cache\flutter.version.json`）。
「已核实」表示读过对应文件或量过大小；「推断」表示按平台行为推理，未在真机或对应网络下实测。

| 领域 | 现状 / 证据 | 判断 |
| --- | --- | --- |
| Web 渲染器来源 | 已核实：`build/web/flutter_bootstrap.js` 的 `_flutter.buildConfig` 带 `engineRevision`，`_flutter.loader.load` 只传了 `serviceWorkerSettings`。Flutter 工具默认 `web-resources-cdn` 为开（`flutter_tools/lib/src/runner/flutter_command.dart:149,1489-1496`），loader 在没有 `canvasKitBaseUrl` 时解析到 `https://www.gstatic.com/flutter-canvaskit/<rev>/`。 | 产物目录里的本地 `canvaskit/` 没被用到。墙内直连不可达时引擎初始化失败（推断）。 |
| Web 加载体验 | 已核实：`web/index.html` 的 `<body>` 只有一个 `<script>`，没有任何占位。`main.dart.js` 3,095,753 B，渲染器 wasm 5.4~7.3 MB，字体 7.97 MB。 | 首屏前是空白页。 |
| Web 品牌信息 | 已核实：标题 `bihua`、描述 `A new Flutter project.`、无 `lang`、清单主题色 `#0175C2`、五个图标与 Flutter 模板字节数一致。 | 模板默认值。 |
| Web 产物体积 | 已核实：`build/web` 共 92 MB，其中 `canvaskit/` 37 MB（含 dart2js 构建用不到的 skwasm/wimp/webparagraph），`*.js.symbols` 约 7 MB。 | 只影响部署体积，不影响加载。 |
| 渲染：重建范围 | 已核实：`lib/features/detail/presentation/detail_page.dart:322` 在页面 `build` 里 `ref.watch` 播放器；播放器每 16 ms 发一次状态（`stroke_player_controller.dart:23`）。 | 播放期间整页 60 Hz 重建。 |
| 渲染：缩略图重绘 | 已核实：`detail_page.dart:1302` 每次 `build` 新建 `StrokePlayerState`；`stroke_canvas.dart:291` 用 `!=` 判断是否重绘；`stroke_player_state.dart` 没有 `==`。 | 父级每次重建，N 个缩略图各重绘一次，且各走一层 `saveLayer`（`stroke_canvas.dart:151`）。 |
| 渲染：每帧几何 | 已核实：`stroke_canvas.dart:224` 的 `_isClosedPath` 每次绘制对每笔 `computeMetrics()`；`:233` 的 `_computeSourceBounds` 每次 `getBounds()`。 | 与播放进度无关的量被每帧重算。 |
| Android 身份 | 已核实：`android/app/build.gradle.kts:9,24` 为 `com.example.bihua`；`:37` release 用 debug 签名；`AndroidManifest.xml:3` 标签 `bihua`；`mipmap-*/ic_launcher.png` 是 Flutter 模板图标。 | 不能上架，也不宜给测试用户。 |
| Android 启动与状态栏 | 已核实：`drawable/launch_background.xml` 纯白，`values-night/styles.xml` 纯黑；`lib/` 内没有任何 `SystemChrome` / `AnnotatedRegion`。应用只有浅色主题。 | 冷启动有白/黑 → 粉底的闪变；Android 15+ 边到边下首页状态栏图标可能看不清（推断）。 |
| Android 返回 | 已核实：清单没有 `enableOnBackInvokedCallback`，`lib/` 没有 `PopScope`。 | 预测性返回未启用。 |
| TTS 语言回退 | 已核实：`detail_page.dart:129-135` 靠 `setLanguage` 抛异常来回退到 `zh`；Android 插件不可用时 `result.success(0)`，不抛异常（`flutter_tts-4.2.5/android/.../FlutterTtsPlugin.kt:504-511`）。 | Android 上回退是死代码，缺中文语音时静默失败。 |
| TTS 生命周期 | 已核实：只在页面 `dispose` 和换字时 `stop()`，没有生命周期观察。 | 退到后台后朗读继续（推断，按 Android `TextToSpeech` 行为）。 |
| Android 工具链 | 已核实：Gradle 8.14 / AGP 8.11.1 / Kotlin 2.2.20，正好是 Flutter 3.47.1 的最低支持版本；模板已是 9.3.1 / 9.1.0 / 2.4.0。 | 现在能构建；升级需在 Mac 上单独做。 |

## 优先级与取舍

| 优先级 | 项目 | 预期收益 | 主要代价 / 风险 |
| --- | --- | --- | --- |
| P0 | B1 渲染器本地化 | 消除墙内打不开的风险 | 部署时必须带上 `canvaskit/`，服务器须以 `application/wasm` 返回 `.wasm` |
| P0 | A1 / A2 / A3 渲染性能 | 播放时去掉整页重建和缩略图重绘 | 几何预计算须保证金样逐字节不变 |
| P1 | C1~C4 Android 外观与系统行为 | 启动、桌面、状态栏观感一致 | 本机不能构建，Mac 上验证 |
| P1 | B2~B4 Web 加载与品牌 | 首屏不再空白，标题/图标/安装信息正确 | 字体预加载须确认不重复下载 |
| P1 | C5 签名接线 | 生成 keystore 后无需再改代码 | 无 `key.properties` 时行为不变 |
| P2 | C6 / C7 TTS 与状态栏（Dart） | 缺中文语音时有提示；退后台停止朗读 | 需真机确认 |
| P2 | B5 / B6 / B7 标题、打包脚本、无障碍 | 体验与可维护性 | 低 |

## 设计

### A. 两端共用的渲染性能

- **A1 缩略图重绘**：`StrokePlayerState` 补值相等（逐字段 + `strokeWeights` 逐项），保持纯 Dart 不引入 Flutter 依赖；`_StrokeTile` 改为 `StatefulWidget`，预览态在 State 里只建一次。
- **A2 重建范围**：页面 `build` 改为 `ref.read(provider.notifier)`；「笔顺动画」卡片内部用 `Consumer` 监听播放态。`DetailPage.lastPlayerProvider`、自动播放逻辑、`_buildPlayerControls` 不变。
- **A3 几何预计算**：`StrokeGeometry` 增加 `closedFlags`、`rawBounds`、`maxSide`、`lineStrokeWidth`，在 `StrokeGeometryCache._build` 里算一次。painter 按 `flipYAxis` 对单个矩形做翻转换算，缓存键不变。

约束不变：不引入多笔 `Path.combine`（Web CanvasKit 会吞字腔，见 AGENTS.md 2026-08-25 记录）。

### B. Web 端

- **B1**：新增 `web/flutter_bootstrap.js`，由 `{{flutter_js}}`、`{{flutter_build_config}}` 和自定义 `_flutter.loader.load` 组成，`config.canvasKitBaseUrl` 设为 `canvaskit/`，不传 `serviceWorkerSettings`。Flutter 构建时会把该文件当模板替换占位符。
- **B2**：`index.html` 加内联 CSS 占位（`#F8F2F2` 底、logo、应用名、转圈），`runApp()` 完成后隔两帧移除。
- **B3**：`lang`、标题、描述、`theme-color`、Open Graph 基本标签、180 px `apple-touch-icon`、16/32 px favicon；清单改名称、语言、`id`、主题色、图标。实施时先看引擎注入的 viewport，缺 `viewport-fit=cover` 才补。
- **B4**：预加载 Regular / Bold 两个 TTF，让字体与 `main.dart.js`、渲染器并行下载。浏览器里确认每个字体只请求一次，出现重复下载就撤掉。
- **B5**：`web_url` 增加 `setDocumentTitle`（非 Web 为空实现），在 `_UrlSyncObserver._sync` 里随路由设置标题。
- **B6**：`tools/package_web.py` —— 校验产物用的是本地渲染器（删掉 B1 会直接报错）；裁剪 dart2js 构建用不到的 skwasm/wimp/webparagraph 变体和 `*.js.symbols`；`--serve` 起一个 `.wasm` 返回 `application/wasm` 的本地预览服务器。每次重新构建后重跑。
- **B7**：搜索栏的查询、拍照两个纯图标按钮和笔顺缩略图补语义标签。

### C. Android 端

- **C1** `res/values/strings.xml` 定义 `app_name`，清单改引用。
- **C2** `tools/build_app_icons.py` 用随包的 Noto Sans SC 画出全套图标：Android 五档密度传统图标、自适应图标（前景 / 背景 / 单色层）、Web 的 192/512、maskable、`apple-touch-icon`、favicon。小尺寸 favicon 用去掉圆格的简化版。
- **C3** 启动背景改 `#F8F2F2`；`values-night` 与浅色保持一致；启动/正常主题的状态栏颜色 `#F8F2F2` 并启用深色状态栏图标。导航栏不动（Android 7.x 不支持深色导航栏图标）。
- **C4** 清单加 `android:enableOnBackInvokedCallback="true"`。
- **C5** `build.gradle.kts` 读取可选的 `key.properties`，存在则用 release 签名，不存在回退 debug。
- **C6** `_initTts` 按返回值判断（Android 返回 1/0），`zh-CN` 不可用再试 `zh`，都不可用标记为不支持语音；页面加 `WidgetsBindingObserver`，进入后台时停止朗读。
- **C7** `app.dart` 的 `builder` 根部加 `AnnotatedRegion<SystemUiOverlayStyle>`（状态栏 `#F8F2F2` + 深色图标，导航栏字段留空），`appBarTheme.systemOverlayStyle` 同步。
- **C8** 更新 `docs/Android打包指南.md`。

### D. 文档

README 增加「Web 构建与部署」并修正过时的自动播放速度描述；AGENTS.md 增加 Windows 侧备注；CHANGELOG 加一条。

## 涉及文件

- Dart：`lib/features/detail/application/stroke_player_state.dart`、`stroke_geometry.dart`、`lib/features/detail/presentation/detail_page.dart`、`widgets/stroke_canvas.dart`、`lib/core/router/web_url_web.dart`、`web_url_none.dart`、`lib/app.dart`、`lib/core/theme/app_theme.dart`、`lib/core/widgets/hanzi_search_bar.dart`
- Web：`web/index.html`、`web/flutter_bootstrap.js`（新增）、`web/manifest.json`、`web/favicon.png`、`web/icons/*`
- Android：`android/app/build.gradle.kts`、`android/app/src/main/AndroidManifest.xml`、`res/values/{strings,colors,styles}.xml`、`res/values-night/styles.xml`、`res/drawable*/launch_background.xml`、`res/mipmap-*/*`、`res/mipmap-anydpi-v26/ic_launcher.xml`、`res/drawable-*/ic_launcher_{foreground,monochrome}.png`
- 工具与文档：`tools/build_app_icons.py`、`tools/package_web.py`、`README.md`、`AGENTS.md`、`CHANGELOG.md`、`docs/Android打包指南.md`

## 验收标准

- `flutter analyze` 无告警；`flutter test` 全绿，现有金样逐字节不变。
- 新增测试通过：`StrokePlayerState` 值相等；播放若干帧后缩略图各只绘制一次且页面级组件不重建（修复前应失败）；预计算的闭合标记与包围盒和原逐帧计算一致；TTS 语言返回值判定。
- release 构建后浏览器里：资源请求中没有 gstatic；占位页在首帧后消失；每个字体只请求一次；中文无豆腐块；深链与前进后退正常；标签标题随页面变化；控制台无报错。
- Android 侧 XML 可解析、Kotlin DSL 引用的资源存在、图标各尺寸齐全（Windows 上只能做到这一步）。

## Mac / 真机验证清单

```bash
cd /Users/jyy/Documents/opensources/codex-bihua
export GRADLE_OPTS="-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=7897 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=7897"
flutter test
flutter build apk --release --split-per-abi
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

真机逐项确认：

- 桌面：图标是棕红底圆格「笔」，名称是「汉字笔画」。
- 冷启动：启动页与首页同为粉底，没有白/黑闪变；系统深色模式下同样。
- Android 15 及以上：首页和详情页顶部状态栏的时间、电量图标清晰可见。
- 返回手势：有预测性返回动画，详情页返回到首页。
- 点「朗读」后按 Home 退到后台，朗读立即停止。
- 设备没有中文语音（或临时禁用中文 TTS 数据）时，点「朗读」提示「当前设备暂不支持语音播放」。
- Web 回归：`flutter drive -d chrome --headless --driver=test_driver/integration_test.dart --target=integration_test/e2e_test.dart`，以及 `integration_test/canvas_probe_test.dart`（Windows 跑不了）。

## 本轮不做的事

- **包名**：仍是 `com.example.bihua`，需要最终包名，发布前再改。
- **keystore 生成**：密钥只能由所有者本人生成和保管，本轮只接好读取逻辑。
- **Gradle / AGP / Kotlin 升到 9.x**：本机无法构建验证，AGP 9 有破坏性变更，在 Mac 上单独做。
- **R8 压缩与 Dart 混淆**：APK 只省约 2%，且这里验证不了。
- **dart2wasm**：被 `flutter_tts` 的 Web 互操作代码阻塞（见 `tools/cache/build_web.log`）。
- **Web 离线缓存**：已决定不加。
- **首页「显示全部」惰性化、JSON 解码移出主线程、宽屏双栏布局**：要改交互或需要真机基线，按「先量化再优化」另开一轮。
