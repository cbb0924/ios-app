# 小笼包（Aurora）· 多模块 iOS App（SwiftUI）

一个用 Swift 编写的 iOS 多模块应用：在同一个 App 里内置「专注 Focus / 律动 Pulse / 账本 Vault」三个风格迥异的模块，切换模块就像切换到另一个全新的 App，并且会立即终止上一个模块的全部后台任务与进程。支持灵动岛 / 锁屏实时活动、桌面小组件、全局可拖动侧边栏，以及一整套自研的 UI 控件库。

> 应用显示名称为「小笼包」，图标为清新风格的小笼包；工程代号 / Scheme 仍为 Aurora。
>
> 三个模块默认**没有任何示例数据**：账单、账户、任务、训练课程都由用户自己新增与维护，数据实时保存在本机，并支持**导出 / 导入 JSON 备份**；列表项支持长按**编辑 / 置顶 / 删除**。

## 功能一览

### 1. 多模块（一键切换成"另一个 App"）
- 三个模块拥有完全独立的视觉语言：配色、圆角、阴影、字体风格、页签栏形态（悬浮胶囊 / 通栏停靠）、背景光斑。
- 在任意模块的「我的」页签中切换模块，确认后播放过渡动画并进入全新界面。
- **默认模块**：可在「我的 → 启动与默认页签」中设置每次打开 App 直接进入的模块（跟随上次 / 专注 / 律动 / 账本）。启动时在 `AppEnvironment` 初始化阶段同步确定模块与页签，首帧即目标页面，不会先显示默认模块再闪切。
- **默认页签**：每个模块都可以单独设置进入时默认停留的页签（例如进入账本直接看「账单」），切换模块进入时同样直接落在默认页签上。

### 2. 模块切换即彻底销毁旧模块（生命周期隔离）
- 每个模块都有独立的 `Runtime`（继承 `BaseModuleRuntime`），所有计时器、常驻异步任务、Combine 订阅、通知监听、实时活动都必须登记在案。
- 切换模块时立刻调用 `shutdown()`：逐一 `invalidate` 计时器、`cancel` 任务、清空订阅、移除监听、结束灵动岛活动，并返回释放报告。
- 过渡动画中会实时展示释放明细（计时器 / 任务 / 订阅 / 监听 / 灵动岛），切换完成后弹出提示。
- 视图树通过 `.id(env.activeModule)` 强制重建，旧模块的状态对象、手势与订阅一并释放。

### 3. 灵动岛与实时活动（ActivityKit）
- 专注模块：番茄钟倒计时同步到灵动岛与锁屏（剩余时间 + 进度条）。
- 律动模块：实时心率展示、训练进度（已用时 / 心率 / 进度）同步到灵动岛与锁屏。
- 小组件扩展里实现了完整的灵动岛展开态 / 紧凑态 / 最小态以及锁屏横幅。
- 模块被切换或销毁时，其发起的实时活动会立即结束，不残留、不耗电。

### 4. 桌面小组件（WidgetKit）
- 「专注 · 今日进度」「律动 · 心率与圆环」「账本 · 资产与预算」三个小组件，均支持小号 / 中号两种尺寸。
- 点击小组件通过 `aurora://module/<id>` 深链直接切换到对应模块。

### 5. 全局可拖动侧边栏
- 侧边栏手柄悬浮在屏幕边缘，可自由拖动（跟手），松手后吸附到较近的一侧（左 / 右），并记住停靠侧与纵向位置。
- 朝屏幕内侧滑动或轻点手柄即可展开面板；面板从手柄当前停靠的一侧滑出，支持拖动面板或点击遮罩收起。
- 手柄透明度支持 10% ~ 100% 自定义（滑杆可在「我的」页签与侧边栏设置中调节），拖动时会自动提亮方便看清。
- 面板顶部固定显示「模块名称 + X 关闭按钮」，底部固定显示「侧边栏设置 / 收起 / 返回上一级（真正的页面返回）」。
- 每个模块的侧边栏内容完全不同（专注控制与节奏设置、训练控制与心率偏好、预算管理与记账入口）。
- 侧边栏覆盖模块内所有页面（含导航压栈后的详情页）；在「我的」页签或侧边栏设置中可以随时开关、调整手柄大小 / 透明度 / 触感反馈 / 停靠边缘。

### 6. 自研 UI 控件库（`Aurora/DesignSystem`）
- `AuroraCard` / `AuroraSubCard` 卡片容器、`AuroraPrimaryButtonStyle` 等三种按钮样式、`AuroraToggle` 开关、`AuroraSlider` 滑动条、`RingProgressView` 环形进度、`ProgressBar`、`SparklineView` 折线图、`BarChartView` 柱状图、`StatTile` 数据卡片、`TagBadge` 标签、`SectionHeader` 区块标题、`PillSelector` 分段选择器、`AuroraTextField` 输入框、`ModulePage` 页面容器、`AuroraTabBar` 页签栏、`ToastOverlay` 轻提示。
- 所有控件通过 `@Environment(\.auroraTheme)` 读取主题，切换模块时自动换肤。

## 目录结构

```
.
├── project.yml                  # XcodeGen 工程描述（生成 Aurora.xcodeproj）
├── Shared/                      # 主 App 与小组件扩展共享代码
│   ├── AuroraActivityAttributes.swift   # 灵动岛实时活动数据模型
│   ├── ModuleID.swift           # 模块标识与基础元数据
│   ├── ModuleTab.swift          # 页签定义
│   └── Color+Hex.swift
├── Aurora/
│   ├── App/                     # 应用入口、全局环境、根视图、切换过渡层
│   ├── Core/
│   │   ├── Theme/               # 模块主题与背景
│   │   ├── Models/              # 路由模型 DetailPayload
│   │   ├── Navigation/          # ModuleRouter（每页签独立导航栈）
│   │   ├── Lifecycle/           # BaseModuleRuntime / ModuleFactory
│   │   ├── Services/            # 设置、触感、轻提示、实时活动、模块数据备份与本地持久化
│   │   └── Support/             # 通用小工具
│   ├── DesignSystem/            # 自研 UI 控件
│   └── Features/
│       ├── Sidebar/             # 手柄、面板、浮层、设置弹层
│       ├── Common/              # 我的页签共用区块与详情页
│       └── Modules/
│           ├── Focus/           # 专注模块（浅色靛紫 · 悬浮页签栏）
│           ├── Pulse/           # 律动模块（暗夜霓虹 · 悬浮页签栏）
│           └── Vault/           # 账本模块（暖米鎏金 · 通栏页签栏）
├── AuroraWidgets/               # 小组件扩展（3 个桌面小组件 + 灵动岛 UI）
├── Aurora/Resources/Assets.xcassets
├── scripts/make_icon.py         # 生成小笼包 App 图标
├── scripts/icon_source.png      # 小笼包图标原图
└── .github/workflows/ios-build.yml  # CI：生成工程 → 编译 → 打包未签名 IPA → 上传/发布
```

## 本地构建

环境要求：macOS + Xcode 16 及以上、[XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```bash
brew install xcodegen
xcodegen generate
open Aurora.xcodeproj
```

未签名 IPA 的命令行构建方式与 CI 一致（见 `.github/workflows/ios-build.yml`），核心命令：

```bash
xcodebuild -project Aurora.xcodeproj -scheme Aurora -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO build
```

## 开发规则（协作约定）

1. **代码结构工整、层次分明**：视图（`Features`）/ 运行时（`Lifecycle` + 各模块 `*Runtime`）/ 服务（`Core/Services`）/ 模型（`Core/Models`）/ 设计系统（`DesignSystem`）各归其位；公共复用逻辑放到 `Core` 或 `Features/Common`，每个文件只做一件事，新增文件按职责放入对应目录。
2. **中文注释**：每个类型、关键方法与复杂逻辑都写简洁的中文文档注释，说明"做什么、为什么"；UI 文案使用简体中文。
3. **模块之间互不影响**：专注 / 律动 / 账本三个模块的视图、主题、运行时、数据存储完全独立，不直接引用彼此的内部类型；跨模块跳转只通过 `AppEnvironment` / `ModuleRouter`；每个模块的后台资源（计时器、常驻 `Task`、Combine 订阅、通知监听、灵动岛实时活动）必须登记到 `BaseModuleRuntime`，切换模块时 `shutdown()` 会立即全部终止并销毁旧模块视图树，避免残留任务导致耗电与资源占用。
4. **改完即提交并构建**：每次改动完成后提交到 `main` 并推送到 GitHub，触发 GitHub Actions（`.github/workflows/ios-build.yml`）自动构建；构建完成后下载生成的未签名 IPA 作为交付产物。

## GitHub Actions 自动构建

推送到 `main` 分支（或手动触发 `workflow_dispatch`）后，`.github/workflows/ios-build.yml` 会：

1. 选择最新 Xcode，安装 / 检查 XcodeGen；
2. `xcodegen generate` 生成工程；
3. 以 `CODE_SIGNING_ALLOWED=NO` 编译 Release 版 `Aurora.app`（内含 `AuroraWidgets.appex`）；
4. 打包成 `Payload/Aurora.app` 并压缩为 `dist/Aurora-unsigned.ipa`；
5. 上传为 Actions Artifact `Aurora-unsigned-ipa`，并尝试创建同名 GitHub Release 方便直接下载。

产出的 IPA 为**未签名包**，需要使用 Sideloadly、AltStore、TrollStore 或自己的开发者证书重签后才能安装到真机。灵动岛与桌面小组件需要 iOS 17 及以上。
