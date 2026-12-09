import Foundation
import llama

enum EngineError: LocalizedError {
    case loadFailed
    case noModel
    case templateFailed
    case decodeFailed

    var errorDescription: String? {
        switch self {
        case .loadFailed: return "Could not load the model file."
        case .noModel: return "No model is loaded."
        case .templateFailed: return "Could not build the chat prompt."
        case .decodeFailed: return "The model failed while generating."
        }
    }
}

/// Real on-device inference via llama.cpp (llama.xcframework, Metal-accelerated).
/// All llama.cpp state lives inside this actor so calls are serialized.
actor LlamaCore {
    private var loadedPath: String?
    private var model: OpaquePointer?

    /// How much conversation to keep, chosen from what this phone can afford
    /// rather than exposed as a setting. The weights sit in memory alongside the
    /// KV cache, so a big model on a small phone gets a shorter window. Kept
    /// deliberately conservative: running out of memory kills the app outright,
    /// while a shorter window only loses the oldest turns.
    static func contextLength(forModelAt path: String?) -> Int {
        let ramGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
        var weightsGB = 1.5
        if let path,
           let size = try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int64 {
            weightsGB = Double(size) / 1_073_741_824
        }
        // iOS grants an app well under half the device's RAM; leave room for the
        // rest of the app and the system on top of the weights.
        let budgetGB = max(0.25, ramGB * 0.32 - weightsGB)
        // ~0.06 GB per 1k tokens with the 8-bit KV cache, across these models.
        let affordable = Int((budgetGB / 0.06) * 1000)
        return min(8192, max(2048, (affordable / 1024) * 1024))
    }
    private var vocab: OpaquePointer?

    func load(path: String) throws {
        unload()
        llama_backend_init()
        var mparams = llama_model_default_params()
        #if targetEnvironment(simulator)
        mparams.n_gpu_layers = 0  // the simulator's emulated Metal computes garbage — use CPU
        #else
        mparams.n_gpu_layers = 99 // offload everything to Metal
        #endif
        guard let m = llama_model_load_from_file(path, mparams) else {
            throw EngineError.loadFailed
        }
        model = m
        vocab = llama_model_get_vocab(m)
        loadedPath = path
    }

    func unload() {
        if let model { llama_model_free(model) }
        model = nil
        vocab = nil
        loadedPath = nil
    }

    func generate(history: [(role: String, content: String)],
                  temperature: Float, topP: Float, maxTokens: Int, thinking: Bool,
                  onToken: @escaping @Sendable (String) -> Void) throws -> GenerationStats {
        guard let model, let vocab else { throw EngineError.noModel }

        // 1. Build the prompt with the model's own chat template
        let tmpl = llama_model_chat_template(model, nil)
        var cStrings: [UnsafeMutablePointer<CChar>] = []
        defer { cStrings.forEach { free($0) } }
        var cMsgs: [llama_chat_message] = history.map { msg in
            let r = strdup(msg.role)!
            let c = strdup(msg.content)!
            cStrings.append(r)
            cStrings.append(c)
            return llama_chat_message(role: r, content: c)
        }
        var bufSize: Int32 = 32768
        var buf = [CChar](repeating: 0, count: Int(bufSize))
        var written = llama_chat_apply_template(tmpl, &cMsgs, cMsgs.count, true, &buf, bufSize)
        if written > bufSize {
            bufSize = written
            buf = [CChar](repeating: 0, count: Int(bufSize))
            written = llama_chat_apply_template(tmpl, &cMsgs, cMsgs.count, true, &buf, bufSize)
        }
        guard written > 0 else { throw EngineError.templateFailed }
        var prompt = String(decoding: buf[0..<Int(written)].map { UInt8(bitPattern: $0) }, as: UTF8.self)

        // Thinking off = PRE-FILL an empty reasoning block, which is what the
        // Qwen3 template does for `enable_thinking: false`. We used to append
        // "/no_think" to the user turn, an older convention this model does not
        // honour: it emitted an opening `<think>` of its own and sometimes
        // stopped there, one token in, leaving the turn with no answer at all.
        // The template ends with `<|im_start|>assistant\n`, so the block goes
        // straight on the end of the prompt.
        if !thinking {
            prompt += "<think>\n\n</think>\n\n"
        }

        // 2. Tokenize
        var tokens = [llama_token](repeating: 0, count: Int(written) + 64)
        var tokenCount: Int32 = 0
        prompt.withCString { cs in
            tokenCount = llama_tokenize(vocab, cs, Int32(strlen(cs)), &tokens, Int32(tokens.count), true, true)
        }
        if tokenCount < 0 {
            tokens = [llama_token](repeating: 0, count: Int(-tokenCount))
            prompt.withCString { cs in
                tokenCount = llama_tokenize(vocab, cs, Int32(strlen(cs)), &tokens, Int32(tokens.count), true, true)
            }
        }
        guard tokenCount > 0 else { throw EngineError.templateFailed }
        tokens = Array(tokens[0..<Int(tokenCount)])

        // 3. Fresh context per reply (simple + robust; avoids KV-cache bookkeeping)
        var cparams = llama_context_default_params()
        cparams.n_ctx = UInt32(Self.contextLength(forModelAt: loadedPath))
        // 8-bit KV cache: roughly halves what the context costs in memory, for a
        // quality difference that isn't noticeable at these sizes. Without it the
        // larger windows below would not fit alongside the model weights.
        cparams.type_k = GGML_TYPE_Q8_0
        cparams.type_v = GGML_TYPE_Q8_0
        cparams.n_batch = UInt32(max(512, Int(tokenCount) + 8))
        let threads = Int32(max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
        cparams.n_threads = threads
        cparams.n_threads_batch = threads
        guard let ctx = llama_init_from_model(model, cparams) else { throw EngineError.decodeFailed }
        defer { llama_free(ctx) }

        // 4. Sampler chain: temperature + top-p
        let smpl = llama_sampler_chain_init(llama_sampler_chain_default_params())
        defer { llama_sampler_free(smpl) }
        llama_sampler_chain_add(smpl, llama_sampler_init_top_p(topP, 1))
        llama_sampler_chain_add(smpl, llama_sampler_init_temp(max(0.05, temperature)))
        llama_sampler_chain_add(smpl, llama_sampler_init_dist(UInt32.random(in: 0..<UInt32.max)))

        // 5. Decode the prompt
        var rc: Int32 = tokens.withUnsafeMutableBufferPointer { bp in
            let batch = llama_batch_get_one(bp.baseAddress, Int32(bp.count))
            return llama_decode(ctx, batch)
        }
        guard rc == 0 else { throw EngineError.decodeFailed }

        // 6. Generation loop with UTF-8-safe streaming
        var pendingBytes: [UInt8] = []
        var generated = 0
        // 0 = Auto: give the model room and let it finish on its own.
        let maxNewTokens = maxTokens <= 0 ? 2048 : max(64, maxTokens)
        var newToken: llama_token = 0
        let startTime = Date()

        while generated < maxNewTokens && !Task.isCancelled {
            newToken = llama_sampler_sample(smpl, ctx, -1)
            if llama_vocab_is_eog(vocab, newToken) { break }

            var piece = [CChar](repeating: 0, count: 256)
            let pieceLen = llama_token_to_piece(vocab, newToken, &piece, 256, 0, true)
            if pieceLen > 0 {
                pendingBytes.append(contentsOf: piece[0..<Int(pieceLen)].map { UInt8(bitPattern: $0) })
                // Emit only when the pending buffer is valid UTF-8 (tokens can split characters)
                if let text = String(bytes: pendingBytes, encoding: .utf8) {
                    onToken(text)
                    pendingBytes.removeAll()
                }
            }

            rc = withUnsafeMutablePointer(to: &newToken) { p in
                let batch = llama_batch_get_one(p, 1)
                return llama_decode(ctx, batch)
            }
            if rc != 0 { break }
            generated += 1
        }
        if !pendingBytes.isEmpty, let tail = String(bytes: pendingBytes, encoding: .utf8) {
            onToken(tail)
        }
        return GenerationStats(tokens: generated, seconds: Date().timeIntervalSince(startTime))
    }
}

/// ChatEngine adapter used by the UI.
final class LlamaEngine: ChatEngine {
    private let core = LlamaCore()

    func loadModel(at url: URL) async throws {
        try await core.load(path: url.path)
    }

    @discardableResult
    func reply(history: [ChatMessage], config: GenerationConfig,
               onToken: @escaping @Sendable (String) -> Void) async throws -> GenerationStats {
        // Tool results from EARLIER turns are dropped.
        //
        // A lookup's passages can run to a couple of thousand characters, and
        // once the model has written its answer from them they are spent — but
        // they used to sit in the history for the rest of the conversation. Ask
        // three survival questions in one chat and most of a 4k context is old
        // manual text, crowding out the conversation itself.
        //
        // Everything after the last user message belongs to the turn being
        // answered now, so that is what's kept.
        let currentTurn = history.lastIndex { $0.role == .user } ?? 0
        var mapped: [(role: String, content: String)] = history.enumerated().compactMap { index, msg in
            switch msg.role {
            case .user:
                // Attached-document text travels with the message but never shows in the UI.
                let content = msg.hiddenContext.map { "\($0)\n\n---\n\n\(msg.text)" } ?? msg.text
                return ("user", content)
            case .assistant:
                guard !msg.text.isEmpty else { return nil }
                // Past reasoning is noise to the model — send only the final answers back.
                return ("assistant", Self.stripThinking(msg.text))
            case .tool:
                guard index > currentTurn else { return nil }
                // Qwen3 expects a tool result as a USER turn wrapped in
                // <tool_response> tags — that is what its chat template emits,
                // and what it was trained on. The `tool` role looks more
                // correct, but `llama_chat_apply_template` is not the jinja
                // template: it falls back to plain ChatML, which renders the
                // role as `<|im_start|>tool`, a sequence the model has never
                // seen. The wrapper is what stops it counterfeiting results.
                guard let result = msg.hiddenContext else { return nil }
                return ("user", "<tool_response>\n\(result)\n</tool_response>")
            case .system:
                return nil // UI-only notices never go to the model
            }
        }
        let systemPrompt = config.systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !systemPrompt.isEmpty {
            mapped.insert(("system", systemPrompt), at: 0)
        }
        return try await core.generate(history: mapped,
                                       temperature: Float(config.temperature),
                                       topP: Float(config.topP),
                                       maxTokens: config.maxTokens,
                                       thinking: config.thinking,
                                       onToken: onToken)
    }

    func unload() async {
        await core.unload()
    }

    /// Removes a `<think>…</think>` block (closed or still open) from a reply.
    static func stripThinking(_ text: String) -> String {
        guard let start = text.range(of: "<think>") else { return text }
        if let end = text.range(of: "</think>") {
            return (String(text[..<start.lowerBound]) + String(text[end.upperBound...]))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return String(text[..<start.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
