//
//  SharedStore.swift
//  LiveActivityProbe
//
//  App Group 共享存储：count / lastEvent / lastUpdated / eventLog
//  - 主 App 与 Widget Extension（AppIntent 所在进程）都会读写这一份数据。
//  - AppIntent 在 Widget Extension 进程里跑，改完共享区再 update Live Activity。
//
//  该文件必须同时加入 App target 与 Widget Extension target。
//

import Foundation

// MARK: - 事件定义

/// 探针要观测的交互事件。rawValue 会直接写进 App Group 的 lastEvent，也是日志里显示的名字。
enum ProbeEvent: String, CaseIterable, Identifiable {
    /// 主 App 请求启动 Live Activity
    case activityStart
    /// 主 App 写入共享区并推送刷新
    case activityUpdate
    /// Live Activity 里点 “+1”
    case intentFeed
    /// Live Activity 里点计数区域（探针用的“抚摸”式交互）
    case intentPet
    /// Live Activity 里点 “打开App”
    case intentOpenApp
    /// Live Activity 里点 “刷新”
    case intentRefresh
    /// 从灵动岛/悬浮区域点开 App（widgetURL → onOpenURL）
    case deeplinkOpen
    /// 从锁屏 / 通知中心降级视图点开 App（带 source=lockscreen）
    case lockScreenTap
    /// 主 App 主动结束 Live Activity
    case activityEnd

    var id: String { rawValue }
}

// MARK: - 日志条目

struct ProbeLogEntry: Codable, Identifiable, Hashable {
    var id: String
    var event: String
    var detail: String
    var timestamp: Date

    init(event: ProbeEvent, detail: String, timestamp: Date = Date()) {
        self.id = UUID().uuidString
        self.event = event.rawValue
        self.detail = detail
        self.timestamp = timestamp
    }
}

// MARK: - Deep link

enum ProbeDeepLink {
    /// 必须与 App/Info.plist 里 CFBundleURLSchemes 的 scheme 一致
    static let scheme = "liveactivityprobe"
    static let host = "probe"

    static let bare = URL(string: "liveactivityprobe://probe")!

    static func url(source: String) -> URL {
        var components = URLComponents(url: bare, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "source", value: source)]
        return components?.url ?? bare
    }
}

// MARK: - 共享存储

final class SharedStore {

    /// 必须与两个 target 的 .entitlements 里 com.apple.security.application-groups 完全一致
    static let appGroupID = "group.com.example.LiveActivityProbe"

    static let shared = SharedStore()

    /// 共享区保留的日志条数上限（界面上只显示最近 10 条）
    static let maxLogCount = 40

    private enum Key {
        static let count = "count"
        static let lastEvent = "lastEvent"
        static let lastUpdated = "lastUpdated"
        static let eventLog = "eventLog"
    }

    private let lock = NSLock()
    private let defaults: UserDefaults?

    /// App Group 是否真正可用（没有授权时 containerURL 为 nil，这是最常见的“点了没反应”原因）
    let isAppGroupAvailable: Bool

    private init() {
        self.defaults = UserDefaults(suiteName: Self.appGroupID)
        self.isAppGroupAvailable = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) != nil
    }

    // MARK: 读

    var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return defaults?.integer(forKey: Key.count) ?? 0
    }

    var lastEvent: String? {
        lock.lock()
        defer { lock.unlock() }
        return defaults?.string(forKey: Key.lastEvent)
    }

    var lastUpdated: Date? {
        lock.lock()
        defer { lock.unlock() }
        let stamp = defaults?.double(forKey: Key.lastUpdated) ?? 0
        return stamp > 0 ? Date(timeIntervalSince1970: stamp) : nil
    }

    var log: [ProbeLogEntry] {
        lock.lock()
        defer { lock.unlock() }
        return loadLogLocked()
    }

    // MARK: 写

    /// 一次原子写入：更新 count（可选）、lastEvent、lastUpdated，并追加一条日志。
    @discardableResult
    func commit(event: ProbeEvent, detail: String, count: Int? = nil) -> ProbeLogEntry {
        lock.lock()
        defer { lock.unlock() }

        let now = Date()
        if let count {
            defaults?.set(count, forKey: Key.count)
        }
        defaults?.set(event.rawValue, forKey: Key.lastEvent)
        defaults?.set(now.timeIntervalSince1970, forKey: Key.lastUpdated)

        var entries = loadLogLocked()
        let entry = ProbeLogEntry(event: event, detail: detail, timestamp: now)
        entries.insert(entry, at: 0)
        if entries.count > Self.maxLogCount {
            entries = Array(entries.prefix(Self.maxLogCount))
        }
        if let data = try? JSONEncoder().encode(entries) {
            defaults?.set(data, forKey: Key.eventLog)
        }
        return entry
    }

    /// 启动新一轮探针时把计数清零
    func reset() {
        lock.lock()
        defer { lock.unlock() }
        defaults?.set(0, forKey: Key.count)
    }

    // MARK: 内部

    private func loadLogLocked() -> [ProbeLogEntry] {
        guard let data = defaults?.data(forKey: Key.eventLog), !data.isEmpty,
              let entries = try? JSONDecoder().decode([ProbeLogEntry].self, from: data)
        else { return [] }
        return entries
    }
}
