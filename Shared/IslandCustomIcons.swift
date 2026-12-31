import SwiftUI
import UIKit

/// 用户上传的自定义图标缓存。
///
/// 图标数据来自环境值 `islandCustomIcons`（App 内为完整尺寸 PNG，实时活动中为缩略图 PNG），
/// 这里的缓存避免界面每秒刷新时反复解码图片数据。
enum IslandCustomIconCache {

    private static let cache = NSCache<NSString, UIImage>()

    /// 按槽位与数据内容生成缓存键，命中则直接返回已解码的图片
    static func image(id: String, data: Data) -> UIImage? {
        let key = "\(id)-\(data.count)-\(data.prefix(24).base64EncodedString())" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

/// 环境值：当前可用的自定义图标数据（图标槽位名 → 图片数据）。
///
/// 主 App 在灵动岛模块根视图注入全部已上传图标；
/// 实时活动扩展则把 `ContentState` 里携带的缩略图注入同一环境键，`IslandIconView` 会自动优先使用。
private struct IslandCustomIconsKey: EnvironmentKey {
    static let defaultValue: [String: Data] = [:]
}

extension EnvironmentValues {
    var islandCustomIcons: [String: Data] {
        get { self[IslandCustomIconsKey.self] }
        set { self[IslandCustomIconsKey.self] = newValue }
    }
}
