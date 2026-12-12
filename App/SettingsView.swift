import SwiftUI

/// Settings, in the app's own language rather than iOS's.
///
/// This was a stock `Form`: grey grouped list, system fonts, system section
/// headers. Every other screen had been pulled onto the Stitch foundation by
/// then, so it was the one place the app still announced itself as a default
/// SwiftUI project. Nothing here changes what the controls DO — the same
/// bindings, the same confirmation, the same licence credits.
struct SettingsView: View {
    @EnvironmentObject var modelStore: ModelStore
    @EnvironmentObject var chatStore: ChatStore
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("systemPrompt") private var systemPrompt = GenerationConfig.defaultSystemPrompt
    @AppStorage("temperature") private var temperature = GenerationConfig.defaultTemperature
    @AppStorage("maxTokens") private var maxTokens = 0
    @State private var confirmClearChats = false
    @State private var showPrivacy = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                NomadHeader(status: "100% ON DEVICE")
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        appearanceSection
                        modelSettingsSection
                        deviceSection
                        storageSection
                        aboutSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
            }
            .background(Nomad.canvas)
            .navigationBarHidden(true)
            .confirmationDialog("Delete all chats?", isPresented: $confirmClearChats,
                                titleVisibility: .visible) {
                Button("Delete all chats", role: .destructive) {
                    for conv in chatStore.conversations { chatStore.delete(conv.id) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes every conversation from this phone.")
            }
        }
        .tint(Nomad.ember)
    }

    // MARK: Appearance

    private var appearanceSection: some View {
        section("APPEARANCE") {
            // "Light" and "Dark", not the design brief's "Daylight" and
            // "Blackout": both of those words already mean something else in
            // THIS app. Daylight is the hours-of-light readout on Navigate,
            // and in an app that ships FEMA's power-outage guidance, a setting
            // called Blackout reads like a disaster rather than a colour
            // scheme. The Alpine naming earns its keep in the palette, where
            // it stays internal.
            NomadSegmented(options: [(value: "system", title: "System"),
                                     (value: "light", title: "Light"),
                                     (value: "dark", title: "Dark")],
                           selection: $appearance)
        }
    }

    // MARK: Model settings

    private var modelSettingsSection: some View {
        section("MODEL SETTINGS", footer: "The system prompt sets the AI's personality and rules for every chat.") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("SYSTEM PROMPT")
                    TextField("System prompt", text: $systemPrompt, axis: .vertical)
                        .lineLimit(2...8)
                        .font(Nomad.bodyMD)
                        .foregroundStyle(Nomad.ink)
                        .padding(10)
                        .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
                }

                NomadDivider()

                // "Creativity" invited turning it UP for survival questions,
                // which is backwards: this is the sampling temperature, and a
                // higher setting only makes the wording more adventurous and
                // more prone to drift. Named for what it does to the answer,
                // with the end of the scale you are at spelled out.
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        fieldLabel("ANSWER STYLE")
                        Spacer()
                        Text("\(styleWord) · \(String(format: "%.1f", temperature))")
                            .font(Nomad.labelMD)
                            .tracking(Nomad.labelMDTracking)
                            .foregroundStyle(Nomad.ember)
                            .monospacedDigit()
                    }
                    Slider(value: $temperature, in: 0.1...1.5, step: 0.1)
                        .tint(Nomad.ember)
                    HStack {
                        Text("PRECISE")
                        Spacer()
                        Text("BALANCED")
                        Spacer()
                        Text("VARIED")
                    }
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
                }

                NomadDivider()

                VStack(alignment: .leading, spacing: 8) {
                    fieldLabel("REPLY LENGTH")
                    // Segmented rather than the wheel-style Picker row: four
                    // short options are a choice you want to see all of, and
                    // it matches the appearance control above.
                    NomadSegmented(options: [(value: 0, title: "Auto"),
                                             (value: 256, title: "Short"),
                                             (value: 512, title: "Medium"),
                                             (value: 1024, title: "Long")],
                                   selection: $maxTokens)
                }

                NomadDivider()

                Button {
                    systemPrompt = GenerationConfig.defaultSystemPrompt
                    temperature = GenerationConfig.defaultTemperature
                    maxTokens = 0
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Text("Reset model settings")
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.ember)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Device

    private var deviceSection: some View {
        section("DEVICE INFORMATION") {
            VStack(spacing: 0) {
                row("Memory", "\(ModelCatalog.deviceRAMGB) GB RAM")
                NomadDivider()
                row("Inference", "On-device (Metal GPU)")
                NomadDivider()
                stackedRow("Model tier plan", tierNames)
                NomadDivider()
                // The one line in this app that is worth saying plainly, so
                // it gets the colour that means "good" everywhere else.
                row("Data sent to servers", "None", valueColour: Nomad.meadow)
            }
        }
    }

    // MARK: Storage

    private var storageSection: some View {
        section("STORAGE", footer: "Everything lives on this phone. Deleting is instant and permanent.") {
            VStack(spacing: 0) {
                if downloadedModels.isEmpty {
                    Text("No models downloaded yet.")
                        .font(Nomad.bodyMD)
                        .foregroundStyle(Nomad.slate)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 10)
                } else {
                    ForEach(downloadedModels) { model in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(model.name)
                                    .font(Nomad.body(15, weight: .medium))
                                    .foregroundStyle(Nomad.ink)
                                Text(model.sizeLabel)
                                    .font(Nomad.labelMD)
                                    .tracking(Nomad.labelMDTracking)
                                    .foregroundStyle(Nomad.faint)
                            }
                            Spacer(minLength: 8)
                            Button(role: .destructive) {
                                modelStore.delete(model)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 15))
                                    .foregroundStyle(Nomad.onAlert)
                                    .frame(width: 36, height: 36)
                                    .background(Nomad.alertFill, in: Circle())
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 8)
                        NomadDivider()
                    }
                }
                row("Map data", mapDataSummary)
                NomadDivider()
                row("Saved chats", "\(nonEmptyChatCount)")
                NomadDivider()
                Button {
                    confirmClearChats = true
                } label: {
                    Text("Delete all chats")
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.onAlert)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: About

    private var aboutSection: some View {
        // GeoNames is CC-BY 4.0, so this credit is a licence condition, not a
        // courtesy. Natural Earth is public domain and needs none, but saying
        // where the map comes from is worth doing anyway.
        section("ABOUT",
                footer: "Nomad AI — every reply is generated on this iPhone. Your chats never leave the device.\n\nMap geography from Natural Earth (public domain). Place names from GeoNames, licensed CC BY 4.0.") {
            VStack(spacing: 0) {
                row("Version", appVersion)
                NomadDivider()
                // Opens a sheet rather than a link: App Review wants the
                // policy reachable in the app, and an app that works with no
                // signal should not have one screen that needs one.
                Button { showPrivacy = true } label: {
                    Text("Privacy Policy")
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.ember)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                NomadDivider()
                Button {
                    UserDefaults.standard.set(false, forKey: "hasOnboarded")
                    NotificationCenter.default.post(name: .replayIntro, object: nil)
                } label: {
                    Text("Replay intro")
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.ember)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $showPrivacy) { PrivacyPolicyView() }
        #if DEBUG
        // `--screen 4 --privacy` opens the sheet straight away, the same way
        // `--sos` does on the header. It is several taps down a scrolling
        // screen otherwise, which makes checking its layout tedious.
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--privacy") { showPrivacy = true }
        }
        #endif
    }

    // MARK: Pieces

    /// A labelled card: the mono section label the rest of the app uses, the
    /// card itself, and an optional explanation underneath.
    private func section<Content: View>(_ title: String, footer: String? = nil,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NomadSectionLabel(text: title)
            content()
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nomadCard()
            if let footer {
                Text(footer)
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.faint)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
        }
    }

    /// A read-only fact: name on the left, value on the right in mono.
    private func row(_ label: String, _ value: String,
                     valueColour: Color = Nomad.slate) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(Nomad.bodyMD)
                .foregroundStyle(Nomad.ink)
            Spacer(minLength: 8)
            Text(value)
                .font(Nomad.labelMD)
                .tracking(Nomad.labelMDTracking)
                .foregroundStyle(valueColour)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 12)
    }

    /// Like `row`, but with each value on its own line. Three model names
    /// joined by separators wrapped mid-name against the right edge, which
    /// read as a typo rather than a list.
    private func stackedRow(_ label: String, _ values: [String]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label)
                .font(Nomad.bodyMD)
                .foregroundStyle(Nomad.ink)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                ForEach(values, id: \.self) { value in
                    Text(value)
                        .font(Nomad.labelMD)
                        .tracking(Nomad.labelMDTracking)
                        .foregroundStyle(Nomad.slate)
                }
            }
        }
        .padding(.vertical, 12)
    }

    /// Which end of the scale the current value sits at.
    private var styleWord: String {
        if temperature <= 0.45 { return "Precise" }
        if temperature <= 0.9 { return "Balanced" }
        return "Varied"
    }

    /// A control's name inside a card — SYSTEM PROMPT, ANSWER STYLE, REPLY
    /// LENGTH. 12pt slate, the same weight as a section label: these head
    /// their own blocks rather than captioning something above them, and at
    /// 10pt faint they read as footnotes to the control instead.
    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(Nomad.labelMD)
            .tracking(Nomad.labelMDTracking)
            .foregroundStyle(Nomad.slate)
    }

    private var downloadedModels: [CatalogModel] {
        ModelCatalog.models.filter { modelStore.states[$0.id] == .downloaded }
    }

    private var nonEmptyChatCount: Int {
        chatStore.conversations.filter { !$0.messages.isEmpty }.count
    }

    private var tierNames: [String] {
        let plan = ModelCatalog.tierPlan()
        return [ModelTier.fast, .balanced, .best].compactMap { plan[$0]?.name }
    }

    /// Downloads live in Models → Maps; this is just the storage readout.
    private var mapDataSummary: String {
        let bytes = TerrainStore.shared.bytesOnDisk() + StreetTiles.shared.bytesOnDisk()
        return bytes == 0 ? "None" : ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    private var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        return "v\(v)"
    }
}
