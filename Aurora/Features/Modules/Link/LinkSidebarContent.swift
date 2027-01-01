import SwiftUI
import UIKit

/// 外链模块专属的侧边栏内容
struct LinkSidebarContent: View {
    @EnvironmentObject private var router: ModuleRouter
    @EnvironmentObject private var sidebar: SidebarController
    @ObservedObject var runtime: LinkRuntime

    var body: some View {
        SidebarSection("概览") {
            SidebarInfoRow(symbol: "link", title: "站点总数", value: "\(runtime.links.count) 个")
            SidebarInfoRow(symbol: "pin.fill", title: "置顶站点", value: "\(runtime.pinnedCount) 个")
            if let latest = runtime.recentlyOpened(limit: 1).first {
                SidebarInfoRow(symbol: "clock.arrow.circlepath", title: "最近打开", value: latest.title)
            } else {
                SidebarInfoRow(symbol: "clock.arrow.circlepath", title: "最近打开", value: "暂无")
            }
        }

        SidebarSection("快捷操作") {
            SidebarActionRow(
                symbol: "plus.circle.fill",
                title: "添加外链",
                subtitle: "快速配置一个新的网站",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .linkConfig
                    }
                    NotificationCenter.default.post(name: .linkQuickAdd, object: nil)
                }
            )
            SidebarActionRow(
                symbol: "house.fill",
                title: "回到首页",
                subtitle: "查看已配置的站点卡片",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .linkHome
                    }
                }
            )
            SidebarActionRow(
                symbol: "slider.horizontal.3",
                title: "打开配置页",
                subtitle: "编辑、排序或删除已配置的站点",
                action: {
                    sidebar.close()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                        router.selectedTab = .linkConfig
                    }
                }
            )
        }

        let recent = runtime.recentlyOpened(limit: 3)
        if !recent.isEmpty {
            SidebarSection("最近打开") {
                ForEach(recent) { link in
                    SidebarActionRow(
                        symbol: link.symbol,
                        title: link.title,
                        subtitle: runtime.openedText(link.lastOpenedAt),
                        action: {
                            sidebar.close()
                            open(link)
                        }
                    )
                }
            }
        }

        SidebarSection("浏览设置") {
            SidebarToggleRow(
                symbol: "safari.fill",
                title: "用系统 Safari 打开",
                subtitle: "关闭后在 App 内用内置浏览器打开",
                isOn: $runtime.openInSystemBrowser
            )
            SidebarToggleRow(
                symbol: "textformat.alt",
                title: "卡片显示域名",
                subtitle: "首页卡片标题下方显示站点域名",
                isOn: $runtime.showAddressOnCard
            )
        }

        SidebarSection("运行状态") {
            SidebarInfoRow(symbol: "cpu", title: "活跃后台资源", value: "\(runtime.activeResourceCount) 项")
            SidebarInfoRow(symbol: "clock", title: "模块运行时长", value: runtime.uptimeText)
            SidebarInfoRow(symbol: "link", title: "站点总数", value: "\(runtime.links.count) 个")
        }
    }

    /// 从侧边栏打开站点：优先回到首页再进入内置浏览器
    private func open(_ link: ExternalLink) {
        guard let url = link.url else { return }
        runtime.recordOpen(link)
        if runtime.openInSystemBrowser {
            UIApplication.shared.open(url)
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                router.selectedTab = .linkHome
            }
            router.push(.linkWeb(link))
        }
    }
}
