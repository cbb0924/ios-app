# 项目规则（ios-app / 小笼包）

## 开发规则
1. 代码结构工整、层次分明：视图 / 运行时 / 服务 / 模型 / 设计系统各归其位；公共复用放 Core 或 Features/Common；每个文件只做一件事。新增 Swift 文件要确认 XcodeGen 的 `project.yml` sources 能自动包含（按目录通配）。
2. 中文注释：类型、关键方法、复杂逻辑写中文文档注释；UI 文案用简体中文。
3. 模块隔离：Focus / Pulse / Vault 的视图、主题、Runtime、数据存储互相独立，不直接引用彼此内部类型；跨模块交互只通过 AppEnvironment / ModuleRouter。所有后台资源（Timer、Task、Combine 订阅、通知监听、Live Activity）必须登记到 BaseModuleRuntime，切换模块时 shutdown() 一次性清空并销毁旧视图树。
4. 每次改完：git commit → git push origin main（SSH 已可用）→ 等 GitHub Actions 构建 → 下载生成的未签名 IPA 到本地 dist/ 并交付。
5. 更新记录（2026-12-31 用户要求）：每次更新改动都要写进更新记录 —— 在 `Aurora/Core/Models/AppChangelog.swift` 的 `AppChangelog.entries` 最前面追加一条（日期 + 标题 + 条目），四个模块「我的」页签的「更新记录」卡片会自动展示。

## 项目信息
- 仓库：git@github.com:cbb0924/ios-app.git（main）
- App 显示名：小笼包；工程/Scheme：Aurora；三模块 Focus/Pulse/Vault；iOS 17+、Swift 5、XcodeGen 由 project.yml 生成工程。
- CI：.github/workflows/ios-build.yml（push main 自动触发，macos-15-intel，产物 Aurora-unsigned.ipa 上传 Artifact + GitHub Release）。注意 macos-15 是 arm64 运行器，2026-12-31 连续两次排队 15 分钟拿不到机器失败，改用 macos-15-intel。
- 本机 Windows 无 Swift 工具链，本地只能做语法检查；真正编译验证依赖 GitHub Actions。
- 本机未安装 gh CLI；可用 GitHub 公开 REST API（curl）查询 Actions 运行状态并从 Release 下载 IPA（Release 资产无需鉴权）。
- `.workbuddy/` 目录需要纳入版本库（2026-12-31 用户要求，已从 .gitignore 移除）。
