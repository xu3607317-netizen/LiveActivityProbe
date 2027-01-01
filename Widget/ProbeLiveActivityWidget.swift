//
//  ProbeLiveActivityWidget.swift
//  LiveActivityProbeWidgetExtension
//
//  三种形态都要测：
//  1. 灵动岛 compact（leading 里放 Button(intent:) 验证紧凑区能否点）
//  2. 灵动岛 expanded（三个 AppIntent 按钮）
//  3. 锁屏 / 通知中心降级视图（同一套按钮 + widgetURL 区分 lockScreenTap）
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct ProbeLiveActivityWidget: Widget {

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ProbeAttributes.self) { context in
            // 锁屏 / 通知中心（降级形态）
            ProbeLockScreenView(context: context)
                .activityBackgroundTint(Color.black.opacity(0.35))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(ProbeDeepLink.url(source: "lockscreen"))
        } dynamicIsland: { context in
            DynamicIsland {
                // 左侧：计数（整块做成按钮 → 记 intentPet）
                DynamicIslandExpandedRegion(.leading) {
                    Button(intent: PetIntent()) {
                        HStack(spacing: 6) {
                            Image(systemName: "waveform.path.ecg")
                                .font(.system(size: 13, weight: .semibold))
                            Text("\(context.state.count)")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 6)
                }

                // 右侧：最近事件
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(context.state.lastEvent)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.cyan)
                        Text(context.state.lastUpdated.formatted(.dateTime.hour().minute().second()))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.trailing, 6)
                }

                // 底部：三个 AppIntent 按钮
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        ProbeIntentButton(title: "+1", systemImage: "plus", tint: .cyan, intent: FeedIntent())
                        ProbeIntentButton(title: "打开App", systemImage: "arrow.up.forward.app", tint: .white, intent: OpenAppIntent())
                        ProbeIntentButton(title: "刷新", systemImage: "arrow.clockwise", tint: .white, intent: RefreshIntent())
                    }
                    .padding(.top, 2)
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                // 紧凑区只允许 Button / Toggle，这里验证 AppIntent 能否被点到
                Button(intent: FeedIntent()) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.cyan)
                }
                .buttonStyle(.plain)
            } compactTrailing: {
                Text("\(context.state.count)")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            } minimal: {
                Text("\(context.state.count)")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            // 非按钮区域的点击 → 打开 App
            .widgetURL(ProbeDeepLink.url(source: "dynamicisland"))
            .keylineTint(.cyan)
        }
    }
}

// MARK: - 锁屏 / 通知中心降级视图

struct ProbeLockScreenView: View {

    let context: ActivityViewContext<ProbeAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LIVE ACTIVITY 探针")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                    Text("\(context.state.count)")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("lastEvent")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.6))
                    Text(context.state.lastEvent)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.cyan)
                    Text(context.state.lastUpdated.formatted(.dateTime.hour().minute().second()))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                }
            }

            HStack(spacing: 8) {
                ProbeIntentButton(title: "+1", systemImage: "plus", tint: .cyan, intent: FeedIntent())
                ProbeIntentButton(title: "打开App", systemImage: "arrow.up.forward.app", tint: .white, intent: OpenAppIntent())
                ProbeIntentButton(title: "刷新", systemImage: "arrow.clockwise", tint: .white, intent: RefreshIntent())
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - 通用按钮样式

/// 注意：Live Activity 里的可交互控件必须是 Button(intent:)，普通手势不会被执行。
struct ProbeIntentButton<I: AppIntent>: View {

    let title: String
    let systemImage: String
    let tint: Color
    let intent: I

    var body: some View {
        Button(intent: intent) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.14))
            )
            .foregroundStyle(tint)
        }
        .buttonStyle(.plain)
    }
}
