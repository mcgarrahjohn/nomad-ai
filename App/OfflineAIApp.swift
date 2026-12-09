import SwiftUI
import UIKit

@main
struct NomadAIApp: App {
    @StateObject private var modelStore = ModelStore()
    @StateObject private var chatStore = ChatStore()
    @AppStorage("appearance") private var appearance = "system"
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // iOS reports −1 for battery level unless monitoring was switched on
        // beforehand, so the Device Info tool needs this enabled at launch.
        UIDevice.current.isBatteryMonitoringEnabled = true
        // Begin watching connectivity now, so the web tools are judged on a
        // settled answer rather than whatever the monitor knew at first ask.
        NetworkMonitor.shared.start()
        // The tab bar is drawn by `NomadTabBar`, because the design marks the
        // selected tab with a solid ember pill and UIKit only lets you tint
        // the icon and label inside its own grey capsule.
        //
        // The system bar is made invisible here rather than hidden outright.
        // It still exists, so it still reserves the space every screen lays
        // out against; hiding it with `.toolbar(.hidden, for: .tabBar)` and
        // insetting by hand did not work — a `safeAreaInset` on a tab does not
        // reach inside it, so our bar floated over the screens and covered the
        // bottom of each one, chat composer included.
        let tabBar = UITabBarAppearance()
        tabBar.configureWithTransparentBackground()
        tabBar.selectionIndicatorTintColor = .clear
        for layout in [tabBar.stackedLayoutAppearance,
                       tabBar.inlineLayoutAppearance,
                       tabBar.compactInlineLayoutAppearance] {
            for item in [layout.normal, layout.selected] {
                item.iconColor = .clear
                item.titleTextAttributes = [.foregroundColor: UIColor.clear]
            }
        }
        UITabBar.appearance().standardAppearance = tabBar
        UITabBar.appearance().scrollEdgeAppearance = tabBar
        // The basemap is NOT preloaded here. It is built when the Navigate tab
        // is first opened — see Basemap.prepare — so an app launch that never
        // goes near a map doesn't pay a second of CPU or carry 2.3 million
        // points in memory for nothing.
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(modelStore)
                .environmentObject(chatStore)
                .preferredColorScheme(colorScheme)
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background {
                chatStore.saveCurrent()
            }
        }
    }

    private var colorScheme: ColorScheme? {
        switch appearance {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }
}
