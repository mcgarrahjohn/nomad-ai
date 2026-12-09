import Foundation

/// The bundled survival reference. Plain text compiled into the app, so it
/// opens with no connection, no download and no model loaded.
///
/// IMPORTANT — PROVENANCE: this text was written for this app from widely
/// taught first-aid and field-craft practice. It is NOT copied from any
/// manual, and it carries no source citations, because a citation we haven't
/// verified is worse than none. Before shipping, the first-aid articles in
/// particular need review against a current authority — Red Cross and AHA
/// guidance changes, and compression rates, tourniquet use and spinal
/// handling have all moved in the last decade.
///
/// Design rule: the model NEVER paraphrases these. They are shown verbatim and
/// the AI is layered on top for questions. A hallucinated first-aid step is the
/// one failure this app cannot have.
///
/// Size note: all of this is text, which is close to free. ~50 articles is
/// well under 200 KB against a 12 MB basemap — so depth here costs writing and
/// verification time, not download size.
struct Guide: Identifiable, Hashable {
    let id: String
    let title: String
    /// One line, shown under the title — the reason to act.
    let summary: String
    /// Numbered actions, in the order you do them.
    let steps: [String]
    /// Things that get people hurt. Shown in ember under the steps.
    let warnings: [String]
    /// Extra words that should match a search without cluttering the page.
    let keywords: [String]
    /// Where the text came from, shown under the title. Only set on articles
    /// taken from a real published source — never invented. An article with no
    /// source was written for this app and carries no outside authority.
    let source: String?

    init(id: String, title: String, summary: String, steps: [String],
         warnings: [String] = [], keywords: [String] = [], source: String? = nil) {
        self.source = source
        self.id = id
        self.title = title
        self.summary = summary
        self.steps = steps
        self.warnings = warnings
        self.keywords = keywords
    }

    /// Everything the AI gets when you ask about this article.
    var asContext: String {
        var out = "GUIDE: \(title)\n\(summary)\n\nSteps:\n"
        for (i, s) in steps.enumerated() { out += "\(i + 1). \(s)\n" }
        if !warnings.isEmpty {
            out += "\nWarnings:\n"
            for w in warnings { out += "- \(w)\n" }
        }
        return out
    }

    /// Text searched by the keyword search.
    var haystack: String {
        ([title, summary] + steps + warnings + keywords).joined(separator: " ").lowercased()
    }
}

struct GuideCategory: Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String
    let guides: [Guide]
}

enum GuideLibrary {
    /// The six tiles at the top of the tab — the cases where seconds matter.
    static let emergencyIDs = ["bleeding", "cpr", "choking", "anaphylaxis", "hypothermia", "shock"]

    static var emergencies: [Guide] {
        emergencyIDs.compactMap { id in all.first { $0.id == id } }
    }

    static var all: [Guide] { categories.flatMap(\.guides) }

    static func guide(_ id: String) -> Guide? { all.first { $0.id == id } }

    /// Keyword search: every word you typed has to appear somewhere in the
    /// article. No embeddings needed, so it works with nothing downloaded.
    static func search(_ query: String) -> [Guide] {
        let words = query.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 1 }
        guard !words.isEmpty else { return [] }
        return all.filter { guide in
            let hay = guide.haystack
            return words.allSatisfy { hay.contains($0) }
        }
    }

    /// Ordered by how urgently you're likely to need them.
    static let categories: [GuideCategory] = [
        GuideCategory(id: "firstaid", title: "First Aid", icon: "cross.case.fill",
                      guides: GuideContent.firstAid),
        GuideCategory(id: "cold", title: "Cold & Heat", icon: "thermometer.medium",
                      guides: GuideContent.coldAndHeat),
        GuideCategory(id: "water", title: "Water", icon: "drop.fill",
                      guides: GuideContent.water),
        GuideCategory(id: "fire", title: "Fire", icon: "flame.fill",
                      guides: GuideContent.fire),
        GuideCategory(id: "shelter", title: "Shelter", icon: "tent.fill",
                      guides: GuideContent.shelter),
        GuideCategory(id: "navigation", title: "Navigation", icon: "location.north.line.fill",
                      guides: GuideContent.navigation),
        GuideCategory(id: "signalling", title: "Signalling & Rescue", icon: "dot.radiowaves.left.and.right",
                      guides: GuideContent.signalling),
        GuideCategory(id: "food", title: "Food", icon: "leaf.fill",
                      guides: GuideContent.food),
        GuideCategory(id: "weather", title: "Weather & Hazards", icon: "cloud.bolt.rain.fill",
                      guides: GuideContent.weather),
        GuideCategory(id: "animals", title: "Animals & Bites", icon: "pawprint.fill",
                      guides: GuideContent.animals),
        GuideCategory(id: "home", title: "Blackout & Disaster", icon: "house.fill",
                      guides: GuideContent.home)
    ]
}

/// Content lives in GuideContent+*.swift, split by area so each file stays
/// readable and reviewable on its own.
enum GuideContent {}
