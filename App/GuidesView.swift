import SwiftUI

extension Notification.Name {
    /// Guides asks the tab bar to switch to Chat after attaching an article.
    static let openChat = Notification.Name("openChat")
}

#if DEBUG
/// A screen `--open-guide <target>` can push straight to. Debug only: it
/// exists so the index screens can be screenshotted from the command line
/// during a design pass, and it compiles out of release builds.
enum ScreenshotRoute: Hashable {
    case category(String)
    case source(String)
    case manual(String)
    case chapter(Int)

    init?(_ target: String) {
        let value = String(target.drop(while: { $0 != ":" }).dropFirst())
        if target.hasPrefix("category:") { self = .category(value) }
        else if target.hasPrefix("source:") { self = .source(value) }
        else if target.hasPrefix("manual:") { self = .manual(value) }
        else if target.hasPrefix("chapter:"), let n = Int(value) { self = .chapter(n) }
        else { return nil }
    }

    @ViewBuilder var view: some View {
        switch self {
        case .manual(let designation):
            if let manual = Manual.all.first(where: { $0.designation.contains(designation) }) {
                ManualView(manual: manual)
            }
        case .category(let id):
            if let category = GuideLibrary.categories.first(where: { $0.id == id }) {
                GuideCategoryView(category: category)
            }
        case .source(let name):
            if let group = GovDocs.shared?.bySource.first(where: { $0.source.contains(name) }) {
                GovSourceView(source: group.source, docs: group.docs)
            }
        case .chapter(let number):
            if let manual = Manual.firstAid,
               let chapter = manual.chapters.first(where: { $0.number == number }) {
                ManualChapterView(chapter: chapter)
            }
        }
    }
}
#endif

/// The survival reference. Built emergency-first: in a real emergency nobody
/// browses, so the six cases where seconds matter sit at the top as one-tap
/// tiles and everything else lives below.
struct GuidesView: View {
    @EnvironmentObject var chatStore: ChatStore
    @State private var query = ""
    /// Which topic's articles are shown. Empty until the first layout, when
    /// it resolves to the largest category.
    @State private var topic = ""
    @State private var path = NavigationPath()
    /// Only ever set by `--focus-search`, below.
    @FocusState private var searchFocused: Bool

    private var results: [Guide] { GuideLibrary.search(query) }
    private var searching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                NomadHeader(status: "OFFLINE LIBRARY")
                ScrollView {
                    VStack(spacing: 18) {
                        searchField
                        if searching {
                            searchResults
                        } else {
                            emergencySection
                            topicBar
                            // A topic hides the manuals: they aren't
                            // categorised — FM 21-76 is water AND fire AND
                            // shelter — so the only honest thing a chip can do
                            // to them is show or hide them, and when you've
                            // asked for one subject eight whole manuals are in
                            // the way.
                            if topic.isEmpty { officialSection }
                            browseSection
                            footer
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
            }
            .background(Nomad.canvas)
            .navigationBarHidden(true)
            .scrollDismissesKeyboard(.immediately)
            .tint(Nomad.ember)
            .navigationDestination(for: Guide.self) { GuideDetailView(guide: $0) }
            #if DEBUG
            .navigationDestination(for: ScreenshotRoute.self) { $0.view }
            // `--open-guide` pushes straight into a screen so a design pass can
            // be screenshotted; a simulator can't be tapped from a script. With
            // no value it opens the first emergency article; `category:<id>`,
            // `source:<name>` and `chapter:<number>` open the three index
            // screens that are otherwise two taps deep.
            // `--focus-search` raises the keyboard on launch. Layout that
            // only goes wrong WITH a keyboard up — the tab bar landing on the
            // search field — cannot be screenshotted from a script otherwise.
            .onAppear {
                if ProcessInfo.processInfo.arguments.contains("--focus-search") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { searchFocused = true }
                }
                let args = ProcessInfo.processInfo.arguments
                guard let i = args.firstIndex(of: "--open-guide"), path.isEmpty else { return }
                let target = i + 1 < args.count ? args[i + 1] : ""
                if let route = ScreenshotRoute(target) {
                    path.append(route)
                } else if let first = GuideLibrary.emergencies.first {
                    path.append(first)
                }
            }
            #endif
        }
    }

    // MARK: Topics

    /// The horizontal topic chips. Filtering here rather than navigating into a
    /// category keeps the whole library one screen deep.
    private var topicBar: some View {
        let items: [(value: String, title: String)] =
            [(value: "", title: "All")] + topics.map { (value: $0.id, title: $0.title) }
        return NomadChipBar(items: items, selection: $topic)
            .padding(.horizontal, -16)
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 10) {
            // Slate rather than faint — see the matching note in MapDownloads.
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Nomad.slate)
            // Drawn as our own overlay rather than passed as the TextField's
            // title, because SwiftUI renders a placeholder in its own tertiary
            // grey and gives no way to colour it — which left the words far
            // dimmer than the magnifying glass sitting next to them.
            TextField("", text: $query)
                .font(Nomad.bodyMD)
                .autocorrectionDisabled()
                .focused($searchFocused)
                .overlay(alignment: .leading) {
                    if query.isEmpty {
                        Text("Search survival manuals, knots, first aid…")
                            .font(Nomad.bodyMD)
                            .foregroundStyle(Nomad.slate)
                            .lineLimit(1)
                            .allowsHitTesting(false)
                    }
                }
            if searching {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Nomad.faint)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        // The design's input: a VISIBLE pale-blue keyline and a small shadow,
        // not a floating card. That edge is what makes it read as something
        // you type into.
        .background(Nomad.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Nomad.keyline, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.04), radius: 2, x: 0, y: 1)
    }

    private var searchResults: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(results.isEmpty ? "NO MATCHES" : "\(results.count) RESULT\(results.count == 1 ? "" : "S")")
            if results.isEmpty {
                Text("Nothing matched every word. Try fewer words, or a plainer one — \"bleeding\" rather than \"haemorrhaging\".")
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.slate)
                    .padding(.vertical, 4)
            }
            ForEach(results) { guide in
                NavigationLink {
                    GuideDetailView(guide: guide)
                } label: {
                    row(guide)
                }
                .buttonStyle(.plain)
                if guide.id != results.last?.id { NomadDivider() }
            }

            // The manual is searched too — it holds far more detail than the
            // app's own articles, and it's the part with the real numbers.
            let fromGov = GovDocs.shared?.search(query) ?? []
            if !fromGov.isEmpty {
                NomadDivider().padding(.vertical, 4)
                Text("IN OFFICIAL GUIDANCE")
                    .font(Nomad.label(10)).tracking(1.5)
                    .foregroundStyle(Nomad.meadow)
                ForEach(Array(fromGov.enumerated()), id: \.offset) { _, hit in
                    NavigationLink {
                        GovDocView(doc: hit.doc)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(hit.section.heading == "Overview" ? hit.doc.title : hit.section.heading)
                                .font(Nomad.body(15, weight: .semibold))
                                .foregroundStyle(Nomad.ink)
                            Text("\(hit.doc.source) · \(hit.doc.title)")
                                .font(Nomad.bodySM)
                                .foregroundStyle(Nomad.slate)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            let fromManual = Manual.all.flatMap { m in m.search(query).map { (m, $0.chapter, $0.section) } }
            if !fromManual.isEmpty {
                NomadDivider().padding(.vertical, 4)
                Text("IN THE FIELD MANUAL")
                    .font(Nomad.label(10)).tracking(1.5)
                    .foregroundStyle(Nomad.ember)
                ForEach(Array(fromManual.enumerated()), id: \.offset) { _, hit in
                    NavigationLink {
                        ManualChapterView(chapter: hit.1)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(hit.2.heading)
                                .font(Nomad.body(15, weight: .semibold))
                                .foregroundStyle(Nomad.ink)
                            Text("\(hit.0.designation) · \(hit.1.title)")
                                .font(Nomad.bodySM)
                                .foregroundStyle(Nomad.slate)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Nomad.card, in: RoundedRectangle(cornerRadius: Nomad.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Nomad.cardRadius).strokeBorder(Nomad.hairline))
    }

    private func row(_ guide: Guide) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(guide.title)
                    .font(Nomad.body(15, weight: .semibold))
                    .foregroundStyle(Nomad.ink)
                Text(guide.summary)
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.slate)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Nomad.faint)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    // MARK: Emergencies

    /// The article featured in the dark card.
    ///
    /// The longest-titled emergency, so the headline fills two lines and the
    /// card carries the weight the design gives it. They are all one tap from
    /// First Aid and from search, so which one leads is a presentation choice
    /// rather than a clinical one.
    private var featured: Guide? {
        GuideLibrary.emergencies.max { $0.title.count < $1.title.count }
    }

    private var emergencySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // The dark hero. One near-black surface in a page of white cards,
            // so the thing you need when seconds matter is the thing your eye
            // lands on first.
            if let first = featured {
                NavigationLink {
                    GuideDetailView(guide: first)
                } label: {
                    // Centred, not top-aligned: the design's own markup is
                    // `flex items-center`, so the button sits against the
                    // middle of the text block rather than lining up with the
                    // first label.
                    HStack(alignment: .center, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Circle().fill(Nomad.ember).frame(width: 7, height: 7)
                                Text("RAPID PROTOCOL")
                                    .font(Nomad.labelSM)
                                    .tracking(Nomad.labelSMTracking)
                                    // Pale ember, not full strength: the dot
                                    // carries the colour, the words carry the
                                    // reading.
                                    .foregroundStyle(Nomad.emberPale)
                            }
                            Text(first.title)
                                .font(Nomad.headlineSM)
                                .foregroundStyle(Nomad.onInverse)
                                .multilineTextAlignment(.leading)
                                // Wraps to two lines when the title is long,
                                // but does NOT reserve the second line — that
                                // left a visible hole under a short title.
                                // The card's height comes from the summary
                                // below, which always holds two lines.
                                .lineLimit(2)
                            Text(first.summary)
                                .font(Nomad.bodySM)
                                .foregroundStyle(Nomad.onInverse.opacity(0.75))
                                .multilineTextAlignment(.leading)
                                .lineLimit(2, reservesSpace: true)
                        }
                        Spacer(minLength: 8)
                        Text("OPEN GUIDE")
                            .font(Nomad.labelSM)
                            .tracking(Nomad.labelSMTracking)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(Nomad.ember, in: Capsule())
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nomadCard(fill: Nomad.inverse)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

        }
    }

    // MARK: Official sources

    /// The whole Army manual, carried verbatim. Set apart from the app's own
    /// guides on purpose: those are short action lists, this is the source
    /// document with the real numbers in it.
    private var officialSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            NomadSectionLabel(text: "FIELD MANUALS",
                              trailing: "\(officialEntries.count) SOURCES STORED")

            // Ordered by how much is in each, biggest first, so the list
            // leads with the sources that carry the most. Manuals and web
            // publishers interleave rather than sitting in separate blocks —
            // what matters to someone looking is size, not format.
            ForEach(officialEntries, id: \.id) { entry in
                NavigationLink {
                    entry.destination
                } label: {
                    officialRow(icon: entry.icon, title: entry.title,
                                detail: entry.detail, tag: entry.tag,
                                count: entry.countLabel)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// One entry per source, whether it's a bundled manual or a set of
    /// published web documents.
    private struct OfficialEntry: Identifiable {
        let id: String
        let title: String
        let detail: String
        let icon: String
        let count: Int
        let tag: String
        let countLabel: String
        let destination: AnyView
    }

    private var officialEntries: [OfficialEntry] {
        var entries: [OfficialEntry] = []

        for manual in Manual.all {
            entries.append(OfficialEntry(
                id: manual.designation,
                title: manual.title,
                detail: "\(manual.designation), reproduced complete and word for word.",
                icon: manual.icon,
                count: manual.chapters.count,
                tag: manual.designation == "TC 4-02.1" ? "Medical" : "Survival",
                countLabel: "\(manual.chapters.count) chapters",
                destination: AnyView(ManualView(manual: manual))))
        }

        for group in GovDocs.shared?.bySource ?? [] {
            entries.append(OfficialEntry(
                id: group.source,
                title: group.source,
                detail: "Published guidance, reproduced in full.",
                icon: GovDocs.icon(for: group.source),
                count: group.docs.count,
                tag: "Official",
                countLabel: "\(group.docs.count) topic\(group.docs.count == 1 ? "" : "s")",
                destination: AnyView(GovSourceView(source: group.source, docs: group.docs))))
        }

        return entries.sorted { $0.count > $1.count }
    }

    /// Each tag carries its own colour, as the design does — medical in the
    /// alert pink, survival in glacial blue, published sources in meadow. One
    /// colour for all of them made the tags decorative rather than informative.
    private static func tagStyle(_ tag: String) -> (fill: Color, ink: Color) {
        switch tag {
        case "Medical":  return (Nomad.alertFill, Nomad.onAlert)
        case "Survival": return (Nomad.glacial.opacity(0.15), Nomad.glacial)
        default:         return (Nomad.meadow.opacity(0.15), Nomad.meadow)
        }
    }

    /// A source card, in the design's shape: a category tag, a "stored" mark,
    /// a Space Grotesk title, the description, then a hairline and a READ row.
    private func officialRow(icon: String, title: String, detail: String,
                             tag: String, count: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                let style = Self.tagStyle(tag)
                Text(tag.uppercased())
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(style.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(style.fill, in: Capsule())
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 11))
                    Text("Stored")
                        .font(Nomad.body(12, weight: .medium))
                }
                .foregroundStyle(Nomad.meadow)
            }

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 18))
                    .foregroundStyle(Nomad.ember)
                Text(title)
                    .font(Nomad.headlineSM)
                    .foregroundStyle(Nomad.ink)
                    .multilineTextAlignment(.leading)
            }

            Text(detail)
                .font(Nomad.bodySM)
                .foregroundStyle(Nomad.slate)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            NomadDivider()

            HStack {
                Text(count)
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
                Spacer()
                HStack(spacing: 5) {
                    Text("READ")
                        .font(Nomad.labelMD)
                        .tracking(Nomad.labelMDTracking)
                    Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(Nomad.ember)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nomadCard()
        .contentShape(Rectangle())
    }

    // MARK: Browse

    /// Categories biggest first, which is also the order they appear in the
    /// chip bar. Sorting by size rather than by a hand-kept order means the
    /// list stays honest as articles are added.
    private var topics: [GuideCategory] {
        GuideLibrary.categories
            .filter { $0.id != "official" }
            .sorted { $0.guides.count > $1.guides.count }
    }

    /// The articles shown under the chips. Empty topic means All — every
    /// quick guide, de-duplicated in case one ever sits in two categories.
    private var shownGuides: [Guide] {
        if topic.isEmpty {
            // Alphabetical, NOT category order. Concatenating the categories
            // put the whole First Aid block at the top, so "All" opened with
            // a dozen first-aid articles and read as though the chip hadn't
            // changed anything. A–Z is obviously everything.
            var seen = Set<String>()
            return topics.flatMap(\.guides)
                .filter { seen.insert($0.id).inserted }
                .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        }
        // Within a category the authored order is deliberate — most urgent
        // first — so it is left alone.
        return topics.first { $0.id == topic }?.guides ?? []
    }

    private var browseSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            NomadSectionLabel(text: "QUICK GUIDES",
                              trailing: topic.isEmpty
                                        ? "\(GuideLibrary.all.count) ARTICLES"
                                        : "\(shownGuides.count) ARTICLES")
            // ALL shows the categories, so the library can still be browsed by
            // subject and each one opened on its own screen. Picking a chip
            // shows that category's articles directly. Replacing the category
            // list with the chips lost a way in that people were using.
            if topic.isEmpty {
                VStack(spacing: 0) {
                    ForEach(topics) { category in
                        NavigationLink {
                            GuideCategoryView(category: category)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: category.icon)
                                    .font(.system(size: 16))
                                    .foregroundStyle(Nomad.ember)
                                    .frame(width: 26)
                                Text(category.title)
                                    .font(Nomad.body(16, weight: .medium))
                                    .foregroundStyle(Nomad.ink)
                                Spacer()
                                Text("\(category.guides.count)")
                                    .font(Nomad.labelSM)
                                    .foregroundStyle(Nomad.faint)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Nomad.faint)
                            }
                            .padding(.vertical, 13)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if category.id != topics.last?.id {
                            NomadDivider()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .nomadCard()
            } else if !shownGuides.isEmpty {
                VStack(spacing: 0) {
                    ForEach(shownGuides) { guide in
                        NavigationLink(value: guide) {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(guide.title)
                                        .font(Nomad.body(15, weight: .semibold))
                                        .foregroundStyle(Nomad.ink)
                                        .multilineTextAlignment(.leading)
                                    Text(guide.summary)
                                        .font(Nomad.bodySM)
                                        .foregroundStyle(Nomad.slate)
                                        .multilineTextAlignment(.leading)
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Nomad.faint)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if guide.id != shownGuides.last?.id {
                            NomadDivider()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .nomadCard()
            }
        }
    }

    private var footer: some View {
        Text("All \(GuideLibrary.all.count) guides and the complete field manual are stored inside the app. They work with no connection, no download and no model loaded.")
            .font(Nomad.bodySM)
            .foregroundStyle(Nomad.faint)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.top, 4)
    }

    /// Kept as a thin wrapper so the search results read identically to every
    /// other section label in the app.
    private func sectionLabel(_ text: String) -> some View {
        NomadSectionLabel(text: text)
    }
}

/// One category's articles.
struct GuideCategoryView: View {
    let category: GuideCategory

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NomadPageHeader(
                    title: category.title,
                    metaIcon: category.icon,
                    metaText: "\(category.guides.count) guide\(category.guides.count == 1 ? "" : "s")"
                ) {
                    NomadBadge(text: "100% OFFLINE", tint: Nomad.glacial)
                }

                NomadSectionLabel(text: "ARTICLES",
                                  trailing: "\(category.guides.count) TOTAL")
                    .padding(.top, 4)

                VStack(spacing: 0) {
                    ForEach(category.guides) { guide in
                        NavigationLink {
                            GuideDetailView(guide: guide)
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(guide.title)
                                        .font(Nomad.body(15, weight: .medium))
                                        .foregroundStyle(Nomad.ink)
                                        .multilineTextAlignment(.leading)
                                    Text(guide.summary)
                                        .font(Nomad.bodySM)
                                        .foregroundStyle(Nomad.slate)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Nomad.faint)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if guide.id != category.guides.last?.id {
                            NomadDivider()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .nomadCard()
            }
            .padding(16)
            .padding(.bottom, 16)
        }
        .background(Nomad.canvas)
        .navigationTitle("Quick Guides")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// An article. Big type, numbered steps, imperative voice — meant to be read
/// once, fast, possibly one-handed.
struct GuideDetailView: View {
    let guide: Guide
    @EnvironmentObject var chatStore: ChatStore
    @EnvironmentObject var modelStore: ModelStore
    @Environment(\.dismiss) private var dismiss

    /// What kind of article this is. `Guide` has no category field — the
    /// grouping lives in `GuideLibrary.categories` — so it is looked up, with
    /// the six emergencies labelled CRITICAL rather than by their section.
    private var categoryName: String {
        if GuideLibrary.emergencies.contains(where: { $0.id == guide.id }) { return "Critical" }
        return GuideLibrary.categories
            .first { $0.guides.contains(where: { $0.id == guide.id }) }?.title
            ?? "Field Guide"
    }

    /// Roughly how long this takes to read, at ~200 words a minute. Honest
    /// rather than precise: the point is "this is short" before someone
    /// commits to reading it with cold hands.
    private var minutes: Int {
        let words = (guide.summary + " " + guide.steps.joined(separator: " ")
                     + " " + guide.warnings.joined(separator: " "))
            .split(whereSeparator: \.isWhitespace).count
        return max(1, Int((Double(words) / 200).rounded(.up)))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                if !guide.warnings.isEmpty { warningBlock }
                if !guide.steps.isEmpty {
                    NomadSectionLabel(text: "FIELD PROTOCOL",
                                      trailing: "\(guide.steps.count) STEP\(guide.steps.count == 1 ? "" : "S")")
                        .padding(.top, 4)
                    ForEach(Array(guide.steps.enumerated()), id: \.offset) { i, step in
                        stepCard(number: i + 1, text: step)
                    }
                }
                askButton
                provenance
            }
            .padding(16)
            .padding(.bottom, 16)
        }
        .background(Nomad.canvas)
        .navigationTitle(categoryName)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Header

    /// Everything you need before deciding to read: what kind of thing this is,
    /// that it works with no signal, the title, the one-line summary, and how
    /// long it will take.
    private var headerCard: some View {
        NomadPageHeader(
            title: guide.title,
            titleSize: 30,
            summary: guide.summary,
            metaIcon: "clock",
            metaText: metaLine
        ) {
            NomadBadge(text: categoryName.uppercased(),
                       tint: Nomad.onAlert,
                       fill: Nomad.alertFill,
                       icon: nil)
            NomadBadge(text: "100% OFFLINE", tint: Nomad.glacial)
        }
    }

    private var metaLine: String {
        var parts: [String] = []
        if !guide.steps.isEmpty { parts.append("\(guide.steps.count) steps") }
        parts.append("\(minutes) min read")
        // Deliberately short: the source is already stated in full at the foot
        // of the article, and a third clause here wrapped onto a second line.
        return parts.joined(separator: " · ")
    }

    // MARK: Blocks

    /// ONE warning block, however many warnings there are.
    ///
    /// Each warning used to get its own pink card. Severe Bleeding has four, so
    /// the article opened with a wall of pink that pushed the actual steps off
    /// the screen — and when everything is alarming, nothing is. They are
    /// grouped under a single heading instead.
    private var warningBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13))
                Text("DO NOT")
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
            }
            .foregroundStyle(Nomad.onAlert)

            ForEach(Array(guide.warnings.enumerated()), id: \.offset) { i, warning in
                if i > 0 { Rectangle().fill(Nomad.onAlert.opacity(0.2)).frame(height: 1) }
                Text(warning)
                    .font(Nomad.bodyMD)
                    .foregroundStyle(Nomad.onAlert)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Nomad.alertFill,
                    in: RoundedRectangle(cornerRadius: Nomad.cardRadius, style: .continuous))
    }

    /// One card per step. A numbered list is cheaper to build and much harder
    /// to follow with one hand in bad light: a card per step gives each one a
    /// clear beginning and end, and a place for the eye to return to.
    private func stepCard(number: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(Nomad.body(14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Nomad.ember, in: Circle())
            Text(text)
                .font(Nomad.bodyMD)
                .foregroundStyle(Nomad.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nomadCard()
    }

    private var askButton: some View {
        Button {
            chatStore.newChat()
            chatStore.pendingGuide = (guide.title, guide.asContext)
            NotificationCenter.default.post(name: .openChat, object: nil)
            dismiss()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles").font(.system(size: 15, weight: .semibold))
                Text("Ask Nomad AI About This")
                    .font(Nomad.body(16, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
        }
        .background(Nomad.ember, in: Capsule())
        .foregroundStyle(.white)
        .padding(.top, 4)
    }

    private var provenance: some View {
        Text(guide.source == nil
             ? "Written for this app from standard field practice — no outside source. It is a reference, not a substitute for trained medical help; get professional care whenever it is reachable."
             : "Quoted from a published public-domain source. It is a reference, not a substitute for trained help.")
            .font(Nomad.bodySM)
            .foregroundStyle(Nomad.faint)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
    }
}
