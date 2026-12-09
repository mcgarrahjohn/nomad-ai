import SwiftUI

extension Notification.Name {
    static let replayIntro = Notification.Name("replayIntro")
}

#if DEBUG
/// `--screen N` boots straight to tab N with the intro skipped, so a design
/// pass can be screenshotted from the command line in the simulator instead of
/// guessed at. Inert without the argument, and compiled out of release.
let screenshotTab: Int? = {
    let args = ProcessInfo.processInfo.arguments
    guard let i = args.firstIndex(of: "--screen"), i + 1 < args.count else { return nil }
    return Int(args[i + 1])
}()
#endif

struct ContentView: View {
    @EnvironmentObject var chatStore: ChatStore
    @EnvironmentObject var modelStore: ModelStore
    @State private var showOnboarding: Bool = {
        #if DEBUG
        if screenshotTab != nil { return false }
        #endif
        return !UserDefaults.standard.bool(forKey: "hasOnboarded")
    }()
    /// True while a keyboard is on screen, so the tab bar can step aside.
    @State private var keyboardUp = false
    @State private var tab: Int = {
        #if DEBUG
        if let t = screenshotTab { return t }
        #endif
        return 0
    }()

    var body: some View {
        ZStack(alignment: .bottom) {
            tabs
            // Sits exactly over the system bar, which is invisible but still
            // holding the space — see the appearance setup in NomadAIApp.
            //
            // Hidden while the keyboard is up. SwiftUI lifts anything pinned
            // to the bottom of a ZStack when the keyboard appears, and this
            // bar landed on top of whatever field had just been tapped — the
            // Guides search box disappeared behind it. `.ignoresSafeArea`
            // on the bar alone does NOT fix that: the ZStack's own bounds
            // shrink, so the bar moves with them whatever it ignores. And
            // ignoring the keyboard on the whole stack would stop the chat
            // composer rising, which is worse. Tab bars are no use mid-typing
            // anyway, so it gets out of the way.
            if !keyboardUp {
                NomadTabBar(selection: $tab)
                    .transition(.opacity)
            }
            if showOnboarding {
                OnboardingView(isPresented: $showOnboarding)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .replayIntro)) { _ in
            withAnimation(.easeIn(duration: 0.25)) { showOnboarding = true }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: UIResponder.keyboardWillShowNotification)) { _ in
            withAnimation(.easeOut(duration: 0.18)) { keyboardUp = true }
        }
        .onReceive(NotificationCenter.default.publisher(
            for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.18)) { keyboardUp = false }
        }
        .task {
            #if DEBUG
            AutoTest.prepareScreenshot(modelStore: modelStore)
            if AutoTest.runAskIfRequested(chatStore: chatStore, modelStore: modelStore) { return }
            AutoTest.runIfRequested(chatStore: chatStore, modelStore: modelStore)
            #endif
        }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            ChatView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(0)
            NavigateView()
                .tabItem { Label("Navigate", systemImage: "location.north.circle") }
                .tag(1)
            GuidesView()
                .tabItem { Label("Guides", systemImage: "book.closed.fill") }
                .tag(2)
            ModelsView()
                .tabItem { Label("Models", systemImage: "square.and.arrow.down.on.square") }
                .tag(3)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(4)
        }
        .tint(Nomad.ember)
        // "Ask about this" in a guide attaches the article then sends us here.
        .onReceive(NotificationCenter.default.publisher(for: .openChat)) { _ in
            tab = 0
        }
    }
}

/// The tab bar from the design: a blurred surface, a mono uppercase label
/// under each icon, and an ember pill behind the tab you are on.
///
/// Drawn over the system bar rather than replacing it, so every screen still
/// lays out against the space UIKit reserves.
struct NomadTabBar: View {
    @Binding var selection: Int

    /// Icons come in pairs — the outline for a tab you are not on, the filled
    /// one for the tab you are, which is what the design's `FILL 1` axis does.
    private struct Item {
        let title: String
        let icon: String
        let filled: String
    }

    private let items: [Item] = [
        Item(title: "Chat", icon: "bubble.left.and.bubble.right",
             filled: "bubble.left.and.bubble.right.fill"),
        Item(title: "Navigate", icon: "location.north.circle",
             filled: "location.north.circle.fill"),
        Item(title: "Guides", icon: "book.closed", filled: "book.closed.fill"),
        Item(title: "Models", icon: "square.and.arrow.down.on.square",
             filled: "square.and.arrow.down.on.square.fill"),
        Item(title: "Settings", icon: "gearshape", filled: "gearshape.fill"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let active = selection == index
                Button {
                    guard selection != index else { return }
                    withAnimation(.easeOut(duration: 0.18)) { selection = index }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    VStack(spacing: 3) {
                        // Fixed height: the five symbols are not the same size
                        // on their own, which left the labels off a shared
                        // baseline — "MODELS" sat lower than "CHAT".
                        Image(systemName: active ? item.filled : item.icon)
                            .font(.system(size: 18))
                            .frame(height: 20)
                        // The system tab-bar label, not the mono telemetry
                        // style: uppercase JetBrains Mono is the design's
                        // choice but it is harder to read at this size, and
                        // this is a label you glance at rather than study.
                        Text(item.title)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(active ? Color.white : Nomad.slate)
                    // Every pill is one slot wide, so the ember shape is the
                    // same whichever tab you are on. Hugging the label instead
                    // made CHAT a circle and GUIDES a long oval.
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background {
                        // A rounded rectangle rather than a true capsule: at
                        // this height a capsule's ends curve in exactly where
                        // the label sits, so "NAVIGATE" and "SETTINGS" ran
                        // into the edge of the pill.
                        if active {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Nomad.ember)
                        }
                    }
                    .padding(.horizontal, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        // Kept close to the height UIKit reserves for its own bar — much
        // taller and the bar eats into the screen above it. The top padding
        // was 3, which left the pills pressed against the bar's top edge;
        // the chat composer now carries its own bottom clearance, so a few
        // points can go back here.
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 0)
        .background {
            // Opaque, not translucent: the system bar underneath is invisible
            // but still draws its own selection capsule, which showed through
            // a blurred surface as a grey ghost behind the ember pill.
            Rectangle()
                .fill(Nomad.canvas)
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: Color.black.opacity(0.06), radius: 8, y: -2)
        }
    }
}
