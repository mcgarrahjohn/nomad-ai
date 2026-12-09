import Foundation
import llama

/// On-device text embeddings via llama.cpp — powers document search.
/// Tiny models, CPU inference: instant and battery-friendly.
actor EmbeddingCore {
    static let shared = EmbeddingCore()

    private var model: OpaquePointer?
    private var vocab: OpaquePointer?
    private var ctx: OpaquePointer?
    private var loadedPath: String?

    func ensureLoaded(path: String) throws {
        guard loadedPath != path else { return }
        unload()
        var mparams = llama_model_default_params()
        mparams.n_gpu_layers = 0
        guard let m = llama_model_load_from_file(path, mparams) else { throw EngineError.loadFailed }
        model = m
        vocab = llama_model_get_vocab(m)
        var cparams = llama_context_default_params()
        cparams.n_ctx = 2048
        cparams.n_batch = 2048
        cparams.n_ubatch = 2048
        cparams.embeddings = true
        cparams.pooling_type = LLAMA_POOLING_TYPE_MEAN
        let threads = Int32(max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
        cparams.n_threads = threads
        cparams.n_threads_batch = threads
        guard let c = llama_init_from_model(m, cparams) else {
            llama_model_free(m); model = nil; vocab = nil
            throw EngineError.loadFailed
        }
        ctx = c
        loadedPath = path
    }

    func unload() {
        if let ctx { llama_free(ctx) }
        if let model { llama_model_free(model) }
        ctx = nil; model = nil; vocab = nil; loadedPath = nil
    }

    /// Mean-pooled, L2-normalized embedding per text.
    func embed(_ texts: [String]) throws -> [[Float]] {
        guard let model, let vocab, let ctx else { throw EngineError.noModel }
        let nEmbd = Int(llama_model_n_embd(model))
        var result: [[Float]] = []
        result.reserveCapacity(texts.count)

        for text in texts {
            var tokens = [llama_token](repeating: 0, count: max(64, text.utf8.count + 16))
            var count: Int32 = 0
            text.withCString { cs in
                count = llama_tokenize(vocab, cs, Int32(strlen(cs)), &tokens, Int32(tokens.count), true, true)
            }
            if count < 0 {
                tokens = [llama_token](repeating: 0, count: Int(-count))
                text.withCString { cs in
                    count = llama_tokenize(vocab, cs, Int32(strlen(cs)), &tokens, Int32(tokens.count), true, true)
                }
            }
            guard count > 0 else {
                result.append([Float](repeating: 0, count: nEmbd))
                continue
            }
            let capped = Int(min(count, 2000))

            if let mem = llama_get_memory(ctx) {
                llama_memory_clear(mem, true)
            }
            var batch = llama_batch_init(Int32(capped), 0, 1)
            defer { llama_batch_free(batch) }
            for i in 0..<capped {
                batch.token[i] = tokens[i]
                batch.pos[i] = llama_pos(i)
                batch.n_seq_id[i] = 1
                batch.seq_id[i]![0] = 0
                batch.logits[i] = 1
            }
            batch.n_tokens = Int32(capped)
            guard llama_encode(ctx, batch) >= 0,
                  let emb = llama_get_embeddings_seq(ctx, 0) else {
                throw EngineError.decodeFailed
            }
            var vec = Array(UnsafeBufferPointer(start: emb, count: nEmbd))
            let norm = (vec.reduce(Float(0)) { $0 + $1 * $1 }).squareRoot()
            if norm > 0 { vec = vec.map { $0 / norm } }
            result.append(vec)
        }
        return result
    }
}

/// Splits a document, finds the parts that answer the question, on-device.
enum DocumentSearch {
    /// Overlapping character chunks, split on sentence-ish boundaries where possible.
    static func chunk(_ text: String, size: Int = 900, overlap: Int = 150) -> [String] {
        guard text.count > size else { return [text] }
        var chunks: [String] = []
        var start = text.startIndex
        while start < text.endIndex {
            let hardEnd = text.index(start, offsetBy: size, limitedBy: text.endIndex) ?? text.endIndex
            var end = hardEnd
            // Prefer to break at a newline or sentence end near the boundary.
            if hardEnd < text.endIndex {
                let windowStart = text.index(hardEnd, offsetBy: -200, limitedBy: start) ?? start
                if let brk = text.range(of: "\n", options: .backwards, range: windowStart..<hardEnd)?.upperBound
                    ?? text.range(of: ". ", options: .backwards, range: windowStart..<hardEnd)?.upperBound {
                    end = brk
                }
            }
            chunks.append(String(text[start..<end]).trimmingCharacters(in: .whitespacesAndNewlines))
            if end >= text.endIndex { break }
            start = text.index(end, offsetBy: -overlap, limitedBy: text.startIndex) ?? text.startIndex
            if start >= end { start = end }
        }
        return chunks.filter { !$0.isEmpty }
    }

    /// The document parts most relevant to the question, in document order.
    static func topChunks(question: String, document: String,
                          modelPath: String, k: Int = 4) async throws -> [String] {
        let chunks = chunk(document)
        guard chunks.count > k else { return chunks }
        try await EmbeddingCore.shared.ensureLoaded(path: modelPath)
        let vectors = try await EmbeddingCore.shared.embed([question] + chunks)
        guard let q = vectors.first else { return Array(chunks.prefix(k)) }
        let scored = vectors.dropFirst().enumerated().map { (i, v) -> (Int, Float) in
            (i, zip(q, v).reduce(0) { $0 + $1.0 * $1.1 })
        }
        let top = scored.sorted { $0.1 > $1.1 }.prefix(k).map(\.0).sorted()
        return top.map { chunks[$0] }
    }
}
