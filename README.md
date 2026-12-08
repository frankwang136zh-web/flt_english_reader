# English Reader

Flutter 英语阅读学习 App，使用 Riverpod 管理状态，SQLite 保存账号、阅读记录和收藏，支持本地词典与 DeepSeek 翻译。

## 环境与运行

CI 固定使用 Flutter **3.41.9** / Dart **3.11.5**。Android 开发需要 Android SDK 与 JDK 17；iOS 开发需要 macOS、Xcode 和 CocoaPods。

```bash
flutter --version
flutter pub get --enforce-lockfile
flutter run
```

本地词典可以直接使用。在线查词、短语翻译与阅读理解请求 `https://47.116.55.99`。用户通过邮箱登录或注册后，App 使用服务器返回的 Bearer 令牌。三项 AI 功能共享每账号每 30 分钟 10 次额度。

模型变更后生成 JSON 序列化代码：

```bash
dart run build_runner build --delete-conflicting-outputs
```

## 代码结构与职责

```text
lib/
  main.dart                  启动与初始化
  model/models/              数据模型
  model/riverpods/            状态管理、数据装配与依赖注入
  model/enum_collections/     枚举
  services/                  数据库、认证、网络与 AI 服务
  ui/pages/                  业务页面
  ui/widgets/                共享组件与业务组件
  utils/                     配置存储、主题与工具
assets/                      文章、词典、字体与动画
scripts/check.sh             本地质量检查入口
test/                        数据库、业务流程和 Widget 测试
.github/workflows/           GitHub Actions
```

页面负责展示和交互，Provider 负责状态，Service 负责持久化与外部调用。新增功能优先复用这些层次；服务通过构造参数或 Provider 注入测试替身，避免测试依赖真实 AI 与用户数据库。

## 本地检查与 CI

```bash
./scripts/check.sh
```

脚本依次运行依赖锁定检查、`flutter analyze --fatal-infos`、`flutter test --coverage`，任何一步失败即退出。单独运行测试：

```bash
flutter test test/db_manager_test.dart
```

GitHub Actions 的 `Flutter CI` 在 push、pull request 和手动触发时执行同样检查。Linux runner 安装 SQLite 原生库，测试不需要 API Key 或签名证书。成功后上传 `flutter-coverage` 产物，内含 `lcov.info`，保留 7 天。

提交并推送到 GitHub 后，在仓库 **Actions → Flutter CI** 查看真实运行结果；本地通过不代表远端已验证。当前流水线覆盖分析与测试，不执行安装包构建或发布。

## Git 工作约定

- 按独立功能或修复提交，相关测试与实现一起提交。
- 提交信息使用 `feat(reader): ...`、`fix(storage): ...`、`test: ...`、`ci: ...`、`docs: ...` 等形式，说明具体目的。
- 提交前运行 `./scripts/check.sh` 和 `git diff --check`，检查 `git diff --staged`，避免夹带无关文件。
- 提交 `pubspec.lock` 与模型生成文件，忽略构建产物、本地密钥和签名材料。
- PR 中写明变化、验证结果及已知限制，CI 通过后再合并。保留真实开发历史。

## 打包与发布

版本在 `pubspec.yaml` 的 `version` 中维护，例如 `1.0.0+1`；发布前递增构建号。

Android 本地验证包：

```bash
flutter build apk --debug
# build/app/outputs/flutter-apk/app-debug.apk
```

Android 发布包：

```bash
flutter build appbundle --release
# build/app/outputs/bundle/release/app-release.aab
```

当前 Android release 配置仍使用 debug 签名，应用标识仍为示例值。正式上架前须更换唯一 applicationId，在 Gradle 配置正式签名，并将密钥库和凭据保存在仓库外；不能直接将当前配置构建的包作为正式发布包。完成真机回归后，在目标商店填写应用信息、隐私政策、截图及数据使用声明，上传对应格式的包并提交审核。

iOS 在 Xcode 打开 `ios/Runner.xcworkspace`，设置唯一 Bundle ID、开发者 Team 和签名，随后构建：

```bash
flutter build ipa --release
```

使用 Xcode Organizer 将 Archive 上传至 App Store Connect，先进行 TestFlight 验证，再完善截图、隐私声明、审核说明并提交审核。IPA 构建需要有效签名与开发者环境。本文提供发布操作流程，不表示已完成商店上架或 release 构建验证。

## 邮箱账号

账号由阅读 API 管理。输入邮箱点「继续」后，App 检查邮箱是否已注册，再进入登录或注册。注册成功会自动登录。不发送邮箱验证邮件。

旧本地模拟账号需在服务端重新注册或登录。设备上的阅读记录和收藏仍按原账号 ID 保存，未自动迁移到线上账号。


## 本地埋点与阅读漏斗

「我的 → 埋点与阅读漏斗」可查看本地待上报队列、上报结果和「打开 → 阅读满10秒 → 读完」漏斗。SQLite 模拟接收端无需服务器，支持离线缓存、退避重试、冷启动补报与事件去重。事件字典、统计口径、演示步骤和分析 SQL 见 [埋点说明](docs/analytics.md)。


## 交付补充：首次拿到项目如何运行

本节面向首次接收项目的 HR 和技术评审，补充前文的操作细节。项目没有业务服务器，不需要部署后端、创建云数据库或手工导入 SQLite；本地数据表在运行时自动创建。

### HR 快速体验

- 若交付附件包含 Android APK，优先在 Android 7.0 及以上手机安装，按系统提示允许该来源安装应用，保持网络连接后打开。APK 不适用于 iPhone。
- 若只有源码，需由具备 Flutter 开发环境的技术同事按下文运行；源码压缩包不能直接作为手机安装包使用。
- 本仓库当前没有提供 APK 下载链接或演示视频链接。安装包和视频如另行交付，请以交付附件为准。
- iPhone 真机体验需要开发签名安装或单独提供的 TestFlight 测试入口；本 README 不提供可直接安装的已签名 IPA 或 TestFlight 链接。

### 支持平台与前置条件

| 项目 | 要求 |
| --- | --- |
| Flutter / Dart | 使用前文指定的 Flutter 3.41.9，内含 Dart 3.11.5；不需要另外安装 Dart |
| Android | Windows、macOS 或 Linux 上安装 Flutter 与 Android SDK，准备模拟器或开启 USB 调试的手机；目标系统 Android 7.0 / API 24 及以上 |
| Android Java 环境 | 按前文准备 JDK 17；用 `flutter doctor -v` 确认 Flutter 实际使用的 Java 路径 |
| iOS | macOS、Xcode、Xcode 命令行工具和 CocoaPods；目标系统 iOS 15 及以上 |
| iOS 模拟器 | 在 Xcode 中安装至少一个 iOS Simulator Runtime；无需配置真机开发者签名即可采用模拟器路线 |
| 网络 | 首次安装依赖需要访问 pub.dev、Android 构建依赖仓库或 CocoaPods 依赖源；首次加载文章也需要联网 |
| Web / 桌面 | 本次交付以 Android / iOS 为运行入口；不要选择 Chrome、macOS、Windows 或 Linux 桌面设备作为本作业的验收运行目标 |

仅 `flutter` 命令存在还不够：请确认 `flutter doctor -v` 中所选目标平台的工具链没有阻塞错误。使用相同 Flutter 版本和依赖锁文件可减少环境差异，但不代表任意 Xcode、SDK 或设备组合均已通过构建验证。

### 第一步：获取源码与安装依赖

使用 Git 获取：

```bash
git clone https://github.com/frankwang136zh-web/flt_english_reader.git
cd flt_english_reader
flutter --version
flutter doctor -v
flutter pub get --enforce-lockfile
```

若收到源码 ZIP，请完整解压后，在包含 `pubspec.yaml` 的项目根目录执行上述最后三条命令。保留 `assets/`、`android/`、`ios/`、`pubspec.lock` 等目录与文件，不要只复制 `lib/`。

模型生成文件已经随源码提交，首次运行不需要先执行 build_runner。无需复制作者机器上的 `.dart_tool/`、`build/`、`ios/Pods/` 或 `android/local.properties`，这些内容由本机工具生成。

### 第二步 A：在 Android 上运行

1. 在 Android Studio 的 SDK Manager 中安装项目构建所需的 SDK 与工具；在 Device Manager 中创建并启动 Android 模拟器，或连接已开启开发者选项和 USB 调试的 Android 手机并允许电脑调试。
2. 若 `flutter doctor -v` 提示 Android licenses 未接受，执行 `flutter doctor --android-licenses` 并按交互提示处理。
3. 在项目根目录查看设备，再指定 Android 设备启动：

```bash
flutter devices
flutter run -d <ANDROID_DEVICE_ID>
```

`<ANDROID_DEVICE_ID>` 是占位符，须替换成 `flutter devices` 输出中 Android 设备的实际 ID，不要连同尖括号原样输入。例如输出确实存在 `emulator-5554` 时，执行 `flutter run -d emulator-5554`。

首次 Android 构建可能需要下载 Gradle、SDK / NDK 和插件依赖，耗时通常长于后续启动。等待终端给出构建结果，不要把首次下载耗时直接视为应用卡死。

### 第二步 B：在 iOS 模拟器上运行（macOS）

先打开一次 Xcode，完成首次启动的组件安装与许可确认，并安装 iOS 模拟器运行时。在项目根目录执行：

```bash
flutter pub get --enforce-lockfile
cd ios
pod install
cd ..
open -a Simulator
flutter devices
flutter run -d <IOS_SIMULATOR_DEVICE_ID>
```

把 `<IOS_SIMULATOR_DEVICE_ID>` 替换成列表中已启动的 iOS 模拟器 UUID。若列表没有模拟器，先在 Xcode 的 Devices and Simulators 中创建并启动设备，再重新执行 `flutter devices`。

请优先使用模拟器路线。若需要运行到 iPhone 真机，使用 Xcode 打开 `ios/Runner.xcworkspace`，在 Runner 的 Signing & Capabilities 中将作者的 Team 更换为自己的团队，确认 Bundle Identifier、设备信任和开发者模式，再选择对应真机执行 `flutter run -d <IOS_DEVICE_ID>`。

### 第三步：首次进入 App 与推荐体验顺序

1. **首页**：首次启动保持联网，等待文章列表加载完成。文章是 assets 中的分级 Mock 数据，不需要服务端账号或数据库准备。
2. **阅读**：打开文章，滚动正文；退出后在「我的 → 阅读记录」查看，并再次进入验证阅读恢复。
3. **取词**：长按选择正文单词后点击翻译。本地词典命中的单词可以本地返回；词典未命中的单词、短语翻译及 AI 测验需要网络和有效的阅读 API 访问凭证。
4. **收藏**：收藏文章，在收藏页查看；在单词翻译弹窗中收藏生词，再到「我的 → 生词本」查看。
5. **阅读漏斗**：打开文章并保持前台可见，累计阅读至少 10 秒；滚动到正文接近底部，累计有效阅读至少 30 秒后退出。进入「我的 → 埋点与阅读漏斗」，查看已接收事件及漏斗；必要时点击「立即上报 / 重试」。后台和弹窗遮挡不计入时长，完整口径见 [埋点说明](docs/analytics.md)。
6. **邮箱账号**：可先以游客体验阅读。从「我的」进入登录或注册，使用邮箱、昵称和至少 8 位密码创建线上账号。阅读记录和收藏仍保存在设备。

在线翻译与测验依赖阅读 API 的可用性、访问凭证及服务端额度。本地词典命中时直接在设备上返回结果。

### 网络与离线行为说明

- 首页虽然使用本地 Mock 文章，当前实现仍通过 `NetworkService` 做联网探测，目标为 `www.baidu.com:443`。首次安装没有列表缓存时，探测失败可能显示“网络连接断开”，需要恢复网络后点击重试或重新进入页面。
- 公司代理、防火墙或网络规则可能阻止该探测；能访问其他网站不等于该目标可达。此情况属于当前 Mock 加载逻辑的限制，不需要另行启动服务器。
- 已经成功缓存的列表可以在后续离线访问；文章封面等远程资源和 AI 调用仍可能需要网络。不要以“纯本地项目”理解为所有功能首次启动都可断网使用。
- 埋点面板中的“模拟离线”只控制本地模拟上报，不会断开手机网络；此模式与首页的联网检测相互独立。

### 常见启动问题

| 现象 | 处理方式 |
| --- | --- |
| 找不到 `flutter` 命令或 SDK 版本不匹配 | 先安装指定版本 Flutter，并将其 `bin` 加入 PATH，再确认 `flutter --version` |
| 提示找不到 `pubspec.yaml` | 切换到解压或 clone 后的项目根目录 |
| 找不到设备、自动选择错误目标 | 启动 Android / iOS 模拟器或连接手机，执行 `flutter devices` 后用 `-d` 指定移动设备 |
| Debug 模式下转场或滑动卡顿 | 普通 `flutter run` 默认使用 Debug 模式，转场和滑动可能比 Release 更容易掉帧。评估流畅度时，优先在真机上运行 `flutter run --profile`，或体验 Release 安装包。 |
| 依赖锁定检查失败 | 确认 Flutter 版本与交付版本一致，检查网络和锁文件完整性；先保留错误日志，不要直接删锁文件或执行全量依赖升级 |
| Android SDK / licenses / Java 错误 | 根据 `flutter doctor -v` 配置 SDK、许可证和实际使用的 JDK；SDK / NDK 缺失时安装构建日志要求的版本 |
| iOS 提示 CocoaPods 或 Pods 缺失 | 确认 `pod --version` 可用，先执行 `flutter pub get`，再在 `ios/` 下执行 `pod install`；Xcode 打开 `.xcworkspace` |
| iOS 真机提示 Team / provisioning profile 错误 | 改用模拟器，或在 Xcode 中配置自己的开发者签名 |
| 首页没有文章或显示断网 | 按上面的网络说明恢复可用网络，然后重试；首次安装没有离线缓存 |
| AI 翻译/测验失败 | 检查网络与阅读 API 访问凭证与服务状态，先用本地词典和其他功能继续验证 |
| 执行 `./scripts/check.sh` 被拒绝或 Windows 不支持 Bash | macOS/Linux 可用 `bash scripts/check.sh`；Windows PowerShell 可逐条执行下文的 Flutter 检查命令 |
| 更新源码后状态与预期不一致 | 停止旧的 `flutter run` 后完整重新启动；不要只依赖热重载来验证 `main()` 初始化变化 |

若仍无法启动，请提供目标平台、`flutter --version`、`flutter doctor -v` 与第一段实际报错文字，便于区分工具链问题和应用问题。不要仅提供最后一行 `BUILD FAILED`。

### 技术验收与交付边界

推送和交付前，在项目根目录执行：

```bash
flutter pub get --enforce-lockfileq
flutter analyze --fatal-infos
flutter test --coverage
git diff --check
```

在 macOS / Linux 上也可执行前文的 `./scripts/check.sh`。这些命令验证依赖、静态分析和测试，不等同于安装包构建成功；请再按实际目标设备运行一次，并在 GitHub Actions 确认本次提交的结果。无需为了首次运行而先执行这些测试命令。

目前已知的交付范围：
- 文章、阅读记录和收藏为本地实现，账号由服务端认证。阅读记录和收藏不跨设备同步。
- 搜索页和「习题本」入口仍为占位内容，不作为已完成功能验收；文章内的 AI 测验与习题本列表是不同功能。
- 埋点支持本地模拟接收、重试和漏斗，不是已连接线上分析平台。详细覆盖项和未实现项以 [埋点说明](docs/analytics.md) 为准。
- 当前 CI 只验证分析和测试，未覆盖 Android / iOS 原生构建、签名或商店发布。
- ~~当前已知项目有危险行为，明文暴露了APIKEY。确认账号余额不多，且目的是为了降低首次运行成本，所以明文暴露，理论上来讲放在服务器才更合理，现在时间紧任务重所以先在App内实现。~~
- AI 功能已改为通过服务器调用，DeepSeek API Key 仅保存在服务端。在线查词、短语翻译和阅读理解出题仅限已登录用户，三个接口共享额度：每个账号在任意连续 30 分钟内最多调用 10 次。
- 有问题请随时联系我
