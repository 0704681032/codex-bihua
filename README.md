# 中文汉字笔画应用（Flutter）

本项目实现了一个 Android 优先的中文汉字笔画应用首版，包含：

- 首页：1~20 汉字查询、拼音/笔画/部首筛选、汉字举例、易错汉字。
- 详情页：汉字笔顺展示、打开页面自动播放（慢速）、播放/暂停、上一笔/下一笔控制。
- 离线字库（按需分片加载，详见 `docs/字库更新指南.md`）：
  - `assets/data/chars_index.json`（~440KB 轻量索引，启动即加载，9574 字）；
  - `assets/data/shards/`（150 片 × 64 字笔画数据，详情页按需加载）；
  - `assets/data/references/`（组词+中文释义参考分片，与笔画分片同编号）。
  - `chars_3500.json` / `stroke_names.json` / `words.json` / `definitions_zh.json`
    是数据管线中间产物，不打包进应用，勿手改。

## 目录

- `lib/features/home` 首页
- `lib/features/detail` 详情页与播放器
- `lib/features/dictionary` 字库模型、仓储、查询与过滤
- `assets/data` 离线数据
- `test` 单元测试与 Widget 测试

## 环境与运行

1. 安装 Flutter（建议 stable）。
2. 在项目根目录执行：

```bash
flutter pub get
flutter test
```

3. 按目标平台运行：

```bash
# Web（推荐本地调试）
flutter run -d chrome

# macOS
flutter run -d macos

# Android（需本机已安装 Android SDK/设备）
flutter run -d android
```

## Chrome 运行与 APK 打包

在本仓库根目录执行：

```bash
flutter pub get
```

### 1) Chrome 运行

```bash
flutter run -d chrome
```

### 2) 生成 Android APK（Release）

```bash
flutter build apk --release
```

产物路径：

`build/app/outputs/flutter-apk/app-release.apk`

可选（按 ABI 分包，减小单包体积）：

```bash
flutter build apk --release --split-per-abi
```

## Web 构建与部署

```bash
export PUB_HOSTED_URL=https://pub.flutter-io.cn            # 国内镜像，按需
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
flutter build web --release
python3 tools/package_web.py               # 校验渲染器来源、裁剪未用文件、打印体积
python3 tools/package_web.py --serve 8766  # 本机预览 http://127.0.0.1:8766/
```

每次 `flutter build web` 之后都要重跑 `package_web.py`（构建会把裁掉的文件还原）。
部署 `build/web` 整个目录（裁剪后约 66MB，首屏需要的部分约 16MB，均未压缩）。服务器有三点要求：

- **`canvaskit/` 必须一起部署，`.wasm` 要以 `application/wasm` 返回。** 渲染器从本站加载，
  不依赖 gstatic.com；MIME 类型不对时渲染器加载失败，应用起不来。
- **不要对资源发送 `Cache-Control: no-store`。** `index.html` 预加载了两个中文字体，
  引擎启动后还会再请求一次，两次请求靠浏览器缓存去重；`no-store` 会让首次访问多下载约 7.8MB。
  `max-age` 和 `no-cache` 都只下载一次。
- **`index.html`、`flutter_bootstrap.js`、`main.dart.js` 发新版本后要立即生效**（`no-cache`），
  否则浏览器可能拿新页面配旧脚本。

`python -m http.server` 只适合临时看一眼：`.wasm` 的 MIME 类型取自系统映射，不一定正确；
本地预览请用上面的 `package_web.py --serve`。

`web/flutter_bootstrap.js` 是本应用的加载入口（本站渲染器、加载占位页、加载失败重试），
**不要删除**：删掉后渲染器会退回从 gstatic.com 加载，`package_web.py` 会因此报错。

## Android 安装运行（首次配置）

如果执行 `flutter doctor -v` 出现 `Unable to locate Android SDK`，请按下面配置：

1. 安装 Android Studio，并在首次启动时安装 Android SDK 与 Command-line Tools。
2. 配置 SDK 路径（将路径替换为你本机实际路径）：

```bash
flutter config --android-sdk ~/Library/Android/sdk
```

3. 接受 Android 许可证：

```bash
flutter doctor --android-licenses
```

4. 再次检查环境：

```bash
flutter doctor -v
```

5. 连接真机（开启开发者模式与 USB 调试）或启动模拟器后运行：

```bash
flutter devices
flutter run -d android
```

## 关键行为

- 详情页默认状态：整字黑色。
- 打开详情页后自动进入播放，速度为常速（`speed=1.0`）。
- 当前笔为红色，已播放笔画为黑色，未播放笔画为浅灰。

## 数据说明

- `assets/data/chars_3500.json` 已替换为真实数据（9565 个 CJK 字），不再使用合成占位笔画。
- 数据来源：Make Me a Hanzi（`graphics.txt` + `dictionary.txt`）。
- 许可证说明见：`assets/data/LICENSE.md`。

## 常见问题

- 页面效果看起来和代码不一致（常见于 web 缓存）：

```bash
flutter clean
flutter pub get
flutter run -d chrome
```

然后在浏览器执行强刷：`Cmd + Shift + R`。
