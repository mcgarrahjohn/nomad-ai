import Foundation
import CoreGraphics
import ImageIO

/// Shaded relief under the map, so terrain reads at a glance.
///
/// WHY A HILLSHADE AND NOT CONTOUR LINES: contours need real elevation values,
/// and at the resolution a global bundle can afford (2–5 km) the lines come out
/// coarse and jagged — harder to read than shading and far more bytes. The
/// hillshade is 2.17 km per pixel in 5.7 MB because smooth greyscale is exactly
/// what JPEG is good at. Your numeric altitude already comes from GPS.
///
/// Tiled at 10° so the phone never decodes the whole 131 MB image. Ocean-only
/// tiles were dropped at build time — the map draws its own sea.
final class ReliefTiles {
    static let shared = ReliefTiles()

    /// Degrees of latitude and longitude covered by one tile.
    static let step = 10

    private var cache: [String: CGImage] = [:]
    /// Tiles we've already looked for and failed to find — mostly open ocean.
    private var missing: Set<String> = []
    private let limit = 24

    /// Where downloaded terrain packs live. Each pack is a folder of 1-degree
    /// JPEG tiles named t<lon>_<lat>.jpg, roughly 20x finer than the bundled
    /// world relief. Nothing here is required: with no packs the map falls
    /// back to the coarse tiles that ship inside the app.
    static var packsDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask)[0]
        return base.appendingPathComponent("terrain", isDirectory: true)
    }

    private init() {
        try? FileManager.default.createDirectory(at: Self.packsDirectory,
                                                 withIntermediateDirectories: true)
    }

    /// Forget what we've cached and what we concluded was missing. Call after
    /// a pack is installed or deleted, or the map keeps showing the old answer.
    func invalidate() {
        cache.removeAll()
        missing.removeAll()
    }

    /// A high-resolution tile for this whole-degree square, if any installed
    /// pack covers it. Degrees are the south-west corner.
    func detailTile(lon: Int, lat: Int, inverted wantInverted: Bool = false) -> CGImage? {
        let name = "t\(lon)_\(lat)"
        let key = name + (wantInverted ? "i" : "")
        if let hit = cache[key] { return hit }
        if missing.contains(key) { return nil }

        let fm = FileManager.default
        // Tiles are written flat into the terrain folder by TerrainStore.
        // (An earlier design nested each pack in its own subfolder; that
        // mismatch meant downloaded tiles were on disk and never drawn.)
        let url = Self.packsDirectory.appendingPathComponent("\(name).jpg")
        guard fm.fileExists(atPath: url.path),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let loaded = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            missing.insert(key)
            return nil
        }
        let image = wantInverted ? (inverted(loaded) ?? loaded) : loaded
        if cache.count >= limit { cache.removeAll(keepingCapacity: true) }
        cache[key] = image
        return image
    }

    /// Tiles are stored centred on mid-grey and darkening only, which suits a
    /// light map. On the dark theme the same shading has to LIGHTEN instead, so
    /// the tile is inverted once and cached under its own key.
    private func inverted(_ image: CGImage) -> CGImage? {
        let w = image.width, h = image.height
        guard let space = CGColorSpace(name: CGColorSpace.linearGray),
              let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8,
                                  bytesPerRow: w, space: space,
                                  bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = ctx.data else { return nil }
        let bytes = data.bindMemory(to: UInt8.self, capacity: w * h)
        for i in 0..<(w * h) { bytes[i] = 255 &- bytes[i] }
        return ctx.makeImage()
    }

    /// The tile covering a given tile index, or nil if that square is all sea.
    func tile(x: Int, y: Int, inverted wantInverted: Bool = false) -> CGImage? {
        let key = "r\(x)_\(y)" + (wantInverted ? "i" : "")
        if let hit = cache[key] { return hit }
        if missing.contains(key) { return nil }

        let name = "r\(x)_\(y)"
        guard let url = Bundle.main.url(forResource: name, withExtension: "jpg")
                ?? Bundle.main.url(forResource: name, withExtension: "jpg", subdirectory: "relief"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let loaded = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else {
            missing.insert(key)
            return nil
        }
        let image = wantInverted ? (inverted(loaded) ?? loaded) : loaded

        // Bounded cache: a wide zoom can touch many tiles, and these are small,
        // but there's no reason to hold the whole world in memory.
        if cache.count >= limit { cache.removeAll(keepingCapacity: true) }
        cache[key] = image
        return image
    }

    /// Geographic bounds of a tile index, as (west, north) corner degrees.
    static func origin(x: Int, y: Int) -> (lon: Double, lat: Double) {
        (lon: Double(x * step) - 180, lat: 90 - Double(y * step))
    }

    /// Tile indices covering a longitude/latitude window.
    static func indices(lonRange: ClosedRange<Double>, latRange: ClosedRange<Double>) -> [(x: Int, y: Int)] {
        let x0 = Int(floor((lonRange.lowerBound + 180) / Double(step)))
        let x1 = Int(floor((lonRange.upperBound + 180) / Double(step)))
        let y0 = Int(floor((90 - latRange.upperBound) / Double(step)))
        let y1 = Int(floor((90 - latRange.lowerBound) / Double(step)))
        var out: [(x: Int, y: Int)] = []
        for y in y0...y1 where y >= 0 && y < 180 / step {
            for x in x0...x1 {
                // Wrap longitude so a window crossing the date line still works.
                let wrapped = ((x % (360 / step)) + (360 / step)) % (360 / step)
                out.append((x: wrapped, y: y))
            }
        }
        return out
    }
}
