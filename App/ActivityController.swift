//
//  ActivityController.swift
//  LiveActivityProbe
//
//  主 App 侧：启动 / 更新 / 结束 Live Activity，处理 deep link，把共享区状态同步到界面。
//

import ActivityKit
import Combine
import Foundation

@MainActor
final class ActivityController: ObservableObject {

    static let shared = ActivityController()

    private let store = SharedStore.shared
    private var activity: Activity<ProbeAttributes>?
    private var pollTimer: Timer?

    @Published private(set) var count = 0
    @Published private(set) var lastEvent = "—"
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var log: [ProbeLogEntry] = []
    @Published private(set) var isActivityRunning = false
    @Published private(set) var appGroupAvailable = true
    @Published private(set) var activitiesEnabled = true
    @Published private(set) var status = "就绪"

    private init() {}

    // MARK: - 三个主按钮

    /// 启动 Live Activity
    func startActivity() {
        activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        guard activitiesEnabled else {
            store.commit(event: .activityStart, detail: "失败：系统 / 本 App 的实时活动未开启")
            status = "实时活动未开启，请到 设置 > LiveActivity探针 > 实时活动 打开"
            loadState()
            return
        }

        status = "请求 Live Activity…"

        Task { @MainActor in
            // 清掉上一次探测残留的 Activity，保证只有一条在跑
            for existing in Activity<ProbeAttributes>.activities {
                await existing.end(nil, dismissalPolicy: .immediate)
            }
            activity = nil
            store.reset()

            let entry = store.commit(event: .activityStart, detail: "Activity.request()")
            let attributes = ProbeAttributes(sessionId: UUID().uuidString, startedAt: entry.timestamp)
            let content = ActivityContent(state: contentState(from: entry), staleDate: nil)

            do {
                let requested = try Activity.request(
                    attributes: attributes,
                    content: content,
                    pushType: nil
                )
                activity = requested
                status = "Live Activity 已启动 · id=\(requested.id.prefix(8))"
            } catch {
                status = "启动失败：\(error.localizedDescription)"
                store.commit(event: .activityStart, detail: "失败：\(error.localizedDescription)")
            }
            loadState()
        }
    }

    /// 更新状态：count + 1，写共享区，并立即推送刷新 Live Activity
    func updateAndRefresh() {
        let next = store.count + 1
        let entry = store.commit(event: .activityUpdate, detail: "app 写入 count=\(next)", count: next)
        status = "已写入 count=\(next)，并推送 update"

        Task { @MainActor in
            await push(contentState(from: entry))
            loadState()
        }
    }

    /// 结束 Live Activity
    func endActivity() {
        store.commit(event: .activityEnd, detail: "app 请求结束")
        Task { @MainActor in
            for existing in Activity<ProbeAttributes>.activities {
                await existing.end(nil, dismissalPolicy: .immediate)
            }
            activity = nil
            status = "Live Activity 已结束"
            loadState()
        }
    }

    // MARK: - Deep link

    func handleDeepLink(_ url: URL) {
        guard url.scheme == ProbeDeepLink.scheme else { return }

        let source = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == "source" }?
            .value ?? "unknown"

        // 锁屏 / 通知中心降级视图走 lockScreenTap，灵动岛走 deeplinkOpen
        let event: ProbeEvent = (source == "lockscreen") ? .lockScreenTap : .deeplinkOpen
        store.commit(event: event, detail: "source=\(source) · \(url.absoluteString)")
        status = "收到 deep link · source=\(source)"
        loadState()
    }

    // MARK: - 状态同步

    func loadState() {
        count = store.count
        lastEvent = store.lastEvent ?? "—"
        lastUpdated = store.lastUpdated
        log = Array(store.log.prefix(10))
        appGroupAvailable = store.isAppGroupAvailable
        activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        isActivityRunning = !Activity<ProbeAttributes>.activities.isEmpty
    }

    /// 轮询共享区：AppIntent 在 Widget 进程里写入的数据，前台界面靠这个读到
    func startPolling() {
        stopPolling()
        let timer = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.loadState()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - 内部

    private func contentState(from entry: ProbeLogEntry) -> ProbeAttributes.ContentState {
        ProbeAttributes.ContentState(
            count: store.count,
            lastEvent: entry.event,
            lastUpdated: entry.timestamp
        )
    }

    private func push(_ state: ProbeAttributes.ContentState) async {
        let content = ActivityContent(state: state, staleDate: nil)
        if let activity {
            await activity.update(content)
            return
        }
        // App 被重启后内存里没有句柄，从系统里捞回来
        if let existing = Activity<ProbeAttributes>.activities.first {
            activity = existing
            await existing.update(content)
        }
    }
}
