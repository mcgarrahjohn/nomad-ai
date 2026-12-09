import Foundation
import AVFoundation
import whisper

/// On-device speech-to-text via whisper.cpp. No audio ever leaves the phone.
actor WhisperCore {
    static let shared = WhisperCore()

    private var ctx: OpaquePointer?
    private var loadedPath: String?

    func ensureLoaded(path: String) throws {
        guard loadedPath != path else { return }
        unload()
        var cparams = whisper_context_default_params()
        #if targetEnvironment(simulator)
        cparams.use_gpu = false  // the simulator's emulated Metal computes garbage — use CPU
        #endif
        guard let c = whisper_init_from_file_with_params(path, cparams) else {
            throw EngineError.loadFailed
        }
        ctx = c
        loadedPath = path
    }

    func unload() {
        if let ctx { whisper_free(ctx) }
        ctx = nil
        loadedPath = nil
    }

    /// Transcribes 16 kHz mono Float32 samples to text.
    func transcribe(samples: [Float]) throws -> String {
        guard let ctx else { throw EngineError.noModel }
        guard samples.count > 1600 else { return "" }   // under 0.1s: nothing to hear
        var params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY)
        params.print_progress = false
        params.print_realtime = false
        params.print_timestamps = false
        params.print_special = false
        params.no_timestamps = true
        params.n_threads = Int32(max(2, ProcessInfo.processInfo.activeProcessorCount - 2))
        let rc = samples.withUnsafeBufferPointer { bp in
            whisper_full(ctx, params, bp.baseAddress, Int32(bp.count))
        }
        guard rc == 0 else { throw EngineError.decodeFailed }
        var out = ""
        for i in 0..<whisper_full_n_segments(ctx) {
            if let cs = whisper_full_get_segment_text(ctx, i) {
                out += String(cString: cs)
            }
        }
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Thread-safe sample buffer the audio tap writes into from its own thread.
final class SampleSink: @unchecked Sendable {
    private var samples: [Float] = []
    private let lock = NSLock()

    func append(_ chunk: [Float]) {
        lock.lock(); samples.append(contentsOf: chunk); lock.unlock()
    }

    func drain() -> [Float] {
        lock.lock(); defer { lock.unlock() }
        let out = samples
        samples = []
        return out
    }
}

/// Records microphone audio as 16 kHz mono Float32 — whisper's input format.
@MainActor
final class VoiceRecorder: ObservableObject {
    @Published var isRecording = false
    @Published var isTranscribing = false

    private let engine = AVAudioEngine()
    private let sink = SampleSink()

    func requestPermission() async -> Bool {
        await withCheckedContinuation { cont in
            AVAudioApplication.requestRecordPermission { ok in
                cont.resume(returning: ok)
            }
        }
    }

    func start() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement)
        try session.setActive(true)

        _ = sink.drain()

        let input = engine.inputNode
        let inFormat = input.outputFormat(forBus: 0)
        guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000,
                                            channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: inFormat, to: outFormat) else {
            throw EngineError.loadFailed
        }
        let sink = self.sink
        input.installTap(onBus: 0, bufferSize: 4096, format: inFormat) { buffer, _ in
            let ratio = 16000.0 / inFormat.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio + 32)
            guard let outBuf = AVAudioPCMBuffer(pcmFormat: outFormat, frameCapacity: capacity) else { return }
            var err: NSError?
            var fed = false
            converter.convert(to: outBuf, error: &err) { _, status in
                if fed { status.pointee = .noDataNow; return nil }
                fed = true
                status.pointee = .haveData
                return buffer
            }
            guard err == nil, let ch = outBuf.floatChannelData?[0] else { return }
            sink.append(Array(UnsafeBufferPointer(start: ch, count: Int(outBuf.frameLength))))
        }
        engine.prepare()
        try engine.start()
        isRecording = true
    }

    func stop() -> [Float] {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        isRecording = false
        return sink.drain()
    }
}
