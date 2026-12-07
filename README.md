# English Reader

Flutter 英语阅读学习 App，使用 Riverpod 管理状态，SQLite 保存账号、阅读记录和收藏，支持本地词典与 DeepSeek 翻译。

## 环境与运行

CI 固定使用 Flutter **3.41.9** / Dart **3.11.5**。Android 开发需要 Android SDK 与 JDK 17；iOS 开发需要 macOS、Xcode 和 CocoaPods。

```bash
flutter --version
flutter pub get --enforce-lockfile
flutter run
```

本地词典不需要 API Key。AI 翻译和测验需要配置：

```bash
cp config/deepseek.example.json config/deepseek.local.json
# 在本地文件中填写 DEEPSEEK_API_KEY
flutter run --dart-define-from-file=config/deepseek.local.json
```

本地密钥文件已被 Git 忽略。不要在代码、测试、日志或提交中填写真实密钥。客户端注入的密钥仍会进入安装包；正式发布应通过服务端代理调用 AI。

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
config/                      无密钥配置示例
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
flutter build appbundle --release --dart-define-from-file=config/deepseek.local.json
# build/app/outputs/bundle/release/app-release.aab
```

当前 Android release 配置仍使用 debug 签名，应用标识仍为示例值。正式上架前须更换唯一 applicationId，在 Gradle 配置正式签名，并将密钥库和凭据保存在仓库外；不能直接将当前配置构建的包作为正式发布包。完成真机回归后，在目标商店填写应用信息、隐私政策、截图及数据使用声明，上传对应格式的包并提交审核。

iOS 在 Xcode 打开 `ios/Runner.xcworkspace`，设置唯一 Bundle ID、开发者 Team 和签名，随后构建：

```bash
flutter build ipa --release --dart-define-from-file=config/deepseek.local.json
```

使用 Xcode Organizer 将 Archive 上传至 App Store Connect，先进行 TestFlight 验证，再完善截图、隐私声明、审核说明并提交审核。IPA 构建需要有效签名与开发者环境。本文提供发布操作流程，不表示已完成商店上架或 release 构建验证。

## 本地 Mock 邮箱账号

`DBManager.registerUser` 在本机 SQLite 注册邮箱账号，邮箱去除首尾空白并转小写；密码使用独立随机盐与 PBKDF2-HMAC-SHA256 哈希保存。`DBManager.loginUser` 校验凭据，返回不含密码的用户模型。

该功能用于本地演示，不提供服务端认证或邮件验证。具体业务行为以代码和测试为准。
