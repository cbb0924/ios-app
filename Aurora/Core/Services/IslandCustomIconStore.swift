import UIKit

/// 用户自定义图标存储。
///
/// 图标保存在主 App 沙盒的 `Documents/IslandIcons/` 目录：
/// - `<槽位>.png`：最长边 192 像素，用于 App 内预览、工坊与编辑器；
/// - `<槽位>_live.png`：最长边 32 像素缩略图，由实时活动状态携带给小组件扩展
///   （扩展进程无法访问主 App 文档目录，也不使用 App Group）；
/// - `icons.json`：用户新增的自定义图标记录（名称、创建时间与顺序）。
enum IslandCustomIconStore {

    /// 图标目录名
    private static let folderName = "IslandIcons"
    /// 实时活动缩略图文件名后缀
    private static let liveSuffix = "_live"
    /// 自定义图标记录文件名
    private static let recordsFileName = "icons.json"

    /// 图标存放目录（不存在时会在写入前自动创建）
    private static var directoryURL: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent(folderName, isDirectory: true)
    }

    /// 自定义图标记录文件地址
    private static var recordsURL: URL {
        directoryURL.appendingPathComponent(recordsFileName)
    }

    /// 某个槽位对应的文件地址
    private static func fileURL(slot: String, live: Bool) -> URL {
        directoryURL.appendingPathComponent(slot + (live ? liveSuffix : "") + ".png")
    }

    // MARK: - 读取

    /// 读取全部已上传图标：完整尺寸与实时活动缩略图
    static func loadAll() -> (full: [String: Data], thumbnails: [String: Data]) {
        var full: [String: Data] = [:]
        var thumbnails: [String: Data] = [:]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil)) ?? []
        for url in urls where url.pathExtension.lowercased() == "png" {
            let name = url.deletingPathExtension().lastPathComponent
            guard let data = try? Data(contentsOf: url) else { continue }
            if name.hasSuffix(liveSuffix) {
                let slot = String(name.dropLast(liveSuffix.count))
                thumbnails[slot] = data
            } else {
                full[name] = data
            }
        }
        return (full, thumbnails)
    }

    /// 读取自定义图标记录（不存在或损坏时返回空数组）
    static func loadRecords() -> [IslandCustomIconRecord] {
        guard let data = try? Data(contentsOf: recordsURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([IslandCustomIconRecord].self, from: data)) ?? []
    }

    /// 保存自定义图标记录
    static func saveRecords(_ records: [IslandCustomIconRecord]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(records) else { return }
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try? data.write(to: recordsURL, options: .atomic)
    }

    /// 生成一个新的自定义图标槽位名（唯一，不会与内置图标冲突）
    static func makeSlotID() -> String {
        "island_custom_" + UUID().uuidString.prefix(8).lowercased()
    }

    // MARK: - 写入与删除

    /// 保存用户选择的图片到指定槽位，同时生成实时活动缩略图
    /// - Returns: 完整尺寸数据与缩略图数据；失败时返回 nil
    static func save(slot: String, image: UIImage) -> (full: Data, thumbnail: Data?)? {
        guard let full = resizedPNG(image, maxPixel: 192) else { return nil }
        // 缩略图用于随实时活动状态（系统上限 4KB）下发给小组件扩展，需要控制体积
        var thumbnail = resizedPNG(image, maxPixel: 32)
        if let data = thumbnail, data.count > 1100 {
            thumbnail = compressedIconData(data, maxBytes: 1100) ?? data
        }
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try full.write(to: fileURL(slot: slot, live: false), options: .atomic)
            if let thumbnail {
                try thumbnail.write(to: fileURL(slot: slot, live: true), options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: fileURL(slot: slot, live: true))
            }
            return (full, thumbnail)
        } catch {
            return nil
        }
    }

    /// 删除某个槽位上传的图标，恢复为内置符号 / 资源目录图片
    static func remove(slot: String) {
        try? FileManager.default.removeItem(at: fileURL(slot: slot, live: false))
        try? FileManager.default.removeItem(at: fileURL(slot: slot, live: true))
    }

    /// 把图标数据压缩到不超过 `maxBytes` 字节。
    ///
    /// 实时活动状态会以 JSON（Data 走 base64）传给小组件扩展，连同组件配置一起受系统 4KB 限制。
    /// 这里优先缩小 PNG 尺寸（保留透明通道），仍超限时再退回 JPEG 压缩（背景为黑色，
    /// 正好贴合灵动岛的黑色背景）。压缩失败返回 nil。
    static func compressedIconData(_ data: Data, maxBytes: Int) -> Data? {
        if data.count <= maxBytes { return data }
        guard let image = UIImage(data: data) else { return nil }
        // 1) 逐级缩小尺寸，仍使用带透明通道的 PNG
        for pixel in [32, 28, 24, 20, 16] {
            if let png = resizedPNG(image, maxPixel: CGFloat(pixel)), png.count <= maxBytes {
                return png
            }
        }
        // 2) 仍超限时使用 JPEG（体积小得多）
        for pixel in [32, 24, 16] {
            for quality in [0.7, 0.5, 0.3] {
                if let jpeg = resizedJPEG(image, maxPixel: CGFloat(pixel), quality: quality), jpeg.count <= maxBytes {
                    return jpeg
                }
            }
        }
        return nil
    }

    /// 等比缩放到最长边不超过 `maxPixel` 像素，并编码为 JPEG（不保留透明通道，透明区域为黑色）
    static func resizedJPEG(_ image: UIImage, maxPixel: CGFloat, quality: CGFloat) -> Data? {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }
        let ratio = min(1, maxPixel / max(pixelWidth, pixelHeight))
        let targetSize = CGSize(
            width: max(1, (pixelWidth * ratio).rounded()),
            height: max(1, (pixelHeight * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    // MARK: - 图片处理

    /// 把图片等比缩放到最长边不超过 `maxPixel` 像素，并编码为保留透明通道的 PNG
    static func resizedPNG(_ image: UIImage, maxPixel: CGFloat) -> Data? {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }
        let ratio = min(1, maxPixel / max(pixelWidth, pixelHeight))
        let targetSize = CGSize(
            width: max(1, (pixelWidth * ratio).rounded()),
            height: max(1, (pixelHeight * ratio).rounded())
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.pngData()
    }
}
