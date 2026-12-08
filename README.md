# FreePi 手机版（FreePiPhone）

FreePi 的 iPhone 版源码，自用，不上架 App Store。

## 已经在里面的东西

- SwiftUI 四标签界面：聊天 / 会话 / 工程 / 设置
- 账号与密钥：令牌和 key 只进钥匙串
- 两条模型通道：免费额度、自带密钥，会话内随时切
- 本地模型：1B / 1.5B Q4，下载 + 断点续传 + SHA256 校验，2B 起藏在实验模式
- 内存与热控：1.8 GB 推荐线、2 GB 硬红线，热状态四档，20% 低电保护，切后台卸载
- 日志清理：设置页手动清 + 说人话命令清，共用一套逻辑，钉住的删不掉
- 设置页最下面一块是广告：开关在上，广告位在开关下面

## 怎么编译

本机不需要装 Xcode：推到 GitHub 后，Actions 会自动跑 `编译 iOS 应用包`，
产出一个未签名的 `FreePiPhone.ipa`，在 Actions 页面的 Artifacts 里下载。
拿到 ipa 后按 `iPhone装App指南.md` 用 SideStore 装到手机上。

本机想自己编译：

```bash
brew install xcodegen
xcodegen generate
open FreePiPhone.xcodeproj
```

## 目录

```
FreePiPhone/
├── App/        入口、根视图
├── Chat/       聊天与会话列表
├── Models/     通道、在线客户端、本地模型仓库
├── Storage/    SwiftData 实体、日志清理
├── Settings/   设置页、广告位
├── Workspace/  工程页、GitHub 推送
└── Support/    钥匙串、内存守卫、热控
```
