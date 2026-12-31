# Liao Administrative System — Flutter client

Flutter 管理员端客户端，支持 Windows 与 Android。

- 6 种界面语言：en / zh / ja / ko / de / ru（JSON/ARB-i18n）
- 磨砂玻璃方片、无圆角、扁平瑞士排版
- Discord OAuth（PKCE，后端完成回调）
- 首页服务器开关、翻译语言对/方案、互通状态与开关、十月四个开关与两份可编辑名单、续费信息、关于/更新
- 启动后自动检查更新（每个进程一次）：可选更新可关闭弹窗，强制更新点“取消”退出软件
- 非管理员登录被拒绝时清除本地会话后在 3 秒内退出，下次启动不会自动登录
- 随机句子存于 `assets/data/quotes.json`（142 条，中文句子已本地化为 5 种语言；非中文全文不变）

## 构建

本机工程路径含中文时，Windows 的 MSBuild 可能无法读取 Flutter 中间产物。请先把 `app/` 复制到纯 ASCII 路径再构建，参见根目录 `scripts/build_all.ps1`。

```powershell
flutter pub get
flutter build windows --release
flutter build apk --release
```

Android 发布签名：把 `android/key.properties.example` 复制为 `android/key.properties`，并准备 `android/keystore/liao-admin-release.jks`。未提供时回退到 debug 签名（仅用于本地调试）。

API 基地址通过编译期参数覆盖：

```powershell
flutter build windows --release --dart-define=API_BASE_URL=https://www.selfice.pw/las-api
```
