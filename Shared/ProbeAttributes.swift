//
//  ProbeAttributes.swift
//  LiveActivityProbe
//
//  Live Activity 的静态属性 + 动态内容状态。
//  该文件必须同时加入 App target 与 Widget Extension target。
//

import ActivityKit
import Foundation

struct ProbeAttributes: ActivityAttributes {

    /// 动态内容：主 App 与 Widget Extension 双向写入共享区后，都通过这个结构推送给 Live Activity。
    public struct ContentState: Codable, Hashable {
        /// 当前计数
        var count: Int
        /// 最近一次事件名（ProbeEvent.rawValue），方便在锁屏视图上直接看到谁触发了刷新
        var lastEvent: String
        /// 最近一次写入时间
        var lastUpdated: Date
    }

    /// 一次探针会话的唯一 ID，用于区分多次启动
    var sessionId: String
    /// 启动时间
    var startedAt: Date
}
