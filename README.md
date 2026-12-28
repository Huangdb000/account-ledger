# 账号台账

记录每个邮箱 / 手机号绑定、注册了哪些应用的 iOS 台账 App（SwiftUI，iOS 17+）。

## 功能

- 首页按「邮箱 / 手机号」分类，每个邮箱或手机号一张卡片，点进去是绑定的应用列表
- 每个应用记录：应用名、注册时间、用途备注、是否实名、找回方式、备注
- 搜索应用名，立刻看到它绑在哪个邮箱 / 手机号上
- 数据只保存在手机本地（JSON 文件），不上传任何服务器；不保存密码
- 可选 Face ID / 密码锁
- 导出 / 导入 JSON 备份（换手机迁移）

## 构建

GitHub Actions 在 macos runner 上用 XcodeGen 生成工程并编译未签名 IPA，
产物在 Actions artifact 和 Releases 中。下载后自行签名安装
（免费签名约 7 天过期，需重签）。

本地构建（Mac）：

```bash
brew install xcodegen
base64 -D -i icon-1024.png.b64 -o AccountLedger/Assets.xcassets/AppIcon.appiconset/icon-1024.png
xcodegen generate
open AccountLedger.xcodeproj
```

<!-- 触发构建 2：macOS runner 容量排队重试 -->
