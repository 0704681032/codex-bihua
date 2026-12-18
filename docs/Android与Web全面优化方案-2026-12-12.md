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

## 实施记录（2026-12-13）

A~D 已在分支 `optimize/android-web` 的工作区落地（未提交）。下面是实施中与方案的出入、方案里没有的发现，以及验证到了哪一步。

### 与方案的出入

| 项 | 方案 | 实际 | 原因 |
| --- | --- | --- | --- |
| A3 几何预计算 | 增加 `closedFlags`、`rawBounds`、`maxSide`、`lineStrokeWidth` | 只加前两个 | 后两个是包围盒上的两次算术运算，不在每帧的昂贵路径上 |
| B3 viewport | 缺 `viewport-fit=cover` 才补 | 不补 | 加上并实测后撤回：这个版本的 Flutter Web 引擎不读刘海屏安全区（`viewPadding` 只有键盘一项），页面会铺到刘海下面而 `SafeArea` 让不开 |
| B4 字体预加载 | 出现重复下载就撤掉 | 保留 | 本机预览服务器发 `Cache-Control: no-store` 时确实下两次；换成 `max-age` / `no-cache` 后各只传输一次（服务端按字节记录确认）。部署要求已写进 README |
| B2 加载失败态 | — | 多加了两处 | 加载器在入口脚本加载失败时不会 reject：补了捕获阶段的 `error` 监听，以及 `onEntrypointLoaded` 里的 `try/catch`，失败时才出得来「加载失败，点击重试」 |

### 方案里没有的发现

1. **启动时会联网取 Roboto**。Web 引擎初始化时自己从 gstatic 下载 Roboto，并等它下完才继续；字体清单里已有名为 `Roboto` 的字族时才跳过。处理：`pubspec.yaml` 声明 `Roboto` 字族，指向 `assets/fonts/RobotoShim.ttf`（20KB，`tools/build_font_shim.py` 生成）。
2. **详情页标题栏在字体 CDN 不通时整行空白**。主题里的 `appBarTheme.titleTextStyle`、`snackBarTheme.contentTextStyle` 没带 `fontFamily`，而 AppBar / SnackBar 是把它们直接当默认文字样式用的，不并入主题字体。标题的中文因此落到引擎默认字族，首次打开详情页时要从 `fonts.gstatic.com` 下载 5 个 Noto 回退字体分片；本机有代理所以平时看不出来，把 CDN 屏蔽后标题就没了。处理：两处样式带上随包字体（`test/app_theme_test.dart`）。
3. **词例里有不换行空格**。111 个字的英文词例含 U+00A0，随包字体没有这个字形，同样会触发回退下载。处理：`CharacterEntry.fromJson` 里换成普通空格（`test/character_entry_test.dart`）。
4. **控件每帧重建会让整页重画**。做 A2 时发现播放控件的 `Ink` 每次重建都会让所在的 `Material` 整块重画，所以控件改为只在播放状态或速度变化时重建；`test/detail_page_test.dart` 的「playback repaints only the main canvas」断言页面级重绘次数为 0。
5. **加了一道字体覆盖守卫**。`test/bundled_font_coverage_test.dart` 检查应用能显示的非 ASCII 字符都在两个随包字体的 `cmap` 里。`tools/build_font_subset.py` 的字符集相应补上笔画分片，保证「重跑脚本能修好测试报出的缺字」。

### 验证范围

Windows 本机做到的：

- `flutter analyze` 无告警；`flutter test` 85 项全过（原 62 项，新增 23 项）。金样没有被重新生成，测试通过即与提交里的金样逐字节一致。
- 从零 `flutter build web --release` + `py tools/package_web.py`：渲染器来自本站；裁掉 23.81MB，部署目录 90.34MB → 66.53MB；首屏 16.18MB（未压缩）。
- 真实浏览器（应用内嵌 Chromium，release 构建）：在页面里把发往 `gstatic|googleapis` 的请求全部拒绝来模拟断网，同时包一层 CanvasKit 的 `Paragraph.unresolvedCodepoints` 统计缺字。走完首页和 丈/喜/丽/欧/㐆/永 六个详情页（丽、㐆、永 滚到了底部的词例、释义和组词）以及提示条：共 884 次段落缺字检查，缺字 0，被拦下的请求 0。对照组：故意排一个扩展 B 区的字符，监测能报出 U+20000。标题栏、提示条、「永」的释义和组词均截图确认正常显示。
- 其余与上一版构建一致：无 gstatic 请求、字体各传输一次、占位页与失败重试、深链、站内搜索、前进后退、标题随页面变化、播放。
- Android：XML 可解析、Kotlin DSL 引用的资源齐全、图标各密度尺寸正确（静态核对）。

没有验证的：

- Android 的运行时表现（启动页、状态栏、预测性返回、图标、TTS）：本机没有 Android SDK，等 Mac 构建和真机，清单见上文。
- `flutter drive` 的 E2E 和 CanvasKit 像素探针：Windows 跑不了，以 Mac 为准。
- 真实的弱网 / 无代理环境：只用「屏蔽 CDN」模拟过。

### Mac 侧验证（2026-12-14）

环境：Mac 的 Flutter 是 3.41.1，不是 Windows 的 3.47.1，所以下面的结论是「3.41.1 上也通过」，不代表两边产物一致。Chrome 158，chromedriver 用了同版本的 158.0.8127.109（brew 装的还是 152）。

通过的：

- `flutter pub get` + `flutter analyze`（零告警）+ `flutter test` 85 项全过，金样没有重新生成。
- `flutter build web --release` + `python3 tools/package_web.py`：渲染器来自本站；裁掉 18.94MB；首屏 16.39MB；部署体积 66.63MB。
- `flutter drive` E2E 9 项（E2E-1 ~ E2E-9）全过，约 50 秒，进程正常退出；`canvas_probe_test.dart`（阳，幽灵墨图层）通过。
- release 包在无头 Chrome 里冒烟：首页、站内 hash 跳到 `#/detail/永`、返回、冷启动直达 `#/detail/丽` 都正常。资源请求全部发往本站，没有 gstatic；占位页在首帧后移除；两个 Noto 字体各完整传输一次（引擎取用时只剩约 300 字节的重验证请求）；控制台无报错；截图里中文无豆腐块。
- `flutter build apk --release --split-per-abi` 成功：arm64 38.7MB / armeabi-v7a 36.2MB / x86_64 40.1MB。
- APK 内容核对：应用名「汉字笔画」、`page_bg`、`enableOnBackInvokedCallback=true`、五档密度图标加自适应图标、启动主题的父主题是 `Theme.Light.NoTitleBar`（日夜同值，包里只有一个配置）、签名是本机 debug 密钥（v2，有效期到 2056 年，与 8 月的包同一把，可以直接覆盖安装）。

仍未验证的：

- 真机清单的 7 项（图标、启动页、状态栏、预测性返回、后台停止朗读、无中文语音时的提示、主题图标）：当时没有连接设备。

打包时踩到的：

- 前两次打包失败都是网络问题，没有改任何配置：第一次三个仓库的 TLS 握手全部被中断；第二次 Maven Central 对所有请求回 403，直连和走代理都一样。半小时内自行恢复，第三次 29 秒通过。再遇到这两种报错，先确认连通性再重试。

### 核验时顺带发现的旧问题（本轮未处理）

- **组词拼音的声调位置有两类错误**，来自 `tools/build_words_dictionary.py` 的 `tone_syllable`，三端都受影响：
  - `iu` 韵母的声调标在了 `i` 上（应为最后一个元音 `u`）：989 处，如「永久 yǒng jǐu」「丘 qīu」。
  - ü 写成 `u:` 的音节没有被转换，原样输出：329 处，如「绿 lu:4」「女 nu:3」。
  
  这是数据问题，按约定不在本轮范围内。修的话需要改脚本并重新生成 `words.json` 和参考分片；本机没有 CC-CEDICT 缓存，重新生成要联网下载。

### 自动化核验的注意事项

应用内嵌浏览器窗口不在前台时出帧会滞后，截图可能仍是上一帧；导航后要等页面状态真的变了再判断。坐标点击（`cua.click`）之后的第一张截图会放大成左上角局部，是工具的问题；需要触发点击时可以在页面里派发 pointer 事件。工具偶尔会把标签页地址改回上一个 hash，同样不是应用的问题（不操作时应用 16 秒内不会自己跳转）。
