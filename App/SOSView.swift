import SwiftUI
import AVFoundation
import CoreLocation
import UIKit

/// What the SOS button opens.
///
/// Deliberately NOT a panic button that "calls for help" — an app cannot place
/// a call on its own, cannot reach a satellite, and cannot summon anyone. What
/// it can do is the things that matter when you are the one signalling with no
/// connection: say exactly where you are, make the phone visible and audible
/// from a distance, and put the right guide one tap away.
///
/// Laid out after the Stitch SOS screen — distress beacon, live telemetry, a
/// grid of offline tools, then the protocols — with its "Medical ID" tile left
/// out (it needs stored personal details, which is its own decision) and a
/// signal card added, because dialling and satellite SOS are the two things
/// this app genuinely cannot do for you.
struct SOSView: View {
    @StateObject private var location = LocationService.shared
    @StateObject private var torch = TorchSignal.shared
    @StateObject private var siren = SirenSignal.shared
    @Environment(\.dismiss) private var dismiss
    @State private var screenFlashing = false
    @State private var showFrequencies = false
    @State private var copied = false

    private var beaconRunning: Bool { torch.running || siren.running }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                topBar
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        beaconCard
                        telemetryCard
                        toolsSection
                        signalCard
                        footnote
                    }
                    .padding(16)
                    .padding(.bottom, 24)
                }
            }
            .background(Nomad.canvas)
            .navigationBarHidden(true)
            .onAppear { location.start() }
            .onDisappear { stopEverything() }
        }
        .fullScreenCover(isPresented: $screenFlashing) {
            ScreenFlashView(isShowing: $screenFlashing)
        }
        .sheet(isPresented: $showFrequencies) { DistressFrequenciesView() }
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                stopEverything()
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Close")
                        .font(Nomad.body(15, weight: .medium))
                }
                .foregroundStyle(Nomad.ink)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // No title at all. "Emergency SOS" wrapped between Close and the
            // GPS chip, "SOS" on its own was a label for a screen whose first
            // card already says what it is.
            Spacer(minLength: 6)

            NomadBadge(text: location.coordinate == nil ? "SEARCHING" : "GPS LOCKED",
                       tint: location.coordinate == nil ? Nomad.ember : Nomad.meadow,
                       fill: (location.coordinate == nil ? Nomad.ember : Nomad.meadow).opacity(0.14),
                       icon: nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Nomad.canvas)
        .overlay(alignment: .bottom) { NomadDivider() }
    }

    // MARK: Beacon

    /// One switch for both signals, because in the moment you want "make this
    /// phone as findable as possible", not a choice between two radio buttons.
    private var beaconCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Nomad.ember)
                    .frame(width: 38, height: 38)
                    .background(Nomad.emberPale.opacity(0.55), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Distress Beacon")
                        .font(Nomad.headlineSM)
                        .foregroundStyle(Nomad.ink)
                    Text("VISUAL + ACOUSTIC SIGNAL")
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                        .foregroundStyle(Nomad.faint)
                }
                Spacer(minLength: 6)
                NomadBadge(text: beaconRunning ? "ACTIVE" : "STANDBY",
                           tint: beaconRunning ? Nomad.onAlert : Nomad.slate,
                           fill: beaconRunning ? Nomad.alertFill : Nomad.tile,
                           icon: nil)
            }

            Button {
                if beaconRunning {
                    stopEverything()
                } else {
                    torch.start()
                    siren.start()
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                }
            } label: {
                HStack(spacing: 8) {
                    // No `sos` glyph next to the word SOS — it rendered as
                    // "SOS START SOS BEACON".
                    if beaconRunning {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 15, weight: .bold))
                    }
                    Text(beaconRunning ? "STOP BEACON" : "START SOS BEACON")
                        .font(Nomad.headlineSM)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 56)
            }
            .background(beaconRunning ? Nomad.onAlert : Nomad.ember, in: Capsule())
            .foregroundStyle(.white)

            Text(beaconRunning
                 ? "Flashing and sounding the Morse distress signal. Leave it running while anyone could be looking your way."
                 : "Flashes the torch and sounds an alarm in Morse — three short, three long, three short.")
                .font(Nomad.bodySM)
                .foregroundStyle(Nomad.slate)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nomadCard()
    }

    // MARK: Telemetry

    private var telemetryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("LIVE TELEMETRY", systemImage: "antenna.radiowaves.left.and.right")
                    .font(Nomad.labelMD)
                    .tracking(Nomad.labelMDTracking)
                    .foregroundStyle(Nomad.slate)
                Spacer()
                if let acc = location.horizontalAccuracy, acc > 0 {
                    NomadBadge(text: String(format: "ACCURATE TO ±%.0f M", acc),
                               tint: Nomad.meadow,
                               fill: Nomad.meadow.opacity(0.14),
                               icon: nil)
                }
            }

            HStack(spacing: 8) {
                tile("LATITUDE", latitudeText)
                tile("LONGITUDE", longitudeText)
                tile("ALTITUDE", altitudeText)
            }

            // Degrees-minutes-seconds stays below the tiles: it is the form a
            // dispatcher or a radio operator will ask for, and the one you
            // read aloud.
            if let dms = location.coordinateText {
                Text(dms)
                    .font(Nomad.labelMD)
                    .tracking(Nomad.labelMDTracking)
                    .foregroundStyle(Nomad.slate)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Finding your position — step into the open with a clear view of the sky.")
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.slate)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Button {
                UIPasteboard.general.string = shareText
                copied = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
            } label: {
                Label(copied ? "Copied" : "Copy coordinates",
                      systemImage: copied ? "checkmark" : "doc.on.doc")
                    .font(Nomad.body(15, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .background(Nomad.tile, in: Capsule())
            .overlay(Capsule().strokeBorder(Nomad.keyline, lineWidth: 1))
            .foregroundStyle(Nomad.ink)
            .disabled(location.coordinate == nil)
            .opacity(location.coordinate == nil ? 0.5 : 1)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nomadCard()
    }

    private func tile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(Nomad.labelSM)
                .tracking(Nomad.labelSMTracking)
                .foregroundStyle(Nomad.faint)
            Text(value)
                .font(Nomad.label(12, weight: .semibold))
                .foregroundStyle(Nomad.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
    }

    // MARK: Tools

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("OFFLINE SIGNALLING & TOOLS")
                    .font(Nomad.labelMD)
                    .tracking(Nomad.labelMDTracking)
                    .foregroundStyle(Nomad.slate)
                Spacer()
                Text("TAP TO ACTIVATE")
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
            }

            // Two by two, as the design has it. Each one says what it is and
            // what it costs you, because every one of them eats battery.
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)], spacing: 10) {
                toolTile(icon: "flashlight.on.fill", tint: Nomad.ember,
                         title: "Torch Morse SOS", detail: "Visual strobe",
                         active: torch.running,
                         disabled: !TorchSignal.isAvailable) { torch.toggle() }

                toolTile(icon: "speaker.wave.3.fill", tint: Nomad.glacial,
                         title: "Acoustic Siren", detail: "Two-tone alarm",
                         active: siren.running,
                         disabled: false) { siren.toggle() }

                toolTile(icon: "sun.max.fill", tint: Nomad.ember,
                         title: "Screen Strobe", detail: "No torch needed",
                         active: false, disabled: false) { screenFlashing = true }

                toolTile(icon: "antenna.radiowaves.left.and.right", tint: Nomad.meadow,
                         title: "Distress Freqs", detail: "121.5 MHz / SAR",
                         active: false, disabled: false) { showFrequencies = true }
            }
        }
    }

    private func toolTile(icon: String, tint: Color, title: String, detail: String,
                          active: Bool, disabled: Bool,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(active ? .white : tint)
                    .frame(width: 38, height: 38)
                    .background(active ? tint : tint.opacity(0.12), in: Circle())
                Text(title)
                    .font(Nomad.headline(17))
                    .foregroundStyle(Nomad.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(active ? "RUNNING — TAP TO STOP" : detail.uppercased())
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(active ? tint : Nomad.faint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .frame(height: 150, alignment: .top)
            .background(Nomad.card, in: RoundedRectangle(cornerRadius: Nomad.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Nomad.cardRadius, style: .continuous)
                    .strokeBorder(active ? tint : Nomad.keyline.opacity(0.6),
                                  lineWidth: active ? 1.5 : 1)
            )
            .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
    }

    // NOTE: the Stitch screen ends with a "Rapid Emergency Protocols" list
    // linking to guides. Left out deliberately: the Guides tab is one tap
    // away with all 72 of them and a search box, and choosing four to put
    // here would be guessing which emergency this is — the one thing a
    // screen like this must not do.

    // MARK: Signal

    /// The two things this app CANNOT do, said plainly rather than pretended
    /// at. A button that looked like it called for help but didn't would be
    /// the worst thing in this whole app.
    private var signalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("IF YOU HAVE A SIGNAL")
                .font(Nomad.labelMD)
                .tracking(Nomad.labelMDTracking)
                .foregroundStyle(Nomad.slate)

            Button {
                if let url = URL(string: "tel://911") { UIApplication.shared.open(url) }
            } label: {
                Label("Call 911", systemImage: "phone.fill")
                    .font(Nomad.headlineSM)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .background(Nomad.ember, in: Capsule())
            .foregroundStyle(.white)

            Text("Opens the dialler — you still press call. Emergency calls can connect on any carrier's network, even with no bars showing for yours.")
                .font(Nomad.bodySM)
                .foregroundStyle(Nomad.slate)
                .fixedSize(horizontal: false, vertical: true)

            NomadDivider()

            // Same weight as the card's own heading above it — this is a
            // second section inside the card, not a caption.
            Text("NO SIGNAL AT ALL")
                .font(Nomad.labelMD)
                .tracking(Nomad.labelMDTracking)
                .foregroundStyle(Nomad.slate)

            Text("iPhone 14 and later can text emergency services by satellite. This app cannot start it for you — hold the side button and either volume button until the Emergency SOS slider appears, then follow the satellite prompt and point the phone at open sky.")
                .font(Nomad.bodySM)
                .foregroundStyle(Nomad.slate)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nomadCard()
    }

    private var footnote: some View {
        Label("Signalling burns battery fast. Run it when someone could be looking, and keep enough charge to call when you have a signal.",
              systemImage: "battery.25")
            .font(Nomad.bodySM)
            .foregroundStyle(Nomad.faint)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Values

    private func stopEverything() {
        torch.stop()
        siren.stop()
    }

    private var latitudeText: String {
        guard let c = location.coordinate else { return "—" }
        return String(format: "%.4f° %@", abs(c.latitude), c.latitude >= 0 ? "N" : "S")
    }

    private var longitudeText: String {
        guard let c = location.coordinate else { return "—" }
        return String(format: "%.4f° %@", abs(c.longitude), c.longitude >= 0 ? "E" : "W")
    }

    private var altitudeText: String {
        guard let alt = location.altitude else { return "—" }
        return String(format: "%.0f m", alt)
    }

    /// What lands on the clipboard: everything a rescuer would ask for.
    private var shareText: String {
        var parts: [String] = []
        if let dms = location.coordinateText { parts.append(dms) }
        if let decimal = location.decimalText { parts.append(decimal) }
        if let alt = location.altitude { parts.append(String(format: "Altitude %.0f m", alt)) }
        if let acc = location.horizontalAccuracy, acc > 0 {
            parts.append(String(format: "Accurate to %.0f m", acc))
        }
        parts.append(Date().formatted(date: .abbreviated, time: .shortened))
        return parts.joined(separator: "\n")
    }
}

// MARK: - Distress frequencies

/// Static reference, carried because it is useless to look up when you need
/// it. These are the internationally monitored distress channels.
struct DistressFrequenciesView: View {
    @Environment(\.dismiss) private var dismiss

    private let entries: [(band: String, frequency: String, detail: String)] = [
        ("AIR DISTRESS", "121.5 MHz",
         "The international aeronautical emergency frequency, monitored by airliners and air traffic control."),
        ("MARINE DISTRESS", "VHF Channel 16 · 156.8 MHz",
         "Monitored by coastguards and shipping. Say MAYDAY three times, then your position."),
        ("BEACONS", "406 MHz",
         "What a PLB or EPIRB transmits to the search-and-rescue satellites. A phone cannot send on this."),
        ("GMRS / FRS", "Channel 20 · 462.675 MHz",
         "The channel hikers most often monitor in North America."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Say your call sign or name, the word MAYDAY or your emergency, your position, and what you need. Then stop and listen.")
                        .font(Nomad.bodyMD)
                        .foregroundStyle(Nomad.slate)
                        .fixedSize(horizontal: false, vertical: true)

                    ForEach(entries, id: \.frequency) { entry in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(entry.band)
                                .font(Nomad.labelSM)
                                .tracking(Nomad.labelSMTracking)
                                .foregroundStyle(Nomad.faint)
                            Text(entry.frequency)
                                .font(Nomad.headlineSM)
                                .foregroundStyle(Nomad.ember)
                            Text(entry.detail)
                                .font(Nomad.bodySM)
                                .foregroundStyle(Nomad.slate)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .nomadCard()
                    }

                    Text("A phone cannot transmit on any of these. They are here for when you have a radio, or are telling someone else what to call.")
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.faint)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
            }
            .background(Nomad.canvas)
            .navigationTitle("Distress Frequencies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.ember)
                }
            }
        }
    }
}

// MARK: - The signals themselves

/// The torch, flashing ··· ——— ··· on a loop.
///
/// Morse timing is relative: a dash is three dots, the gap between symbols one
/// dot, between letters three. At 200ms a dot the whole group takes about six
/// seconds, which is slow enough to read from a distance and fast enough to
/// repeat often.
@MainActor
final class TorchSignal: ObservableObject {
    static let shared = TorchSignal()
    @Published private(set) var running = false

    static var isAvailable: Bool {
        AVCaptureDevice.default(for: .video)?.hasTorch ?? false
    }

    private var task: Task<Void, Never>?

    func toggle() { running ? stop() : start() }

    func start() {
        guard !running,
              let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        running = true
        task = Task {
            let pattern: [UInt64] = [1, 1, 1, 3, 3, 3, 1, 1, 1]
            let dot: UInt64 = 200_000_000
            while !Task.isCancelled {
                for (index, length) in pattern.enumerated() {
                    guard !Task.isCancelled else { break }
                    Self.setTorch(device, on: true)
                    try? await Task.sleep(nanoseconds: dot * length)
                    Self.setTorch(device, on: false)
                    try? await Task.sleep(nanoseconds: dot * ((index == 2 || index == 5) ? 3 : 1))
                }
                try? await Task.sleep(nanoseconds: dot * 10)
            }
            Self.setTorch(device, on: false)
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        running = false
        if let device = AVCaptureDevice.default(for: .video), device.hasTorch {
            Self.setTorch(device, on: false)
        }
    }

    private static func setTorch(_ device: AVCaptureDevice, on: Bool) {
        guard (try? device.lockForConfiguration()) != nil else { return }
        if on {
            try? device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
        } else {
            device.torchMode = .off
        }
        device.unlockForConfiguration()
    }
}

/// A two-tone siren in the same Morse rhythm, generated on the fly.
///
/// No audio file ships with the app: the tone is synthesised, so it costs
/// nothing in the bundle and can be as loud as the hardware allows. The
/// session is `.playback` with `.duckOthers` off, so it keeps sounding with
/// the screen locked.
@MainActor
final class SirenSignal: ObservableObject {
    static let shared = SirenSignal()
    @Published private(set) var running = false

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var task: Task<Void, Never>?
    private var prepared = false

    func toggle() { running ? stop() : start() }

    func start() {
        guard !running else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            return
        }
        if !prepared {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: Self.format)
            prepared = true
        }
        guard (try? engine.start()) != nil else { return }
        running = true
        player.play()

        task = Task {
            let pattern: [Double] = [0.2, 0.2, 0.2, 0.6, 0.6, 0.6, 0.2, 0.2, 0.2]
            while !Task.isCancelled {
                for (index, length) in pattern.enumerated() {
                    guard !Task.isCancelled else { break }
                    // Alternating pitch: a siren carries further than a flat
                    // tone and is unmistakably a signal rather than wildlife.
                    schedule(frequency: index % 2 == 0 ? 1_100 : 850, seconds: length)
                    try? await Task.sleep(nanoseconds: UInt64(length * 1_000_000_000))
                    let gap = (index == 2 || index == 5) ? 0.6 : 0.2
                    try? await Task.sleep(nanoseconds: UInt64(gap * 1_000_000_000))
                }
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        running = false
        player.stop()
        engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!

    private func schedule(frequency: Double, seconds: Double) {
        let frames = AVAudioFrameCount(Self.format.sampleRate * seconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: Self.format, frameCapacity: frames),
              let samples = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = frames
        let step = 2 * Double.pi * frequency / Self.format.sampleRate
        for frame in 0..<Int(frames) {
            // A short fade at each end, or the square start of the tone
            // clicks through the speaker.
            let fade = min(1.0, min(Double(frame), Double(Int(frames) - frame)) / 500)
            samples[frame] = Float(sin(step * Double(frame)) * fade)
        }
        player.scheduleBuffer(buffer, at: nil)
    }
}

/// The same distress rhythm on the screen, for a phone with no torch or one
/// whose torch is being saved. Full screen, maximum brightness, and it puts
/// the brightness back on the way out.
struct ScreenFlashView: View {
    @Binding var isShowing: Bool
    @State private var lit = false
    @State private var previousBrightness = UIScreen.main.brightness

    var body: some View {
        ZStack {
            (lit ? Color.white : Color.black)
                .ignoresSafeArea()
            VStack {
                Spacer()
                Button {
                    isShowing = false
                } label: {
                    Text("Stop")
                        .font(Nomad.headlineSM)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 32)
                        .frame(height: 52)
                        .background(Nomad.ember, in: Capsule())
                }
                .padding(.bottom, 40)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .task {
            UIScreen.main.brightness = 1.0
            let pattern: [UInt64] = [1, 1, 1, 3, 3, 3, 1, 1, 1]
            let dot: UInt64 = 200_000_000
            while !Task.isCancelled {
                for (index, length) in pattern.enumerated() {
                    guard !Task.isCancelled else { break }
                    lit = true
                    try? await Task.sleep(nanoseconds: dot * length)
                    lit = false
                    try? await Task.sleep(nanoseconds: dot * ((index == 2 || index == 5) ? 3 : 1))
                }
                try? await Task.sleep(nanoseconds: dot * 10)
            }
        }
        .onDisappear {
            UIScreen.main.brightness = previousBrightness
        }
    }
}
