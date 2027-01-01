//
//  LiveActivityRefresher.swift
//  LiveActivityProbeWidgetExtension
//
//  AppIntent 运行在 Widget Extension 进程里，改完 App Group 后由这里把最新状态
//  update 回所有正在跑的 Live Activity。
//

import ActivityKit
import Foundation

enum LiveActivityRefresher {

    static func currentState() -> ProbeAttributes.ContentState {
        let store = SharedStore.shared
        return ProbeAttributes.ContentState(
            count: store.count,
            lastEvent: store.lastEvent ?? "—",
            lastUpdated: store.lastUpdated ?? Date()
        )
    }

    /// 把共享区里的最新 count / lastEvent 推给所有 Activity
    static func refreshAll() async {
        let content = ActivityContent(state: currentState(), staleDate: nil)
        for activity in Activity<ProbeAttributes>.activities {
            await activity.update(content)
        }
    }
}
