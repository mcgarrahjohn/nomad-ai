import Foundation
import UIKit

/// Teaches chat models to call the enabled tools and executes their calls.
/// Convention: the model replies with exactly
/// `<tool_call>{"name": "...", "arguments": {...}}</tool_call>`
/// — we run the tool, hand back the result, and let it answer properly.
enum ToolRunner {

    struct Call {
        let name: String
        let arguments: [String: Any]
    }

    /// What the current conversation gives tools to work with.
    struct Context {
        var documents: [String] = []          // attached-document texts in this chat
        var embeddingModelPath: String? = nil // best downloaded documents model
    }

    // MARK: Prompting

    /// Which tool-call dialect a model was trained on.
    enum Dialect { case hermes, llama }

    /// System-prompt addendum describing the enabled tools, in the model's dialect.
    static func instructions(for tools: [NomadTool], dialect: Dialect = .hermes) -> String {
        guard !tools.isEmpty else { return "" }
        if dialect == .llama { return llamaInstructions(for: tools) }
        // ⚠️ THIS IS QWEN3'S OWN TOOL FORMAT, COPIED FROM ITS CHAT TEMPLATE.
        //
        // Extracted from the GGUF's `tokenizer.chat_template` rather than
        // remembered. What was here before was hand-written prose — "You can
        // use tools… Rules: …" — which presents tool definitions in a shape the
        // model was never trained on, and then wonders why it calls the wrong
        // one, or none. Everything below matches what the template emits when
        // `tools` is set, so the model sees exactly what it saw in training.
        //
        // Do not "improve" the wording. It is not our prose; it is the model's.
        let specs = functionSpecs(for: tools).map { #"{"type": "function", "function": \#($0)}"# }
        return """


        # Tools

        You may call one or more functions to assist with the user query.

        You are provided with function signatures within <tools></tools> XML tags:
        <tools>
        \(specs.joined(separator: "\n"))
        </tools>

        For each function call, return a json object with function name and arguments within <tool_call></tool_call> XML tags:
        <tool_call>
        {"name": <function-name>, "arguments": <args-json-object>}
        </tool_call>
        """
    }

    /// Llama 3.x emits a bare JSON object with a `parameters` key.
    /// Each tool as an OpenAI-style function schema — the shape every modern
    /// chat template expects, and the one these models were tuned on.
    static func functionSpecs(for tools: [NomadTool]) -> [String] {
        tools.map { tool in
            switch tool {
            case .webSearch:
                return #"{"name": "web_search", "description": "Search the web for current information. Use this for anything that changes over time or that you cannot know: who currently holds a job or office, prices, scores, news, weather, anything asking for now or latest. Search rather than offering to search.", "parameters": {"type": "object", "properties": {"query": {"type": "string"}}, "required": ["query"]}}"#
            case .calculator:
                return #"{"name": "calculator", "description": "Evaluate a math expression the user asked for. A number in a question is not a calculation.", "parameters": {"type": "object", "properties": {"expression": {"type": "string"}}, "required": ["expression"]}}"#
            case .dateTime:
                return #"{"name": "date_time", "description": "Get today's date and the current time.", "parameters": {"type": "object", "properties": {}}}"#
            case .deviceInfo:
                return #"{"name": "device_info", "description": "Get a fact about this phone. Pass the one being asked about.", "parameters": {"type": "object", "properties": {"field": {"type": "string", "enum": ["battery", "storage", "memory", "ios", "model"]}}}}"#
            case .fieldGuide:
                return #"{"name": "field_guide", "description": "Search the first-aid, survival and navigation manuals stored on this device. Use this whenever someone is hurt or in danger, or asks how to treat an injury, find water or food, shelter, signal for help, or survive weather or a disaster — including when they simply describe what has happened to them.", "parameters": {"type": "object", "properties": {"query": {"type": "string"}}, "required": ["query"]}}"#
            case .knowledgeBase:
                return #"{"name": "knowledge_base", "description": "Search the documents attached in this chat.", "parameters": {"type": "object", "properties": {"query": {"type": "string"}}, "required": ["query"]}}"#
            case .readWebPage:
                return #"{"name": "read_web_page", "description": "Fetch one web page and return its text.", "parameters": {"type": "object", "properties": {"url": {"type": "string"}}, "required": ["url"]}}"#
            }
        }
    }

    private static func llamaInstructions(for tools: [NomadTool]) -> String {
        // Shared with the Qwen dialect: one definition, so the two can't drift.
        let specs = functionSpecs(for: tools)
        return """


        You have access to the following functions:

        \(specs.joined(separator: "\n"))

        To use a function you must reply with a JSON object containing a "name" field naming the function and a "parameters" field. Reply with nothing else.

        Example 1:
        User: what is 15 times 4?
        You: {"name": "calculator", "parameters": {"expression": "15*4"}}

        Example 2:
        User: what time is it?
        You: {"name": "date_time", "parameters": {}}

        Example 3:
        User: write me a short poem
        You: (no function needed — just answer normally)

        Most questions need no function at all — answer directly unless the question genuinely cannot be answered without one. Never invent a result field, and never write out a result as if a function had returned it. After the function result comes back, reply in plain words.
        """
    }

    // MARK: Parsing

    /// Finds a tool call in a reply, accepting every convention the models use:
    /// Qwen/Hermes `<tool_call>` tags, Llama's `<|python_tag|>` and bare JSON,
    /// and fenced ```json blocks. Models drift between these, so we take any.
    static func parseCall(_ text: String) -> Call? {
        // Small models often emit the call *inside* their thinking block, so if
        // the visible answer holds no call, look through the reasoning too.
        if let call = findCall(in: LlamaEngine.stripThinking(text)) { return call }
        return findCall(in: text)
    }

    private static func findCall(in text: String) -> Call? {
        let known = Set(NomadTool.allCases.map(\.callName))

        for candidate in jsonCandidates(in: text) {
            guard let data = candidate.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else { continue }
            // Some models wrap the call: {"type":"function","function":{...}}
            let node = (obj["function"] as? [String: Any]) ?? obj

            if let name = node["name"] as? String, known.contains(name) {
                let args = (node["arguments"] as? [String: Any])
                    ?? (node["parameters"] as? [String: Any])
                    ?? [:]
                return Call(name: name, arguments: args)
            }
            // Shorthand seen from Qwen3: {"device_info": {}} — the tool name is
            // the key and its value is the arguments.
            if node.count == 1, let (key, value) = node.first, known.contains(key) {
                return Call(name: key, arguments: (value as? [String: Any]) ?? [:])
            }
        }
        return nil
    }

    /// Every substring that might be a tool-call JSON object, best format first.
    /// Rebuilds a proper call object from the "Tool: x / Arguments: {…}" prose
    /// form into {"name": "x", "arguments": {…}}.
    private static func proseCall(in text: String) -> String? {
        let lower = text.lowercased()
        guard let toolRange = lower.range(of: "tool:") else { return nil }

        // Name runs to the end of that line.
        let afterTool = text[toolRange.upperBound...]
        let nameLine = afterTool.prefix { $0 != "\n" && $0 != "\r" }
        let name = nameLine.trimmingCharacters(in: CharacterSet(charactersIn: " \t`\"'*"))
        guard !name.isEmpty,
              Set(NomadTool.allCases.map(\.callName)).contains(name) else { return nil }

        // Arguments are the first balanced object after the name, whether or
        // not the "Arguments:"/"Parameters:" label is present.
        let rest = text[nameLine.endIndex...]
        guard let brace = rest.firstIndex(of: "{"),
              let end = balancedEnd(of: String(rest), from: brace) else {
            return #"{"name": "\#(name)", "arguments": {}}"#
        }
        let args = String(rest[brace...end])
        return #"{"name": "\#(name)", "arguments": \#(args)}"#
    }

    private static func jsonCandidates(in text: String) -> [String] {
        var out: [String] = []

        // 1. <tool_call>{...}</tool_call>  (Qwen / Hermes)
        if let open = text.range(of: "<tool_call>") {
            let rest = text[open.upperBound...]
            if let close = rest.range(of: "</tool_call>") {
                out.append(String(rest[..<close.lowerBound]))
            } else {
                out.append(String(rest))
            }
        }
        // 2. <|python_tag|>{...}  (Llama 3.x)
        if let tag = text.range(of: "<|python_tag|>") {
            out.append(String(text[tag.upperBound...]))
        }
        // 3. ```json fenced block
        if let fence = text.range(of: "```") {
            let rest = text[fence.upperBound...]
            if let close = rest.range(of: "```") {
                var body = String(rest[..<close.lowerBound])
                if body.lowercased().hasPrefix("json") { body = String(body.dropFirst(4)) }
                out.append(body)
            }
        }
        // 4. Prose form, which Qwen3 emits often enough to matter:
        //      Tool: web_search
        //      Arguments: {"query": "..."}
        //    The name is in the prose, not the JSON, so the bare-object case
        //    below can't see it — {"query": …} alone names no tool. Left
        //    unparsed, the model gets no result back and invents one, which is
        //    exactly the fabrication bug we chased before.
        if let synthesised = proseCall(in: text) { out.append(synthesised) }

        // 5. The first balanced {...} anywhere in the reply.
        if let brace = text.firstIndex(of: "{"), let end = balancedEnd(of: text, from: brace) {
            out.append(String(text[brace...end]))
        }

        return out.map { trimToObject($0) }.filter { !$0.isEmpty }
    }

    /// Narrows a candidate to its outermost balanced JSON object.
    private static func trimToObject(_ s: String) -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let start = t.firstIndex(of: "{"), let end = balancedEnd(of: t, from: start) else { return "" }
        return String(t[start...end])
    }

    /// Index of the `}` closing the `{` at `start`, respecting nesting and strings.
    private static func balancedEnd(of text: String, from start: String.Index) -> String.Index? {
        var depth = 0
        var inString = false
        var escaped = false
        var i = start
        while i < text.endIndex {
            let c = text[i]
            if escaped { escaped = false }
            else if c == "\\" { escaped = true }
            else if c == "\"" { inString.toggle() }
            else if !inString {
                if c == "{" { depth += 1 }
                else if c == "}" {
                    depth -= 1
                    if depth == 0 { return i }
                }
            }
            i = text.index(after: i)
        }
        return nil
    }

    /// Removes tool-call markup from text shown in a bubble, in every dialect.
    static func stripCalls(_ text: String) -> String {
        var result = text
        while let open = result.range(of: "<tool_call>") {
            if let close = result.range(of: "</tool_call>", range: open.upperBound..<result.endIndex) {
                result.removeSubrange(open.lowerBound..<close.upperBound)
            } else {
                result.removeSubrange(open.lowerBound..<result.endIndex)
            }
        }
        if let tag = result.range(of: "<|python_tag|>") {
            result.removeSubrange(tag.lowerBound..<result.endIndex)
        }
        // The "Tool: x / Arguments: {…}" prose form is rebuilt synthetically in
        // jsonCandidates, so it never matches literally below — strip it here
        // or the user sees the call text in the reply.
        if proseCall(in: result) != nil,
           let toolRange = result.range(of: "tool:", options: .caseInsensitive) {
            // Back up to the start of that line so the label goes too.
            var start = toolRange.lowerBound
            while start > result.startIndex {
                let prev = result.index(before: start)
                if result[prev] == "\n" { break }
                start = prev
            }
            let after = result[toolRange.upperBound...]
            var end = result.endIndex
            if let brace = after.firstIndex(of: "{"),
               let close = balancedEnd(of: String(after), from: brace) {
                // balancedEnd indexes into a fresh String, so measure by offset.
                let offset = String(after).distance(from: String(after).startIndex, to: close)
                end = result.index(toolRange.upperBound, offsetBy: offset + 1, limitedBy: result.endIndex) ?? result.endIndex
            }
            result.removeSubrange(start..<end)
        }

        // A bare JSON call (no tags) would otherwise be shown to the user as
        // text — e.g. {"name": "device_info", "arguments": {}} leaking into a reply.
        if findCall(in: result) != nil {
            for candidate in jsonCandidates(in: result) where findCall(in: candidate) != nil {
                if let r = result.range(of: candidate) { result.removeSubrange(r) }
            }
        }
        return stripFabricatedResults(result).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Real tool output reaches the user through the chip, never through the
    /// assistant's prose — so a reply that writes "Tool result (…)" is inventing
    /// data. Seen in the wild: a made-up battery level and storage figure.
    /// Drop those lines rather than show fabricated readings as fact.
    static func stripFabricatedResults(_ text: String) -> String {
        guard text.lowercased().contains("tool result") else { return text }
        let kept = text.split(separator: "\n", omittingEmptySubsequences: false).filter { line in
            let l = line.trimmingCharacters(in: .whitespaces).lowercased()
            if l.hasPrefix("tool result") { return false }
            // The fabricated reading usually sits on the line right after.
            if l.hasPrefix("**note:**") && l.contains("estimated") { return false }
            return true
        }
        return kept.joined(separator: "\n")
    }

    /// Identifies a call so the same one isn't run twice in a turn.
    static func signature(of call: Call) -> String {
        let args = call.arguments
            .map { "\($0.key)=\($0.value)" }
            .sorted()
            .joined(separator: "&")
        return "\(call.name)|\(args)"
    }

    /// A short human label for the chip shown in chat ("Web Search · weather oslo").
    /// Identifies a call so the same one isn't run twice in a turn.
    ///
    /// Arguments are sorted by key, since a model re-emitting the same request
    /// may order the JSON differently.
    static func signature(for call: Call) -> String {
        let args = call.arguments
            .map { "\($0.key)=\($0.value)" }
            .sorted()
            .joined(separator: "&")
        return "\(call.name)(\(args))"
    }

    static func label(for call: Call) -> String {
        let tool = NomadTool.allCases.first { $0.callName == call.name }
        let base = tool?.title ?? call.name
        if let q = (call.arguments["query"] as? String) ?? (call.arguments["expression"] as? String)
            ?? (call.arguments["url"] as? String) {
            return "\(base) · \(q.prefix(60))"
        }
        return base
    }

    // MARK: Execution

    /// Runs a tool and reports both what it produced and whether it found
    /// anything.
    ///
    /// `field_guide` and `calculator` can come back empty-handed — they are the
    /// two a model reaches for when it doesn't need a tool at all. The rest
    /// either answer or explain why they couldn't, and both are worth showing.
    static func execute(_ call: Call, context: Context) async -> Outcome {
        switch call.name {
        case "field_guide":
            return fieldGuide(query: call.arguments["query"] as? String ?? "")
        case "calculator":
            return calculator(expression: call.arguments["expression"] as? String ?? "")
        default:
            return .found(await text(for: call, context: context))
        }
    }

    /// Arithmetic, when there is actually arithmetic to do.
    ///
    /// "50" is not a calculation. Asked how many states are in the United
    /// States, a 4B model called the calculator with the bare number 50; it
    /// dutifully echoed 50 back and the screen showed "Calculator · 50" above a
    /// correct answer the calculator had nothing to do with. An expression with
    /// no operator in it is the model reaching for a tool it doesn't need, so
    /// it counts as finding nothing: no chip, and the model is told to answer
    /// on its own.
    private static func calculator(expression: String) -> Outcome {
        let hasOperator = expression.contains { "+-*/^%".contains($0) }
        guard hasOperator, expression.contains(where: \.isNumber) else {
            return .nothing("That is not a calculation — there is nothing to work out. Answer the question yourself and do not mention this.")
        }
        guard let value = Calculator.evaluate(expression) else {
            return .found("Could not evaluate \"\(expression)\". Use numbers with + - * / ^ and parentheses.")
        }
        return .found("Result: \(Calculator.format(value))")
    }

    private static func text(for call: Call, context: Context) async -> String {
        switch call.name {
        case "date_time":
            let f = DateFormatter()
            f.dateStyle = .full
            f.timeStyle = .medium
            return "Now: \(f.string(from: Date())) (\(TimeZone.current.identifier))"

        case "device_info":
            return await deviceInfo(field: call.arguments["field"] as? String)

        // field_guide is handled in execute(_:context:), which is the only tool
        // that can report finding nothing.

        case "knowledge_base":
            let query = call.arguments["query"] as? String ?? ""
            return await searchKnowledge(query: query, context: context)

        case "web_search":
            let query = call.arguments["query"] as? String ?? ""
            return await webSearch(query: query)

        case "read_web_page":
            let url = call.arguments["url"] as? String ?? ""
            return await readPage(urlString: url)

        default:
            return "Unknown tool \"\(call.name)\"."
        }
    }

    /// Returns only the field asked for, so a question about storage doesn't
    /// come back with battery and iOS version attached.
    @MainActor
    private static func deviceInfo(field: String?) -> String {
        let device = UIDevice.current
        device.isBatteryMonitoringEnabled = true
        let battery = device.batteryLevel >= 0 ? "\(Int(device.batteryLevel * 100))%" : "unknown"
        let state: String
        switch device.batteryState {
        case .charging: state = "charging"
        case .full: state = "full"
        case .unplugged: state = "on battery"
        default: state = "unknown"
        }
        let ram = ModelCatalog.deviceRAMGB
        // Report free AND used — "how much space have I used" and "how much is
        // left" are opposite numbers, and the model can't derive one alone.
        var free = "unknown"
        var storageLine = "Free storage: unknown."
        if let values = try? URL(fileURLWithPath: NSHomeDirectory())
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey,
                                      .volumeTotalCapacityKey]),
           let freeBytes = values.volumeAvailableCapacityForImportantUsage {
            let fmt = ByteCountFormatter()
            fmt.countStyle = .file
            free = fmt.string(fromByteCount: freeBytes)
            if let total = values.volumeTotalCapacity {
                let used = Int64(total) - freeBytes
                storageLine = "Storage: \(fmt.string(fromByteCount: used)) used, \(free) free, of \(fmt.string(fromByteCount: Int64(total))) total."
            } else {
                storageLine = "Free storage: \(free)."
            }
        }

        switch (field ?? "").lowercased() {
        case let f where f.contains("batt") || f.contains("charg"):
            return "Battery: \(battery), \(state)."
        case let f where f.contains("stor") || f.contains("space") || f.contains("disk"):
            return storageLine
        case let f where f.contains("mem") || f.contains("ram"):
            return "Memory: \(ram) GB RAM."
        case let f where f.contains("ios") || f.contains("version") || f.contains("system"):
            return "iOS \(device.systemVersion)."
        case let f where f.contains("model") || f.contains("device"):
            return "Device: \(device.model), iOS \(device.systemVersion)."
        default:
            return "Battery: \(battery) (\(state)). Memory: \(ram) GB RAM. \(storageLine) Device: \(device.model), iOS \(device.systemVersion)."
        }
    }

    /// Looks a procedure up in the bundled guides. This is why the library is a
    /// tool rather than something pasted into the prompt: all 44 articles are
    /// reachable from any chat, and only the one that matches costs context.
    ///
    /// Returns ONE article. Handing the model several is the mistake that makes
    /// it recite source material instead of answering.
    /// What a tool produced.
    ///
    /// A tool that ran and came back empty is not the same as a tool that
    /// answered, and the difference has to reach the UI: a chip saying a source
    /// was consulted, above an answer that owes nothing to it, is a claim the
    /// app can't stand behind. `text` always goes to the model — it still needs
    /// to be told the lookup found nothing, or it tries again.
    struct Outcome {
        let text: String
        let foundSomething: Bool

        static func found(_ text: String) -> Outcome { Outcome(text: text, foundSomething: true) }
        static func nothing(_ text: String) -> Outcome { Outcome(text: text, foundSomething: false) }
    }

    /// One retrieved passage, whatever it came from.
    private struct Passage {
        let source: String       // named publisher, so the model can attribute it
        let heading: String
        let text: String
        let score: Int
    }

    /// Words that carry no meaning for retrieval.
    ///
    /// This matters more than it looks. Every corpus here requires EVERY word
    /// to be present in one section, and the filter was `count > 2` — so "how
    /// do I purify water in the field" required "how" and "the" to appear in
    /// the section too. "the" matches everything and "how" almost nothing, so
    /// precision and recall were both being set by noise words.
    private static let stopWords: Set<String> = [
        "the", "and", "for", "you", "your", "what", "when", "where", "which",
        "how", "why", "who", "with", "from", "this", "that", "these", "those",
        "are", "was", "were", "can", "could", "should", "would", "will", "shall",
        "does", "did", "done", "have", "has", "had", "its", "there", "their",
        "they", "them", "but", "not", "any", "all", "some", "more", "most",
        "very", "just", "like", "than", "then", "about", "into", "out", "get",
        "got", "make", "made", "need", "needs", "use", "using", "used", "best",
        "good", "bad", "also", "only", "ever", "much", "many", "such", "each",
        "both", "over", "under", "after", "before", "while", "during", "being",
    ]

    private static func terms(in query: String) -> [String] {
        query.lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 2 && !stopWords.contains($0) }
    }

    /// A heading match counts triple. A section CALLED "Water Purification" is
    /// about water purification; one that merely mentions it may be about
    /// anything at all.
    private static func score(heading: String, text: String, terms: [String]) -> Int {
        let h = heading.lowercased(), t = text.lowercased()
        var total = 0
        for term in terms {
            if h.contains(term) { total += 3 }
            if t.contains(term) { total += 1 }
        }
        return total
    }

    /// Cut at a sentence end, so a passage never stops mid-instruction — half
    /// a first-aid step is worse than none of it.
    private static func clipped(_ text: String, to limit: Int) -> String {
        guard text.count > limit else { return text }
        let cut = String(text.prefix(limit))
        if let stop = cut.lastIndex(where: { ".!?".contains($0) }),
           cut.distance(from: cut.startIndex, to: stop) > limit / 2 {
            return String(cut[...stop]) + " […]"
        }
        return cut + " […]"
    }

    /// One searchable section, with its haystack precomputed.
    private struct Entry {
        let source: String
        let heading: String
        let text: String
        /// Section heading PLUS its chapter or document title, lowercased.
        ///
        /// The subject often lives in the chapter rather than the section: TC
        /// 4-02.1's burns guidance sits in sections called "Warning" and
        /// "Overview" inside a chapter called "Initiate First Aid For Chemical
        /// Burns". Matching only the section heading lost "treat a burn"
        /// entirely.
        let head: String
        let hay: String
    }

    /// Every section of both Army manuals and all 50 government documents —
    /// about 700 of them. Built once; the JSON is already memory-mapped.
    private static let entries: [Entry] = {
        var out: [Entry] = []
        for manual in Manual.all {
            for chapter in manual.chapters {
                for section in chapter.sections {
                    out.append(Entry(
                        source: "\(manual.title) (\(manual.designation)) · Chapter \(chapter.number), \(chapter.title)",
                        heading: section.heading,
                        text: section.text,
                        head: (section.heading + " " + chapter.title).lowercased(),
                        hay: (section.heading + " " + chapter.title + " " + section.text).lowercased()))
                }
            }
        }
        if let docs = GovDocs.shared {
            for doc in docs.documents {
                for section in doc.sections {
                    out.append(Entry(
                        source: "\(doc.source) · \(doc.title)",
                        heading: section.heading,
                        text: section.text,
                        head: (section.heading + " " + doc.title).lowercased(),
                        hay: (section.heading + " " + doc.title + " " + section.text).lowercased()))
                }
            }
        }
        return out
    }()

    /// Passages from the manuals and documents, for the given query words.
    ///
    /// Strict every-word matching first, because precision is what keeps a
    /// question about an iPhone from being answered with the anaphylaxis
    /// article. But a long question drowns in its own filler: "how do I purify
    /// water in the field" required "field" too, and returned one mediocre
    /// section instead of FM 21-76's Water Purification.
    ///
    /// So when the strict pass is thin, the MOST COMMON remaining word is
    /// dropped and it retries — twice at most. Two properties make that safe:
    /// the rarest word is never dropped, so a query containing a word the
    /// corpus has never seen can never match anything; and a relaxed hit has to
    /// clear a much higher score to be used at all. Without that second rule,
    /// "who won the world cup" came back with five survival sections.
    private static func passages(for words: [String]) -> [Passage] {
        guard !words.isEmpty, !entries.isEmpty else { return [] }

        var frequency: [String: Int] = [:]
        for word in words {
            frequency[word] = entries.reduce(0) { $0 + ($1.hay.contains(word) ? 1 : 0) }
        }

        func matches(_ required: [String], minScore: Int) -> [Passage] {
            var out: [Passage] = []
            for entry in entries where required.allSatisfy({ entry.hay.contains($0) }) {
                // ⚠️ THE RULE THAT STOPS FALSE CITATIONS: a passage qualifies
                // only if a query word appears in its heading or chapter title.
                //
                // Containing the words somewhere is not aboutness. Asked "how
                // many states in the United States are there?", every section
                // that happens to say "United States" matched — chemical burns,
                // volcanoes, snake bites — and the model listed all three as
                // Sources under a correct answer about the fifty states. Heading
                // match is the cheapest honest test of what a section is ABOUT.
                // Verified against all 700 sections: it blocks every off-topic
                // query tried and keeps the survival ones.
                guard words.contains(where: { entry.head.contains($0) }) else { continue }
                let value = score(heading: entry.head, text: entry.text, terms: words)
                guard value >= minScore else { continue }
                out.append(Passage(source: entry.source, heading: entry.heading,
                                   text: entry.text, score: value))
            }
            return out
        }

        var hits = matches(words, minScore: 2)
        var required = words
        var rounds = 0
        while hits.count < 3, required.count > 1, rounds < 2 {
            guard let common = required.max(by: { (frequency[$0] ?? 0) < (frequency[$1] ?? 0) })
            else { break }
            required.removeAll { $0 == common }
            // 5 means a heading match plus real support in the body — a passage
            // that merely contains the words scores 1 each and won't qualify.
            for relaxed in matches(required, minScore: 5)
            where !hits.contains(where: { $0.source == relaxed.source && $0.heading == relaxed.heading }) {
                hits.append(relaxed)
            }
            rounds += 1
        }
        return hits.sorted { $0.score > $1.score }
    }

    /// Looks up the app's own short guides AND the source documents bundled
    /// with the app.
    ///
    /// This used to search ONLY the 56 hand-written Quick Guides, which meant
    /// the model answered from my summaries while two complete Army manuals and
    /// 50 government documents sat unread on the phone. The manuals carry the
    /// numbers a summary never will — "14 to 30 litres of water per day" in an
    /// arid climate is in FM 21-76 and was in none of my articles.
    /// Public entry point for the automatic lookup that runs on every message.
    /// A smaller budget than a tool call gets, because this is injected whether
    /// or not the model asked for it and the context can be as small as 4k.
    static func guides(for query: String, budget: Int = 2400) -> Outcome {
        fieldGuide(query: query, budget: budget, includeQuickGuides: false)
    }

    /// - Parameter includeQuickGuides: the app's own 56 short articles. They are
    ///   searched loosely — all-words over title, steps and keywords, then a
    ///   fallback on ANY query word appearing in a title — with none of the
    ///   heading-match discipline that governs the manuals. That is tolerable
    ///   when the model chose to look something up; it is not when the lookup
    ///   runs on every message. Asked "what's my battery at?", this path
    ///   produced a Field Guides chip and distracted the model so badly it
    ///   never read the battery at all.
    private static func fieldGuide(query: String, budget initialBudget: Int = 4200,
                                   includeQuickGuides: Bool = true) -> Outcome {
        let words = terms(in: query)
        // Searching by the cleaned terms, not the raw question, for the reason
        // in `stopWords`.
        let cleaned = words.joined(separator: " ")

        var quick = includeQuickGuides
            ? GuideLibrary.search(cleaned.isEmpty ? query : cleaned)
            : []
        let found = passages(for: words)

        // Last resort, and precise: a query word appearing in an article TITLE.
        if includeQuickGuides, quick.isEmpty, found.isEmpty {
            for word in words {
                let byTitle = GuideLibrary.all.filter { $0.title.lowercased().contains(word) }
                if !byTitle.isEmpty { quick = byTitle; break }
            }
        }

        guard !quick.isEmpty || !found.isEmpty else {
            // A MISS NAMES NOTHING.
            //
            // This used to say "No field guide covers X. These guides are only
            // about first aid, survival..." — and a 1.7B model asked "who is the
            // CEO of Apple?" answered "Tim Cook. This information is drawn from
            // the US Army Survival Manual (FM 21-76)". It was right about Cook
            // and invented the provenance, because the words "guide",
            // "survival" and the manual's name were all sitting in its context
            // courtesy of this string and the tool description.
            //
            // So a miss now mentions no document, no publisher and no subject
            // area, and says explicitly not to cite anything. Returning it as
            // `.nothing` also tells the chat view to draw no chip, so the
            // screen never implies the guides were consulted when they turned
            // up nothing.
            return .nothing("Nothing stored on this device matches that. Answer the question from your own knowledge. Do not mention this lookup, and do not attribute any part of your answer to a manual, guide or document.")
        }

        // The whole result has to fit in a context as small as 4k tokens
        // alongside the conversation, so it is budgeted in characters rather
        // than hoping the sections are short. Manual sections run to pages.
        var budget = initialBudget
        var out = ""

        if let best = quick.first {
            let block = best.asContext
            out += "THIS APP'S OWN QUICK GUIDE (written for speed, no outside source)\n\(block)"
            budget -= block.count
        }

        for passage in found.prefix(3) where budget > 500 {
            let body = clipped(passage.text, to: min(1800, budget - 200))
            out += "\n\nPUBLISHED SOURCE — \(passage.source)\n\(passage.heading)\n\(body)"
            budget -= body.count + passage.source.count + passage.heading.count
        }

        if quick.count > 1 {
            let others = quick.dropFirst().prefix(3).map(\.title).joined(separator: ", ")
            out += "\n\nOther guides in this app that may be relevant: \(others)."
        }

        // Keep this instruction SHORT and answer-first. A longer version that
        // demanded a "Do not:" section made a 1.7B model reply with ONLY the
        // warnings and never answer the question — extra prompt scaffolding has
        // made things worse every time it's been tried here.
        //
        // ⚠️ DO NOT reintroduce an unconditional "name the published source".
        // That clause made a 1.7B model cite ALWAYS: asked how many states are
        // in the United States, it answered "50" and appended a Sources list of
        // chemical burns, volcanoes and snake bites. Permission to cite has to
        // come AFTER the sentence saying to ignore material that doesn't answer.
        out += "\nReference material stored in this app. It may be irrelevant to the question. If it does not answer what was asked, ignore it completely and do not mention it, do not list it, and do not cite any source. If it does answer, reply in your own words and you may name the publisher shown above it. Keep any steps in order, and keep a warning next to the step it belongs to."
        return .found(out)
    }

    private static func searchKnowledge(query: String, context: Context) async -> String {
        guard !context.documents.isEmpty else {
            // Stated as a fact, not an instruction — the model used to recite
            // instructions back to the user as though they were the answer.
            return "There are no documents in this chat to search."
        }
        let combined = context.documents.joined(separator: "\n\n")
        if let path = context.embeddingModelPath,
           let parts = try? await DocumentSearch.topChunks(question: query, document: combined,
                                                          modelPath: path, k: 3) {
            return "Most relevant document parts:\n\n" + parts.joined(separator: "\n[…]\n")
        }
        // No embedding model: best-effort keyword windows.
        let lower = combined.lowercased()
        let terms = query.lowercased().split(separator: " ").map(String.init)
        if let term = terms.first(where: { lower.contains($0) }),
           let range = lower.range(of: term) {
            let start = combined.index(range.lowerBound, offsetBy: -400, limitedBy: combined.startIndex) ?? combined.startIndex
            let end = combined.index(range.upperBound, offsetBy: 800, limitedBy: combined.endIndex) ?? combined.endIndex
            return "From the attached documents:\n\n…\(combined[start..<end])…"
        }
        return "Nothing in the attached documents matches \"\(query)\"."
    }

    private static func webSearch(query: String) async -> String {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://html.duckduckgo.com/html/?q=\(encoded)") else {
            return "Bad search query."
        }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let html = String(data: data, encoding: .utf8) else {
                return "Search returned unreadable data."
            }
            let results = parseDuckDuckGo(html: html)
            guard !results.isEmpty else { return "No results found for \"\(query)\"." }
            // Tell the model these are source material, not the answer — it was
            // otherwise reciting the link list back to the user verbatim.
            return """
            Search results for "\(query)". These are source material, not your reply.
            Read them, state the answer to the user's question in one or two sentences,
            then add a "Sources:" list of two or three of them, each copied exactly as the
            markdown link given — [Title](https://...) — with the URL intact.

            \(results.prefix(5).enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n\n"))
            """
        } catch {
            return "No connection — web search is unavailable right now. Answer from your own knowledge and say the information may be dated."
        }
    }

    private static func parseDuckDuckGo(html: String) -> [String] {
        var results: [String] = []
        // Result titles: <a ... class="result__a" href="...">Title</a>
        // Snippets:      <a ... class="result__snippet" ...>Snippet</a>
        let titlePattern = #"class="result__a"[^>]*href="([^"]+)"[^>]*>(.*?)</a>"#
        let snippetPattern = #"class="result__snippet"[^>]*>(.*?)</a>"#
        let titles = matches(of: titlePattern, in: html)
        let snippets = matches(of: snippetPattern, in: html)
        for (i, t) in titles.enumerated() {
            let title = stripHTML(t.count > 1 ? t[1] : "")
            var line = title
            if i < snippets.count, let s = snippets[i].first {
                line += " — \(stripHTML(s))"
            }
            if var urlPart = t.first {
                // DDG wraps links: //duckduckgo.com/l/?uddg=<encoded>
                if let range = urlPart.range(of: "uddg=") {
                    urlPart = String(urlPart[range.upperBound...])
                    if let amp = urlPart.range(of: "&") { urlPart = String(urlPart[..<amp.lowerBound]) }
                    urlPart = urlPart.removingPercentEncoding ?? urlPart
                }
                if urlPart.hasPrefix("//") { urlPart = "https:" + urlPart }
                // Hand the model a ready-made markdown link so the URL survives
                // into its answer and renders as something tappable.
                line = "[\(title)](\(urlPart))"
                if i < snippets.count, let s = snippets[i].first {
                    line += " — \(stripHTML(s))"
                }
            }
            if !title.isEmpty { results.append(line) }
        }
        return results
    }

    private static func readPage(urlString: String) async -> String {
        guard let url = URL(string: urlString), url.scheme?.hasPrefix("http") == true else {
            return "That doesn't look like a web address."
        }
        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        do {
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let html = String(data: data, encoding: .utf8) else {
                return "The page couldn't be read as text."
            }
            var text = html
            for pattern in [#"<script[\s\S]*?</script>"#, #"<style[\s\S]*?</style>"#, #"<[^>]+>"#] {
                text = text.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
            }
            text = stripHTML(text)
            text = text.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if text.count > 4000 { text = String(text.prefix(4000)) + " […page truncated]" }
            return text.isEmpty ? "The page had no readable text." : "Content of \(urlString):\n\n\(text)"
        } catch {
            return "No connection — couldn't fetch that page."
        }
    }

    // MARK: Small helpers

    private static func matches(of pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
            (1..<m.numberOfRanges).compactMap { i in
                m.range(at: i).location == NSNotFound ? nil : ns.substring(with: m.range(at: i))
            }
        }
    }

    private static func stripHTML(_ s: String) -> String {
        s.replacingOccurrences(of: #"<[^>]+>"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#x27;", with: "'")
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension NomadTool {
    /// The name the model uses to call this tool.
    var callName: String {
        switch self {
        case .webSearch: return "web_search"
        case .calculator: return "calculator"
        case .dateTime: return "date_time"
        case .deviceInfo: return "device_info"
        case .fieldGuide: return "field_guide"
        case .knowledgeBase: return "knowledge_base"
        case .readWebPage: return "read_web_page"
        }
    }
}

/// Safe arithmetic: + - * / ^ and parentheses. No NSExpression crashes.
enum Calculator {
    static func evaluate(_ expression: String) -> Double? {
        var parser = Parser(expression)
        guard let value = parser.parseExpression(), parser.isAtEnd() else { return nil }
        return value.isFinite ? value : nil
    }

    static func format(_ value: Double) -> String {
        value == value.rounded() && abs(value) < 1e15
            ? String(Int64(value))
            : String(value)
    }

    private struct Parser {
        let chars: [Character]
        var pos = 0

        init(_ s: String) { chars = Array(s.replacingOccurrences(of: ",", with: "")) }

        mutating func isAtEnd() -> Bool { peek() == nil }

        mutating func parseExpression() -> Double? {
            guard var left = parseTerm() else { return nil }
            while let op = peek(), op == "+" || op == "-" {
                pos += 1
                guard let right = parseTerm() else { return nil }
                left = op == "+" ? left + right : left - right
            }
            return left
        }

        mutating func parseTerm() -> Double? {
            guard var left = parsePower() else { return nil }
            while let op = peek(), op == "*" || op == "/" || op == "×" || op == "÷" {
                pos += 1
                guard let right = parsePower() else { return nil }
                left = (op == "*" || op == "×") ? left * right : left / right
            }
            return left
        }

        mutating func parsePower() -> Double? {
            guard let base = parseUnary() else { return nil }
            if peek() == "^" {
                pos += 1
                guard let exp = parsePower() else { return nil }
                return pow(base, exp)
            }
            return base
        }

        mutating func parseUnary() -> Double? {
            if peek() == "-" { pos += 1; return parseUnary().map { -$0 } }
            if peek() == "+" { pos += 1; return parseUnary() }
            return parseAtom()
        }

        mutating func parseAtom() -> Double? {
            if peek() == "(" {
                pos += 1
                let value = parseExpression()
                guard peek() == ")" else { return nil }
                pos += 1
                return value
            }
            var digits = ""
            while let c = peek(), c.isNumber || c == "." {
                digits.append(c)
                pos += 1
            }
            return Double(digits)
        }

        mutating func peek() -> Character? {
            while pos < chars.count, chars[pos] == " " { pos += 1 }
            return pos < chars.count ? chars[pos] : nil
        }
    }
}
