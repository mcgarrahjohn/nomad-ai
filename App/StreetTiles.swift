import Foundation
import CoreGraphics
import CoreLocation

/// Streets, paths and tracks from OpenStreetMap, stored as small tiles on the
/// phone.
///
/// TILE SIZE IS 0.1°, not a whole degree, and that is deliberate. A degree of
/// dense city is over a million ways — too big to fetch in one request and
/// catastrophic to lose halfway. At 0.1° each tile is a few hundred KB, a
/// failure costs one tile, and a download resumes where it stopped.
///
/// Measured: a 25 km box over San Francisco is ~107,000 ways and 4.9 MB stored;
/// the same box over Yosemite is 312 ways and 0.2 MB. The places you'd be lost
/// are nearly free; cities cost real megabytes but you're usually in signal.
///
/// Licence: OpenStreetMap data is ODbL — the app must credit "© OpenStreetMap
/// contributors" wherever this is shown.
final class StreetTiles {
    static let shared = StreetTiles()

    /// Degrees per tile. Changing this invalidates everything on disk.
    static let step = 0.1

    enum Kind: UInt8 {
        case motorway = 0, major = 1, minor = 2, path = 3, other = 4

        /// Paths and tracks are what matter off-grid; motorways matter for
        /// walking out. Minor streets are context.
        var width: CGFloat {
            switch self {
            case .motorway: return 2.2
            case .major: return 1.6
            case .minor: return 0.8
            case .path: return 1.1
            case .other: return 0.7
            }
        }
    }

    struct Way {
        let kind: Kind
        let points: [CGPoint]          // x = longitude, y = latitude
        let minLon, minLat, maxLon, maxLat: Float
    }

    private var cache: [String: [Way]] = [:]
    private var missing: Set<String> = []
    private let cacheLimit = 40

    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask)[0]
        return base.appendingPathComponent("streets", isDirectory: true)
    }

    private init() {
        try? FileManager.default.createDirectory(at: Self.directory,
                                                 withIntermediateDirectories: true)
    }

    func invalidate() {
        cache.removeAll()
        missing.removeAll()
    }

    /// Tile key for a coordinate. Integers so the filename has no decimal point
    /// or minus-sign ambiguity.
    static func key(lon: Double, lat: Double) -> String {
        let x = Int(floor(lon / step)), y = Int(floor(lat / step))
        return "s\(x)_\(y)"
    }

    static func origin(key: String) -> (lon: Double, lat: Double)? {
        let parts = key.dropFirst().split(separator: "_")
        guard parts.count == 2, let x = Int(parts[0]), let y = Int(parts[1]) else { return nil }
        return (Double(x) * step, Double(y) * step)
    }

    static func url(for key: String) -> URL {
        directory.appendingPathComponent("\(key).bin")
    }

    func has(_ key: String) -> Bool {
        FileManager.default.fileExists(atPath: Self.url(for: key).path)
    }

    /// Ways in a tile, loaded on demand and cached.
    func ways(forKey key: String) -> [Way] {
        if let hit = cache[key] { return hit }
        if missing.contains(key) { return [] }
        guard let data = try? Data(contentsOf: Self.url(for: key), options: .mappedIfSafe),
              data.count > 10,
              data[0] == 0x4E, data[1] == 0x53, data[2] == 0x54, data[3] == 0x52  // "NSTR"
        else {
            missing.insert(key)
            return []
        }

        var offset = 5
        func u8() -> UInt8 { defer { offset += 1 }; return data[offset] }
        func u16() -> UInt16 {
            defer { offset += 2 }
            return data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt16.self) }
        }
        func u32() -> UInt32 {
            defer { offset += 4 }
            return data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }
        }
        func f32() -> Float {
            defer { offset += 4 }
            return data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: Float.self) }
        }

        let count = Int(u32())
        var out: [Way] = []
        out.reserveCapacity(count)
        for _ in 0..<count {
            guard offset + 3 <= data.count else { break }
            let kind = Kind(rawValue: u8()) ?? .other
            let n = Int(u16())
            guard n > 1, offset + n * 8 <= data.count else { break }
            var pts = [CGPoint](); pts.reserveCapacity(n)
            var minLon = Float.greatestFiniteMagnitude, minLat = Float.greatestFiniteMagnitude
            var maxLon = -Float.greatestFiniteMagnitude, maxLat = -Float.greatestFiniteMagnitude
            for _ in 0..<n {
                let lon = f32(), lat = f32()
                pts.append(CGPoint(x: CGFloat(lon), y: CGFloat(lat)))
                minLon = min(minLon, lon); maxLon = max(maxLon, lon)
                minLat = min(minLat, lat); maxLat = max(maxLat, lat)
            }
            out.append(Way(kind: kind, points: pts,
                           minLon: minLon, minLat: minLat, maxLon: maxLon, maxLat: maxLat))
        }

        if cache.count >= cacheLimit { cache.removeAll(keepingCapacity: true) }
        cache[key] = out
        return out
    }

    /// Every way overlapping a window, from whichever tiles are downloaded.
    func ways(inLon lonRange: ClosedRange<Double>, lat latRange: ClosedRange<Double>) -> [Way] {
        var out: [Way] = []
        let x0 = Int(floor(lonRange.lowerBound / Self.step))
        let x1 = Int(floor(lonRange.upperBound / Self.step))
        let y0 = Int(floor(latRange.lowerBound / Self.step))
        let y1 = Int(floor(latRange.upperBound / Self.step))
        // Backstop only: the view's own zoom cut-off (NavigateView.streetSpanKm)
        // should keep this to about four tiles. 64 was the old ceiling and it
        // let a 40 km view pull in tens of thousands of ways per frame, which
        // is what made zooming stutter. Streets aren't readable that far out
        // anyway, so refusing is the right answer rather than a hidden cost.
        guard (x1 - x0 + 1) * (y1 - y0 + 1) <= 16 else { return [] }
        for x in x0...x1 {
            for y in y0...y1 {
                out.append(contentsOf: ways(forKey: "s\(x)_\(y)").filter { w in
                    Double(w.maxLon) >= lonRange.lowerBound && Double(w.minLon) <= lonRange.upperBound
                        && Double(w.maxLat) >= latRange.lowerBound && Double(w.minLat) <= latRange.upperBound
                })
            }
        }
        return out
    }

    func bytesOnDisk() -> Int64 {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: Self.directory, includingPropertiesForKeys: [URLResourceKey.fileSizeKey])) ?? []
        var total: Int64 = 0
        for url in files {
            total += Int64((try? url.resourceValues(forKeys: [URLResourceKey.fileSizeKey]))?.fileSize ?? 0)
        }
        return total
    }

    func tileCount() -> Int {
        ((try? FileManager.default.contentsOfDirectory(at: Self.directory,
                                                       includingPropertiesForKeys: nil)) ?? []).count
    }

    func deleteAll() {
        for url in (try? FileManager.default.contentsOfDirectory(
            at: Self.directory, includingPropertiesForKeys: nil)) ?? [] {
            try? FileManager.default.removeItem(at: url)
        }
        invalidate()
    }
}
