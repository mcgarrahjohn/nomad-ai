import SwiftUI

/// What kind of model is on screen — one at a time, picked from the chip bar.
enum ModelsTab: String, CaseIterable, Identifiable {
    case chat, photos, voice, documents, images, maps
    var id: String { rawValue }

    var title: String {
        switch self {
        case .chat: return "Chat"
        case .photos: return "Photos"
        case .voice: return "Voice"
        case .documents: return "Documents"
        case .images: return "Images"
        case .maps: return "Maps"
        }
    }

    var icon: String {
        switch self {
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .photos: return "camera.fill"
        case .voice: return "mic.fill"
        case .documents: return "doc.text.fill"
        case .images: return "photo.fill"
        case .maps: return "map.fill"
        }
    }
}

/// A few choices per job, sized to this phone: FAST / BALANCED / BEST.
/// One kind on screen at a time — no model zoo, no wall of cards.
struct ModelsView: View {
    @EnvironmentObject var modelStore: ModelStore
    @State private var tab: ModelsTab = .chat

    private let plan = ModelCatalog.tierPlan()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                NomadHeader(status: modelStore.activeModel == nil ? "NO MODEL" : "ON DEVICE",
                            statusDot: modelStore.activeModel == nil ? Nomad.ember : Nomad.meadow)
                tabBar
                ScrollView {
                    VStack(spacing: 14) {
                        content
                        HStack(spacing: 6) {
                            Image(systemName: "lock.fill").font(.system(size: 11))
                            Text(tab == .maps
                                 ? "Map data downloads once, then never touches the network again."
                                 : "Models download using an internet connection, then never touch the network again.")
                        }
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.faint)
                        .padding(.top, 6)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
            .background(Nomad.canvas)
            .navigationBarHidden(true)
            .alert("Download failed", isPresented: Binding(
                get: { modelStore.lastError != nil },
                set: { if !$0 { modelStore.lastError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(modelStore.lastError ?? "")
            }
        }
    }

    /// The chip bar: one tap shows just that kind of model.
    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ModelsTab.allCases) { t in
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) { tab = t }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        // Same chip as the Guides topic bar — mono, uppercase,
                        // ink when chosen — with the icon kept, because these
                        // chips name kinds of model rather than topics.
                        HStack(spacing: 6) {
                            Image(systemName: t.icon)
                                .font(.system(size: 11, weight: .semibold))
                            Text(t.title.uppercased())
                                .font(Nomad.labelSM)
                                .tracking(Nomad.labelSMTracking)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(tab == t ? Nomad.ink : Nomad.tile, in: Capsule())
                        .overlay {
                            if tab != t {
                                Capsule().strokeBorder(Nomad.keyline, lineWidth: 1)
                            }
                        }
                        .foregroundStyle(tab == t ? Nomad.canvas : Nomad.slate)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(Nomad.canvas)
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .chat:
            blurb("Three chat models, picked for this iPhone. All of them can use tools and think things through — bigger just means better answers, more slowly.")
            ForEach(ModelTier.allCases) { tier in
                if let model = plan[tier] {
                    TierCard(tier: tier, model: model)
                }
            }
        case .photos:
            blurb("One small vision model answers questions about any photo you attach in chat.")
            kindCard(rows: [(ModelTier.balanced, ModelCatalog.smolVLM)],
                     note: "Attach a photo in chat with the + button and ask about it.",
                     labelOverride: "Vision")
        case .voice:
            blurb("Voice typing — tap the mic in chat and speak. Words become text on-device.")
            kindCard(rows: ModelCatalog.speechPlan,
                     note: "Bigger models hear better; Tiny is instant.")
        case .documents:
            blurb("Document search — attach big PDFs in chat and the right parts reach the model.")
            kindCard(rows: ModelCatalog.documentPlan,
                     note: "Attach a PDF with the + button in chat; these models find the parts that answer your question.")
        case .images:
            blurb("Picture generation, made on this phone.")
            kindCard(rows: ModelCatalog.imagePlan,
                     note: "Image generation arrives in an update — your picks will be ready here.")
        case .maps:
            blurb("The map already works everywhere with no connection. These add detail for somewhere you're going — download before you travel, then it needs no signal again.")
            MapDownloadsSection()
        }
    }

    private func blurb(_ text: String) -> some View {
        Text(text)
            .font(Nomad.bodyMD)
            .foregroundStyle(Nomad.slate)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.bottom, 2)
    }

    /// Compact tier rows for a model kind. Downloadable when its engine has shipped.
    private func kindCard(rows: [(tier: ModelTier, model: CatalogModel)], note: String,
                          labelOverride: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(rows, id: \.model.id) { row in
                KindRow(tier: row.tier, model: row.model, tierColor: tierColor(row.tier),
                        labelOverride: labelOverride)
                if row.model.id != rows.last?.model.id {
                    NomadDivider()
                }
            }
            Text(note)
                .font(Nomad.bodySM)
                .foregroundStyle(Nomad.faint)
                .padding(.top, 8)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .nomadCard()
    }

    private func tierColor(_ tier: ModelTier) -> Color {
        switch tier {
        case .fast: return Nomad.meadow
        case .balanced: return Nomad.glacial
        case .best: return Nomad.ember
        }
    }
}

/// One compact row in a non-chat section: tier, name, and a small download control.
struct KindRow: View {
    @EnvironmentObject var modelStore: ModelStore
    let tier: ModelTier
    let model: CatalogModel
    let tierColor: Color
    var labelOverride: String? = nil

    private var state: ModelState { modelStore.states[model.id] ?? .notDownloaded }

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                // Same hierarchy as TierCard: the tier leads, the model name is
                // the small identifier underneath it.
                Text(labelOverride ?? tier.title)
                    .font(Nomad.headline(17))
                    .foregroundStyle(tierColor)
                    .frame(width: 88, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.description)
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.ink)
                        .lineLimit(2)
                    Text(model.name)
                        .font(Nomad.label(10))
                        .foregroundStyle(Nomad.faint)
                        .lineLimit(1)
                }
                Spacer()
                control
            }
            if case .downloading(let progress) = state {
                ProgressView(value: progress)
                    .tint(Nomad.ember)
            }
            if case .extracting(let progress) = state {
                ProgressView(value: progress)
                    .tint(Nomad.glacial)
            }
        }
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var control: some View {
        if !model.available {
            Text(model.sizeLabel)
                .font(Nomad.label(10))
                .foregroundStyle(Nomad.faint)
        } else {
            switch state {
            case .notDownloaded:
                Button {
                    modelStore.download(model)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.down.circle.fill")
                        Text(model.sizeLabel)
                    }
                    .font(Nomad.body(13, weight: .medium))
                    .foregroundStyle(Nomad.ink)
                }
                .buttonStyle(.borderless)
            case .downloading:
                Button {
                    modelStore.cancelDownload(model)
                } label: {
                    Image(systemName: "xmark.circle")
                        .foregroundStyle(Nomad.faint)
                }
                .buttonStyle(.borderless)
            case .extracting:
                Text("Unpacking")
                    .font(Nomad.label(10))
                    .foregroundStyle(Nomad.glacial)
            case .downloaded:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Nomad.meadow)
            }
        }
    }
}

struct TierCard: View {
    @EnvironmentObject var modelStore: ModelStore
    let tier: ModelTier
    let model: CatalogModel

    private var state: ModelState { modelStore.states[model.id] ?? .notDownloaded }
    private var isActive: Bool { modelStore.activeModelID == model.id }
    /// Whether the file is actually on the phone, active or not.
    private var isOnDisk: Bool { if case .downloaded = state { true } else { false } }

    // The active card takes the DARK HERO surface — the same treatment as the
    // featured guide. A pale ember wash could not compete with two white cards
    // beside it; a near-black card among white ones is unmissable, and it is
    // already the app's established "this is the one" signal.
    private var titleInk: Color { isActive ? Nomad.onInverse : Nomad.ink }
    private var bodyInk: Color { isActive ? Nomad.onInverse.opacity(0.82) : Nomad.slate }
    private var quietInk: Color { isActive ? Nomad.onInverse.opacity(0.6) : Nomad.faint }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                // The tier colour lives in the icon chip, not the title. Set as
                // three coloured headings it read as a toy — green, blue and
                // orange shouting at each other down the page — and worse, the
                // "Best" heading was ember, the app's one INTERACTIVE colour,
                // so it looked like a button. Colour now identifies the tier at
                // chip size; ember is reserved for what you can touch and what
                // you've chosen.
                Image(systemName: tier.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(isActive ? Nomad.onInverse : tierColor)
                    .frame(width: 30, height: 30)
                    .background(isActive ? Color.white.opacity(0.14) : tierColor.opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                // The tier IS the choice — nobody picks a model called
                // "Qwen3 1.7B", they pick Fast or Best.
                Text(tier.title)
                    .font(Nomad.headline(23))
                    .foregroundStyle(titleInk)
                Spacer()
                if isActive {
                    Text("ACTIVE")
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Nomad.ember, in: Capsule())
                        .foregroundStyle(.white)
                }
            }

            Text("\(tier.blurb) \(model.description)")
                .font(Nomad.bodyMD)
                .foregroundStyle(bodyInk)
                .fixedSize(horizontal: false, vertical: true)

            // Size carries real weight in the decision, so it stays legible.
            // The model name is a technical identifier — it belongs here, set
            // small in mono like a part number, not as the card's heading.
            HStack(spacing: 12) {
                // Says the file is here, in meadow — the colour this app uses
                // for "stored on the phone" on the Guides source cards and the
                // map. Without it, a downloaded model you aren't using was
                // marked only by the ABSENCE of a download button, which is no
                // signal at all when you are deciding what to delete.
                // One phrase, one font: "2.5 GB on phone" rather than a size
                // followed by a mono tag in a different size, which read as
                // two separate facts bolted together.
                Label(isOnDisk ? "\(model.sizeLabel) on phone" : model.sizeLabel,
                      systemImage: isOnDisk ? "checkmark.circle.fill" : "internaldrive")
                    .font(Nomad.body(13, weight: .medium))
                    .foregroundStyle(isOnDisk ? Nomad.meadow : bodyInk)
                if model.supportsTools {
                    Label("Tools", systemImage: "wrench.and.screwdriver")
                        .font(Nomad.bodySM)
                        .foregroundStyle(quietInk)
                }
                Spacer()
                // 12, not 10: this is a part number rather than a heading,
                // but at the smallest step it read as unreadable noise.
                Text(model.name)
                    .font(Nomad.labelMD)
                    .tracking(Nomad.labelMDTracking)
                    .foregroundStyle(quietInk)
                    .lineLimit(1)
            }

            control
        }
        .padding(16)
        // Selection is carried by the whole card, not just its edge: a 1.5pt
        // border at 55% opacity was easy to miss on a scrolling page with three
        // near-identical cards. The surface warms, the border goes to full
        // ember, and the ACTIVE pill stays — three signals, one colour.
        .background(isActive ? Nomad.inverse : Nomad.card,
                    in: RoundedRectangle(cornerRadius: Nomad.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Nomad.cardRadius, style: .continuous)
                .strokeBorder(isActive ? Color.clear : Nomad.keyline.opacity(0.6),
                              lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
        .animation(.easeInOut(duration: 0.2), value: isActive)
    }

    private var tierColor: Color {
        switch tier {
        case .fast: return Nomad.meadow
        case .balanced: return Nomad.glacial
        case .best: return Nomad.ember
        }
    }

    @ViewBuilder
    private var control: some View {
        switch state {
        case .notDownloaded:
            Button {
                modelStore.download(model)
            } label: {
                Label("Download", systemImage: "arrow.down.circle.fill")
                    .font(Nomad.body(15, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .background(Nomad.tile, in: Capsule())
            .overlay(Capsule().strokeBorder(Nomad.keyline, lineWidth: 1))
            .foregroundStyle(Nomad.ink)

        case .downloading(let progress):
            VStack(spacing: 6) {
                ProgressView(value: progress)
                    .tint(Nomad.ember)
                HStack {
                    Text("\(Int(progress * 100))%")
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                        .foregroundStyle(Nomad.faint)
                    Spacer()
                    Button("Cancel") { modelStore.cancelDownload(model) }
                        .font(Nomad.body(13, weight: .medium))
                        .foregroundStyle(Nomad.faint)
                }
            }
            .padding(.top, 2)

        case .extracting(let progress):
            VStack(spacing: 6) {
                ProgressView(value: progress)
                    .tint(Nomad.glacial)
                Text("Unpacking \(Int(progress * 100))%")
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 2)

        case .downloaded:
            if isActive {
                // Ember, not meadow green: a green line inside an ember-bordered
                // card made the selected state look like two unrelated signals.
                Label("Answering your chats", systemImage: "checkmark.circle.fill")
                    .font(Nomad.body(14, weight: .medium))
                    .foregroundStyle(Nomad.emberPale)
                    .frame(height: 36)
            } else {
                // Tinted rather than solid ember. Three stacked solid bars made
                // the cards you HAVEN'T chosen the loudest thing on the page,
                // which is the wrong way round — the filled treatment belongs
                // to the selected card, and it already has the border and pill.
                Button {
                    modelStore.activeModelID = model.id
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Text("Use this model")
                        .font(Nomad.body(15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .background(Nomad.ember.opacity(0.1), in: Capsule())
                .overlay(Capsule().strokeBorder(Nomad.ember.opacity(0.35), lineWidth: 1))
                .foregroundStyle(Nomad.ember)
            }
        }
    }
}
