import Foundation

/// One downloadable model in the curated catalog: pinned Hugging Face
/// download URL, expected size, and capability metadata.
/// What a model is for. One section each in the Models tab. No video — on purpose.
enum ModelKind: String, Codable {
    case chat, image, speech, embedding, vision
}

struct CatalogModel: Identifiable, Codable, Equatable {
    let id: String              // stable slug, also used as local filename base
    let name: String
    let description: String
    let sizeBytes: Int64        // approximate download size (display + free-space check)
    let minRAMGB: Int           // device must have at least this much RAM
    let url: URL                // direct GGUF download URL (Hugging Face resolve link)
    let license: String
    var supportsThinking: Bool = false   // honors /think / /no_think (Qwen3 family)
    /// Whether this model can call tools, and which dialect it speaks. Set per
    /// model from testing — size is a poor proxy for format-following.
    var supportsTools: Bool = false
    var usesLlamaToolFormat: Bool = false
    var kind: ModelKind = .chat
    /// False while this kind's engine hasn't shipped yet: listed, not downloadable.
    var available: Bool = true
    /// Vision models ship as two files: the model plus its image projector.
    var mmprojURL: URL? = nil

    /// Image models ship as a compiled-model ZIP; everything else is a single file.
    var isArchive: Bool { kind == .image }
    var filename: String { isArchive ? "\(id).zip" : "\(id).gguf" }
    var mmprojFilename: String { "\(id).mmproj.gguf" }
    /// Where an archive's contents live once extracted.
    var extractedFolderName: String { id }
    var sizeLabel: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }
}

/// The three choices a person actually makes. No model zoo.
enum ModelTier: String, CaseIterable, Identifiable {
    case fast, balanced, best
    var id: String { rawValue }

    /// Uppercase, for the small tracked mono telemetry labels.
    var label: String { rawValue.uppercased() }
    /// Sentence case, for when the tier is set as a heading. "FAST" at heading
    /// size shouts; "Fast" reads as the name of a choice.
    var title: String { rawValue.capitalized }
    var blurb: String {
        switch self {
        case .fast: return "Instant replies. Lightest on battery."
        case .balanced: return "The sweet spot for this phone."
        case .best: return "Smartest answers this phone can run."
        }
    }
    var icon: String {
        switch self {
        case .fast: return "bolt.fill"
        case .balanced: return "scale.3d"
        case .best: return "brain.head.profile"
        }
    }
}

enum ModelCatalog {
    // MARK: Full curated pool (the tier planner picks three per device)

    static let smol135 = CatalogModel(
        id: "smollm2-135m-instruct-q8",
        name: "SmolLM2 135M",
        description: "Tiny and instant — runs on anything.",
        sizeBytes: 145_000_000, minRAMGB: 3,
        url: URL(string: "https://huggingface.co/bartowski/SmolLM2-135M-Instruct-GGUF/resolve/main/SmolLM2-135M-Instruct-Q8_0.gguf")!,
        license: "Apache 2.0")

    static let llama1b = CatalogModel(
        id: "llama-3.2-1b-instruct-q4km",
        name: "Llama 3.2 1B",
        description: "Meta's smallest Llama — quick and capable.",
        sizeBytes: 808_000_000, minRAMGB: 4,
        url: URL(string: "https://huggingface.co/bartowski/Llama-3.2-1B-Instruct-GGUF/resolve/main/Llama-3.2-1B-Instruct-Q4_K_M.gguf")!,
        license: "Llama 3.2 Community License",
        // Tools off: tested on-device three ways (tag format, JSON schema,
        // few-shot examples) and it narrates or invents calls instead of making
        // them — and got the arithmetic wrong every time. Qwen3 handles tools.
        supportsTools: false, usesLlamaToolFormat: true)

    static let qwen3_0_6b = CatalogModel(
        id: "qwen3-0.6b-q4km",
        name: "Qwen3 0.6B",
        description: "Smallest and quickest — for older phones.",
        sizeBytes: 485_000_000, minRAMGB: 3,
        url: URL(string: "https://huggingface.co/bartowski/Qwen_Qwen3-0.6B-GGUF/resolve/main/Qwen_Qwen3-0.6B-Q4_K_M.gguf")!,
        license: "Apache 2.0", supportsThinking: true, supportsTools: true)

    static let qwen3_1_7b = CatalogModel(
        id: "qwen3-1.7b-q4km",
        name: "Qwen3 1.7B",
        description: "Compact with optional step-by-step thinking.",
        sizeBytes: 1_283_000_000, minRAMGB: 4,
        url: URL(string: "https://huggingface.co/bartowski/Qwen_Qwen3-1.7B-GGUF/resolve/main/Qwen_Qwen3-1.7B-Q4_K_M.gguf")!,
        license: "Apache 2.0", supportsThinking: true, supportsTools: true)

    static let qwen3_4b = CatalogModel(
        id: "qwen3-4b-q4km",
        name: "Qwen3 4B",
        description: "Strong reasoning with optional thinking mode.",
        sizeBytes: 2_500_000_000, minRAMGB: 6,
        url: URL(string: "https://huggingface.co/bartowski/Qwen_Qwen3-4B-GGUF/resolve/main/Qwen_Qwen3-4B-Q4_K_M.gguf")!,
        license: "Apache 2.0", supportsThinking: true, supportsTools: true)

    static let qwen3_8b = CatalogModel(
        id: "qwen3-8b-q4km",
        name: "Qwen3 8B",
        description: "Desktop-class answers. Pushes this phone to its limit.",
        sizeBytes: 5_030_000_000, minRAMGB: 8,
        url: URL(string: "https://huggingface.co/bartowski/Qwen_Qwen3-8B-GGUF/resolve/main/Qwen_Qwen3-8B-Q4_K_M.gguf")!,
        license: "Apache 2.0", supportsThinking: true, supportsTools: true)

    // MARK: Photos (vision) — answers questions about an attached photo

    static let smolVLM = CatalogModel(
        id: "smolvlm2-500m",
        name: "SmolVLM2 500M",
        description: "Ask about any photo — small, quick, on-device.",
        sizeBytes: 546_000_000, minRAMGB: 4,
        url: URL(string: "https://huggingface.co/ggml-org/SmolVLM2-500M-Video-Instruct-GGUF/resolve/main/SmolVLM2-500M-Video-Instruct-Q8_0.gguf")!,
        license: "Apache 2.0", kind: .vision,
        mmprojURL: URL(string: "https://huggingface.co/ggml-org/SmolVLM2-500M-Video-Instruct-GGUF/resolve/main/mmproj-SmolVLM2-500M-Video-Instruct-Q8_0.gguf")!)

    // MARK: Speech (Whisper) — FAST / BALANCED / BEST voice typing

    static let whisperTiny = CatalogModel(
        id: "whisper-tiny",
        name: "Whisper Tiny",
        description: "Instant voice typing in 90+ languages.",
        sizeBytes: 78_000_000, minRAMGB: 3,
        url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-tiny.bin")!,
        license: "MIT", kind: .speech)

    static let whisperBase = CatalogModel(
        id: "whisper-base",
        name: "Whisper Base",
        description: "The sweet spot of speed and accuracy.",
        sizeBytes: 148_000_000, minRAMGB: 3,
        url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin")!,
        license: "MIT", kind: .speech)

    static let whisperSmall = CatalogModel(
        id: "whisper-small",
        name: "Whisper Small",
        description: "Most accurate transcription this phone can run.",
        sizeBytes: 488_000_000, minRAMGB: 4,
        url: URL(string: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.bin")!,
        license: "MIT", kind: .speech)

    // MARK: Image generation — FAST / BEST for this phone

    static let sd21 = CatalogModel(
        id: "coreml-sd-2-1-palettized",
        name: "Stable Diffusion 2.1",
        description: "Compressed for phones — the dependable pick.",
        sizeBytes: 1_200_000_000, minRAMGB: 6,
        url: URL(string: "https://huggingface.co/apple/coreml-stable-diffusion-2-1-base-palettized/resolve/main/coreml-stable-diffusion-2-1-base-palettized_split_einsum_v2_compiled.zip")!,
        license: "CreativeML Open RAIL++-M", kind: .image)

    static let sd15 = CatalogModel(
        id: "coreml-sd-1-5-palettized",
        name: "Stable Diffusion 1.5",
        description: "Richer detail — worth the extra wait.",
        sizeBytes: 1_300_000_000, minRAMGB: 6,
        url: URL(string: "https://huggingface.co/apple/coreml-stable-diffusion-v1-5-palettized/resolve/main/coreml-stable-diffusion-v1-5-palettized_split_einsum_v2_compiled.zip")!,
        license: "CreativeML Open RAIL-M", kind: .image)

    // MARK: Documents (knowledge search) — up to 3

    static let miniLM = CatalogModel(
        id: "all-minilm-l6-v2",
        name: "MiniLM",
        description: "Light and quick document search.",
        sizeBytes: 25_000_000, minRAMGB: 3,
        url: URL(string: "https://huggingface.co/second-state/All-MiniLM-L6-v2-Embedding-GGUF/resolve/main/all-MiniLM-L6-v2-Q8_0.gguf")!,
        license: "Apache 2.0", kind: .embedding)

    static let bgeSmall = CatalogModel(
        id: "bge-small-en",
        name: "BGE Small",
        description: "Balanced search quality for bigger libraries.",
        sizeBytes: 36_000_000, minRAMGB: 3,
        url: URL(string: "https://huggingface.co/CompendiumLabs/bge-small-en-v1.5-gguf/resolve/main/bge-small-en-v1.5-q8_0.gguf")!,
        license: "MIT", kind: .embedding)

    static let nomicEmbed = CatalogModel(
        id: "nomic-embed-text-v1.5",
        name: "Nomic Embed",
        description: "Best retrieval for long documents.",
        sizeBytes: 146_000_000, minRAMGB: 4,
        url: URL(string: "https://huggingface.co/nomic-ai/nomic-embed-text-v1.5-GGUF/resolve/main/nomic-embed-text-v1.5.Q8_0.gguf")!,
        license: "Apache 2.0", kind: .embedding)

    /// Everything the app knows about (also seeds download state on launch,
    /// so a model downloaded on a past tier plan keeps working).
    static let models: [CatalogModel] = [
        qwen3_0_6b, qwen3_1_7b, qwen3_4b, qwen3_8b,
        // Kept so anyone who downloaded these before still has them working.
        smol135, llama1b,
        smolVLM,
        whisperTiny, whisperBase, whisperSmall,
        sd21, sd15,
        miniLM, bgeSmall, nomicEmbed,
    ]

    /// The two image choices for this phone (FAST / BEST).
    static let imagePlan: [(tier: ModelTier, model: CatalogModel)] = [(.fast, sd21), (.best, sd15)]
    /// The three voice-typing choices (FAST / BALANCED / BEST).
    static let speechPlan: [(tier: ModelTier, model: CatalogModel)] = [(.fast, whisperTiny), (.balanced, whisperBase), (.best, whisperSmall)]
    /// The three document-search choices (FAST / BALANCED / BEST).
    static let documentPlan: [(tier: ModelTier, model: CatalogModel)] = [(.fast, miniLM), (.balanced, bgeSmall), (.best, nomicEmbed)]

    // MARK: Device fit

    /// Physical RAM of this device in GB (rounded).
    static var deviceRAMGB: Int {
        Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0).rounded())
    }

    /// The three models offered on THIS device — one per tier, sized to RAM.
    /// All three tiers are Qwen3, so every choice has the same abilities —
    /// tools and thinking — and the tier only trades speed against quality.
    /// Mixing families meant some tiers silently lacked tool calling.
    static func tierPlan(ramGB: Int = deviceRAMGB) -> [ModelTier: CatalogModel] {
        switch ramGB {
        case ..<6:
            return [.fast: qwen3_0_6b, .balanced: qwen3_1_7b, .best: qwen3_4b]
        default:
            return [.fast: qwen3_1_7b, .balanced: qwen3_4b, .best: qwen3_8b]
        }
    }

    static func model(id: String) -> CatalogModel? {
        models.first { $0.id == id }
    }
}
