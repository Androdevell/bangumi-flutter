# iOS 构建与真机安装

iOS 版复用 Android 和 Windows 的 Flutter 页面、主题和 Bangumi 接口。默认 Bundle ID 为 `com.bgm.irena`。工程的最低部署版本设为 iOS 15，持续集成使用 Xcode 26 和 iOS 26 SDK。

## iPhone 本地安装

1. 在装有 Xcode 26 的 Mac 上检出项目，安装 Flutter 3.29.3 和 CocoaPods。在项目根目录执行 `flutter pub get --enforce-lockfile`。
2. 将本机使用的 `oauth-config.json` 私下复制到项目根目录。该文件需要包含 `BGM_OAUTH_APP_ID` 和 `BGM_OAUTH_APP_SECRET`，已被 Git 忽略。
3. 用 Xcode 打开 `ios/Runner.xcworkspace`，选择 **Runner → Signing & Capabilities**，启用自动签名并选自己的 Team。如果 Apple 提示 Bundle ID 已被注册，改为自己的唯一标识。
4. 连接 iPhone，按系统提示开启开发者模式。执行 `flutter run --release --dart-define-from-file=oauth-config.json -d <设备 ID>`。也可先运行 `flutter devices` 查看设备 ID。

公开预览可通过 `flutter build ipa --release` 归档。需要登录的构建可以使用 `--dart-define-from-file=oauth-config.json`，产物仅通过私密渠道交付。

## 构建产物

[iOS 1.5.0 预览](https://github.com/Androdevell/bangumi-flutter/releases/tag/v1.5.0)提供访客版 IPA 与 SHA-256 校验文件。

GitHub 的 **iOS 26 build** 工作流产出 ARM64 未签名 IPA 和 SHA-256 校验文件，并在 iOS 26 模拟器上验证启动。默认构建是访客模式的公开预览。需要登录功能时，手动运行工作流并勾选 `with_oauth`。将两项 OAuth 字段和本地随机生成的 64 位十六进制 `artifact_password` 写入 JSON，保存到 Actions 密钥 `IOS_OAUTH_BUILD`。此模式上传加密归档，解密后的 IPA 经私密渠道交付。用 `openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in <分发文件> -out <tar 文件>` 解密。使用 OpenSSL 3.2 或更新版本时加上 `-saltlen 8`。解压后核对 IPA 的 SHA-256。真机使用前需完成 Apple 签名。

## iOS 入口

- 登录会话和本机设置由 Keychain 保存。
- 长按图片可用系统文件选择器导出原图到「文件」。
- 「我的 → 应用图标」切换主屏幕图标。
- 五个底部导航入口共用悬浮栏。iOS/iPadOS 26 使用 UIKit 的 Liquid Glass 材质，较早版本使用系统毛玻璃，并适配减少透明度设置。
- 封面优先使用 Bangumi 的常规尺寸。超出预览像素预算的单帧 JPEG 和 PNG 在 iOS 后台生成最长边 2048 像素的预览。导出仍保存原始文件。
- Bangumi 的 API、网页登录和站内图片使用应用内的直连兼容。连接仍验证原网站的 HTTPS 证书，其他网站沿用普通网络连接。
- 应用内「打开 Bangumi 链接」支持直接粘贴。iOS 快捷指令也可打开 `bangumi-flutter://open?url=https%3A%2F%2Fbgm.tv%2Fsubject%2F1`。Safari 普通 HTTPS 链接的自动关联需要 Bangumi 域名提供 Apple 的关联文件。

[Flutter iOS 发布指南](https://docs.flutter.dev/deployment/ios) · [Apple SDK 提交要求](https://developer.apple.com/news/upcoming-requirements/?id=04282026a)
