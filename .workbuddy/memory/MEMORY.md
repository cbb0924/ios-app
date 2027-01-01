# 项目规则（ios-app / 小笼包）

## 开发规则
1. 代码结构工整、层次分明：视图 / 运行时 / 服务 / 模型 / 设计系统各归其位；公共复用放 Core 或 Features/Common；每个文件只做一件事。新增 Swift 文件要确认 XcodeGen 的 `project.yml` sources 能自动包含（按目录通配）。
2. 中文注释：类型、关键方法、复杂逻辑写中文文档注释；UI 文案用简体中文。
3. 模块隔离：Focus / Calendar / Vault / Island 的视图、主题、Runtime、数据存储互相独立，不直接引用彼此内部类型；跨模块交互只通过 AppEnvironment / ModuleRouter。所有后台资源（Timer、Task、Combine 订阅、通知监听、Live Activity）必须登记到 BaseModuleRuntime，切换模块时 shutdown() 一次性清空并销毁旧视图树。
4. 每次改完：git commit → 推送到 origin main → 等 GitHub Actions 构建 → 下载生成的未签名 IPA 到本地 dist/ 并交付（只下载 IPA；工程文件由 CI 自动回写，见规则 6，不要手动再提交同步工程文件）。本机（Windows）SSH 到 github.com 不通，origin 已改为 HTTPS（`https://github.com/cbb0924/ios-app.git`）；直连 git push 偶发 502 时改用 GitHub Git Data API 推送脚本。
5. 更新记录（2026-12-31 用户要求）：每次更新改动都要写进更新记录 —— 在 `Aurora/Core/Models/AppChangelog.swift` 的 `AppChangelog.entries` 最前面追加一条（日期 + 标题 + 条目），四个模块「我的」页签的「更新记录」卡片会自动展示。
6. IDEA 识别：仓库需保留共享的 `UniAppIos.iml` + `.idea/modules.xml` / `vcs.xml` / `misc.xml`（`.gitignore` 只忽略 workspace.xml 等个人文件）；`Aurora.xcodeproj` 与 `Aurora/Info.plist`、`AuroraWidgets/Info.plist` 已入库。**工程文件由 CI 自动回写**（2027-01-01 优化）：工作流在 `xcodegen generate` 后自动把 pbxproj / 两份 Info.plist 提交回 main（提交信息 `chore: 自动同步 XcodeGen 工程文件 [skip ci]`，用 GITHUB_TOKEN 推送不触发新构建），本地不再需要下载 `Aurora-xcodeproj` artifact 手动同步，也不要再手动提交「chore: 同步 XcodeGen 工程」造成二次构建；新增 / 删除源文件只需改 `project.yml` 或目录文件，推送后 CI 会自己生成并回写。IntelliJ IDEA 2023.3 + Windows 没有 Swift / iOS 工具链，只能浏览编辑，不能本地编译，构建仍走 CI。
7. 仅改文档不打 IPA（2026-12-31 用户要求）：只改文档 / 规则 / IDE 与 CI 配置（`*.md` / `docs/` / `.workbuddy/` / `.github/` / `.idea/` / `*.iml` / `LICENSE` / `.gitignore`）不触发 GitHub Actions 打包，也不用下载 IPA；工作流已用 `paths-ignore` 跳过。改到 Swift 代码 / 资源 / `project.yml` 才照常构建并下载 IPA。`workflow_dispatch` 可手动强制构建。修这条规则时注意：改工作流文件本身的提交同样被 `.github/**` 忽略，不会再误触发一次构建。

## 项目信息
- 仓库：git@github.com:cbb0924/ios-app.git（main）
- App 显示名：小笼包；工程/Scheme：Aurora；四模块 Focus/Calendar/Vault/Island；iOS 17+、Swift 5、XcodeGen 由 project.yml 生成工程。
- 模块更替（2027-01-01 用户要求）：Pulse 律动模块已下线，原位置替换为 Calendar 日历模块。旧值 "pulse" 由 `ModuleID.resolve(_:)` 迁移到 `.calendar`（SettingsStore / 深链 / 旧默认页签自动忽略）；新增 `Shared/CalendarModels.swift`（日程 / 分类 / 重复 / 提醒 / 月历网格 / 备份 / 小组件快照）。
- CI：.github/workflows/ios-build.yml（push main 自动触发，macos-15-intel，产物 Aurora-unsigned.ipa 上传 Artifact + GitHub Release）。注意 macos-15 是 arm64 运行器，2026-12-31 连续两次排队 15 分钟拿不到机器失败，改用 macos-15-intel。
- 本机 Windows 无 Swift 工具链，本地只能做语法检查；真正编译验证依赖 GitHub Actions。
- 本机未安装 gh CLI；可用 GitHub 公开 REST API（curl）查询 Actions 运行状态并从 Release 下载 IPA（Release 资产无需鉴权）。
- `.workbuddy/` 目录需要纳入版本库（2026-12-31 用户要求，已从 .gitignore 移除）。
- 灵动岛组件类型：双图标 / 日期 / 农历日历 / 倒计时 / 时钟 / 文字签名（网速、内存与「留白动效」已按用户要求下线，旧数据在 `IslandContentKind.init(from:)` 自动迁移为农历日历）。
- 后台刷新约定（2026-12-31 用户要求「不要显示秒，按设置显示」）：实时活动（灵动岛 / 锁屏）里 `Text(Date(), style: .time)` 挂起后会停住；iOS 18+ 用系统托管的 `Text(.currentDate, format: Date.FormatStyle)`（`TimeDataSource`，`IslandLiveTimeText`，zh_CN + 公历 + 当前时区）按分钟 / 秒边界自动推进，输出严格跟随组件日期格式（「时:分」不带秒，「时:分:秒」才到秒）。iOS 17 实时活动只有带秒的 `Text(timerInterval:)` 可选，`showsSeconds == false` 时退化为静态时间文本，指纹在 iOS 17 带主文案（分钟级）便于前台刷新。倒计时不再用 `timerInterval`，始终按设置显示「N 天 / 已到达」。实时活动视图仍注入 `islandTickingClock = true`；桌面小组件走 `live: true` 且该环境值为 false（`.time` / 秒格式用计时文本）。日期 / 农历 / 节气 / 倒计时天数由 `IslandMidnightRefresh`（BGAppRefreshTask，标识 `com.cbb0924.aurora.island.refresh`，最早下一个本地零点）跨天刷新实时活动，桌面卡片一次生成未来 7 天时间线。App 内预览保持 `live: false` 用静态文案 + `TimelineView`。
- 日历跨天 / 提醒约定（2027-01-01）：`CalendarRuntime` 20 秒计时器 + `didBecomeActive` 检测跨天，变更时写共享快照（`CalendarSharedStore`，App Group `group.com.cbb0924.aurora` 优先、回退 `UserDefaults.standard`）并 `WidgetCenter.reloadTimelines`（kind `AuroraCalendarWidget` / `AuroraCalendarDailyWidget`）；`CalendarMidnightRefresh`（BGAppRefreshTask，标识 `com.cbb0924.aurora.calendar.refresh`，已在 Info.plist / project.yml 登记）零点刷新快照、重排提醒；小组件一次生成未来 7 天时间线自跨天。提醒由 `CalendarReminderScheduler` 生成（未来 60 天、最多 50 条、非重复 `UNCalendarNotificationTrigger`，标识前缀 `aurora.calendar.event.`，含事件 ID + 发生日 + 提前秒）经 `NotificationService.replaceCalendarReminders` 全量替换；打开模块 / 回前台 / 零点 / 改日程时自动续排。
