import SwiftUI
import UIKit

/// The US Army Survival Manual, bundled whole and verbatim.
///
/// FM 21-76 is a United States Government work and therefore not subject to
/// copyright (17 USC 105), so it can be carried in full and quoted exactly —
/// no paraphrasing, no licence, no attribution obligation beyond honesty about
/// what it is. 233 pages comes to under half a megabyte, which against a 35 MB
/// basemap is nothing.
///
/// This is deliberately separate from the app's own guides. Those are short
/// action lists written for speed; this is the source document, with the
/// numbers in it — "you should drink 14 to 30 liters of water per day" in an
/// arid climate, which no summary of mine was ever going to contain.
struct Manual: Decodable {
    struct Chapter: Decodable, Identifiable {
        let number: Int
        let title: String
        let sections: [Section]
        var id: Int { number }
    }

    struct Section: Decodable, Identifiable, Hashable {
        let heading: String
        let text: String
        /// Figure images bundled with the app, shown after the text. These are
        /// the manual's own diagrams — knots, shelters, traps, snares — which
        /// are the part no amount of prose replaces.
        var figures: [String] = []
        var id: String { heading + String(text.prefix(24)) }
    }

    let title: String
    let designation: String
    /// Says plainly that this edition has been superseded. Shown in the app.
    let note: String
    let chapters: [Chapter]

    private static func load(_ resource: String) -> Manual? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "json"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              let decoded = try? JSONDecoder().decode(Manual.self, from: data)
        else { return nil }
        return decoded
    }

    /// Survival — field craft, shelter, water, fire, navigation.
    static let shared: Manual? = load("fm21-76")
    /// First Aid — the authority the app's own medical articles lack.
    static let firstAid: Manual? = load("tc4-02-1")

    static var all: [Manual] { [shared, firstAid].compactMap { $0 } }

    /// Each manual gets its own icon — they were all showing the same closed
    /// book, which made two very different documents look interchangeable.
    var icon: String {
        switch designation {
        case "TC 4-02.1": return "cross.case.fill"
        case "FM 21-76":  return "tent.fill"
        default:          return "book.closed.fill"
        }
    }

    /// Sections whose heading or body contains every word typed. Used by the
    /// Guides search and by the field_guide tool, so the model can answer from
    /// the manual's own words rather than a summary of them.
    func search(_ query: String, limit: Int = 12) -> [(chapter: Chapter, section: Section)] {
        let words = query.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 2 }
        guard !words.isEmpty else { return [] }

        var out: [(chapter: Chapter, section: Section)] = []
        for chapter in chapters {
            for section in chapter.sections {
                let hay = (section.heading + " " + section.text).lowercased()
                if words.allSatisfy({ hay.contains($0) }) {
                    out.append((chapter, section))
                    if out.count >= limit { return out }
                }
            }
        }
        return out
    }
}

// MARK: - Reading it

struct ManualView: View {
    let manual: Manual

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Same header card as a guide article: what this is, that it
                // works offline, and how much of it there is.
                NomadPageHeader(
                    title: manual.title,
                    summary: manual.note,
                    metaIcon: manual.icon,
                    metaText: "\(manual.designation) · \(manual.chapters.count) chapters"
                ) {
                    NomadBadge(text: "100% OFFLINE", tint: Nomad.glacial)
                }

                NomadSectionLabel(text: "CONTENTS",
                                  trailing: "\(manual.chapters.count) CHAPTERS")
                    .padding(.top, 4)

                VStack(spacing: 0) {
                    ForEach(manual.chapters) { chapter in
                        NavigationLink {
                            ManualChapterView(chapter: chapter)
                        } label: {
                            HStack(spacing: 12) {
                                Text("\(chapter.number)")
                                    .font(Nomad.label(12, weight: .semibold))
                                    .foregroundStyle(Nomad.ember)
                                    .frame(width: 26, height: 26)
                                    .background(Nomad.ember.opacity(0.12), in: Circle())
                                Text(chapter.title)
                                    .font(Nomad.body(15, weight: .medium))
                                    .foregroundStyle(Nomad.ink)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 8)
                                Text("\(chapter.sections.count)")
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
                        if chapter.id != manual.chapters.last?.id {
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
        .navigationTitle(manual.designation)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ManualChapterView: View {
    let chapter: Manual.Chapter

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Opens like every other reading screen — the chapter used to
                // start with a bare label and a line of text, which read as
                // though the design had not reached it.
                NomadPageHeader(
                    title: chapter.title,
                    metaIcon: "list.bullet",
                    metaText: "\(chapter.sections.count) section\(chapter.sections.count == 1 ? "" : "s")"
                ) {
                    NomadBadge(text: "CHAPTER \(chapter.number)", tint: Nomad.glacial, icon: nil)
                }

                // A card per section. The manual is long, and an unbroken
                // column of prose gives the eye nowhere to rest or return to;
                // a card per section turns it into something you can scan.
                ForEach(chapter.sections) { section in
                    VStack(alignment: .leading, spacing: 12) {
                        // headline, not label: Nomad.label is the MONOSPACED
                        // telemetry style for chips like "POSITION". Using it
                        // for prose headings made them small and odd.
                        Text(section.heading)
                            .font(Nomad.headlineSM)
                            .foregroundStyle(Nomad.ink)
                        // Verbatim. No paraphrase, no trimming — the point of
                        // carrying the manual is that it says what it says.
                        // Laid out block by block so the manual's own bullets
                        // and lists read as lists, not as one wall of prose.
                        ForEach(Array(ManualBlock.parse(section.text).enumerated()), id: \.offset) { _, block in
                            block.view
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nomadCard()
                }
            }
            .padding(16)
            .padding(.bottom, 16)
        }
        .background(Nomad.canvas)
        .navigationTitle("Chapter \(chapter.number)")
        .navigationBarTitleDisplayMode(.inline)
    }
}


/// One piece of the manual's layout — a paragraph, or an item in a list.
enum ManualBlock {
    case paragraph(String)
    case bullet(String)
    case numbered(String, String)
    /// A diagram from the manual, placed where the text refers to it.
    case figure(String)

    /// Splits reflowed manual text back into its visual structure. The source
    /// marks list items with • or a number; everything else is prose.
    static func parse(_ text: String) -> [ManualBlock] {
        var out: [ManualBlock] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let s = line.trimmingCharacters(in: .whitespaces)
            guard !s.isEmpty else { continue }
            if s.hasPrefix("[[FIG:") && s.hasSuffix("]]") {
                out.append(.figure(String(s.dropFirst(6).dropLast(2))))
            } else if s.hasPrefix("•") || s.hasPrefix("-") || s.hasPrefix("–") || s.hasPrefix("*") {
                out.append(.bullet(String(s.dropFirst()).trimmingCharacters(in: .whitespaces)))
            } else if let match = s.range(of: #"^\(?\d+[.)]\s"#, options: .regularExpression) {
                let marker = s[match].trimmingCharacters(in: .whitespaces)
                out.append(.numbered(marker, String(s[match.upperBound...])))
            } else {
                out.append(.paragraph(s))
            }
        }
        return out
    }

    @ViewBuilder
    var view: some View {
        switch self {
        case .paragraph(let text):
            Text(text)
                .font(Nomad.bodyLG)
                .lineSpacing(5)
                .foregroundStyle(Nomad.ink)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        case .bullet(let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("•")
                    .font(Nomad.body(17))
                    .foregroundStyle(Nomad.ember)
                Text(text)
                    .font(Nomad.body(17))
                    .lineSpacing(4)
                    .foregroundStyle(Nomad.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .padding(.leading, 4)
        case .figure(let name):
            if let ui = UIImage(named: name) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .background(Color.white)   // black line art needs white, both themes
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Nomad.hairline))
                    .padding(.vertical, 6)
            }
        case .numbered(let marker, let text):
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(marker)
                    .font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Nomad.ember)
                Text(text)
                    .font(Nomad.body(17))
                    .lineSpacing(4)
                    .foregroundStyle(Nomad.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .padding(.leading, 4)
        }
    }
}
