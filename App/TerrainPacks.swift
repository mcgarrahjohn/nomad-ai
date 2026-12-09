import SwiftUI
import CoreLocation
import ImageIO
import UniformTypeIdentifiers

/// High-resolution terrain for wherever you're going.
///
/// The app ships with world relief at about 2.2 km per pixel — enough to see
/// that a mountain range lies between you and the coast, and not much more.
/// This downloads elevation for an area you choose and renders it on the phone
/// at roughly 55 m per pixel, forty times finer.
///
/// WHY THERE ARE NO FIXED REGIONS: elevation comes from AWS Terrain Tiles, a
/// free open-data endpoint with global coverage, so any degree square on earth
/// can be fetched on demand. Nothing is pre-packaged and nothing is hosted by
/// us. You download where you are going, not where someone guessed.
///
/// Nothing depends on this. With no areas downloaded the map works exactly as
/// it does now, everywhere, with no connection.
/// Where downloadable map packs are fetched from.
///
/// Terrain does NOT use this — elevation comes straight from AWS Terrain
/// Tiles, which is free, global and needs no hosting of ours. This is for the
/// packs that have no public endpoint and must be built and published: park
/// outlines (PAD-US) and, later, street and trail data from OpenStreetMap.
///
/// SWAPPING IT: for local testing, serve the pack folder and put an HTTPS
/// tunnel in front of it — `python3 -m http.server 8000` plus `ngrok http
/// 8000`. A plain `http://192.168.x.x` address will NOT work: iOS App
/// Transport Security refuses cleartext, and local-network access needs
/// Info.plist entries this project's generated plist can't express. When the
/// repo goes up, change this one line to the GitHub Releases URL.
enum PackHosting {
    static let base = URL(string: "https://example.invalid/nomad-packs/")!

    static func url(for packID: String) -> URL {
        base.appendingPathComponent("\(packID).zip")
    }
}

@MainActor
final class TerrainStore: ObservableObject {
    static let shared = TerrainStore()

    enum Phase: Equatable {
        case idle
        case working(done: Int, total: Int)
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle
    /// Degree squares already on disk, as "lon,lat".
    @Published private(set) var installed: Set<String> = []

    /// Zoom 11 is ~55 m per pixel at mid latitudes: fine enough to read a
    /// ridge, coarse enough that a day's walking area is a few megabytes.
    private let zoom = 11
    private let source = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium"

    private init() { refresh() }

    func refresh() {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(at: ReliefTiles.packsDirectory,
                                                 includingPropertiesForKeys: nil)) ?? []
        installed = Set(files.compactMap { url in
            let n = url.deletingPathExtension().lastPathComponent
            guard n.hasPrefix("t") else { return nil }
            let parts = n.dropFirst().split(separator: "_")
            guard parts.count == 2 else { return nil }
            return "\(parts[0]),\(parts[1])"
        })
    }

    func bytesOnDisk() -> Int64 {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: ReliefTiles.packsDirectory,
            includingPropertiesForKeys: [URLResourceKey.fileSizeKey])) ?? []
        var total: Int64 = 0
        for url in files {
            let size = (try? url.resourceValues(forKeys: [URLResourceKey.fileSizeKey]))?.fileSize ?? 0
            total += Int64(size)
        }
        return total
    }

    func deleteAll() {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: ReliefTiles.packsDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in files { try? FileManager.default.removeItem(at: url) }
        ReliefTiles.shared.invalidate()
        refresh()
    }

    /// Whole-degree squares within `radiusKm` of a point.
    func squares(around coord: CLLocationCoordinate2D, radiusKm: Double) -> [(lon: Int, lat: Int)] {
        let dLat = radiusKm / 111.32
        let dLon = radiusKm / max(1, 111.32 * cos(coord.latitude * .pi / 180))
        var out: [(lon: Int, lat: Int)] = []
        for lon in Int(floor(coord.longitude - dLon))...Int(floor(coord.longitude + dLon)) {
            for lat in Int(floor(coord.latitude - dLat))...Int(floor(coord.latitude + dLat)) {
                out.append((lon: lon, lat: lat))
            }
        }
        return out
    }

    func download(around coord: CLLocationCoordinate2D, radiusKm: Double) {
        if case .working = phase { return }
        let wanted = squares(around: coord, radiusKm: radiusKm)
            .filter { !installed.contains("\($0.lon),\($0.lat)") }
        guard !wanted.isEmpty else { return }

        phase = .working(done: 0, total: wanted.count)
        let z = zoom, base = source

        Task.detached(priority: .utility) {
            var done = 0
            for square in wanted {
                do {
                    try await Self.buildSquare(lon: square.lon, lat: square.lat,
                                               zoom: z, source: base)
                } catch {
                    await MainActor.run {
                        self.phase = .failed("Couldn't download terrain. \(error.localizedDescription)")
                    }
                    return
                }
                done += 1
                let finished = done
                await MainActor.run {
                    self.phase = .working(done: finished, total: wanted.count)
                    self.refresh()
                }
            }
            await MainActor.run {
                ReliefTiles.shared.invalidate()   // or the map keeps the blurry tiles
                self.refresh()
                self.phase = .idle
            }
        }
    }

    // MARK: - Building one degree square

    nonisolated private static func lon2x(_ lon: Double, _ z: Int) -> Double { (lon + 180) / 360 * pow(2, Double(z)) }
    nonisolated private static func lat2y(_ lat: Double, _ z: Int) -> Double {
        let r = lat * .pi / 180
        return (1 - log(tan(r) + 1 / cos(r)) / .pi) / 2 * pow(2, Double(z))
    }

    /// Fetches the elevation tiles covering one degree square, shades them and
    /// writes a single JPEG the map can draw.
    nonisolated private static func buildSquare(lon: Int, lat: Int, zoom z: Int, source: String) async throws {
        // One tile of margin so slopes at the edge are computed from real
        // neighbours rather than falling off a cliff of zeros.
        let x0 = Int(lon2x(Double(lon), z)) - 1
        let x1 = Int(lon2x(Double(lon + 1), z)) + 1
        let y0 = Int(lat2y(Double(lat + 1), z)) - 1
        let y1 = Int(lat2y(Double(lat), z)) + 1
        let cols = x1 - x0 + 1, rows = y1 - y0 + 1
        guard cols > 0, rows > 0, cols * rows < 2000 else { return }

        let w = cols * 256, h = rows * 256
        var elevation = [Float](repeating: 0, count: w * h)
        var anyLand = false

        try await withThrowingTaskGroup(of: (Int, Int, [Float]?).self) { group in
            for x in x0...x1 {
                for y in y0...y1 {
                    group.addTask {
                        let url = URL(string: "\(source)/\(z)/\(x)/\(y).png")!
                        guard let (data, response) = try? await URLSession.shared.data(from: url),
                              (response as? HTTPURLResponse)?.statusCode == 200,
                              let src = CGImageSourceCreateWithData(data as CFData, nil),
                              let img = CGImageSourceCreateImageAtIndex(src, 0, nil)
                        else { return (x, y, nil) }
                        return (x, y, decodeTerrarium(img))
                    }
                }
            }
            for try await (x, y, values) in group {
                guard let values else { continue }
                let ox = (x - x0) * 256, oy = (y - y0) * 256
                for row in 0..<256 {
                    let dst = (oy + row) * w + ox
                    for col in 0..<256 {
                        let v = values[row * 256 + col]
                        elevation[dst + col] = v
                        if v > 1 { anyLand = true }
                    }
                }
            }
        }
        guard anyLand else { return }   // all sea: nothing to shade

        let metresPerPixel = 156543.03392 / pow(2, Double(z)) * cos(Double(lat) * .pi / 180)
        let shaded = hillshade(elevation, width: w, height: h, cell: Float(metresPerPixel))

        // Crop the margin back off before writing.
        let px0 = Int((lon2x(Double(lon), z) - Double(x0)) * 256)
        let px1 = Int((lon2x(Double(lon + 1), z) - Double(x0)) * 256)
        let py0 = Int((lat2y(Double(lat + 1), z) - Double(y0)) * 256)
        let py1 = Int((lat2y(Double(lat), z) - Double(y0)) * 256)
        guard px1 > px0, py1 > py0 else { return }

        let cw = px1 - px0, ch = py1 - py0
        var crop = [UInt8](repeating: 128, count: cw * ch)
        for row in 0..<ch {
            let s = (py0 + row) * w + px0
            for col in 0..<cw { crop[row * cw + col] = shaded[s + col] }
        }

        guard let space = CGColorSpace(name: CGColorSpace.linearGray),
              let ctx = CGContext(data: &crop, width: cw, height: ch, bitsPerComponent: 8,
                                  bytesPerRow: cw, space: space,
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let image = ctx.makeImage()
        else { return }

        let out = ReliefTiles.packsDirectory.appendingPathComponent("t\(lon)_\(lat).jpg")
        guard let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
        else { return }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.74] as CFDictionary)
        CGImageDestinationFinalize(dest)
    }

    /// Terrarium encoding: elevation = (R * 256 + G + B / 256) - 32768 metres.
    nonisolated private static func decodeTerrarium(_ image: CGImage) -> [Float]? {
        let w = image.width, h = image.height
        guard w == 256, h == 256,
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w * 4, space: space,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var out = [Float](repeating: 0, count: w * h)
        for i in 0..<(w * h) {
            let r = Float(pixels[i * 4]), g = Float(pixels[i * 4 + 1]), b = Float(pixels[i * 4 + 2])
            out[i] = r * 256 + g + b / 256 - 32768
        }
        return out
    }

    /// Rough download size for an area, from measured tiles: a degree square
    /// of land is about 300 KB of finished imagery.
    nonisolated static func estimate(squares: Int) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(squares) * 300_000, countStyle: .file)
    }

    /// Standard hillshade, light from the north-west at 45°, written to match
    /// the bundled tiles: 128 means flat, darker means shaded. The map inverts
    /// it for the dark theme.
    ///
    /// Done once, here, at download time — not on every frame. Once written the
    /// phone only ever reads finished images, so the map stays fast and works
    /// with no connection for good.
    nonisolated private static func hillshade(_ elevation: [Float], width w: Int, height h: Int, cell: Float) -> [UInt8] {
        var out = [UInt8](repeating: 128, count: w * h)
        let azimuth = Float((360 - 315 + 90) * Double.pi / 180)
        let zenith = Float(45 * Double.pi / 180)
        let flat = cos(.pi / 2 - zenith)      // what level ground returns
        for y in 1..<(h - 1) {
            for x in 1..<(w - 1) {
                let i = y * w + x
                let dzdx = (elevation[i + 1] - elevation[i - 1]) / (2 * cell)
                let dzdy = (elevation[i + w] - elevation[i - w]) / (2 * cell)
                let slope = atan((dzdx * dzdx + dzdy * dzdy).squareRoot())
                let aspect = atan2(dzdy, -dzdx)
                let shade = cos(.pi / 2 - zenith) * cos(slope)
                    + sin(.pi / 2 - zenith) * sin(slope) * cos(azimuth - aspect)
                // Gain: real terrain sits close to flat for most pixels, so
                // without stretching the deviation the shading is barely
                // visible once blended. 1.0 would be physically faithful and
                // look like nothing.
                let gain: Float = 2.1
                let deviation = (min(max(shade, 0), flat) / flat - 1) * gain
                let scaled = min(max(1 + deviation, 0), 1)
                out[i] = UInt8(scaled * 128)
            }
        }
        return out
    }
}

/// Settings → Storage → Terrain. Download detail for where you're going, while
/// you still have a connection; it works offline from then on.
struct TerrainPacksView: View {
    @StateObject private var store = TerrainStore.shared
    @StateObject private var location = LocationService.shared
    @State private var radiusKm: Double = 50
    @State private var query = ""
    @State private var destination: Basemap.Place?

    /// Where the download is centred: a searched destination if one is chosen,
    /// otherwise wherever you are. Choosing matters — you download for a trip
    /// while you still have Wi-Fi at home, not once you have arrived.
    private var centre: CLLocationCoordinate2D? {
        if let d = destination {
            return CLLocationCoordinate2D(latitude: Double(d.lat), longitude: Double(d.lon))
        }
        return location.coordinate
    }

    private var centreName: String {
        destination?.name ?? "where I am"
    }

    private var squares: [(lon: Int, lat: Int)] {
        guard let here = centre else { return [] }
        return store.squares(around: here, radiusKm: radiusKm)
    }
    private var newSquares: Int {
        squares.filter { !store.installed.contains("\($0.lon),\($0.lat)") }.count
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search a destination — anywhere on earth", text: $query)
                        .autocorrectionDisabled()
                    if destination != nil || !query.isEmpty {
                        Button {
                            query = ""; destination = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                        .buttonStyle(.borderless)
                    }
                }
                ForEach(Array(Basemap.shared.searchPlaces(query).enumerated()), id: \.offset) { _, place in
                    Button {
                        destination = place
                        query = ""
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(place.fullName).foregroundStyle(.primary)
                                Text(String(format: "%.3f, %.3f", place.lat, place.lon))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if place.population > 0 {
                                Text(place.population.formatted())
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } header: {
                Text("1 · Where are you going?")
            } footer: {
                Text("Searches the 172,000 towns stored in the app, so it works with no connection. Leave it blank to download around your current position.")
            }

            Section {
                if centre == nil {
                    Label("No position yet — search for a place above, or open Navigate to get a fix.",
                          systemImage: "location.slash")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            // Say WHERE and make it obvious it's changeable —
                            // "Area around where I am" reads as a fact, and the
                            // search above it got overlooked entirely.
                            VStack(alignment: .leading, spacing: 2) {
                                Text(destination == nil ? "Around my position" : "Around \(centreName)")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(destination == nil
                                     ? "Search above for somewhere else"
                                     : "Tap the ✕ above to go back to my position")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Nomad.ember)
                            }
                            Spacer()
                            Text("\(Int(radiusKm)) km")
                                .font(.system(size: 14, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $radiusKm, in: 25...500, step: 25)
                            .tint(Nomad.ember)
                        Text(newSquares == 0
                             ? "Everything within \(Int(radiusKm)) km is already downloaded."
                             : "\(newSquares) new map square\(newSquares == 1 ? "" : "s") · about \(TerrainStore.estimate(squares: newSquares))")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)

                    switch store.phase {
                    case .working(let done, let total):
                        VStack(alignment: .leading, spacing: 6) {
                            ProgressView(value: Double(done), total: Double(total))
                                .tint(Nomad.ember)
                            Text("Building terrain — \(done) of \(total)")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    case .failed(let why):
                        Text(why)
                            .font(.system(size: 12))
                            .foregroundStyle(Nomad.ember)
                    case .idle:
                        Button {
                            if let here = centre {
                                store.download(around: here, radiusKm: radiusKm)
                            }
                        } label: {
                            Label("Download terrain", systemImage: "arrow.down.circle.fill")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        .disabled(newSquares == 0)
                    }
                }
            } header: {
                Text("2 · How much to download")
            } footer: {
                Text("The map already works everywhere with no connection, at about 2 km per pixel. This downloads elevation for the area you choose and renders it on the phone at roughly 55 m per pixel — fine enough to read a ridge.\n\nDo it before you travel. Once downloaded it needs no signal ever again.")
            }

            Section {
                LabeledContent("Map squares", value: "\(store.installed.count)")
                LabeledContent("On this phone",
                               value: ByteCountFormatter.string(fromByteCount: store.bytesOnDisk(), countStyle: .file))
                if !store.installed.isEmpty {
                    Button("Delete downloaded terrain", role: .destructive) {
                        store.deleteAll()
                    }
                }
            } header: {
                Text("Downloaded")
            } footer: {
                Text("Elevation from AWS Terrain Tiles (SRTM and NED), shaded on this phone.")
            }
        }
        .navigationTitle("Terrain")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { store.refresh() }
    }
}
