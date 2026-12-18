# Android 打包指南

> 适用环境：Mac（公司机，Homebrew Flutter）。Windows 机器无 Android SDK，打不了包。
> 最后更新：2026-12-14。Windows 侧对应 Flutter 3.47.1 stable；Mac 侧是 3.41.1（两台机器版本不一致，见 `AGENTS.md`）。
> 2026-12-13 的改动（图标、启动页、清单、签名接线）在 Windows 上只做过静态核对；2026-12-14 已在 Mac 上
> **构建通过并核对了 APK 内容**（记录见 `docs/Android与Web全面优化方案-2026-12-12.md` 的「Mac 侧验证」），
> **真机验证清单仍未做**——下次装机时请过一遍文末的清单。

## 前置条件

| 依赖 | 检查命令 | 说明 |
|------|---------|------|
| Flutter（在 PATH） | `flutter --version` | 本机 `/opt/homebrew/bin/flutter` |
| JDK | `java -version` | 当前 OpenJDK 22 可用 |
| Android SDK | `flutter doctor` | 需接受对应 SDK Platform 许可（compileSdk 36） |

## 关键坑：必须给 Gradle 注入代理

Gradle JVM **不读** shell 的 `HTTP_PROXY/HTTPS_PROXY` 环境变量，直连 maven central 会
被 403。打包前必须通过 `GRADLE_OPTS` 注入 JVM 代理参数：

```bash
export GRADLE_OPTS="-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=7897 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=7897"
```

端口号是本机 Clash 代理端口，换网络环境时先确认代理在跑。

2026-12-14 还遇到两种时段性故障，与代理配置无关，等恢复后重试即可：所有仓库报
`Remote host terminated the handshake`；Maven Central 一律回 403，直连和走代理都一样
（持续约半小时）。连续失败时先用 curl 逐个探一下三个仓库，再决定是等还是改配置。

## 打包命令

```bash
# 通用包（单 APK，所有 ABI，体积最大 ~65MB）
flutter build apk --release

# 按 ABI 拆分（推荐分发用）
flutter build apk --release --split-per-abi
```

## 产物位置

```
build/app/outputs/flutter-apk/
├── app-release.apk            # 通用包（8 月 24 日数值 ~64.8MB，此后没有重打）
├── app-arm64-v8a-release.apk      # 现代 Android 手机 (~38.7MB) ← 主力
├── app-armeabi-v7a-release.apk    # 老设备 (~36.2MB)
└── app-x86_64-release.apk         # 模拟器 (~40.1MB)
```

分包包的体积是 2026-12-14 的数值，比 8 月 24 日各大了约 5.7MB：其中 4.98MB 是随包字体（8 月 27 日为解决豆腐块加入，晚于旧的体积数据），0.33MB 是 `libapp.so` 代码增长，0.16MB 是图标等资源（图标各密度合计约 0.17MB），其余是字库数据。

## 完整一键流程（复制即用）

```bash
cd /Users/jyy/Documents/opensources/codex-bihua
git pull
export GRADLE_OPTS="-Dhttp.proxyHost=127.0.0.1 -Dhttp.proxyPort=7897 -Dhttps.proxyHost=127.0.0.1 -Dhttps.proxyPort=7897"
flutter pub get
flutter test
flutter build apk --release --split-per-abi
ls -lh build/app/outputs/flutter-apk/*.apk
```

> 注意：`flutter run` 会话可以同时存在，不冲突；但不要并行跑两个 build。

## 安装到真机自测

```bash
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

本机无 AVD（`flutter emulators` 为空），只能真机装。

应用名改成了「汉字笔画」，包名仍是 `com.example.bihua`，所以它会和之前装的旧版本互相覆盖；
想并存的话先卸载旧版（debug 签名没变，可以直接覆盖安装）。

## 真机验证清单（2026-12-13 改动）

- [ ] 桌面：图标是棕红底圆格「笔」，名称是「汉字笔画」；长按拖动时自适应图标正常。
- [ ] 冷启动：启动页与首页同为粉底，没有白屏/黑屏闪变；系统切到深色模式后同样。
- [ ] Android 15 及以上：首页和详情页顶部的状态栏时间、电量图标是深色、看得清；
      底部导航标签没有被系统导航条（三键或手势条）挡住。
- [ ] 详情页返回手势：有预测性返回的预览动画。
- [ ] 点「朗读」后按 Home 退到后台，朗读立即停止。
- [ ] 设备没有中文语音（设置 → 无障碍 → 文字转语音，临时切到不含中文的引擎）时，
      点「朗读」提示「当前设备暂不支持语音播放」。
- [ ] 系统主题图标（Android 13+，开启「主题图标」）下，图标是单色的。

## 版本号

版本在 `android/app/build.gradle.kts` 中由 Flutter 默认配置管理：
`versionCode/versionName` 取自 `pubspec.yaml` 的 `version:` 字段，发版前记得递增。

## 签名

release 包用哪个签名由 `android/key.properties` 是否存在决定：

| 情况 | 用的签名 | 能做什么 |
|------|---------|---------|
| 没有 `android/key.properties`（当前） | debug 密钥 | 自己装机测试；**不能上架**，换一台电脑打的包签名不同、无法互相覆盖 |
| 有 `android/key.properties` | 里面的正式密钥 | 上架、对外分发 |

`key.properties` 已在 `android/.gitignore` 里，不会进仓库。密钥只能由所有者本人生成和保管：

```bash
# 1. 生成 keystore（记好两个密码；丢了就无法再更新已上架的应用）
keytool -genkey -v -keystore ~/keys/bihua-release.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias bihua

# 2. 写 android/key.properties（不进仓库；storeFile 写绝对路径最省事，
#    写相对路径的话是相对于 android/app/ 目录）
cat > android/key.properties <<'EOF'
storeFile=/Users/jyy/keys/bihua-release.jks
storePassword=<keystore 密码>
keyAlias=bihua
keyPassword=<密钥密码>
EOF

# 3. 把 keystore 和两个密码另行备份到安全的地方，再打包
```

`key.properties` 里缺任何一项，构建会直接报 `android/key.properties is missing '<项名>'`，
不会悄悄退回 debug 签名。

## 常见问题

| 症状 | 原因 | 处理 |
|------|------|------|
| Could not GET maven central / 403 | Gradle 未走代理 | 确认 `GRADLE_OPTS` 已 export 且代理存活 |
| Gradle daemon 卡住 | 上次构建残留 | `./gradlew stop` 或 `pkill -f gradle` 后重试 |
| License not accepted | SDK 许可未签 | `flutter doctor --android-licenses` |
| 换机器后签名不一致 | debug key 不同 | 没配 `key.properties` 时各机器各用各的 debug key；对外分发请配正式 keystore |
| `android/key.properties is missing 'xxx'` | 文件里缺这一项 | 按上面「签名」一节补齐 |

## 待办

- [x] 在 Mac 上跑通本轮改动的构建（2026-12-14，结果已回填到 `docs/Android与Web全面优化方案-2026-12-12.md` 的「Mac 侧验证」）。
- [ ] 过一遍上面的真机验证清单，并把结果回填到同一处。
- [ ] 生成正式 keystore 并配置 `android/key.properties`（所有者本人）。
- [ ] 把包名从 `com.example.bihua` 换成正式包名（需要先定下来）。
- [ ] Gradle 8.14 / AGP 8.11.1 / Kotlin 2.2.20 正好是 Flutter 3.47.1 的最低支持版本，模板已是 9.3.1 / 9.1.0 / 2.4.0；升级单独做一次，不要和功能改动混在一起。
