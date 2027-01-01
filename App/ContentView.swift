//
//  ContentView.swift
//  LiveActivityProbe
//

import SwiftUI

struct ContentView: View {

    @EnvironmentObject private var controller: ActivityController

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    statusSection
                    actionSection
                    logSection
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Live Activity 探针")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            controller.loadState()
            controller.startPolling()
        }
        .onDisappear {
            controller.stopPolling()
        }
    }

    // MARK: - 状态

    private var statusSection: some View {
        card {
            HStack(alignment: .firstTextBaseline) {
                Text("\(controller.count)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .monospacedDigit()
                VStack(alignment: .leading, spacing: 2) {
                    Text("当前计数").font(.caption).foregroundStyle(.secondary)
                    Text(controller.lastEvent)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.blue)
                }
                Spacer()
            }

            Divider()

            statusRow("App Group", controller.appGroupAvailable ? "可用" : "不可用（检查 App Group 授权）",
                      tint: controller.appGroupAvailable ? .green : .red)
            statusRow("实时活动开关", controller.activitiesEnabled ? "已开启" : "已关闭",
                      tint: controller.activitiesEnabled ? .green : .red)
            statusRow("Activity 状态", controller.isActivityRunning ? "运行中" : "未运行",
                      tint: controller.isActivityRunning ? .green : .secondary)
            if let lastUpdated = controller.lastUpdated {
                statusRow("最后写入时间",
                          lastUpdated.formatted(.dateTime.hour().minute().second()),
                          tint: .secondary)
            }

            Text(controller.status)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - 三个按钮

    private var actionSection: some View {
        VStack(spacing: 10) {
            actionButton("启动 Live Activity", systemImage: "play.circle.fill", tint: .green) {
                controller.startActivity()
            }
            actionButton("更新状态（count + 1）", systemImage: "arrow.clockwise.circle.fill", tint: .blue) {
                controller.updateAndRefresh()
            }
            actionButton("结束 Live Activity", systemImage: "stop.circle.fill", tint: .red) {
                controller.endActivity()
            }
        }
    }

    // MARK: - 日志

    private var logSection: some View {
        card {
            HStack {
                Text("事件日志")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("最近 10 条")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if controller.log.isEmpty {
                Text("还没有事件。点上面的按钮启动探针。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(controller.log) { entry in
                        LogRow(entry: entry)
                        if entry.id != controller.log.last?.id {
                            Divider().padding(.vertical, 6)
                        }
                    }
                }
            }
        }
    }

    // MARK: - 组件

    private func actionButton(_ title: String,
                              systemImage: String,
                              tint: Color,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(size: 16, weight: .semibold))
                Spacer()
            }
            .foregroundStyle(tint)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(tint.opacity(0.25), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func statusRow(_ title: String, _ value: String, tint: Color) -> some View {
        HStack {
            Text(title).font(.footnote).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.footnote.weight(.medium)).foregroundStyle(tint)
        }
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
    }
}

// MARK: - 日志行

private struct LogRow: View {

    let entry: ProbeLogEntry

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(entry.event)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(tint)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(tint.opacity(0.12))
                )

            Text(entry.detail)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(entry.timestamp.formatted(.dateTime.hour().minute().second()))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
        }
    }

    private var tint: Color {
        guard let event = ProbeEvent(rawValue: entry.event) else { return .secondary }
        switch event {
        case .activityStart:   return .green
        case .activityUpdate:  return .blue
        case .intentFeed:      return .orange
        case .intentPet:       return .pink
        case .intentOpenApp:   return .purple
        case .intentRefresh:   return .teal
        case .deeplinkOpen:    return .indigo
        case .lockScreenTap:   return .yellow
        case .activityEnd:     return .gray
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(ActivityController.shared)
}
