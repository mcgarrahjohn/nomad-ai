import SwiftUI

/// Published US Government preparedness guidance, carried whole.
///
/// These are public-domain works (17 USC 105), so the honest thing is to ship
/// the page as published rather than a digest of it. An earlier version of this
/// squeezed each topic into the app's own steps-and-warnings format, which read
/// as authoritative while quietly being my summary. These are the documents.
///
/// CDC is absent on purpose: their CDN refuses automated requests (403), and a
/// digest fetched another way would defeat the point.
struct GovDocs: Decodable {
    struct Document: Decodable, Identifiable {
        let title: String
        /// "Ready.gov (FEMA)", "National Weather Service".
        let source: String
        let url: String
        let sections: [Section]
        var id: String { source + title }

        var words: Int {
            sections.reduce(0) { $0 + $1.text.split(separator: " ").count }
        }
    }

    struct Section: Decodable, Identifiable, Hashable {
        let heading: String
        let text: String
        var id: String { heading + String(text.prefix(24)) }
    }

    let documents: [Document]

    static let shared: GovDocs? = {
        guard let url = Bundle.main.url(forResource: "govdocs", withExtension: "json"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let decoded = try? JSONDecoder().decode(GovDocs.self, from: data)
        else { return nil }
        return decoded
    }()

    /// An icon per publisher, so the list reads as distinct bodies rather
    /// than one undifferentiated pile of government PDFs.
    static func icon(for source: String) -> String {
        switch source {
        case let s where s.contains("FEMA"):        return "shield.lefthalf.filled"
        case let s where s.contains("Weather"):     return "cloud.sun.rain.fill"
        case let s where s.contains("MedlinePlus"): return "heart.text.square.fill"
        case let s where s.contains("Park"):        return "tree.fill"
        case let s where s.contains("Protection"):  return "drop.fill"
        default:                                    return "checkmark.seal.fill"
        }
    }

    /// Grouped for display, so FEMA and the Weather Service don't interleave.
    var bySource: [(source: String, docs: [Document])] {
        let groups = Dictionary(grouping: documents, by: \.source)
        return groups.keys.sorted().map { (source: $0, docs: groups[$0] ?? []) }
    }

    func search(_ query: String, limit: Int = 10) -> [(doc: Document, section: Section)] {
        let words = query.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init).filter { $0.count > 2 }
        guard !words.isEmpty else { return [] }
        var out: [(doc: Document, section: Section)] = []
        for doc in documents {
            for section in doc.sections {
                let hay = (doc.title + " " + section.heading + " " + section.text).lowercased()
                if words.allSatisfy({ hay.contains($0) }) {
                    out.append((doc, section))
                    if out.count >= limit { return out }
                }
            }
        }
        return out
    }
}

struct GovDocView: View {
    let doc: GovDocs.Document

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Header card, matching a guide article: who published it, the
                // title, and that it is here in full.
                NomadPageHeader(
                    title: doc.title,
                    metaIcon: GovDocs.icon(for: doc.source),
                    metaText: doc.source
                ) {
                    NomadBadge(text: "REPRODUCED IN FULL",
                               tint: Nomad.meadow,
                               fill: Nomad.meadow.opacity(0.14))
                }

                ForEach(doc.sections) { section in
                    VStack(alignment: .leading, spacing: 12) {
                        if section.heading != "Overview" {
                            Text(section.heading)
                                .font(Nomad.headlineSM)
                                .foregroundStyle(Nomad.ink)
                        }
                        // Reuses the manual's block layout, so bullets and
                        // paragraphs look the same wherever they came from.
                        ForEach(Array(ManualBlock.parse(section.text).enumerated()), id: \.offset) { _, block in
                            block.view
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nomadCard()
                }

                Text("Published by \(doc.source) and reproduced here as written.\n\(doc.url)")
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.faint)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(16)
            .padding(.bottom, 16)
        }
        .background(Nomad.canvas)
        .navigationTitle(doc.source)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GovSourceView: View {
    let source: String
    let docs: [GovDocs.Document]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NomadPageHeader(
                    title: source,
                    summary: "Published guidance, carried in full and readable with no signal.",
                    metaIcon: GovDocs.icon(for: source),
                    metaText: "\(docs.count) topic\(docs.count == 1 ? "" : "s")"
                ) {
                    NomadBadge(text: "OFFICIAL SOURCE",
                               tint: Nomad.meadow,
                               fill: Nomad.meadow.opacity(0.14))
                }

                NomadSectionLabel(text: "TOPICS",
                                  trailing: "\(docs.count) TOPIC\(docs.count == 1 ? "" : "S")")
                    .padding(.top, 4)

                VStack(spacing: 0) {
                    ForEach(docs) { doc in
                        NavigationLink {
                            GovDocView(doc: doc)
                        } label: {
                            HStack(spacing: 12) {
                                Text(doc.title)
                                    .font(Nomad.body(15, weight: .medium))
                                    .foregroundStyle(Nomad.ink)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Text("\(doc.sections.count)")
                                    .font(Nomad.labelSM)
                                    .foregroundStyle(Nomad.faint)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Nomad.faint)
                            }
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if doc.id != docs.last?.id { NomadDivider() }
                    }
                }
                .padding(.horizontal, 16)
                .nomadCard()
            }
            .padding(16)
            .padding(.bottom, 16)
        }
        .background(Nomad.canvas)
        // Not the source name — the header card already says it, and the two
        // together read as the title printed twice.
        .navigationTitle("Official Guidance")
        .navigationBarTitleDisplayMode(.inline)
    }
}
