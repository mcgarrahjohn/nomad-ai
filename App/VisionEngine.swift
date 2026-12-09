import Foundation
import llama

/// Photo understanding via llama.cpp multimodal (mtmd): a small vision model
/// plus its image projector, answering questions about an attached photo.
actor VisionCore {
    static let shared = VisionCore()

    private var model: OpaquePointer?      // llama_model
    private var mctx: OpaquePointer?       // mtmd_context
    private var loadedKey: String?

    func ensureLoaded(modelPath: String, mmprojPath: String) throws {
        let key = modelPath + "|" + mmprojPath
        guard loadedKey != key else { return }
        unload()
        llama_backend_init()
        var mparams = llama_model_default_params()
        #if targetEnvironment(simulator)
        mparams.n_gpu_layers = 0  // the simulator's emulated Metal computes garbage — use CPU
        #else
        mparams.n_gpu_layers = 99
        #endif
        guard let m = llama_model_load_from_file(modelPath, mparams) else {
            throw EngineError.loadFailed
        }
        var tparams = mtmd_context_params_default()
        #if targetEnvironment(simulator)
        tparams.use_gpu = false
        #else
        tparams.use_gpu = true
        #endif
        tparams.print_timings = false
        tparams.n_threads = Int32(max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
        guard let mc = mtmd_init_from_file(mmprojPath, m, tparams) else {
            llama_model_free(m)
            throw EngineError.loadFailed
        }
        model = m
        mctx = mc
        loadedKey = key
    }

    func unload() {
        if let mctx { mtmd_free(mctx) }
        if let model { llama_model_free(model) }
        mctx = nil; model = nil; loadedKey = nil
    }

    /// The marker string that stands in for the image inside the prompt.
    static var marker: String { String(cString: mtmd_default_marker()) }

    func reply(imageData: Data,
               history: [(role: String, content: String)],
               temperature: Float, topP: Float, maxTokens: Int,
               onToken: @escaping @Sendable (String) -> Void) throws -> GenerationStats {
        guard let model, let mctx else { throw EngineError.noModel }
        guard let vocab = llama_model_get_vocab(model) else { throw EngineError.loadFailed }

        // 1. Build the prompt with the model's own chat template.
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
        let prompt = String(decoding: buf[0..<Int(written)].map { UInt8(bitPattern: $0) }, as: UTF8.self)

        // 2. Decode the image bytes into a bitmap (jpg/png/etc).
        let wrapper = imageData.withUnsafeBytes { raw -> mtmd_helper_bitmap_wrapper in
            mtmd_helper_bitmap_init_from_buf(mctx,
                                             raw.bindMemory(to: UInt8.self).baseAddress,
                                             imageData.count,
                                             false,
                                             mtmd_helper_init_opt_default())
        }
        guard let bitmap = wrapper.bitmap else { throw EngineError.decodeFailed }
        defer { mtmd_bitmap_free(bitmap) }

        // 3. Tokenize text + image together.
        guard let chunks = mtmd_input_chunks_init() else { throw EngineError.templateFailed }
        defer { mtmd_input_chunks_free(chunks) }
        let tokRC: Int32 = prompt.withCString { cs in
            var itext = mtmd_input_text(text: cs, text_len: strlen(cs),
                                        add_special: true, parse_special: true)
            var bitmaps: [OpaquePointer?] = [bitmap]
            return withUnsafePointer(to: &itext) { tp in
                bitmaps.withUnsafeMutableBufferPointer { bp in
                    mtmd_tokenize(mctx, chunks, tp, bp.baseAddress, 1)
                }
            }
        }
        guard tokRC == 0 else { throw EngineError.templateFailed }

        // 4. Fresh llama context per reply.
        var cparams = llama_context_default_params()
        cparams.n_ctx = 4096
        cparams.n_batch = 1024
        cparams.n_ubatch = 1024
        let threads = Int32(max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
        cparams.n_threads = threads
        cparams.n_threads_batch = threads
        guard let lctx = llama_init_from_model(model, cparams) else { throw EngineError.decodeFailed }
        defer { llama_free(lctx) }

        // 5. Evaluate all chunks (text + image embeddings).
        var nPast: llama_pos = 0
        guard mtmd_helper_eval_chunks(mctx, lctx, chunks, 0, 0, 1024, true, &nPast) == 0 else {
            throw EngineError.decodeFailed
        }

        // 6. Sample the reply, streaming UTF-8-safe pieces.
        let smpl = llama_sampler_chain_init(llama_sampler_chain_default_params())
        defer { llama_sampler_free(smpl) }
        llama_sampler_chain_add(smpl, llama_sampler_init_top_p(topP, 1))
        llama_sampler_chain_add(smpl, llama_sampler_init_temp(max(0.05, temperature)))
        llama_sampler_chain_add(smpl, llama_sampler_init_dist(UInt32.random(in: 0..<UInt32.max)))

        var pendingBytes: [UInt8] = []
        var generated = 0
        let maxNewTokens = maxTokens <= 0 ? 1024 : max(64, maxTokens)
        var newToken: llama_token = 0
        let startTime = Date()

        while generated < maxNewTokens && !Task.isCancelled {
            newToken = llama_sampler_sample(smpl, lctx, -1)
            if llama_vocab_is_eog(vocab, newToken) { break }

            var piece = [CChar](repeating: 0, count: 256)
            let pieceLen = llama_token_to_piece(vocab, newToken, &piece, 256, 0, true)
            if pieceLen > 0 {
                pendingBytes.append(contentsOf: piece[0..<Int(pieceLen)].map { UInt8(bitPattern: $0) })
                if let text = String(bytes: pendingBytes, encoding: .utf8) {
                    onToken(text)
                    pendingBytes.removeAll()
                }
            }

            let rc = withUnsafeMutablePointer(to: &newToken) { p in
                let batch = llama_batch_get_one(p, 1)
                return llama_decode(lctx, batch)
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
