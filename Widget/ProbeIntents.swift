//
//  ProbeIntents.swift
//  LiveActivityProbeWidgetExtension
//
//  Live Activity 里可点击的 AppIntent。全部跑在 Widget Extension 进程，
//  所以每一步都要自己写 App Group（跳进程）+ 立刻 update 回 Live Activity。
//

import ActivityKit
import AppIntents
import Foundation

// MARK: - +1

struct FeedIntent: AppIntent {

    static var title: LocalizedStringResource = "探针 +1"
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        let store = SharedStore.shared
        let next = store.count + 1
        store.commit(event: .intentFeed, detail: "widget +1 → count=\(next)", count: next)
        await LiveActivityRefresher.refreshAll()
        return .result()
    }
}

// MARK: - 点计数区域（“抚摸”式交互，只记录不改 count）

struct PetIntent: AppIntent {

    static var title: LocalizedStringResource = "探针计数区点击"
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        SharedStore.shared.commit(event: .intentPet, detail: "widget 点计数区域")
        await LiveActivityRefresher.refreshAll()
        return .result()
    }
}

// MARK: - 打开 App

struct OpenAppIntent: AppIntent {

    static var title: LocalizedStringResource = "打开 App"
    static var isDiscoverable: Bool = false
    /// 点完直接把宿主 App 拉到前台
    static var openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        SharedStore.shared.commit(event: .intentOpenApp, detail: "widget 点“打开App”")
        await LiveActivityRefresher.refreshAll()
        // 带 deep link 进 App，App 侧 onOpenURL 会再记一条 deeplinkOpen
        return .result(opensIntent: OpenURLIntent(url: ProbeDeepLink.url(source: "intent")))
    }
}

// MARK: - 刷新

struct RefreshIntent: AppIntent {

    static var title: LocalizedStringResource = "刷新 Live Activity"
    static var isDiscoverable: Bool = false

    func perform() async throws -> some IntentResult {
        // 只重读共享区并重新推送，用来验证“按钮能触发 + 能立刻刷新视图”
        SharedStore.shared.commit(event: .intentRefresh, detail: "widget 点“刷新”")
        await LiveActivityRefresher.refreshAll()
        return .result()
    }
}
