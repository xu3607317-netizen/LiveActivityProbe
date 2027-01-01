//
//  LiveActivityProbeApp.swift
//  LiveActivityProbe
//

import SwiftUI

@main
struct LiveActivityProbeApp: App {

    @StateObject private var controller = ActivityController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(controller)
                // widgetURL / AppIntent 打开的 deep link 都会落到这里
                .onOpenURL { url in
                    controller.handleDeepLink(url)
                }
        }
    }
}
