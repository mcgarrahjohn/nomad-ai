import SwiftUI

/// The tools a chat model may call. Each can be switched on or off;
/// the chosen set is remembered and will drive tool-calling as each
/// tool's implementation lands.
enum NomadTool: String, CaseIterable, Identifiable {
    case webSearch, calculator, dateTime, deviceInfo, fieldGuide, knowledgeBase, readWebPage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .webSearch: return "Web Search"
        case .calculator: return "Calculator"
        case .dateTime: return "Date & Time"
        case .deviceInfo: return "Device Info"
        case .fieldGuide: return "Field Guides"
        case .knowledgeBase: return "Knowledge Base"
        case .readWebPage: return "Read a Web Page"
        }
    }

    var blurb: String {
        switch self {
        case .webSearch: return "Search the web and cite sources (needs a connection)."
        case .calculator: return "Exact math, no guessing."
        case .dateTime: return "Today's date and the current time."
        case .deviceInfo: return "Battery, storage, and memory of this phone."
        case .fieldGuide: return "Look up first aid and survival steps from the bundled guides."
        case .knowledgeBase: return "Search your attached documents."
        case .readWebPage: return "Fetch one page and read it (needs a connection)."
        }
    }

    var icon: String {
        switch self {
        case .webSearch: return "globe"
        case .calculator: return "plus.forwardslash.minus"
        case .dateTime: return "calendar.badge.clock"
        case .deviceInfo: return "iphone"
        case .fieldGuide: return "book.closed"
        case .knowledgeBase: return "books.vertical"
        case .readWebPage: return "doc.richtext"
        }
    }

    /// Tools that can't work without a connection; hidden from the model offline.
    var needsInternet: Bool {
        self == .webSearch || self == .readWebPage
    }

    private var storageKey: String { "tool.\(rawValue)" }

    /// Whether this tool is offered to the model by default.
    ///
    /// Calculator and Device Info are OFF. Not because they're broken, but
    /// because they are the two a small model reaches for when it shouldn't:
    /// asked "who is the CEO of Apple?" a 4B called `device_info`, and asked
    /// how many states are in the United States it called the calculator with
    /// the bare number 50. Neither question needs either tool, and neither tool
    /// is much use in a survival app — the questions they answer ("how much
    /// storage do I have", "what's 40 × 7") are rare enough to be worth a trip
    /// to the tools list.
    ///
    /// Offering a model a tool it cannot use well has a cost even when the
    /// result is harmless: a wrong chip on screen, and a wasted generation
    /// round before the real answer.
    /// All tools are on.
    ///
    /// Calculator and Device Info were briefly defaulted off, after a 4B model
    /// called the calculator with the bare number 50 and `device_info` for a
    /// question about Apple's CEO. That turned out to be the wrong fix: the
    /// cause was a hand-written rules block telling it to send "any sum,
    /// however simple" to the calculator and to prefer `device_info` over
    /// guessing — in a format the model was never trained to read. With the
    /// tools declared the way its own chat template declares them, it picks
    /// correctly, and switching the calculator off only bought unassisted
    /// arithmetic: 1847 / 13 came back as "142.07".
    private var defaultsOn: Bool { true }

    var isOn: Bool {
        get { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? defaultsOn }
        nonmutating set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    static var activeCount: Int {
        allCases.filter(\.isOn).count
    }
}

/// Per-tool on/off switches, reached from the Tools row in Chat Controls.
struct ToolsListView: View {
    /// Bumps to re-render after a toggle writes to UserDefaults.
    @State private var revision = 0

    var body: some View {
        Form {
            Section {
                ForEach(NomadTool.allCases) { tool in
                    Toggle(isOn: Binding(
                        get: { tool.isOn },
                        set: {
                            tool.isOn = $0
                            revision += 1
                            // Lets the Chat Controls row refresh its "N on" count.
                            let d = UserDefaults.standard
                            d.set(d.integer(forKey: "toolsRevision") + 1, forKey: "toolsRevision")
                        }
                    )) {
                        HStack(spacing: 12) {
                            Image(systemName: tool.icon)
                                .font(.system(size: 16))
                                .foregroundStyle(Nomad.ember)
                                .frame(width: 26)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tool.title)
                                Text(tool.blurb)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(Nomad.ember)
                }
            } footer: {
                Text("Models that support tool calling use what's switched on here. Tool-by-tool rollout is underway — your choices are remembered.")
            }
        }
        .id(revision)
        .navigationTitle("Tools")
        .navigationBarTitleDisplayMode(.inline)
    }
}
