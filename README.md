# 小笼包（Aurora）· 多模块 iOS App（SwiftUI）

一个用 Swift 编写的 iOS 多模块应用：在同一个 App 里内置「专注 Focus / 日历 Calendar / 账本 Vault / 灵动岛 Island」四个风格迥异的模块，切换模块就像切换到另一个全新的 App，并且会立即终止上一个模块的全部后台任务与进程。支持自定义灵动岛组件、实时活动、桌面小组件、全局可拖动侧边栏，以及一整套自研的 UI 控件库。

> 应用显示名称为「小笼包」，图标为清新风格的小笼包；工程代号 / Scheme 仍为 Aurora。
>
> 各模块默认**没有任何示例数据**：日程、账单、账户、任务都由用户自己新增与维护，数据实时保存在本机，并支持**导出 / 导入 JSON 备份**；列表项支持长按**编辑 / 删除**。

## 功能一览

### 1. 多模块（一键切换成"另一个 App"）
- 四个模块拥有完全独立的视觉语言：配色、圆角、阴影、字体风格、页签栏形态（悬浮胶囊 / 通栏停靠）、背景光斑。
- 在任意模块的「我的」页签中切换模块，确认后播放过渡动画并进入全新界面。
- **默认模块**：可在「我的 → 启动与默认页签」中设置每次打开 App 直接进入的模块（跟随上次 / 专注 / 日历 / 账本 / 灵动岛）。启动时在 `AppEnvironment` 初始化阶段同步确定模块与页签，首帧即目标页面，不会先显示默认模块再闪切。
- **默认页签**：每个模块都可以单独设置进入时默认停留的页签（例如进入账本直接看「账单」），切换模块进入时同样直接落在默认页签上。

### 2. 模块切换即彻底销毁旧模块（生命周期隔离）
- 每个模块都有独立的 `Runtime`（继承 `BaseModuleRuntime`），所有计时器、常驻异步任务、Combine 订阅、通知监听、实时活动都必须登记在案。
- 切换模块时立刻调用 `shutdown()`：逐一 `invalidate` 计时器、`cancel` 任务、清空订阅、移除监听、结束灵动岛活动，并返回释放报告。
- 过渡动画中会实时展示释放明细（计时器 / 任务 / 订阅 / 监听 / 灵动岛），切换完成后弹出提示。
- 视图树通过 `.id(env.activeModule)` 强制重建，旧模块的状态对象、手势与订阅一并释放。

### 3. 灵动岛与实时活动（ActivityKit）
- **专注任务与目标（可自定义）**：任务预计用时支持**时 / 分 / 秒**自由设置（新建与编辑都用滚轮分别选时、分、秒，最小 1 秒）；任务右侧播放按钮或任务详情页「为这个任务开始计时」可为**指定任务单独计时**，计时时长取该任务的时分秒，结束后自动把任务标记为已完成；首页「今日目标」右上角可自定义每日目标分钟数；专注 1–180 分钟、休息 1–60 分钟均可调。
- **专注倒计时紧凑态宽度**：灵动岛紧凑态使用「隐藏参考文本 + 计时文本覆盖」的方式固定宽度，避免 `Text(timerInterval:)` 吃满可用宽度把灵动岛拉成黑条。
- **灵动岛与组件**：专注模块：番茄钟倒计时同步到灵动岛与锁屏（剩余时间 + 进度条）。倒计时使用系统托管的 `Text(timerInterval:countsDown:)` / `ProgressView(timerInterval:countsDown:)`，**App 退到后台被挂起后仍会继续走字**，也不再需要每秒更新实时活动。
- 日历模块不发起实时活动，跨天与提醒由桌面小组件、本地通知和零点后台刷新负责（详见 1.1）。
- 小组件扩展里实现了完整的灵动岛展开态 / 紧凑态 / 最小态以及锁屏横幅。
- 模块被切换或销毁时，其发起的实时活动会立即结束，不残留、不耗电。

### 1.1 日历模块（Calendar · 月历 / 日程 / 提醒）
- **外观**：晨雾蓝白浅色主题（暖橙主色 + 雾蓝辅助色、白色圆角卡片、淡蓝柔光阴影），分类色按浅底调深，整体柔和护眼，不使用大面积深色 / 黑色背景。
- **日历页**：自研 6×7 月历网格，今天高亮、选中日描边，左右滑动或点箭头切换月份，「今天」一键回到今天；每格显示农历 / 节气 / 节日小字与日程分类色圆点（最多 3 个），选中任意一天即在下方展示当天日程，可新建、编辑、删除或进入「当日详情」。
- **节假日与补班**：内置 2025–2027 年国务院办公厅节假日安排（`Shared/ChinaHoliday.swift`），月历格子右上角显示「休 / 班」角标（放假用珊瑚红、补班用雾蓝，放假日期与调休上班日数字同步着色），当日详情、日程分组、侧边栏与桌面小组件同步展示「春节假期」「春节调休补班」等说明。
- **日程页**：顶部展示「下一项日程」与倒计时（15 分钟后 / 2 小时后 / 明天 · 全天 / 进行中等），支持按分类筛选（工作 / 生活 / 学习 / 健康 / 纪念 / 其他），按日期分组展示未来 30 天日程，点击日期标题进入当日详情页。
- **日程编辑**：标题、分类、全天开关、开始 / 结束日期时间、重复规则（不重复 / 每天 / 每周 / 每月 / 每年）、提醒时机（不提醒 / 准时 / 提前 5 / 15 / 30 分钟 / 提前 1 小时 / 提前 1 天）与备注；支持编辑与删除，长按列表项也可快速编辑 / 删除。
- **本地提醒**：由 `CalendarReminderScheduler` 把日程（含重复日程、跨天全天日程）展开成未来 60 天内的具体提醒，最多 50 条，交给 `NotificationService` 以 `UNCalendarNotificationTrigger` 非重复本地通知登记；App 挂起或未运行时也由系统准时弹出，不占用系统闹钟。打开日历、回到前台、修改日程或零点后台刷新时自动重排 / 续排；在「我的 → 提醒」可查看已预约条数与系统通知权限状态，并可一键关闭全部日程提醒。
- **跨天与组件刷新**：App 内每 20 秒检测一次是否跨天（零点后自动更新「今天」、月历高亮、日程列表与提醒），回到前台立即校正；`CalendarMidnightRefresh`（`BGAppRefreshTask`，标识 `com.cbb0924.aurora.calendar.refresh`，最早下一个本地零点）在后台重写共享快照、刷新日历桌面小组件并续排提醒；桌面小组件自身一次生成未来 7 天时间线，即便后台刷新被系统延后，跨天后日期 / 月历 / 农历也会自动切换。
- **数据与备份**：日程保存在本机，并实时写入 App Group 共享容器（`calendar-snapshot.json` 原子写入，主 App 与小组件的 `Config/*.entitlements` 已声明 `group.com.cbb0924.aurora`）供小组件即时读取；共享存储会在运行时读取签名实际授予的 App Groups（重签工具改名的新组也能识别：`SecTaskCopyValueForEntitlement` → `ALTAppGroups` → 工程默认组名），「我的」页签支持 JSON 导出 / 导入备份（导出文件包含全部日程与日历偏好），并显示「桌面组件数据共享」状态与实际使用的组名（签名未保留任何 App Group 权限时会提示重签方式）。

### 3.1 本地通知提醒（专注模块与日历模块）
- **计时结束通知**：专注 / 休息结束时弹一条普通本地通知，触发时间跟随用户设置的专注时长与休息时长（动态计算，不是写死的 25 分钟），App 不在前台也会提醒。
- **每日专注提醒**：在「我的 → 提醒」里开关并自由选择每天提醒的时间（默认 12:00），使用 `UNCalendarNotificationTrigger(repeats: true)` 由系统按天触发，不需要 App 在后台运行。
- **日历日程提醒**（见 1.1）：按每条日程的提醒时机触发，标识前缀 `aurora.calendar.event.`，与专注模块的提醒互不干扰；专注模块的结束提醒在暂停 / 重置 / 跳过 / 离开模块时会自动撤掉，日程提醒离开日历模块后仍由系统按时触发。
- 只使用普通本地通知（`UNUserNotificationCenter`）：不申请闹钟权限、不占用系统闹钟，也不影响其它 App 的通知。

### 4. 灵动岛组件模块（Island · 组件工坊）
- **自定义很多组件**：在「工坊」新建 / 编辑 / 复制 / 置顶 / 删除任意数量的组件，支持 6 种内容类型：双图标、日期、农历日历、倒计时、时钟、文字签名；8 种配色（蜜桃 / 薄荷 / 天空 / 柠檬 / 香芋 / 奶油 / 墨黑 / 抹茶）。
- **日期与农历日历**：8 种日期格式（年月日+星期、月日+周几、纯日期、时间、月日+时间、仅星期……）；农历月日、干支生肖、公历节日、农历传统节日（春节 / 元宵 / 端午 / 中秋 / 除夕……）与二十四节气，全部由 `Shared/ChineseCalendar.swift` 按系统中文农历计算（按天缓存结果）。
- **自定义图标（我的 → 图标栏位）**：在「我的」页签点击「图标栏位」进入独立的图标管理页：从相册选择图片即可**新增**一个自定义图标（独立槽位，不改动内置默认图标），支持更换图片、重命名与删除。内置 12 个默认图标始终可用且**不可删除**（标签「默认」）；被组件引用的图标带「使用中」标签，同样**不可删除**，需先在工坊更换组件图标。编辑器里的图标选择器会列出全部默认图标与自定义图标。实时活动状态受系统 4KB 限制，图标缩略图会自动按预算逐级压缩（缩小尺寸 / JPEG），确保自定义图标能在灵动岛与锁屏显示；只有实在放不下时才回退内置符号。也可以把同名图片放进 `Shared/IslandAssets.xcassets`（`island_cat` / `island_bunny` / `island_star` …）。桌面卡片受系统扩展沙盒限制，仍使用内置符号或资源目录图片。
- **胶囊宽度受控**：紧凑态右侧文本使用短格式（日期显示为「12/31」、时钟只到分钟、文字最多 4 个字）并锁定 44pt 固定宽度，避免长文本把灵动岛胶囊撑成很长的黑条；只有日期格式设为「时:分:秒」时，紧凑态才使用 58pt 宽度放「16:25:33」。
- **图标大小可调**：「我的 → 灵动岛图标大小」用滑条调节图标在胶囊与展开态里的显示尺寸（14–26 pt，默认 18 pt），带实时预览，立即同步到灵动岛并随备份保存。
- **胶囊布局可选**：组件编辑器「基础信息 → 胶囊布局」可选「图标在左 · 文字在右」（默认）或「文字在左 · 图标在右」，灵动岛胶囊与展开态同步镜像排列。
- **挂后台也持续刷新（严格按所选格式显示）**：实时活动（灵动岛 / 锁屏）里 `Text(Date(), style: .time)` 在 App 被挂起后会停住；iOS 18 及以上改用系统托管的实时时钟文本（`TimeDataSource` + `Date.FormatStyle`），由系统在分钟 / 秒边界自动推进，**「时:分」就只显示到分钟、不会多出秒，只有「时:分:秒」才显示秒**，挂后台 / 锁屏后照常走动；紧凑态、展开态、锁屏卡片与桌面卡片统一遵循所选格式。iOS 17 系统只有始终带秒的 `Text(timerInterval:)`，实时活动里的「时:分」会退化为格式正确的静态时间（回到 App 或零点刷新时校正）。倒计时始终按设置显示「N 天 / 已到达」，不在实时活动里变成逐秒倒数。日期、农历、节气节日与倒计时天数在零点通过 `IslandMidnightRefresh`（`BGAppRefreshTask`，系统择机唤醒）刷新实时活动，桌面卡片一次生成未来 7 天时间线按天自动切换，App 回到前台时运行时也会立即校正。
- **展开态排版**：展开卡片内容统一内收（左右各 8pt、底部 6pt），反向布局副标题按类型使用最短文案并允许缩字，避免贴边裁切与省略号截断。
- **App 内预览**：预览页可切换「灵动岛 / 锁屏 / 桌面」三种场景，实时显示紧凑胶囊、展开态、锁屏卡片与桌面卡片效果。
- **一键生效**：点击「在灵动岛上生效」后，组件通过 ActivityKit 显示在真实灵动岛与锁屏；切换模块立即结束活动并取消跨天刷新任务。
- **桌面卡片**：桌面添加「灵动岛卡片」小组件，长按可选择内容类型、主 / 副图标、标题文案、日期格式、配色与倒计时目标日期（使用 AppIntents 配置，无需 App Group）。
- **数据备份**：「我的」页签支持导出 / 导入该模块全部组件配置的 JSON 备份；旧版本保存的「网速 / 内存」组件与「留白动效」设置在升级后自动兼容 / 忽略。

### 4.1 更新记录
- 任意模块的「我的」页签都有一张「更新记录」入口卡片，**点击后进入独立的更新记录页面**（不再把全部记录直接平铺在「我的」页签），页面按时间倒序展示每次更新内容，可点击展开 / 收起。
- 数据源为 `Aurora/Core/Models/AppChangelog.swift`；**项目规则要求每次改动都必须追加一条记录**。

### 5. 桌面小组件（WidgetKit）
- 「专注 · 今日进度」「账本 · 资产与预算」两个小组件，均支持小号 / 中号 / **大号**三种尺寸。
- 「日历 · 日程与节假日」小组件（唯一日历组件，小 / 中 / 大号）：小号左上角为暖橙渐变图标 + 「日历」，显示日期、干支生肖、农历 / 节日、节假日 / 补班角标与最多 2 条今日日程（今天无日程时显示「接下来」最近一项）；中号左侧日期区 + 细分隔线 + 右侧今日日程（无日程时列出「接下来」最近 2 项）；大号提供完整 6×7 月历网格（周一开始 / 周日开始跟随设置、今天渐变圆底、每格农历 / 节气 / 节日小字、休 / 班角标与日程分类圆点）加今日日程。
- 「专注 / 账本 · 每日卡片」两个小组件：显示公历日期、农历、节气节日与每日小提示。
- 日历小组件的时间线一次生成未来 7 天条目，跨天由系统自动切换；App 内修改日程或日历偏好会立即写入 App Group 共享快照并刷新组件，退到后台（回到桌面）时再补刷一次，确保卡片及时显示最新日程。
- 新增「灵动岛卡片」可配置小组件（小号 / 中号），支持日期、农历日历、倒计时、时钟、双图标、文字签名。
- 点击小组件通过 `aurora://module/<id>` 深链直接切换到对应模块。

### 6. 全局可拖动侧边栏
- 侧边栏手柄悬浮在屏幕边缘，可自由拖动（跟手），松手后吸附到较近的一侧（左 / 右），并记住停靠侧与纵向位置。
- 朝屏幕内侧滑动或轻点手柄即可展开面板；面板从手柄当前停靠的一侧滑出，支持拖动面板或点击遮罩收起。
- 手柄透明度支持 10% ~ 100% 自定义（滑杆可在「我的」页签与侧边栏设置中调节），拖动时会自动提亮方便看清。
- 面板顶部固定显示「模块名称 + X 关闭按钮」，底部固定显示「侧边栏设置 / 收起 / 返回上一级（真正的页面返回）」。
- 每个模块的侧边栏内容完全不同（专注控制与节奏设置、今天日期与农历 + 新建日程 / 回到今天 + 日历设置、预算管理与记账入口、灵动岛组件控制）。
- 侧边栏覆盖模块内所有页面（含导航压栈后的详情页）；在「我的」页签或侧边栏设置中可以随时开关、调整手柄大小 / 透明度 / 触感反馈 / 停靠边缘。

### 7. 自研 UI 控件库（`Aurora/DesignSystem`）
- `AuroraCard` / `AuroraSubCard` 卡片容器、`AuroraPrimaryButtonStyle` 等三种按钮样式、`AuroraToggle` 开关、`AuroraSlider` 滑动条、`RingProgressView` 环形进度、`ProgressBar`、`SparklineView` 折线图、`BarChartView` 柱状图、`StatTile` 数据卡片、`TagBadge` 标签、`SectionHeader` 区块标题、`PillSelector` 分段选择器、`AuroraTextField` 输入框、`ModulePage` 页面容器、`AuroraTabBar` 页签栏、`ToastOverlay` 轻提示。
- 所有控件通过 `@Environment(\.auroraTheme)` 读取主题，切换模块时自动换肤。

## 目录结构

```
.
├── project.yml                  # XcodeGen 工程描述（生成 Aurora.xcodeproj）
├── Aurora.xcodeproj/            # XcodeGen 生成的 Xcode 工程（已入库，可直接用 Xcode 打开）
├── Config/                      # 签名权限：主 App 与小组件扩展的 App Group（group.com.cbb0924.aurora）entitlements
├── UniAppIos.iml / .idea/       # 共享 IDEA 项目模块配置（源码目录 Aurora / Shared / AuroraWidgets）
├── Shared/                      # 主 App 与小组件扩展共享代码
│   ├── AuroraActivityAttributes.swift   # 专注实时活动数据模型
│   ├── IslandActivityAttributes.swift   # 自定义灵动岛组件实时活动数据模型
│   ├── IslandModels.swift       # 组件模型：内容类型 / 日期格式 / 配色 / 图标目录 / 渲染文案
│   ├── IslandCustomIcons.swift  # 自定义图标环境值与解码缓存
│   ├── IslandViews.swift        # 组件卡片与灵动岛零件（App 预览 / 锁屏 / 桌面共用）
│   ├── CalendarModels.swift     # 日历共享模型：日程 / 分类 / 重复 / 提醒 / 月历网格 / 备份 / 小组件快照
│   ├── ChineseCalendar.swift    # 农历、干支生肖、节日、二十四节气计算
│   ├── ChinaHoliday.swift       # 法定节假日放假 / 调休补班数据（2025–2027）
│   ├── IslandAssets.xcassets    # 自定义图标资源位（放入 island_xxx 同名图片即可）
│   ├── ModuleID.swift           # 模块标识与基础元数据
│   ├── ModuleTab.swift          # 页签定义
│   └── Color+Hex.swift
├── Aurora/
│   ├── App/                     # 应用入口、全局环境、根视图、切换过渡层
│   ├── Core/
│   │   ├── Theme/               # 模块主题与背景
│   │   ├── Models/              # 路由模型 DetailPayload、App 更新记录 AppChangelog
│   │   ├── Navigation/          # ModuleRouter（每页签独立导航栈）
│   │   ├── Lifecycle/           # BaseModuleRuntime / ModuleFactory
│   │   ├── Services/            # 设置、触感、轻提示、实时活动、自定义图标存储、灵动岛与日历零点跨天刷新、日历提醒调度、模块数据备份与本地持久化
│   │   └── Support/             # 通用小工具
│   ├── DesignSystem/            # 自研 UI 控件
│   └── Features/
│       ├── Sidebar/             # 手柄、面板、浮层、设置弹层
│       ├── Common/              # 我的页签共用区块与详情页
│       └── Modules/
│           ├── Focus/           # 专注模块（浅色靛紫 · 悬浮页签栏）
│           ├── Calendar/        # 日历模块（晨雾浅色 + 暖橙 · 悬浮页签栏）
│           ├── Vault/           # 账本模块（暖米鎏金 · 通栏页签栏）
│           └── Island/          # 灵动岛组件模块（奶油粉绿 · 工坊 / 预览 / 我的）
├── AuroraWidgets/               # 小组件扩展（模块小组件 / 每日卡片 / 可配置灵动岛卡片 / 两种实时活动 UI）
├── Aurora/Resources/Assets.xcassets
├── scripts/make_icon.py         # 生成小笼包 App 图标
├── scripts/icon_source.png      # 小笼包图标原图
└── .github/workflows/ios-build.yml  # CI：生成工程 → 编译 → 打包未签名 IPA → 上传/发布
```

## 本地构建与 IDE 打开

环境要求：macOS + Xcode 16 及以上。仓库已提交 `Aurora.xcodeproj` 与两份 `Info.plist`，可以直接打开；修改了文件结构或 `project.yml` 后再用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 重新生成：

```bash
open Aurora.xcodeproj
# 需要同步新增 / 删除的文件时：
brew install xcodegen
xcodegen generate
```

### 用 IntelliJ IDEA 打开（Windows）
- 仓库已包含共享的 IDEA 项目配置：`UniAppIos.iml` + `.idea/modules.xml`（把 `Aurora`、`Shared`、`AuroraWidgets` 标记为源码目录），仅忽略 `workspace.xml` 等个人文件。**用 IDEA 重新打开项目目录（或 File → Reload All from Disk）即可识别为项目模块**。
- 原因说明：这是 XcodeGen / Xcode 工程，原先仓库里只有 `project.yml`，既没有 `Aurora.xcodeproj`，也没有 IDEA 的模块描述；再加上 IntelliJ IDEA 2023.3 本身不带 Swift / iOS 工具链且运行在 Windows，无法编译或运行 iOS App（Swift 文件只能作为文本浏览 / 编辑）。
- 实际构建请使用 macOS + Xcode 或在 GitHub Actions 上自动构建；IDEA 仅用于查看与编辑代码。git 远端已配置为 HTTPS 地址（`https://github.com/cbb0924/ios-app.git`），本机凭据可直接 fetch / pull。

未签名 IPA 的命令行构建方式与 CI 一致（见 `.github/workflows/ios-build.yml`），核心命令：

```bash
xcodebuild -project Aurora.xcodeproj -scheme Aurora -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build
```

## 开发规则（协作约定）

1. **代码结构工整、层次分明**：视图（`Features`）/ 运行时（`Lifecycle` + 各模块 `*Runtime`）/ 服务（`Core/Services`）/ 模型（`Core/Models`）/ 设计系统（`DesignSystem`）各归其位；公共复用逻辑放到 `Core` 或 `Features/Common`，每个文件只做一件事，新增文件按职责放入对应目录。
2. **中文注释**：每个类型、关键方法与复杂逻辑都写简洁的中文文档注释，说明"做什么、为什么"；UI 文案使用简体中文。
3. **模块之间互不影响**：专注 / 日历 / 账本 / 灵动岛四个模块的视图、主题、运行时、数据存储完全独立，不直接引用彼此的内部类型；跨模块跳转只通过 `AppEnvironment` / `ModuleRouter`；每个模块的后台资源（计时器、常驻 `Task`、Combine 订阅、通知监听、灵动岛实时活动）必须登记到 `BaseModuleRuntime`，切换模块时 `shutdown()` 会立即全部终止并销毁旧模块视图树，避免残留任务导致耗电与资源占用。
4. **改完即提交并构建**：每次代码改动完成后提交到 `main` 并推送到 GitHub，触发 GitHub Actions（`.github/workflows/ios-build.yml`）自动构建；构建完成后下载生成的未签名 IPA 作为交付产物。**只改文档 / 规则 / IDE 与 CI 配置（`*.md`、`docs/`、`.workbuddy/`、`.github/`、`.idea/`、`*.iml`、`LICENSE`、`.gitignore`）时不触发构建、不打包 IPA**（工作流已配置 `paths-ignore`，省下 Actions 时间）；需要强制构建时手动触发 `workflow_dispatch`。
5. **每次更新写进更新记录**：任何用户可见的更新 / 修复 / 优化完成后，都必须在 `Aurora/Core/Models/AppChangelog.swift` 的 `AppChangelog.entries` 最前面追加一条记录（日期 + 标题 + 具体条目），用户可在任意模块的「我的 → 更新记录」中看到。

## GitHub Actions 自动构建

推送到 `main` 分支（或手动触发 `workflow_dispatch`）后，`.github/workflows/ios-build.yml` 会（**只改文档的提交不触发**，见 `paths-ignore`）：

1. 选择最新 Xcode，安装 / 检查 XcodeGen；
2. `xcodegen generate` 生成工程；
3. 以 `CODE_SIGNING_ALLOWED=NO` 编译 Release 版 `Aurora.app`（内含 `AuroraWidgets.appex`）；
4. 打包成 `Payload/Aurora.app` 并压缩为 `dist/Aurora-unsigned.ipa`；
5. 上传为 Actions Artifact `Aurora-unsigned-ipa`，并尝试创建同名 GitHub Release 方便直接下载。

产出的 IPA 为**未签名包**，需要使用 Sideloadly、AltStore、TrollStore 或自己的开发者证书重签后才能安装到真机。灵动岛与桌面小组件需要 iOS 17 及以上。
