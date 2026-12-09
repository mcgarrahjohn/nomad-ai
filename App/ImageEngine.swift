import Foundation
import CoreML
import UIKit
import StableDiffusion

/// On-device picture generation via Apple's Core ML Stable Diffusion pipeline.
/// Runs on the Neural Engine; nothing leaves the phone.
actor ImageCore {
    static let shared = ImageCore()

    private var pipeline: StableDiffusionPipeline?
    private var loadedPath: String?

    /// Apple ships these as a folder of compiled models; find the one holding them.
    nonisolated static func resourcesRoot(in directory: URL) -> URL? {
        let fm = FileManager.default
        func holdsModels(_ url: URL) -> Bool {
            fm.fileExists(atPath: url.appendingPathComponent("TextEncoder.mlmodelc").path)
                || fm.fileExists(atPath: url.appendingPathComponent("vocab.json").path)
        }
        if holdsModels(directory) { return directory }
        guard let kids = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return nil
        }
        for kid in kids where kid.hasDirectoryPath {
            if holdsModels(kid) { return kid }
            if let deeper = resourcesRoot(in: kid) { return deeper }
        }
        return nil
    }

    func ensureLoaded(resourcesAt root: URL) throws {
        guard loadedPath != root.path else { return }
        unload()
        let config = MLModelConfiguration()
        // split_einsum builds are tuned for the Neural Engine.
        config.computeUnits = .cpuAndNeuralEngine
        let pipe = try StableDiffusionPipeline(resourcesAt: root,
                                               controlNet: [],
                                               configuration: config,
                                               disableSafety: true,
                                               reduceMemory: true)
        try pipe.loadResources()
        pipeline = pipe
        loadedPath = root.path
    }

    func unload() {
        pipeline?.unloadResources()
        pipeline = nil
        loadedPath = nil
    }

    /// Generates one picture, reporting step progress (0...1).
    func generate(prompt: String, steps: Int, seed: UInt32,
                  onProgress: @escaping @Sendable (Double) -> Void) throws -> Data {
        guard let pipeline else { throw EngineError.noModel }
        var config = StableDiffusionPipeline.Configuration(prompt: prompt)
        config.stepCount = steps
        config.seed = seed
        config.guidanceScale = 7.5
        config.imageCount = 1
        config.disableSafety = true
        config.schedulerType = .dpmSolverMultistepScheduler

        let images = try pipeline.generateImages(configuration: config) { progress in
            onProgress(Double(progress.step) / Double(max(1, progress.stepCount)))
            return !Task.isCancelled
        }
        guard let cg = images.compactMap({ $0 }).first,
              let data = UIImage(cgImage: cg).jpegData(compressionQuality: 0.92) else {
            throw EngineError.decodeFailed
        }
        return data
    }
}

/// Decides when a chat turn should produce a picture, per the Images setting.
enum ImageIntent {
    /// Phrases that clearly ask for a picture rather than text.
    private static let cues = [
        "draw ", "draw me", "paint ", "picture of", "image of", "photo of",
        "generate an image", "generate a picture", "make an image", "make a picture",
        "create an image", "create a picture", "illustration of", "render ",
        "show me what", "visualize ",
    ]

    /// True when this message should be answered with a generated picture.
    static func wantsImage(_ text: String, mode: String) -> Bool {
        switch mode {
        case "off": return false
        case "on": return true
        default:
            let lower = text.lowercased()
            return cues.contains { lower.contains($0) }
        }
    }

    /// Strips the instruction words so the model gets a clean subject.
    static func cleanPrompt(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let leaders = ["please ", "can you ", "could you ", "draw me a ", "draw me an ", "draw me ",
                       "draw a ", "draw an ", "draw ", "paint a ", "paint an ", "paint ",
                       "generate an image of ", "generate a picture of ", "generate an image ",
                       "make an image of ", "make a picture of ", "create an image of ",
                       "create a picture of ", "show me a picture of ", "show me an image of ",
                       "a picture of ", "an image of ", "a photo of ", "illustration of ",
                       "render ", "visualize "]
        var changed = true
        while changed {
            changed = false
            let lower = s.lowercased()
            for lead in leaders where lower.hasPrefix(lead) {
                s = String(s.dropFirst(lead.count))
                changed = true
                break
            }
        }
        return s.isEmpty ? text : s
    }
}
