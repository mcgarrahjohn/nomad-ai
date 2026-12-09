import Foundation
import CoreLocation

/// Fetches street and trail data from OpenStreetMap and writes it as tiles.
///
/// DESIGN NOTE — why this is a patient background job rather than a button you
/// wait on: the data comes from Overpass, a free shared query service. Measured
/// here, four of five requests returned 502 even with 25-second gaps, and a
/// successful one took 35 seconds. So this fetches ONE 0.1° tile at a time,
/// retries with backoff, skips tiles it already has, and can be stopped and
/// resumed without losing work. Slow and certain beats fast and fragile.
///
/// If pre-built tiles are ever hosted, they slot in as a fast path before the
/// Overpass call and nothing else here changes.
@MainActor
final class StreetDownloader: ObservableObject {
    static let shared = StreetDownloader()

    enum Phase: Equatable {
        case idle
        case working(done: Int, total: Int, failed: Int)
        case stopped(done: Int, failed: Int)
    }

    @Published private(set) var phase: Phase = .idle
    /// The running download. Stopping is plain Swift task cancellation, which
    /// the concurrent fetches can check without reaching back into this
    /// main-actor object.
    private var job: Task<Void, Never>?

    /// Public Overpass instances, tried in turn. One being busy is normal, and
    /// spreading load across them is also politer than hammering one.
    nonisolated static let mirrors = [
        "https://overpass-api.de/api/interpreter",
        "https://overpass.kumi.systems/api/interpreter",
        "https://maps.mail.ru/osm/tools/overpass/api/interpreter"
    ]

    /// How many tiles to fetch at once. Overpass allows a couple of slots per
    /// client; three across three mirrors is well within fair use and turned a
    /// half-hour city download into a few minutes.
    private let slots = 3

    private init() {}

    func stop() { job?.cancel() }

    /// Tiles covering a radius around a point, skipping any already on disk.
    func tilesNeeded(around coord: CLLocationCoordinate2D, radiusKm: Double) -> [String] {
        let step = StreetTiles.step
        let dLat = radiusKm / 111.32
        let dLon = radiusKm / max(1, 111.32 * cos(coord.latitude * .pi / 180))
        var keys: [String] = []
        var lat = (coord.latitude - dLat)
        while lat <= coord.latitude + dLat {
            var lon = (coord.longitude - dLon)
            while lon <= coord.longitude + dLon {
                let key = StreetTiles.key(lon: lon, lat: lat)
                if !keys.contains(key), !StreetTiles.shared.has(key) { keys.append(key) }
                lon += step
            }
            lat += step
        }
        return keys
    }

    func download(around coord: CLLocationCoordinate2D, radiusKm: Double) {
        if case .working = phase { return }
        job?.cancel()
        let keys = tilesNeeded(around: coord, radiusKm: radiusKm)
        guard !keys.isEmpty else { return }

        phase = .working(done: 0, total: keys.count, failed: 0)

        job = Task {
            var done = 0, failed = 0
            var next = 0

            await withTaskGroup(of: Bool.self) { group in
                func start() {
                    guard next < keys.count, !Task.isCancelled else { return }
                    let key = keys[next]
                    let slot = next
                    next += 1
                    group.addTask { await Self.attempt(key: key, startingMirror: slot) }
                }
                // Prime the slots, then top up as each finishes — keeps exactly
                // `slots` requests in flight rather than firing all 30 at once.
                for _ in 0..<min(slots, keys.count) { start() }
                for await ok in group {
                    if ok { done += 1 } else { failed += 1 }
                    phase = .working(done: done, total: keys.count, failed: failed)
                    start()
                }
            }

            StreetTiles.shared.invalidate()
            phase = Task.isCancelled ? .stopped(done: done, failed: failed) : .idle
        }
    }

    // MARK: - One tile

    /// One tile, retried across mirrors with backoff. Each concurrent slot
    /// starts on a different mirror so three in flight means one request each
    /// rather than three at one server.
    nonisolated private static func attempt(key: String, startingMirror: Int) async -> Bool {
        for round in 0..<3 {
            if Task.isCancelled { return false }
            let mirror = mirrors[(startingMirror + round) % mirrors.count]
            if await fetchTile(key: key, mirror: mirror) { return true }
            try? await Task.sleep(nanoseconds: UInt64(2_000_000_000 << round))
        }
        return false
    }

    nonisolated private static func fetchTile(key: String, mirror: String) async -> Bool {
        guard let origin = StreetTiles.origin(key: key) else { return false }
        let step = StreetTiles.step
        let bbox = "\(origin.lat),\(origin.lon),\(origin.lat + step),\(origin.lon + step)"
        let query = """
        [out:json][timeout:90];(way["highway"](\(bbox)););out geom;
        """

        guard let url = URL(string: mirror) else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = "data=\(query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")"
            .data(using: .utf8)
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("NomadAI/1.0 (offline survival map)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 120

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let elements = json["elements"] as? [[String: Any]]
        else { return false }

        var blob = Data("NSTR".utf8)
        blob.append(1)                                   // version
        var count: UInt32 = 0
        var body = Data()

        for element in elements {
            guard let geometry = element["geometry"] as? [[String: Any]], geometry.count > 1,
                  let tags = element["tags"] as? [String: Any],
                  let highway = tags["highway"] as? String else { continue }
            let kind = classify(highway)
            // 16-bit point count: split nothing, just skip absurd ways.
            guard geometry.count < 65_535 else { continue }

            body.append(kind.rawValue)
            var n = UInt16(geometry.count)
            withUnsafeBytes(of: &n) { body.append(contentsOf: $0) }
            for node in geometry {
                guard let lat = node["lat"] as? Double, let lon = node["lon"] as? Double else { continue }
                var x = Float(lon), y = Float(lat)
                withUnsafeBytes(of: &x) { body.append(contentsOf: $0) }
                withUnsafeBytes(of: &y) { body.append(contentsOf: $0) }
            }
            count += 1
        }

        withUnsafeBytes(of: &count) { blob.append(contentsOf: $0) }
        blob.append(body)
        // An empty tile is still a result — write it so we don't ask again.
        try? blob.write(to: StreetTiles.url(for: key))
        return true
    }

    /// OSM has dozens of highway values; these five are what the map draws.
    nonisolated private static func classify(_ highway: String) -> StreetTiles.Kind {
        switch highway {
        case "motorway", "motorway_link", "trunk", "trunk_link":
            return .motorway
        case "primary", "primary_link", "secondary", "secondary_link":
            return .major
        case "residential", "tertiary", "tertiary_link", "unclassified", "living_street", "service":
            return .minor
        case "path", "track", "footway", "bridleway", "steps", "cycleway":
            return .path
        default:
            return .other
        }
    }
}
