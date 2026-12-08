# English Reader

一款 Flutter 英语阅读学习 App。可以按难度和分类浏览文章，记录阅读进度、收藏文章和生词。内置英汉词典，登录后还可使用在线查词、短语翻译和阅读理解出题。

## 快速体验

- **有 Android APK**：在 Android 7.0（API 24）及以上设备安装交付附件中的 APK，按系统提示授权安装，首次打开保持联网。
- **只有源码**：按下文在 Android 或 iOS 运行。iPhone 真机需要开发签名或另行提供的 TestFlight 安装入口。
- 可以先以游客体验阅读、收藏和本地词典。登录和在线 AI 功能使用已部署的阅读 API，评审无需自行部署后端、准备 API Key 或导入数据库。仓库内没有 APK 或演示视频下载链接，如有请以交付附件为准。

## 从源码运行

| 项目 | 环境 |
| --- | --- |
| Flutter | CI 使用 Flutter **3.41.9**，内含 Dart **3.11.5** |
| Android | Windows、macOS 或 Linux，安装 Android SDK 和 JDK 17，准备模拟器或开启 USB 调试的真机 |
| iOS | macOS、Xcode、命令行工具和 CocoaPods，最低 iOS 15。使用模拟器时需安装对应运行时 |

### 获取源码和依赖

```bash
git clone https://github.com/frankwang136zh-web/flt_english_reader.git
cd flt_english_reader
flutter --version
flutter doctor -v
flutter pub get --enforce-lockfile
```

通过 ZIP 交付时，完整解压后在含 `pubspec.yaml` 的目录运行最后三条命令。`flutter doctor -v` 中，所选平台的工具链应无阻塞错误。首次下载依赖需要联网，模型生成文件已提交，无需先运行 `build_runner`。

### Android

在 Android Studio 的 Device Manager 启动模拟器，或连接并在手机上授权 USB 调试。若 `flutter doctor -v` 提示许可证未接受，运行 `flutter doctor --android-licenses`。然后选择设备：

```bash
flutter devices
flutter run -d <ANDROID_DEVICE_ID>
```

将占位符替换为列表中的实际 ID，例如 `emulator-5554`。首次构建可能下载 Gradle、SDK / NDK 和插件依赖。

### iOS

先打开 Xcode，完成首次初始化并安装 iOS 模拟器运行时。然后在项目根目录运行：

```bash
cd ios
pod install
cd ..
open -a Simulator
flutter devices
flutter run -d <IOS_SIMULATOR_DEVICE_ID>
```

用列表中的模拟器 UUID 替换占位符。真机运行前，在 Xcode 打开 `ios/Runner.xcworkspace`，为 Runner 设置自己的签名 Team 和 Bundle Identifier，并确认手机已信任电脑、开启开发者模式。随后通过 `flutter run -d <IOS_DEVICE_ID>` 启动。

## 推荐验收路径

1. **浏览和阅读**：在首页切换分类、打开文章并滚动正文。退出后到「我的 → 阅读记录」查看，重新打开可体验阅读恢复。
2. **取词和收藏**：长按正文中的单词后点翻译。词典命中时在本地返回。收藏文章后可在收藏页查看，收藏生词后可在「我的 → 生词本」查看。
3. **邮箱账号和在线 AI**：在「我的」输入邮箱点「继续」。已注册则输入密码登录，未注册则填写昵称和至少 8 位密码，注册成功自动登录。登录后可体验在线查词、短语翻译和文章内的阅读理解测验。
4. **阅读漏斗**：打开一篇文章并前台阅读至少 10 秒，再滚到正文接近底部并累计有效阅读至少 30 秒。进入「我的 → 埋点与阅读漏斗」查看结果，必要时点击「立即上报 / 重试」。

### 账号、联网和离线行为

- 线上账号和 AI 请求使用阅读 API（`https://47.116.55.99`）。DeepSeek API Key 仅保存在服务端。在线查词、短语翻译和出题仅限登录用户，三个接口共享额度，每个账号在任意连续 30 分钟内最多 10 次，同一公网 IP 最多 30 次。
- 邮箱注册不发送验证邮件。旧的本地模拟账号需重新注册或登录线上账号。阅读记录、文章收藏和生词保存在本机，并按账号 ID 隔离，旧记录不自动迁移或跨设备同步。
- 文章来自内置的分级 Mock 数据，但首页首次加载前仍会探测 `www.baidu.com:443`。没有缓存时，探测失败可能显示断网，需要恢复网络或换网络后重试。已有缓存的列表可离线访问，远程封面和在线 AI 仍依赖网络。
- 搜索页和「习题本」是占位入口。文章内的 AI 测验可单独体验。

### 本地埋点与阅读漏斗

漏斗按一次阅读访问统计「打开文章 → 有效阅读满 10 秒 → 读完」。读完需累计有效阅读至少 30 秒且正文深度达到 90%。后台和弹窗遮挡不计时。调试面板可查看本地待上报队列、接收结果和漏斗，支持模拟离线、退避重试、冷启动补报和事件去重。模拟离线只作用于埋点上报。

事件字典、统计口径、演示步骤和分析 SQL 见 [埋点说明](docs/analytics.md)。

## 常见问题

| 现象 | 处理方式 |
| --- | --- |
| 找不到 Flutter、项目或设备 | 检查 Flutter SDK 和 PATH，在包含 `pubspec.yaml` 的目录运行。用 `flutter devices` 查看设备并用 `-d` 选择移动端设备 |
| 依赖锁定检查失败 | 核对 Flutter 版本、网络和锁文件是否完整，保留错误日志，避免直接删除锁文件或全量升级 |
| Android SDK、许可证或 Java 错误 | 根据 `flutter doctor -v` 配置许可证、SDK 和实际使用的 JDK。缺少 SDK / NDK 时按构建日志补装对应版本 |
| iOS 提示 Pods 或签名错误 | 运行 `pod --version`，先安装 Flutter 依赖再执行 `pod install`，通过 `.xcworkspace` 打开项目。签名问题可先用模拟器绕开真机签名要求 |
| Debug 模式下转场或滑动卡顿 | 普通 `flutter run` 默认使用 Debug 模式。评估流畅度时，优先在真机运行 `flutter run --profile`，或体验 Release 安装包 |
| 首页没有文章 | 首次安装没有列表缓存，保持联网并在页面重试 |
| 在线翻译或测验失败 | 确认已登录且网络、阅读 API 和调用额度可用。本地词典命中时仍可查词 |
| 修改启动逻辑后热重载未生效 | 停止旧的 `flutter run` 后重新启动 |

仍无法启动时，请提供目标平台、`flutter --version`、`flutter doctor -v` 和第一段实际报错，方便定位。有问题请随时联系我。

## 工程结构与检查

```text
lib/
  main.dart                  启动与初始化
  model/models/              数据模型
  model/riverpods/            状态管理与依赖注入
  model/enum_collections/     枚举
  services/                  数据库、认证、网络和 AI 服务
  ui/pages/                  业务页面
  ui/widgets/                共享组件和业务组件
  utils/                     本地配置、主题和工具
assets/                      文章、词典、字体与动画
docs/                        设计与验收说明
test/                        数据库、业务流程和 Widget 测试
scripts/check.sh             本地质量检查
.github/workflows/           GitHub Actions
```

页面负责交互，Provider 负责状态，Service 负责持久化和外部调用。测试可通过构造参数或 Provider 注入替身。模型变更时运行：

```bash
dart run build_runner build --delete-conflicting-outputs
```

提交前运行 `./scripts/check.sh`。Windows PowerShell 或没有 Bash 时，可在根目录逐条执行同样的检查：

```bash
flutter pub get --enforce-lockfile
flutter analyze --fatal-infos
flutter test --coverage
git diff --check
```

GitHub Actions 的 [Flutter CI](https://github.com/frankwang136zh-web/flt_english_reader/actions) 在 push、PR 和手动触发时执行依赖、分析和测试检查。Linux runner 安装 SQLite 原生库，测试无需真实 API Key 或签名。成功后保留 `flutter-coverage` 覆盖率产物 7 天。原生打包和签名需在目标设备和工具链上单独验证。

按功能提交代码和相关测试，保留 `pubspec.lock` 与生成文件，避免提交凭据、签名材料和构建产物。

## 打包与发布

版本记录在 `pubspec.yaml` 的 `version`，发布前递增构建号。

**Android**

```bash
flutter build apk --debug
# build/app/outputs/flutter-apk/app-debug.apk

flutter build appbundle --release
# build/app/outputs/bundle/release/app-release.aab
```

项目当前的 release 构建仍使用调试签名，应用标识仍为示例值。发布前更换唯一的 applicationId，设置正式签名并把密钥库和凭据保存在仓库外。完成真机回归后，在目标商店提交适用的 APK 或 AAB、截图、隐私政策和数据使用声明。

**iOS**

在 `ios/Runner.xcworkspace` 设置 Bundle ID、Team 和发布签名，然后运行 `flutter build ipa --release`。通过 Xcode Organizer 将 Archive 上传到 App Store Connect，先在 TestFlight 验证，再准备截图、隐私声明和审核说明。正式发布包及商店提交仍需在有效签名环境中验证。
