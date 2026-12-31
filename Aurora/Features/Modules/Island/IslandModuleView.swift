import SwiftUI

/// 组件编辑器的展示模式
enum IslandEditorMode: Identifiable {
    case create
    case edit(IslandComponent)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let component): return component.id.uuidString
        }
    }
}

/// 灵动岛组件模块根视图：三页签（工坊 / 预览 / 我的）+ 悬浮页签栏 + 模块专属侧边栏。
struct IslandModuleView: View {
    @ObservedObject var runtime: IslandRuntime
    @State private var editorMode: IslandEditorMode?

    private let theme = ModuleTheme.island

    var body: some View {
        ZStack(alignment: .bottom) {
            ModuleBackground(theme: theme)

            ZStack {
                ModuleTabHost(tab: .islandStudio) {
                    IslandStudioView(
                        runtime: runtime,
                        onCreate: { editorMode = .create },
                        onEdit: { editorMode = .edit($0) }
                    )
                }
                ModuleTabHost(tab: .islandPreview) {
                    IslandPreviewView(runtime: runtime)
                }
                ModuleTabHost(tab: .islandMe) {
                    IslandMeView(runtime: runtime)
                }
            }

            AuroraTabBar()
                .padding(.horizontal, 20)
                .padding(.bottom, 6)
        }
        .overlay {
            SidebarOverlay(moduleID: .island) {
                IslandSidebarContent(
                    runtime: runtime,
                    onCreate: { editorMode = .create }
                )
            }
        }
        .environment(\.auroraTheme, theme)
        // 注入全部已上传的自定义图标，供本模块全部界面（预览 / 工坊 / 编辑器）显示
        .environment(\.islandCustomIcons, runtime.customIcons)
        // 注入图标大小设置，模块内所有预览按当前设置尺寸渲染
        .environment(\.islandIconSize, CGFloat(runtime.iconSize))
        .tint(theme.accent)
        .sheet(item: $editorMode) { mode in
            switch mode {
            case .create:
                IslandEditorView(runtime: runtime, component: nil, onSave: { runtime.add($0) })
                    .environment(\.auroraTheme, theme)
                    .environment(\.islandCustomIcons, runtime.customIcons)
                    .environment(\.islandIconSize, CGFloat(runtime.iconSize))
            case .edit(let component):
                IslandEditorView(runtime: runtime, component: component, onSave: { runtime.update($0) })
                    .environment(\.auroraTheme, theme)
                    .environment(\.islandCustomIcons, runtime.customIcons)
                    .environment(\.islandIconSize, CGFloat(runtime.iconSize))
            }
        }
    }
}
