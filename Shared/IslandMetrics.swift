import Darwin
import Foundation

// MARK: - 系统实时读数模型

/// 组件展示的系统实时读数：网速与内存。
///
/// 主 App 的灵动岛运行时会低频率（每 10 秒）采样一次，
/// 随实时活动状态传给小组件扩展；桌面卡片则在生成时间线时现场采样。
struct IslandSystemMetrics: Codable, Hashable {

    /// 下行速度（字节 / 秒）
    var downloadBytesPerSecond: Double = 0

    /// 上行速度（字节 / 秒）
    var uploadBytesPerSecond: Double = 0

    /// 物理内存总量（字节）
    var totalMemoryBytes: UInt64 = 0

    /// 可用内存（字节）：空闲 + 不活跃 + 可清除的内存
    var availableMemoryBytes: UInt64 = 0

    /// 是否已经得到有效网速（首次采样只记录基准累计字节）
    var hasNetworkSample: Bool = false

    /// 是否成功读取到内存信息
    var hasMemoryData: Bool = false
}

// MARK: - 读数格式化

/// 网速与内存的展示格式（统一使用 1024 进制）
enum IslandMetricsFormat {

    /// 完整速率：例如 "1.2 MB/s"、"356 KB/s"、"0 B/s"
    static func speed(_ bytesPerSecond: Double) -> String {
        let value = max(0, bytesPerSecond)
        if value >= 1_048_576 {
            return String(format: "%.1f MB/s", value / 1_048_576)
        }
        if value >= 1024 {
            return String(format: "%.0f KB/s", value / 1024)
        }
        return String(format: "%.0f B/s", value)
    }

    /// 紧凑速率：用于灵动岛紧凑态右侧，例如 "1.2M/s"、"356K/s"
    static func compactSpeed(_ bytesPerSecond: Double) -> String {
        let value = max(0, bytesPerSecond)
        if value >= 1_048_576 {
            return String(format: "%.1fM/s", value / 1_048_576)
        }
        if value >= 1024 {
            return String(format: "%.0fK/s", value / 1024)
        }
        return String(format: "%.0fB/s", value)
    }

    /// 完整容量：例如 "8.0 GB"、"356 MB"
    static func memory(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824
        if gb >= 0.95 {
            return String(format: "%.1f GB", gb)
        }
        return String(format: "%.0f MB", Double(bytes) / 1_048_576)
    }

    /// 紧凑容量：用于灵动岛紧凑态右侧，例如 "1.8G"、"512M"
    static func compactMemory(_ bytes: UInt64) -> String {
        let gb = Double(bytes) / 1_073_741_824
        if gb >= 0.95 {
            return String(format: "%.1fG", gb)
        }
        return String(format: "%.0fM", Double(bytes) / 1_048_576)
    }
}

// MARK: - 采样器

/// 网速 / 内存采样器。
///
/// - 网速：通过 `getifaddrs` 读取 Wi-Fi（`en*`）与蜂窝（`pdp_ip*`）接口的累计收发字节，
///   用两次采样的差值除以时间间隔得到平均速率（不建立网络连接、不产生流量）。
/// - 内存：总量取 `ProcessInfo.physicalMemory`，可用量取 `host_statistics64` 中的
///   free + inactive + speculative 页数（iOS 系统统计口径，与「设置」中的占用基本一致）。
///
/// 调用频率由上层控制（灵动岛模块每 10 秒一次），单次开销为微秒级，对耗电没有可感知影响。
struct IslandMetricsSampler {

    /// 上一次采样的累计接收字节
    private var lastRX: UInt64?

    /// 上一次采样的累计发送字节
    private var lastTX: UInt64?

    /// 上一次采样的时间
    private var lastSampleDate: Date?

    /// 采样一次系统读数；首次调用只记录基准值（网速需等下一次采样后才有速率）
    mutating func sample(at date: Date = Date()) -> IslandSystemMetrics {
        var metrics = IslandSystemMetrics()

        // 1. 内存
        let memory = Self.memoryInfo()
        metrics.totalMemoryBytes = memory.total
        metrics.availableMemoryBytes = memory.available
        metrics.hasMemoryData = memory.valid

        // 2. 网速
        if let bytes = Self.interfaceBytes() {
            if let lastRX, let lastTX, let lastDate = lastSampleDate {
                let interval = date.timeIntervalSince(lastDate)
                if interval > 0.2 {
                    let rx = Self.wrappedDelta(bytes.rx, lastRX)
                    let tx = Self.wrappedDelta(bytes.tx, lastTX)
                    metrics.downloadBytesPerSecond = Double(rx) / interval
                    metrics.uploadBytesPerSecond = Double(tx) / interval
                    metrics.hasNetworkSample = true
                }
            }
            self.lastRX = bytes.rx
            self.lastTX = bytes.tx
            self.lastSampleDate = date
        }

        return metrics
    }

    // MARK: - 网速统计

    /// 接口计数器为 32 位，累计超过约 4GB 会回绕，这里计算跨回绕的差值
    private static func wrappedDelta(_ current: UInt64, _ previous: UInt64) -> UInt64 {
        if current >= previous { return current - previous }
        let wrap = UInt64(UInt32.max) + 1
        return current + wrap - previous
    }

    /// 汇总当前活跃的 Wi-Fi 与蜂窝接口累计收发字节；取不到时返回 nil
    private static func interfaceBytes() -> (rx: UInt64, tx: UInt64)? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var rx: UInt64 = 0
        var tx: UInt64 = 0
        var found = false
        var pointer = first

        while true {
            let flags = Int32(pointer.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            if isUp,
               let addr = pointer.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_LINK),
               let data = pointer.pointee.ifa_data {
                let name = String(cString: pointer.pointee.ifa_name)
                // en0 / en1 为 Wi-Fi（及部分有线共享），pdp_ip* 为蜂窝数据
                if name.hasPrefix("en") || name.hasPrefix("pdp_ip") {
                    let info = data.assumingMemoryBound(to: if_data.self).pointee
                    rx &+= UInt64(info.ifi_ibytes)
                    tx &+= UInt64(info.ifi_obytes)
                    found = true
                }
            }
            guard let next = pointer.pointee.ifa_next else { break }
            pointer = next
        }

        return found ? (rx, tx) : nil
    }

    // MARK: - 内存统计

    /// 读取物理内存总量与可用内存
    private static func memoryInfo() -> (total: UInt64, available: UInt64, valid: Bool) {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let host = mach_host_self()
        let result = withUnsafeMutablePointer(to: &stats) { pointer -> kern_return_t in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPointer in
                host_statistics64(host, HOST_VM_INFO64, intPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (total, 0, false) }

        let pageSize = UInt64(vm_kernel_page_size)
        let availablePages = UInt64(stats.free_count) + UInt64(stats.inactive_count) + UInt64(stats.speculative_count)
        let available = min(availablePages * pageSize, total)
        return (total, available, true)
    }
}
