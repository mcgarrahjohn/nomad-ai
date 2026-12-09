import Foundation
import SwiftUI
import UIKit

struct ChatMessage: Identifiable, Equatable, Codable {
    var id = UUID()
    var role: Role
    var text: String
    var stats: String? = nil
    /// Filename chip shown on a user message that carried a document.
    var attachmentName: String? = nil
    /// Extracted document text: sent to the model, never shown in the bubble.
    var hiddenContext: String? = nil
    /// Saved photo answered by the vision model; shown as a thumbnail.
    var imagePath: String? = nil
    /// Set on a tool message when the tool ran and found nothing. The message
    /// stays in the history so the model sees the empty result and doesn't call
    /// again; the chat view draws no chip for it, because a chip saying
    /// "Field Guides · CEO of Apple" above an answer that owes nothing to the
    /// guides is a claim the app can't stand behind.
    ///
    /// Optional rather than `Bool = false` on purpose: Swift's synthesised
    /// decoder throws on a missing key for a non-optional, which would make
    /// every chat saved before this field existed fail to load.
    var toolFoundNothing: Bool? = nil

    enum Role: String, Codable { case user, assistant, system, tool }
}

struct Conversation: Identifiable, Equatable, Codable {
    var id = UUID()
    var title: String = "New Chat"
    var createdAt = Date()
    var updatedAt = Date()
    var messages: [ChatMessage] = []

    var exportText: String {
        messages.map { msg in
            switch msg.role {
            case .user: return "You: \(msg.text)"
            case .assistant: return "AI: \(msg.text)"
            case .system: return "[\(msg.text)]"
            case .tool: return "[Tool: \(msg.text)]"
            }
        }.joined(separator: "\n\n")
    }
}

struct GenerationConfig {
    /// 0.5, not 0.7. Someone asking how to treat a wound wants the same
    /// careful answer every time, not a differently-worded one — a higher
    /// sampling temperature only makes the phrasing more adventurous.
    ///
    /// Lives HERE, with the other generation defaults, because the same number
    /// has to be the fallback in three places: this struct, the Settings
    /// slider and the chat tune sheet. Two of them disagreeing would mean the
    /// sheet showed one value and generation used another.
    static let defaultTemperature = 0.5

    static let defaultSystemPrompt =
        "You are Nomad, a calm, practical assistant. Be direct and useful. For first aid, navigation, and survival questions, give clear numbered steps and mention when professional help is essential."

    var systemPrompt: String
    var temperature: Double
    var topP: Double
    var maxTokens: Int
    /// When false (and the model supports it), ask the model to skip its thinking phase.
    var thinking: Bool = true

    static func fromDefaults() -> GenerationConfig {
        let d = UserDefaults.standard
        return GenerationConfig(
            systemPrompt: d.string(forKey: "systemPrompt") ?? defaultSystemPrompt,
            temperature: d.object(forKey: "temperature") as? Double ?? defaultTemperature,
            topP: 0.9,
            maxTokens: d.object(forKey: "maxTokens") as? Int ?? 0,   // 0 = Auto
            // Must match ChatView's @AppStorage default, which is now false —
            // two different fallbacks for the same key would mean the sheet
            // showed one thing and generation did another.
            thinking: d.object(forKey: "thinkingEnabled") as? Bool ?? false
        )
    }
}

struct GenerationStats {
    let tokens: Int
    let seconds: Double
}

protocol ChatEngine {
    func loadModel(at url: URL) async throws
    @discardableResult
    func reply(history: [ChatMessage], config: GenerationConfig,
               onToken: @escaping @Sendable (String) -> Void) async throws -> GenerationStats
    func unload() async
}

@MainActor
final class ChatStore: ObservableObject {
    @Published var conversations: [Conversation] = []
    @Published var currentID: UUID?
    @Published var isGenerating = false
    @Published var isLoadingModel = false
    /// Which model the loading banner should name — chat, vision, or image.
    @Published var loadingModelName: String?
    @Published var loadedModelID: String?
    /// A guide article the user tapped "Ask about this" on. It rides along with
    /// their next message as hidden context, so they can ask a follow-up the
    /// article doesn't answer without re-typing any of it.
    var pendingGuide: (title: String, context: String)?

    private let engine: ChatEngine = LlamaEngine()
    private var generationTask: Task<Void, Never>?

    nonisolated static var chatsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Chats", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    init() {
        loadAllConversations()
        if conversations.isEmpty {
            conversations = [Conversation()]
        }
        currentID = conversations.first?.id
    }

    // MARK: - Conversation access

    var currentMessages: [ChatMessage] {
        guard let idx = index(of: currentID) else { return [] }
        return conversations[idx].messages
    }

    private func index(of id: UUID?) -> Int? {
        guard let id else { return nil }
        return conversations.firstIndex { $0.id == id }
    }

    func newChat() {
        // Reuse the current conversation if it's already empty
        if let idx = index(of: currentID), conversations[idx].messages.isEmpty { return }
        if let emptyIdx = conversations.firstIndex(where: { $0.messages.isEmpty }) {
            currentID = conversations[emptyIdx].id
            return
        }
        let conv = Conversation()
        conversations.insert(conv, at: 0)
        currentID = conv.id
    }

    func select(_ id: UUID) {
        currentID = id
    }

    func rename(_ id: UUID, to title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = index(of: id) else { return }
        conversations[idx].title = trimmed
        saveConversation(id)
    }

    /// Removes the last user message (and any replies after it) and returns its
    /// text so the UI can put it back in the input field for editing.
    func editLastUserMessage() -> String? {
        guard !isGenerating, let idx = index(of: currentID),
              let lastUserIdx = conversations[idx].messages.lastIndex(where: { $0.role == .user })
        else { return nil }
        let text = conversations[idx].messages[lastUserIdx].text
        conversations[idx].messages.removeSubrange(lastUserIdx...)
        saveCurrent()
        return text
    }

    func delete(_ id: UUID) {
        try? FileManager.default.removeItem(at: Self.chatsDirectory.appendingPathComponent("\(id.uuidString).json"))
        conversations.removeAll { $0.id == id }
        if currentID == id {
            if conversations.isEmpty { conversations = [Conversation()] }
            currentID = conversations.first?.id
        }
    }

    // MARK: - Persistence

    private func loadAllConversations() {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: Self.chatsDirectory, includingPropertiesForKeys: nil) else { return }
        let decoder = JSONDecoder()
        var loaded: [Conversation] = []
        for file in files where file.pathExtension == "json" {
            if let data = try? Data(contentsOf: file),
               let conv = try? decoder.decode(Conversation.self, from: data) {
                loaded.append(conv)
            }
        }
        conversations = loaded.sorted { $0.updatedAt > $1.updatedAt }
    }

    func saveConversation(_ id: UUID?) {
        guard let idx = index(of: id) else { return }
        let conv = conversations[idx]
        guard !conv.messages.isEmpty else { return }
        if let data = try? JSONEncoder().encode(conv) {
            try? data.write(to: Self.chatsDirectory.appendingPathComponent("\(conv.id.uuidString).json"), options: .atomic)
        }
    }

    func saveCurrent() { saveConversation(currentID) }

    // MARK: - Chat actions

    func send(_ text: String, attachmentName: String? = nil, hiddenContext: String? = nil,
              imagePath: String? = nil, modelStore: ModelStore) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isGenerating else { return }
        if index(of: currentID) == nil { newChat() }
        guard let idx = index(of: currentID) else { return }

        // Attach a guide the user came from, unless this call already carries
        // its own context (a document or photo takes precedence).
        var attachmentName = attachmentName
        var hiddenContext = hiddenContext
        if let guide = pendingGuide {
            // Cleared either way. If this message already carries its own
            // context (a document or photo) the guide is dropped rather than
            // held — otherwise it would silently reattach to a later message
            // the user never associated with that article.
            pendingGuide = nil
            if hiddenContext == nil {
                attachmentName = attachmentName ?? "Guide: \(guide.title)"
                hiddenContext = guide.context
            }
        }

        // A picture request only needs an image model; a photo question only needs vision.
        let imagesMode = UserDefaults.standard.string(forKey: "imagesMode") ?? "auto"
        let drawable = ImageIntent.wantsImage(trimmed, mode: imagesMode)
            && ModelCatalog.imagePlan.contains { modelStore.states[$0.model.id] == .downloaded }
        guard modelStore.activeModel != nil || imagePath != nil || drawable else {
            conversations[idx].messages.append(ChatMessage(role: .system, text: "Download a model in the Models tab first."))
            return
        }

        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        conversations[idx].messages.append(ChatMessage(role: .user, text: trimmed,
                                                       attachmentName: attachmentName,
                                                       hiddenContext: hiddenContext,
                                                       imagePath: imagePath))
        if conversations[idx].messages.filter({ $0.role == .user }).count == 1 {
            conversations[idx].title = String(trimmed.prefix(40))
        }
        touchAndPromote(idx)
        saveCurrent()

        startGeneration(modelStore: modelStore)
    }

    func stop() {
        generationTask?.cancel()
    }

    /// Re-run the last user prompt (removes the last assistant reply first).
    func regenerate(modelStore: ModelStore) {
        guard !isGenerating, let idx = index(of: currentID),
              conversations[idx].messages.last?.role == .assistant else { return }
        conversations[idx].messages.removeLast()
        saveCurrent()
        startGeneration(modelStore: modelStore)
    }

    private func touchAndPromote(_ idx: Int) {
        conversations[idx].updatedAt = Date()
        if idx != 0 {
            let conv = conversations.remove(at: idx)
            conversations.insert(conv, at: 0)
        }
    }

    private func startGeneration(modelStore: ModelStore) {
        isGenerating = true
        let convID = currentID
        generationTask = Task { [weak self] in
            await self?.runGeneration(convID: convID, modelStore: modelStore)
        }
    }

    /// Which heavy engine may hold memory. Phones can't keep a chat model, a
    /// vision model and a diffusion pipeline resident at once — iOS kills the
    /// app — so each generation path claims the memory before it loads.
    enum HeavyEngine { case chat, vision, image }

    private func releaseEngines(except keep: HeavyEngine) async {
        if keep != .chat, loadedModelID != nil {
            await engine.unload()
            loadedModelID = nil
        }
        if keep != .vision { await VisionCore.shared.unload() }
        if keep != .image { await ImageCore.shared.unload() }
    }

    private func runGeneration(convID: UUID?, modelStore: ModelStore) async {
        defer {
            isGenerating = false
            isLoadingModel = false
            saveConversation(convID)
        }
        // A photo on the latest user message routes the reply through the vision model.
        if let idx = index(of: currentID ?? convID),
           let lastUser = conversations[idx].messages.last(where: { $0.role == .user }),
           lastUser.imagePath != nil {
            await runVisionGeneration(convID: convID, modelStore: modelStore)
            return
        }
        // A request for a picture routes to the image model instead of the chat model.
        let imagesMode = UserDefaults.standard.string(forKey: "imagesMode") ?? "auto"
        if let idx = index(of: currentID ?? convID),
           let lastUser = conversations[idx].messages.last(where: { $0.role == .user }),
           ImageIntent.wantsImage(lastUser.text, mode: imagesMode),
           ModelCatalog.imagePlan.map(\.model).contains(where: { modelStore.states[$0.id] == .downloaded }) {
            await runImageGeneration(convID: convID, prompt: lastUser.text, modelStore: modelStore)
            return
        }
        guard let model = modelStore.activeModel else { return }
        await releaseEngines(except: .chat)
        do {
            if loadedModelID != model.id {
                loadingModelName = model.name
                isLoadingModel = true
                try await engine.loadModel(at: modelStore.localURL(for: model))
                loadedModelID = model.id
                isLoadingModel = false
            }

            // Tools: available to capable models when switched on in Chat Controls.
            var toolContext = ToolRunner.Context()
            if let idx = index(of: convID) {
                toolContext.documents = conversations[idx].messages.compactMap {
                    $0.role == .user ? $0.hiddenContext : nil
                }
            }

            // Only offer tools that can actually do something right now: no web
            // tools offline, no knowledge base without documents. Otherwise the
            // model calls them, they fail, and it recites the failure as an answer.
            let online = NetworkMonitor.shared.isOnline
            let hasDocuments = !toolContext.documents.isEmpty
            var enabledTools = NomadTool.allCases.filter { tool in
                guard tool.isOn else { return false }
                if tool.needsInternet && !online { return false }
                if tool == .knowledgeBase && !hasDocuments { return false }
                return true
            }
            // The guides are NOT offered to the model: they are looked up
            // automatically below. Leaving the tool in the list as well would
            // mean a redundant call and a wasted generation round.
            enabledTools.removeAll { $0 == .fieldGuide }
            let toolsActive = !enabledTools.isEmpty && model.supportsTools
            toolContext.embeddingModelPath = ModelCatalog.documentPlan.reversed()
                .map(\.model)
                .first { modelStore.states[$0.id] == .downloaded }
                .map { modelStore.localURL(for: $0).path }

            // Tools can be withdrawn part-way through a turn. A small model
            // that has started calling tools will often keep calling them —
            // three identical `device_info` calls for "who is CEO of Apple" —
            // and once the budget ran out the final reply was ANOTHER tool
            // call, which gets stripped before display, so the turn ended with
            // no answer at all. Taking the tools away forces prose.
            // ⭐ THE GUIDES ARE LOOKED UP FOR EVERY MESSAGE, NOT WHEN THE MODEL
            // REMEMBERS TO ASK.
            //
            // Tested on Qwen3 4B: it called the guides for "how do I purify
            // water" and "I cut my hand", and did NOT call them for "a snake
            // just bit my leg", "someone collapsed and isn't breathing" or
            // "should I drink seawater" — it answered those from memory. Those
            // are the questions this app exists for, and the snakebite answer
            // it produced ("apply a tight bandage") is not what the manuals say.
            //
            // Nothing is injected unless the lookup finds something: the
            // heading-match gate returns nothing for "what is the capital of
            // France", exactly as it does for a model-initiated call. So this
            // costs a few milliseconds of string matching on an ordinary
            // message, and it SAVES a whole generation round when it does fire,
            // because there is no tool call to emit and no second pass.
            if NomadTool.fieldGuide.isOn, let cIdx = index(of: convID),
               let question = conversations[cIdx].messages.last(where: { $0.role == .user })?.text {
                let found = ToolRunner.guides(for: question)
                if found.foundSomething {
                    var lookup = ChatMessage(role: .tool,
                                             text: "Field Guides · \(question.prefix(60))")
                    lookup.hiddenContext = found.text
                    conversations[cIdx].messages.append(lookup)
                    saveConversation(convID)
                }
            }

            var allowTools = toolsActive
            var toolRoundsUsed = 0
            var callsMade = Set<String>()
            var round = 0
            while round < 6 {
                guard let idx = index(of: convID), !Task.isCancelled else { return }
                let history = conversations[idx].messages
                let placeholder = ChatMessage(role: .assistant, text: "")
                let placeholderID = placeholder.id
                conversations[idx].messages.append(placeholder)

                var config = GenerationConfig.fromDefaults()
                if !model.supportsThinking { config.thinking = true }  // suffix only matters for Qwen3
                if allowTools {
                    config.systemPrompt += ToolRunner.instructions(
                        for: enabledTools,
                        dialect: model.usesLlamaToolFormat ? .llama : .hermes)
                }
                if !online {
                    // Without this it answers current-affairs questions from stale
                    // training data with full confidence — it once named a CEO who
                    // died in 2011 — and the user has no signal that it couldn't check.
                    config.systemPrompt += """


                    This phone currently has no internet connection — it is offline, which is temporary. \
                    If asked to look something up, read a web page, or about anything that changes over \
                    time, say that the phone is offline right now so you cannot check, and that connecting \
                    to Wi-Fi or mobile data would let you. Do not say you are unable to browse in general; \
                    the limitation is the missing connection. Give your best recollection after saying so, \
                    noting it may be out of date.
                    """
                }
                let stats = try await engine.reply(history: history, config: config) { [weak self] token in
                    Task { @MainActor in
                        guard let self,
                              let cIdx = self.index(of: convID),
                              let mIdx = self.conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID })
                        else { return }
                        self.conversations[cIdx].messages[mIdx].text += token
                    }
                }

                guard let cIdx = index(of: convID),
                      let mIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID })
                else { return }
                let replyText = conversations[cIdx].messages[mIdx].text

                // The model asked for a tool: run it, show a chip, and go again.
                if allowTools, !Task.isCancelled,
                   let call = ToolRunner.parseCall(replyText) {
                    // Asking the same thing again, or asking too many times,
                    // means it's stuck rather than working. Drop the repeated
                    // call — it would only add another chip — withdraw the
                    // tools, and let it answer in words.
                    let signature = ToolRunner.signature(for: call)
                    if callsMade.contains(signature) || toolRoundsUsed >= 3 {
                        conversations[cIdx].messages.remove(at: mIdx)
                        allowTools = false
                        round += 1
                        continue
                    }
                    callsMade.insert(signature)
                    toolRoundsUsed += 1
                    conversations[cIdx].messages[mIdx].role = .tool
                    conversations[cIdx].messages[mIdx].text = ToolRunner.label(for: call)
                    // Assume nothing was found until the tool says otherwise.
                    // Showing the chip here and hiding it afterwards made it
                    // FLASH on screen for a frame or two before vanishing —
                    // briefly claiming a lookup that found nothing. A chip is
                    // earned by a result.
                    conversations[cIdx].messages[mIdx].toolFoundNothing = true
                    let outcome = await ToolRunner.execute(call, context: toolContext)
                    if let tIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID }) {
                        // The text always goes to the model — it has to be told
                        // a lookup came back empty, or it calls again.
                        conversations[cIdx].messages[tIdx].hiddenContext = outcome.text
                        conversations[cIdx].messages[tIdx].toolFoundNothing = !outcome.foundSomething
                    }
                    saveConversation(convID)
                    round += 1
                    continue
                }

                // What the user would actually see. A reply made entirely of a
                // tool call the loop didn't take isn't empty — it's JSON that
                // gets stripped before display, leaving a bare "…" under a row
                // of chips and no answer. That is what "three Device Info
                // blocks and then nothing" was.
                // ⚠️ STRIP THINKING TOO. The first version of this check only
                // stripped tool calls, so a reply consisting of the single
                // token "<think>" — which Qwen3 4B does emit, then stops —
                // counted as non-empty, skipped the retry, and was displayed as
                // a bare "…" with "1 tokens" under it. Anything the view hides
                // has to be hidden here as well, or the guard doesn't guard.
                let visible = ToolRunner
                    .stripCalls(LlamaEngine.stripThinking(replyText))
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                if visible.isEmpty, allowTools, !Task.isCancelled {
                    conversations[cIdx].messages.remove(at: mIdx)
                    allowTools = false
                    round += 1
                    continue
                }

                if replyText.isEmpty {
                    // Stopped before any token arrived
                    conversations[cIdx].messages.remove(at: mIdx)
                } else if visible.isEmpty {
                    // Tools are already off and it still produced nothing
                    // usable. Say so rather than leaving a silent "…".
                    conversations[cIdx].messages[mIdx].text =
                        "I couldn't answer that one. Try asking again, or rephrase it."
                } else if stats.tokens > 0, stats.seconds > 0.05 {
                    conversations[cIdx].messages[mIdx].stats =
                        String(format: "%.1f tok/s · %d tokens", Double(stats.tokens) / stats.seconds, stats.tokens)
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--autotest") {
                    print("AUTOTEST_REPLY>>> \(replyText.isEmpty ? "(removed)" : replyText)")
                    print("AUTOTEST_STATS>>> \(stats.tokens) tokens in \(String(format: "%.1f", stats.seconds))s")
                }
                #endif
                break
            }
        } catch is CancellationError {
            // user stopped — partial text stays
        } catch {
            loadedModelID = nil
            if let idx = index(of: convID) {
                conversations[idx].messages.append(ChatMessage(role: .system, text: "Error: \(error.localizedDescription)"))
            }
        }
    }

    /// Draws a picture for the latest request with the on-device image model.
    private func runImageGeneration(convID: UUID?, prompt: String, modelStore: ModelStore) async {
        // Best downloaded image model (BEST before FAST).
        guard let model = ModelCatalog.imagePlan.reversed()
                .map(\.model)
                .first(where: { modelStore.states[$0.id] == .downloaded }),
              let root = ImageCore.resourcesRoot(in: modelStore.extractedURL(for: model)) else {
            if let idx = index(of: convID) {
                conversations[idx].messages.append(ChatMessage(
                    role: .system,
                    text: "To make pictures, download a model in Models → Images."))
            }
            return
        }

        let cleaned = ImageIntent.cleanPrompt(prompt)
        let placeholder = ChatMessage(role: .assistant, text: "Drawing…")
        let placeholderID = placeholder.id
        guard let idx = index(of: convID) else { return }
        conversations[idx].messages.append(placeholder)

        await releaseEngines(except: .image)
        do {
            loadingModelName = model.name
            isLoadingModel = true
            try await ImageCore.shared.ensureLoaded(resourcesAt: root)
            isLoadingModel = false

            let started = Date()
            let data = try await ImageCore.shared.generate(
                prompt: cleaned,
                steps: 20,
                seed: UInt32.random(in: 0..<UInt32.max)) { [weak self] fraction in
                    Task { @MainActor in
                        guard let self,
                              let cIdx = self.index(of: convID),
                              let mIdx = self.conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID })
                        else { return }
                        self.conversations[cIdx].messages[mIdx].text = "Drawing… \(Int(fraction * 100))%"
                    }
                }

            // Save beside the chat and show it in the reply.
            let dir = Self.chatsDirectory.deletingLastPathComponent()
                .appendingPathComponent("Attachments", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("\(UUID().uuidString).jpg")
            try data.write(to: file)

            if let cIdx = index(of: convID),
               let mIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID }) {
                conversations[cIdx].messages[mIdx].text = cleaned
                conversations[cIdx].messages[mIdx].imagePath = file.path
                conversations[cIdx].messages[mIdx].stats =
                    String(format: "%.0fs · %@", Date().timeIntervalSince(started), model.name)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } catch is CancellationError {
            if let cIdx = index(of: convID),
               let mIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID }) {
                conversations[cIdx].messages.remove(at: mIdx)
            }
        } catch {
            if let cIdx = index(of: convID),
               let mIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID }) {
                conversations[cIdx].messages.remove(at: mIdx)
            }
            if let idx = index(of: convID) {
                conversations[idx].messages.append(ChatMessage(role: .system, text: "Picture error: \(error.localizedDescription)"))
            }
        }
    }

    /// Answers the latest photo question with the on-device vision model.
    private func runVisionGeneration(convID: UUID?, modelStore: ModelStore) async {
        let vision = ModelCatalog.smolVLM
        guard modelStore.states[vision.id] == .downloaded else {
            if let idx = index(of: convID) {
                conversations[idx].messages.append(ChatMessage(
                    role: .system,
                    text: "To ask about photos, download \(vision.name) in the Models tab (Photos section)."))
            }
            return
        }
        await releaseEngines(except: .vision)
        do {
            loadingModelName = vision.name
            isLoadingModel = true
            try await VisionCore.shared.ensureLoaded(
                modelPath: modelStore.localURL(for: vision).path,
                mmprojPath: modelStore.mmprojURL(for: vision).path)
            isLoadingModel = false

            guard let idx = index(of: convID), !Task.isCancelled else { return }
            let history = conversations[idx].messages
            guard let lastUser = history.last(where: { $0.role == .user }),
                  let imagePath = lastUser.imagePath,
                  let imageData = try? Data(contentsOf: URL(fileURLWithPath: imagePath)) else { return }

            // The image marker stands in for the photo inside the templated prompt.
            let marker = VisionCore.marker
            var mapped: [(role: String, content: String)] = history.compactMap { msg in
                switch msg.role {
                case .user:
                    let content = msg.id == lastUser.id ? "\(marker)\n\(msg.text)" : msg.text
                    return ("user", content)
                case .assistant:
                    return msg.text.isEmpty ? nil : ("assistant", LlamaEngine.stripThinking(msg.text))
                case .system, .tool:
                    return nil
                }
            }
            mapped.insert(("system", GenerationConfig.fromDefaults().systemPrompt), at: 0)

            let placeholder = ChatMessage(role: .assistant, text: "")
            let placeholderID = placeholder.id
            conversations[idx].messages.append(placeholder)

            let config = GenerationConfig.fromDefaults()
            let stats = try await VisionCore.shared.reply(
                imageData: imageData,
                history: mapped,
                temperature: Float(config.temperature),
                topP: Float(config.topP),
                maxTokens: config.maxTokens) { [weak self] token in
                    Task { @MainActor in
                        guard let self,
                              let cIdx = self.index(of: convID),
                              let mIdx = self.conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID })
                        else { return }
                        self.conversations[cIdx].messages[mIdx].text += token
                    }
                }

            if let cIdx = index(of: convID),
               let mIdx = conversations[cIdx].messages.firstIndex(where: { $0.id == placeholderID }) {
                if conversations[cIdx].messages[mIdx].text.isEmpty {
                    conversations[cIdx].messages.remove(at: mIdx)
                } else if stats.tokens > 0, stats.seconds > 0.05 {
                    conversations[cIdx].messages[mIdx].stats =
                        String(format: "%.1f tok/s · %d tokens · %@", Double(stats.tokens) / stats.seconds, stats.tokens, vision.name)
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        } catch is CancellationError {
            // user stopped — partial text stays
        } catch {
            if let idx = index(of: convID) {
                conversations[idx].messages.append(ChatMessage(role: .system, text: "Photo error: \(error.localizedDescription)"))
            }
        }
    }
}
