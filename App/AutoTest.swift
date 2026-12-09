import Foundation
import SwiftUI
import UIKit

#if DEBUG
/// Thread-safe string accumulator for streaming callbacks in tests.
final class TextAccumulator: @unchecked Sendable {
    private var text = ""
    private let lock = NSLock()
    func add(_ s: String) { lock.lock(); text += s; lock.unlock() }
    var value: String { lock.lock(); defer { lock.unlock() }; return text }
}

/// End-to-end smoke test, triggered by launching with `--autotest`.
/// Downloads the smallest catalog model if needed, sends a prompt, and prints
/// the streamed reply to the console. Lets CI / CLI verify the full pipeline:
/// catalog → download → disk → llama.cpp load → template → generate → stream.
@MainActor
enum AutoTest {
    /// Asks real questions through the real chat pipeline and prints the whole
    /// transcript — every tool call, every chip label, the final answer.
    ///
    ///     --ask "Who is the CEO of Apple?|How many states are in the US?"
    ///     --ask-model qwen3-4b-q4km        (downloads it if absent)
    ///
    /// This exists because tool-calling bugs are only visible end to end: the
    /// retrieval can be right, the guards can be right, and the turn can still
    /// show a wrong chip or no answer. Checking that by hand on a phone, one
    /// screenshot at a time, is how four wrong "it's fixed" claims happened.
    static func runAskIfRequested(chatStore: ChatStore, modelStore: ModelStore) -> Bool {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "--ask"), i + 1 < args.count else { return false }
        let questions = args[i + 1].split(separator: "|").map(String.init)

        var wanted = "qwen3-4b-q4km"
        if let m = args.firstIndex(of: "--ask-model"), m + 1 < args.count { wanted = args[m + 1] }

        Task {
            print("ASK_TOOLS>>> " + NomadTool.allCases
                .map { "\($0.rawValue)=\($0.isOn ? "on" : "off")" }
                .joined(separator: " "))

            guard let model = ModelCatalog.models.first(where: { $0.id == wanted }) else {
                print("ASK_FAIL>>> no model \(wanted)")
                return
            }
            if modelStore.states[model.id] != .downloaded {
                print("ASK_DOWNLOAD>>> \(model.name) \(model.sizeLabel)")
                modelStore.download(model)
                let deadline = Date().addingTimeInterval(3600)
                while modelStore.states[model.id] != .downloaded {
                    if Date() > deadline { print("ASK_FAIL>>> download timed out"); return }
                    if case .notDownloaded = modelStore.states[model.id] ?? .notDownloaded {
                        print("ASK_FAIL>>> download failed: \(modelStore.lastError ?? "unknown")")
                        return
                    }
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                }
            }
            modelStore.activeModelID = model.id
            print("ASK_MODEL>>> \(model.name)")

            // --ask-same-chat keeps one conversation across the questions, so
            // the history grows the way a real chat does. That is the only way
            // to exercise what happens to earlier tool results.
            let sameChat = args.contains("--ask-same-chat")
            if sameChat { chatStore.newChat() }
            for question in questions {
                if !sameChat { chatStore.newChat() }
                print("ASK_Q>>> \(question)")
                chatStore.send(question, modelStore: modelStore)

                let deadline = Date().addingTimeInterval(600)
                while !chatStore.isGenerating && Date() < deadline {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                }
                while chatStore.isGenerating && Date() < deadline {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }

                for message in chatStore.currentMessages where message.role != .user {
                    switch message.role {
                    case .tool:
                        let shown = message.toolFoundNothing == true ? "HIDDEN" : "CHIP"
                        print("ASK_TOOL>>> [\(shown)] \(message.text)")
                    default:
                        let text = message.text.replacingOccurrences(of: "\n", with: " ⏎ ")
                        print("ASK_ANSWER>>> \(text.isEmpty ? "(EMPTY — BUG)" : text)")
                    }
                }
                print("ASK_END>>>")
            }
            print("ASK_DONE>>>")
        }
        return true
    }


    /// Puts the model cards into the states a design pass needs to see — one
    /// tier active, one downloaded, one not — without downloading gigabytes.
    /// Display only: the files aren't there, so don't press anything.
    static func prepareScreenshot(modelStore: ModelStore) {
        guard screenshotTab != nil else { return }
        let plan = ModelCatalog.tierPlan()
        if let balanced = plan[.balanced] {
            modelStore.states[balanced.id] = .downloaded
            modelStore.activeModelID = balanced.id
        }
        if let fast = plan[.fast] { modelStore.states[fast.id] = .downloaded }
    }

    static func runIfRequested(chatStore: ChatStore, modelStore: ModelStore) {
        if ProcessInfo.processInfo.arguments.contains("--autotest-engines") {
            runEngineTests(modelStore: modelStore)
            return
        }
        guard ProcessInfo.processInfo.arguments.contains("--autotest") else { return }
        Task {
            print("AUTOTEST_START>>> device RAM \(ModelCatalog.deviceRAMGB) GB")
            guard let smallest = ModelCatalog.models.min(by: { $0.sizeBytes < $1.sizeBytes }) else { return }

            if modelStore.states[smallest.id] != .downloaded {
                print("AUTOTEST_DOWNLOAD>>> \(smallest.name) (\(smallest.sizeLabel))")
                modelStore.download(smallest)
                let deadline = Date().addingTimeInterval(600)
                while modelStore.states[smallest.id] != .downloaded {
                    if Date() > deadline {
                        print("AUTOTEST_FAIL>>> download timed out")
                        return
                    }
                    if case .notDownloaded = modelStore.states[smallest.id] ?? .notDownloaded {
                        print("AUTOTEST_FAIL>>> download failed: \(modelStore.lastError ?? "unknown")")
                        return
                    }
                    try? await Task.sleep(nanoseconds: 500_000_000)
                }
                print("AUTOTEST_DOWNLOAD>>> complete")
            }

            modelStore.activeModelID = smallest.id
            chatStore.newChat()
            print("AUTOTEST_SEND>>> prompt sent to \(smallest.name)")
            chatStore.send("Reply with one short sentence: what color is the sky on a clear day?",
                           modelStore: modelStore)

            let deadline = Date().addingTimeInterval(300)
            // Wait for generation to start, then finish
            while !chatStore.isGenerating && Date() < deadline {
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
            while chatStore.isGenerating && Date() < deadline {
                try? await Task.sleep(nanoseconds: 500_000_000)
            }
            // Reply text + stats are printed by ChatStore (AUTOTEST_REPLY>>> / AUTOTEST_STATS>>>)
            print("AUTOTEST_DONE>>>")
        }
    }

    /// Exercises the embedding, whisper, and vision engines against models
    /// already on disk (placed by the harness). `--autotest-engines`.
    static func runEngineTests(modelStore: ModelStore) {
        Task {
            print("ENGINETEST_START>>>")

            // 1. Embeddings: related sentences must beat unrelated ones.
            let miniLM = ModelCatalog.miniLM
            if FileManager.default.fileExists(atPath: modelStore.localURL(for: miniLM).path) {
                do {
                    try await EmbeddingCore.shared.ensureLoaded(path: modelStore.localURL(for: miniLM).path)
                    let vecs = try await EmbeddingCore.shared.embed([
                        "The cat sat on the mat.",
                        "A feline rested on the rug.",
                        "Nuclear fusion powers the sun.",
                    ])
                    let near = zip(vecs[0], vecs[1]).reduce(Float(0)) { $0 + $1.0 * $1.1 }
                    let far = zip(vecs[0], vecs[2]).reduce(Float(0)) { $0 + $1.0 * $1.1 }
                    print(String(format: "ENGINETEST_EMBED>>> near %.3f far %.3f %@",
                                 near, far, near > far ? "PASS" : "FAIL"))
                } catch {
                    print("ENGINETEST_EMBED>>> ERROR \(error.localizedDescription)")
                }
            } else {
                print("ENGINETEST_EMBED>>> SKIP (model missing)")
            }

            // 2. Whisper: loads and runs on a second of silence without crashing.
            let tiny = ModelCatalog.whisperTiny
            if FileManager.default.fileExists(atPath: modelStore.localURL(for: tiny).path) {
                do {
                    try await WhisperCore.shared.ensureLoaded(path: modelStore.localURL(for: tiny).path)
                    let silence = [Float](repeating: 0, count: 16000)
                    let text = try await WhisperCore.shared.transcribe(samples: silence)
                    print("ENGINETEST_WHISPER>>> PASS (heard: \"\(text)\")")
                } catch {
                    print("ENGINETEST_WHISPER>>> ERROR \(error.localizedDescription)")
                }
            } else {
                print("ENGINETEST_WHISPER>>> SKIP (model missing)")
            }

            // 3. Vision: a solid red square must be called red.
            let vlm = ModelCatalog.smolVLM
            if FileManager.default.fileExists(atPath: modelStore.localURL(for: vlm).path),
               FileManager.default.fileExists(atPath: modelStore.mmprojURL(for: vlm).path) {
                do {
                    try await VisionCore.shared.ensureLoaded(
                        modelPath: modelStore.localURL(for: vlm).path,
                        mmprojPath: modelStore.mmprojURL(for: vlm).path)
                    let size = CGSize(width: 256, height: 256)
                    let img = UIGraphicsImageRenderer(size: size).image { ctx in
                        UIColor.red.setFill()
                        ctx.fill(CGRect(origin: .zero, size: size))
                    }
                    let jpeg = img.jpegData(compressionQuality: 0.9)!
                    let accum = TextAccumulator()
                    _ = try await VisionCore.shared.reply(
                        imageData: jpeg,
                        history: [("user", "\(VisionCore.marker)\nWhat color is this image? Answer with one word.")],
                        temperature: 0.1, topP: 0.9, maxTokens: 32) { token in
                            accum.add(token)
                        }
                    let reply = accum.value
                    let pass = reply.lowercased().contains("red")
                    print("ENGINETEST_VISION>>> \(pass ? "PASS" : "FAIL") (said: \"\(reply.trimmingCharacters(in: .whitespacesAndNewlines))\")")
                } catch {
                    print("ENGINETEST_VISION>>> ERROR \(error.localizedDescription)")
                }
            } else {
                print("ENGINETEST_VISION>>> SKIP (model missing)")
            }

            // 4. Image generation: a few steps must produce a real JPEG.
            let sd = ModelCatalog.sd21
            let folder = ModelStore.extractedURL(for: sd)
            if let root = ImageCore.resourcesRoot(in: folder) {
                do {
                    try await ImageCore.shared.ensureLoaded(resourcesAt: root)
                    let started = Date()
                    let data = try await ImageCore.shared.generate(
                        prompt: "a red apple on a wooden table",
                        steps: 4, seed: 42) { _ in }
                    let ok = data.count > 2000 && UIImage(data: data) != nil
                    print("ENGINETEST_IMAGE>>> \(ok ? "PASS" : "FAIL") (\(data.count) bytes in \(Int(Date().timeIntervalSince(started)))s)")
                } catch {
                    print("ENGINETEST_IMAGE>>> ERROR \(error.localizedDescription)")
                }
            } else {
                print("ENGINETEST_IMAGE>>> SKIP (model missing at \(folder.path))")
            }

            print("ENGINETEST_DONE>>>")
        }
    }
}
#endif
