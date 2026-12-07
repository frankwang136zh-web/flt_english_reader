# flutter_english_reader

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

#json to model tools
- dart run build_runner build

### 本地 Mock 邮箱账号

`DBManager.registerUser` 在本机 SQLite `users` 表注册邮箱账号，邮箱去除首尾空白并转小写，唯一约束防止重复注册。用户名不能为空，密码至少 8 字符。每个账号使用独立的 16 字节随机盐，密码以 PBKDF2-HMAC-SHA256（100000 次迭代、256 位输出）哈希保存，不保存明文密码。

`DBManager.loginUser` 根据邮箱查询账号并重新派生密码哈希进行比对；成功返回不含密码凭据的 `UserModel`，并更新最近登录时间。`varified` / `isVerified` 表示邮箱验证状态，新注册默认为 false，目前不发送验证邮件，也不限制未验证账号登录。账号信息与凭据在一张表中，重启后仍可用于登录。

当前仅模拟本地账号注册与密码校验，不签发 Token，不自动保存客户端登录态，也未实现服务端认证；用户 ID 字段统一为 `userId`；邮箱验证状态保留 `varified` 字段，并提供 `isVerified` getter。
