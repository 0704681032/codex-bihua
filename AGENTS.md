# 汉字笔画（bihua）—— 项目速览与环境备注

「项目速览」每次都先读。往下是按日期累积的环境备注和踩坑记录，改到相关区域之前再查对应小节；带「已解决」「已完成」的小节是历史记录，不是待办。

## 项目速览

- **是什么**：Flutter 应用「汉字笔画」，汉字笔顺学习。首页（9574 字，按拼音 / 部首 / 笔画数筛选）、详情页（笔顺动画、笔顺表、拼音、组词、中英文释义、朗读）。主要平台是 Android 和 Web。包名 `bihua`；Android `applicationId` 仍是 `com.example.bihua`，等最终包名。
- **目录**：
  - `lib/core/`：路由、主题、通用控件、`PerfLog`、亮度控制。
  - `lib/features/{home,detail,dictionary}/`：按功能分目录，内部按层分 `domain`（模型与仓储接口）、`data`（读资产分片）、`application`（Riverpod provider、播放器、几何缓存、笔画分类器）、`presentation`（页面与控件）。详情页集中在一个大文件 `detail_page.dart`。
  - `assets/data/`：离线字库。`chars_index.json` 启动即加载；`shards/` 是 150 片 × 64 字的笔画数据；`references/` 是同编号的组词与释义。`chars_3500.json`、`stroke_names.json`、`words.json`、`definitions_zh.json` 是数据管线的中间产物，不打包，不要手改。
  - `tools/`：数据管线与构建脚本（Python）。`test/`：单元与 Widget 测试、金样（`test/goldens`）。`integration_test/` 与 `test_driver/`：浏览器 E2E，只能在 Mac 上跑。`docs/`：方案、指南、复盘。
- **数据流**：页面通过 `features/dictionary/application/dictionary_providers.dart` 拿仓储和现成的 provider。仓储接口在 `dictionary/domain/dictionary_repository.dart`，唯一实现是 `data/asset_dictionary_repository.dart`。详情页用 `characterByCharProvider` 按字取笔画，组词和释义走 `detail/application/reference_data.dart` 的 `referenceForCharProvider`。分片缺失或损坏抛 `StrokeShardLoadException`；返回 `null` 才表示「字库里没有这个字」。
- **Web 专属代码的边界**：只有 `core/router/web_url_web.dart` 可以引用 `dart:js_interop` 和 `package:web`，由 `web_url.dart` 条件导入，其他平台落到空实现 `web_url_none.dart`。URL 由这个文件手动管理（`main` 里 `runApp` 之前调 `setUrlStrategy(null)`），深链格式 `#/detail/<字>`。
- **改之前先读**：

  | 要改什么 | 先读 |
  |----------|------|
  | 字库、字形、释义、组词数据 | `docs/字库更新指南.md`（固定流程与提示词） |
  | Android 构建、签名、真机验证 | `docs/Android打包指南.md` |
  | Web 入口、随包字体、渲染性能 | `docs/Android与Web全面优化方案-2026-12-12.md`（末尾有实施记录） |
  | 详情页首开、分片 | `docs/下一步优化方案-2026-08-26.md`、`docs/分片粒度决策-2026-08-26.md` |
  | 字形数据源升级 | `docs/hanzi-writer-data升级-2026-08-29.md` |

- **约定**：
  - `flutter analyze` 保持零告警（`flutter_lints` 加 `avoid_print`）。观测耗时用 `PerfLog`，它在 release 构建里是空操作。
  - 改笔画绘制不应该改变金样；确实要变时先说明原因，再 `--update-goldens`。
  - 界面文案和文档用中文；代码注释跟随所在文件（现在中英混用）。
  - 提交信息用英文，格式 `type: summary — details`，正文写清根因和验证了什么。提交和推送只在用户要求时做；用户要求时直接提交到 `main`，不另开分支，也不走 PR（2026-12-13 用户明确要求）。

## Flutter SDK 路径（两台电脑不同，注意区分）

| 设备 | Flutter 路径 | 备注 |
|------|-------------|------|
| Windows（家用） | `E:\flutter\bin` | 不在 PATH 中，需用完整路径调用，如 `/e/flutter/bin/flutter.bat` |
| Mac（公司） | `/opt/homebrew/share/flutter/bin/flutter` | Homebrew 安装，`flutter` 已在 PATH，可直接调用 |

⚠️ 两台机器的 SDK 版本不一致（2026-12-14 实测）：Windows 是 Flutter 3.47.1（见 `docs/Android打包指南.md`），Mac 是 3.41.1。提交里的 `pubspec.lock` 是 3.47.1 解析出来的，在 Mac 上 `flutter pub get` 会把它改写（SDK 钉死的 `meta` / `test_api` / `matcher` / `vector_math` 等被降级，共 36 项），同时改写 `.flutter-plugins-dependencies`（里面是 Windows 的绝对路径）。这两个文件的本地改动不要从 Mac 提交。降级状态下 analyze、test、E2E、Web release 构建、Android 打包都通过（2026-12-14）。根治是把 Mac 升到 3.47.1。

## 国内镜像（Windows 下跑任何 flutter 命令前先设置）

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
```

## 常用命令

```bash
# 拉依赖
/e/flutter/bin/flutter.bat pub get

# 静态检查与测试
/e/flutter/bin/flutter.bat analyze
/e/flutter/bin/flutter.bat test

# Web 启动（Chrome）
/e/flutter/bin/flutter.bat run -d chrome --web-port 8765

# Web 发布构建，然后必须跑打包脚本（见下方 2026-12-13 小节）；
# 加 --serve 顺便起本地预览
/e/flutter/bin/flutter.bat build web --release
py tools/package_web.py --serve 8766
```

演示或给用户测试一律用最后两行（release 构建 + 打包脚本的预览服务器），不要用 debug 的 `flutter run`，也不要裸起 `python -m http.server`。

### Mac 端到端测试 / Android 打包备注（2026-08-24 踩坑记录）

- **Web E2E 需要 chromedriver 且大版本必须与 Chrome 一致**（2026-12-14 更新：Chrome 已升 158，brew 的 chromedriver 仍是 152，大版本不匹配。匹配的 158.0.8127.109 在 `tools/cache/cdt/chromedriver-158.0.8127.109-mac-arm64/chromedriver-mac-arm64/chromedriver`（`tools/cache/` 不入库；丢了从官方 Chrome for Testing 桶重下，npmmirror 上没找到这个版本），起服务用它的完整路径；或者 `brew upgrade --cask chromedriver` 后换回 `/opt/homebrew/bin/chromedriver`。Chrome 升级后先对一下 `chromedriver --version`）。运行前先起服务：`chromedriver --port=4444 &`，再：
  `flutter drive -d chrome --headless --driver=test_driver/integration_test.dart --target=integration_test/e2e_test.dart`
  并设置 `NO_PROXY=127.0.0.1,localhost`（本机代理 127.0.0.1:7897 会劫持 localhost 导致 502）。
  ⚠️ 踩坑（2026-08-26）：若 4444 端口残留旧版本 chromedriver（`curl 127.0.0.1:4444/status` 看版本），`flutter drive` 会无限挂起（headless Chrome 停在 `data:,` 空白页、frontend_server 0 CPU）——先 `pkill -f "chromedriver --port=4444"` 再起新版。全套 8 用例正常约 1~2 分钟跑完。
- **Android 打包必须给 Gradle 注入代理**（Gradle JVM 不读 HTTP_PROXY 环境变量，直连 maven central 被 403），完整流程见 `docs/Android打包指南.md`：
  ```bash
  export GRADLE_OPTS="-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=7897 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=7897"
  flutter build apk --release [--split-per-abi]
  ```
- 本机无 AVD 镜像，`flutter emulators` 为空；Android 真机集成测试（app_flow_test.dart）待有设备再跑。

## Windows 已知限制

- 未装 Visual Studio C++ 工具链 → 不能构建 Windows 桌面应用
- 未装 Android SDK → 不能构建 Android
- Web（Chrome/Edge）可用 ✅

## Windows 侧补充（2026-08-29）

- **数据更新（词库/字形/释义）的标准提示词已固化在 `docs/字库更新指南.md` 开头**——用户说"更新词库"等模糊诉求时，按该文档对应场景执行即可。
- **Python 走 `py` 启动器**（`python`/`python3` 是 WindowsApps 空壳无输出），如 `py tools/build_chars_dictionary.py ...`。
- **字形数据源已升级为 hanzi-writer-data 2.0.1**（makemeahanzi 活跃维护派生，Arphic 许可，同坐标同格式）：`build_chars_dictionary.py --hanzi-writer-data <解包目录> --upgrade-from assets/data/chars_3500.json`，字符集/元数据锁定、差异报告自动打印。详见 `docs/hanzi-writer-data升级-2026-08-29.md`。数据源下载走 npmmirror 直连（无需代理）。
- **Windows 上 `flutter drive` Web E2E 暂未跑通**，已排查并确认的坑（勿重走）：
  1. 冷启动首次编译 >10 分钟是正常的（`frontend_server` 跑在 **dartaotruntime.exe** 进程里，别只盯 dart.exe 的 CPU 判断死活）；
  2. `flutter drive` 要求**外部预先起好** chromedriver（`--port=4444`），它不会自己拉起；
  3. `C:\SeleniumDrivers` 里的 chromedriver 是 110，与 Chrome 152 不匹配；匹配版驱动已下载到 `tools/cache/cdt/chromedriver-win64/`（来源 npmmirror 的 chrome-for-testing 镜像）；
  4. `flutter test -d chrome` 对 integration_test **直接不支持**（"Web devices are not supported for integration tests yet"）；
  5. 即便 1~3 全部就位，本机（用户 Chrome 常驻 + 系统代理 127.0.0.1:7897）drive 仍挂在 resident runner 拉起浏览器一步，原因未明——**Windows 侧 E2E 用「release 构建 + 静态服务器 + 真浏览器人工核验」替代**，drive 断言以 Mac 侧为准。

## Windows 侧补充（2026-12-13，Android/Web 优化轮）

方案与依据见 `docs/Android与Web全面优化方案-2026-12-12.md`。

- **Web release 构建后必须跑 `py tools/package_web.py`**：校验渲染器确实是本站加载、裁掉 dart2js 用不到的 skwasm/wimp/webparagraph 变体与 `*.js.symbols`（约 24MB）、打印首屏体积。每次 `flutter build web` 都会把裁掉的文件还原。本地预览用 `py tools/package_web.py --serve 8766`，不要裸用 `python -m http.server`（`.wasm` 的 MIME 取自系统映射，不保证正确）。
- **两处「看起来多余、删了就出问题」的文件**：
  - `web/flutter_bootstrap.js`：自定义加载入口。没有它，渲染器会从 `www.gstatic.com` 加载（墙内白屏），也没有加载占位页和失败重试。
  - `assets/fonts/RobotoShim.ttf` + `pubspec.yaml` 里的 `Roboto` 字族：Web 引擎启动时会自己去 gstatic 下载 Roboto，并**等它下完**才初始化；字体清单里已有 `Roboto` 字族时才跳过。生成：`py tools/build_font_shim.py`。
- **图标统一由 `py tools/build_app_icons.py` 生成**（Android 传统图标/自适应图标/单色层 + Web 图标/favicon），不要手改产物；改样式改脚本。依赖 Pillow。
- **不要给 Web 加 `viewport-fit=cover`**：这个 Flutter Web 引擎不读取刘海屏安全区（`viewPadding` 只有键盘一项），加上后页面会铺到刘海下面而 `SafeArea` 让不开。
- **含 `Ink` 的控件每次重建都会让所在的 `Material` 整块重画**：高频变化的 `ref.watch` 用 `select` 只取需要的字段，别把 `Ink`/按钮放进每帧重建的范围（`test/detail_page_test.dart` 的「playback repaints only the main canvas」守着这一点）。
- **主题里单独给组件设的 `TextStyle` 必须自带 `fontFamily`（`appFontFamily`）**：`appBarTheme.titleTextStyle`、`snackBarTheme.contentTextStyle` 是被 AppBar / SnackBar 直接当默认文字样式用的，不并入主题的 `fontFamily`。少了它，文字落到引擎默认字族，Web 上中文靠运行时从 `fonts.gstatic.com` 下载回退字体，连不上时整行不显示（详情页标题曾是空白）。`test/app_theme_test.dart` 守着这两处。
- **`test/bundled_font_coverage_test.dart` 守「应用能显示的非 ASCII 字符都在随包字体里」**：读 `lib` 的字符串（去掉注释）、索引/部首/参考分片原文、笔画分片经 `CharacterEntry.fromJson` 之后的字段。失败时按报出的字符重跑 `py tools/build_font_subset.py`；该脚本的字符集必须覆盖这个测试读的所有来源，否则重跑也修不好。
- **本机内嵌浏览器的出帧和截图都不可靠**：窗口不在前台时 `requestAnimationFrame` 被节流，Flutter 界面不更新；在出帧时也可能滞后几秒，截图拿到的还是上一页。核验时等页面里的状态真的变了（而不是等固定毫秒数）再下结论，不要据此判断页面有问题。整页和裁剪截图会拼错位；坐标点击（`cua.click`）后的第一张截图会放大成左上角局部，要触发点击可以在页面里派发 pointer 事件。自动化工具偶尔会把地址改回上一个 hash，也不是应用的问题。
- **排查「哪段文字在联网取字体」**：本机有代理，回退字体下载得下来，问题被掩盖。在页面里把 `window.fetch` 和 `XMLHttpRequest` 对 `gstatic|googleapis` 的请求一律拒绝来模拟断网，再包一层 `flutterCanvasKit.Paragraph.prototype.unresolvedCodepoints`（段落文字从 `ParagraphBuilder.MakeFromFontCollection` / `MakeFromFontProvider` 返回的 builder 上包 `addText` / `build` 拿到）。先装监测再触发页面；排一个字体里没有的字符做对照，确认监测报得出来。
- Android 端本轮改动（图标、启动页、清单、签名接线）**已在 Mac 上构建通过并核对了 APK 内容（2026-12-14）；真机验证清单的 7 项还没做**，清单在 `docs/Android打包指南.md`。
- **已知的旧问题，尚未修**：组词拼音有两类错误，来自 `tools/build_words_dictionary.py` 的 `tone_syllable`——`iu` 韵母的声调标在了 `i` 上（989 处音节，如「永久 yǒng jǐu」），CC-CEDICT 里写成 `u:` 的 ü 没有转换、原样输出（329 处，如「绿 lu:4」）。修的时候要改脚本并重新生成 `words.json` 和参考分片，按 `docs/字库更新指南.md` 的流程走；本机没有 CC-CEDICT 缓存，需要联网下载。详见方案文档的「实施记录」。

## 已完成（2026-08-24）

- [x] 端到端测试补齐并全绿：integration_test/e2e_test.dart 8 个用例（深链冷启动/首页渲染/搜索全量数据/播放状态机/速度切换/TTS/词卡/浏览器返回前进联动），`flutter drive -d chrome --headless` 全过
- [x] 修复 setSpeed 钳制上限 3.0 与「快速」预设 3.2 冲突（快速永远无法选中的 bug）
- [x] 修复 Web 引擎分段推送裸 `/detail`、`/` 路由时落到错误页的问题（现统一落首页，深链详情页点返回不再见到"详情页参数缺失"）
- [x] 统一深链 URL 格式为 `#/detail/<字>`（与引擎写法一致；旧 `#/char/<字>` 链接仍兼容）
- [x] Android 打包打通：app-release.apk 64.8MB + 按 ABI 拆分（arm64 32.9MB / armeabi-v7a 30.4MB / x86_64 34.3MB）

- [x] Mac（公司）Flutter 路径补充到上表：`/opt/homebrew/share/flutter/bin/flutter`（已在 PATH）
- [x] 动画节奏：按笔画长度归一化时长 —— `StrokePlayerKey.strokeWeights` + 控制器按权重推进，权重由中轴线长度归一化（0.3~1.0）
- [x] 组词库扩充 —— CC-CEDICT → `assets/data/words.json`（6122 字，带调拼音，儿童过滤），`tools/build_words_dictionary.py`；详情页懒加载
- [x] 汉字解释中文释义 —— 新华字典数据 → `assets/data/definitions_zh.json`（7451 字），`tools/build_definitions_zh.py`；英文释义降为补充
- [x] 笔画名称分类器 —— 双轨制：cnchar-order 权威名称（6807 字）+ `StrokeClassifier` 几何回退（重构为独立模块）；32 字官方金样集回归测试通过
- [x] 浏览器返回键联动 —— URL pushState + popstate 监听 + NavigatorObserver 统一同步（`app.dart` / `web_url_web.dart`）

## 已解决（2026-08-27）：release 构建 web 中文豆腐块 ☒ ✅

- 现象：`flutter build web --release` 后大量汉字渲染成 ☒（且每个浏览器不同：
  无头直连 Chrome 完美、走代理/内嵌浏览器烂一片），debug `flutter run` 却正常。
- 根因：CanvasKit 渲染器的中文回退字体在运行时从 fonts.gstatic.com 按
  unicode 区块分块下载，墙内/代理下部分区块静默失败 → 命中区块的字全部
  tofu。debug 会话曾正常纯属缓存运气。这是墙内真实用户必踩的生产级问题。
- 修复：中文随包字体。`tools/build_font_subset.py` 从 Noto Sans SC 可变字体
  （下载地址在脚本头部，需代理）实例化 wght 400/700 并按应用实际字符集
  （lib 字符串 + 字库/组词/释义 JSON + 拼音音标 + CJK 标点，1.1 万字符）
  裁剪出 ~3.9MB×2 的 TTF，经 pubspec `fonts:` 进 FontManifest，主题设
  `fontFamily: 'NotoSansSC'`。不再依赖 CDN，任何网络确定性渲染。
  ⚠️ 新增 UI 文案/字库数据后需重跑该脚本，否则新字符仍走 CDN 回退
  （`test/bundled_font_coverage_test.dart` 会报出缺的是哪些字）。
- 注意：`flutter run` debug 服务器连续重启后可能进入坏状态——对它自己
  拉起的 Chrome 正常、对其它浏览器静默白屏（main.dart.js 仅 8.7KB stub、
  控制台零错误、Dart main 不执行）。给用户演示/测试一律用
  `flutter build web --release` + `py tools/package_web.py --serve 8766`
  （见「常用命令」）。
- 已解决（同日）：应用运行中外部修改 hash 不路由。根因两层：
  ① 片段导航（改 hash/点外链）只触发 `hashchange` 不触发 `popstate`，
     而应用只监听了后者 → 补了 `hashchange` 监听（同一条
     readCharFromUrl → 导航链路，popstate/hashchange 连发由目标字去重）；
  ② 框架默认安装的 SingleEntryStrategy（history.state 标记
     {"flutter":true}）会把外部片段导航**回滚**到自己的条目（实测改 hash
     3s 内被打回 '#/'，应用根本收不到最终 URL）→ `setUrlStrategy(null)`
     （flutter_web_plugins，main 里 runApp 前调用）让框架退场，URL 完全
     归应用手动管理。E2E-9 覆盖此场景，返回/前进联动（E2E-8）无回归。
- ⚠️ flutter drive 已知怪癖：用例全部通过打印 "All tests passed!" 之后
  可能幽灵重启 app 并挂住不退出——以打印的结果为准，杀掉进程即可。

## 已解决（2026-08-27）：灰笔在黑笔旁「看起来突然加粗」✅

- 根因（像素级取证）：灰杠厚度全程恒定（~33-40 设备px），非真变粗。待写笔画
  用**不透明**浅灰（#CFCFD4）且绘制在黑笔之后，圆头端帽伸进黑笔画范围，
  在黑底上显形成亮灰轮廓，读作「加粗」。
- 最终方案：**幽灵墨图层**（不改几何、纯合成）。待写笔画画进一个
  `saveLayer` 图层，层内用不透明墨色 strokeBlack（重叠处颜色均匀、交接处
  不显形），整层以 16.5% alpha 叠加（`AppPalette.strokeGhost =
  Color(0x2B24242A)`，saveLayer 只取其透明度）。合成数学：
  叠底色 ≈ #CFD0D3（与旧灰观感一致）；叠黑笔精确还原成墨色（端帽隐形）；
  叠红笔加深 ~13%（读作墨层叠合）；完成态不建图层，逐像素不变。
- 历史教训（前三次尝试均回退，勿重走）：
  ① 两遍绘制（先灰后黑）——凸起仍在 + 黑啃灰新伪影；
  ② 黑剪影外缘描底色细缝——播放中整字碎裂；
  ③ `Path.combine(union)` 整字剪影——**web CanvasKit 吞字腔**（fillType
     nonZero/evenOdd 与宿主 Skia 分歧，同一代码两引擎几何结果不同）。
  约束不变：任何依赖 `Path.combine` 多笔合并的方案在 web 上不可用。
- 验证闭环（2026-08-27 全绿）：
  - 宿主金样矩阵：`flutter test --update-goldens` 重生成 yang/字 两套，
    14_complete 与基线**逐字节一致**；idle 观感一致；交接态端帽消失。
  - 全量 `flutter test` 62/62。
  - **CanvasKit 像素探针** `integration_test/canvas_probe_test.dart`
    （flutter drive headless Chrome）：透明度真引擎生效、左右端帽压黑区
    精确还原墨色、三种状态「日」字腔全程镂空（防 union 吞腔回归）。
  - ⚠️ 探针/集成测试取字例数据必须走 `AssetDictionaryRepository` 分片链路
    —— chars_3500.json 已不在 pubspec 资产清单，web 上 rootBundle 404
    （宿主测试 dart:io 直读文件所以不暴露）。
- 已知微小观感变化：灰笔经过处米字格红虚线隐约透出（原被不透明灰盖住，
  幅度 ~16%，似铅笔稿压辅助线）；灰笔与红笔交接处红轻微加深（即修复目标）。

### 后续可选优化

- 首页性能已解决（38MB→435KB 索引启动）。详情页分片粒度也已从 256 字降到 64 字（2026-08-26）。
- `definitions_zh.json` 约 3.9MB，已不再整包加载：组词和释义按字拆进了 `assets/data/references/`。
- 数据再生成完整流程见 `docs/字库更新指南.md`（含源头更新、降级行为、测试校验）。
