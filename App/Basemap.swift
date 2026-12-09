import Foundation
import CoreLocation
import CoreGraphics

/// World geography bundled with the app — coastlines, borders, lakes, rivers
/// and towns, built from public-domain Natural Earth data. It ships inside the
/// app, so the map works with no connection and nothing to download.
///
/// This is orientation-scale geography, not street mapping: enough to know
/// which side of the ridge you're on and where the nearest town lies, which is
/// what matters when you're off-grid.
final class Basemap {
    enum Layer: UInt8, CaseIterable {
        // Order must match the LAYERS list in convert.py exactly. The parser
        // identifies the trailing places section by this enum returning nil for
        // its id, so never remove a case while the matching .bin still ships it.
        case coastline = 0, borders = 1, lakes = 2, rivers = 3, roads = 4, urban = 5
        case countries = 6, rail = 7, glacier = 8, parks = 9, riversNA = 10, lakesNA = 11
        case land = 12
    }

    struct Shape {
        let points: [CGPoint]        // x = longitude, y = latitude
        let minLon, minLat, maxLon, maxLat: Float
    }

    struct Place {
        /// What the point is. A spring must not look like a city.
        enum Kind: UInt8 {
            case town = 0, spring = 1, well = 2, waterfall = 3, reservoir = 4
            case peak = 5, pass = 6, range = 7, cave = 8, park = 9, oasis = 10

            /// Water is the one that keeps you alive; it gets its own colour.
            var isWater: Bool {
                self == .spring || self == .well || self == .waterfall
                    || self == .reservoir || self == .oasis
            }
        }

        let name: String
        let lon, lat: Float
        let population: UInt32
        let kind: Kind
        /// "CO, US" for towns — so three places called Boulder can be told
        /// apart, and so "boulder co" finds the right one. Empty for natural
        /// features, which aren't searched.
        let region: String

        /// "Boulder, CO, US"
        var fullName: String { region.isEmpty ? name : "\(name), \(region)" }
    }

    static let shared = Basemap()

    /// Whether `shared` has been built yet.
    ///
    /// Readable WITHOUT touching `shared`, which is the whole point: each
    /// `static let` is lazily initialised on first access, so a view that asked
    /// "is the map ready?" by reaching for `shared` would trigger the very
    /// second of parsing it was trying to avoid.
    nonisolated(unsafe) private(set) static var isReady = false

    /// Builds the basemap off the main thread, calling back on the main actor
    /// when it's usable.
    ///
    /// Parsing 2.3 million points takes about a second. Done lazily on first
    /// access — which was the first tap on the Navigate tab — that second was
    /// spent on the main thread with the tap already committed, and the tab
    /// appeared to hang. It isn't done at app launch either: someone who never
    /// opens Navigate shouldn't pay a second of CPU and the memory to hold it.
    static func prepare(_ done: @escaping @MainActor () -> Void) {
        if isReady {
            Task { @MainActor in done() }
            return
        }
        Task.detached(priority: .userInitiated) {
            _ = Basemap.shared
            await MainActor.run { done() }
        }
    }

    private(set) var shapes: [Layer: [Shape]] = [:]
    private(set) var places: [Place] = []
    private(set) var loaded = false
    /// Where towns end and natural features begin in `places`.
    private(set) var firstFeatureIndex = 0

    private init() {
        let started = Date()
        load()
        let points = shapes.values.reduce(0) { $0 + $1.reduce(0) { $0 + $1.points.count } }
        print(String(format: "[NAV] basemap loaded=%@ %d points, %d places, %.2fs",
                     loaded ? "yes" : "NO", points, places.count,
                     Date().timeIntervalSince(started)))
        Self.isReady = true
    }

    private func load() {
        guard let url = Bundle.main.url(forResource: "basemap", withExtension: "bin"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe),
              data.count > 6,
              data[0] == 0x4E, data[1] == 0x4D, data[2] == 0x41, data[3] == 0x50  // "NMAP"
        else { return }

        var offset = 6  // magic + version + layer count
        let version = data[4]
        let layerCount = Int(data[5])

        func u8() -> UInt8 { defer { offset += 1 }; return data[offset] }
        func u32() -> UInt32 {
            defer { offset += 4 }
            return data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }
        }
        func f32() -> Float {
            defer { offset += 4 }
            return data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: Float.self) }
        }

        for _ in 0..<layerCount {
            guard offset + 5 <= data.count else { break }
            let id = u8()
            let count = Int(u32())

            // The last section is places (name + point), not shapes.
            if let layer = Layer(rawValue: id) {
                var list: [Shape] = []
                list.reserveCapacity(count)
                for _ in 0..<count {
                    guard offset + 4 <= data.count else { break }
                    let n = Int(u32())
                    guard offset + n * 8 <= data.count else { break }
                    var pts = [CGPoint]()
                    pts.reserveCapacity(n)
                    var minLon = Float.greatestFiniteMagnitude, minLat = Float.greatestFiniteMagnitude
                    var maxLon = -Float.greatestFiniteMagnitude, maxLat = -Float.greatestFiniteMagnitude
                    for _ in 0..<n {
                        let lon = f32(), lat = f32()
                        pts.append(CGPoint(x: CGFloat(lon), y: CGFloat(lat)))
                        minLon = min(minLon, lon); maxLon = max(maxLon, lon)
                        minLat = min(minLat, lat); maxLat = max(maxLat, lat)
                    }
                    list.append(Shape(points: pts, minLon: minLon, minLat: minLat,
                                      maxLon: maxLon, maxLat: maxLat))
                }
                shapes[layer] = list
            } else {
                var list: [Place] = []
                list.reserveCapacity(count)
                for _ in 0..<count {
                    guard offset + 1 <= data.count else { break }
                    let len = Int(u8())
                    // v2 added a kind byte before the coordinates.
                    let payload = version >= 3 ? len + 14 : (version >= 2 ? len + 13 : len + 12)
                    guard offset + payload <= data.count else { break }
                    let name = String(decoding: data[offset..<(offset + len)], as: UTF8.self)
                    offset += len
                    let kind = version >= 2 ? (Place.Kind(rawValue: u8()) ?? .town) : .town
                    var region = ""
                    if version >= 3 {
                        guard offset + 1 <= data.count else { break }
                        let rLen = Int(u8())
                        guard offset + rLen + 12 <= data.count else { break }
                        region = String(decoding: data[offset..<(offset + rLen)], as: UTF8.self)
                        offset += rLen
                    }
                    list.append(Place(name: name, lon: f32(), lat: f32(),
                                      population: u32(), kind: kind, region: region))
                }
                places = list
                // The writer puts towns first, then natural features ordered
                // water-first. Recording the boundary means neither lookup has
                // to scan the other's 170,000+ entries on every frame.
                firstFeatureIndex = list.firstIndex { $0.kind != .town } ?? list.count
            }
        }
        loaded = !shapes.isEmpty
    }

    /// Shapes whose extent overlaps the visible window — drawing all 670,000
    /// points every frame would be far too slow, and most are off screen.
    func shapes(_ layer: Layer, inLon lonRange: ClosedRange<Float>,
                lat latRange: ClosedRange<Float>) -> [Shape] {
        (shapes[layer] ?? []).filter { s in
            s.maxLon >= lonRange.lowerBound && s.minLon <= lonRange.upperBound &&
            s.maxLat >= latRange.lowerBound && s.minLat <= latRange.upperBound
        }
    }

    /// Towns whose name starts with, or contains, what was typed. Biggest
    /// first, because someone typing "san" means San Francisco before San
    /// Bruno. Searches the bundled gazetteer, so it works with no connection —
    /// which matters, since this is how you choose where to download terrain
    /// for a trip you haven't taken yet.
    func searchPlaces(_ query: String, limit: Int = 20) -> [Place] {
        let needle = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard needle.count >= 2 else { return [] }

        // Every word has to appear somewhere in "name, region", so
        // "boulder co" matches "Boulder, CO, US" but not Boulder, Montana.
        let words = needle.split(separator: " ").map(String.init)
        var starts: [Place] = []
        var contains: [Place] = []
        for place in places[..<firstFeatureIndex] {
            let hay = place.fullName.lowercased()
            guard words.allSatisfy({ hay.contains($0) }) else { continue }
            if place.name.lowercased().hasPrefix(words[0]) {
                starts.append(place)
                if starts.count >= limit { break }
            } else if contains.count < limit {
                contains.append(place)
            }
        }
        return Array((starts + contains).prefix(limit))
    }

    /// Towns in view, biggest first, capped so labels stay readable.
    func places(inLon lonRange: ClosedRange<Float>, lat latRange: ClosedRange<Float>,
                limit: Int = 12) -> [Place] {
        places[..<firstFeatureIndex].lazy
            .filter { lonRange.contains($0.lon) && latRange.contains($0.lat) }
            .prefix(limit)
            .map { $0 }
    }

    /// Springs, wells, peaks, passes, caves and the rest. Stored water-first,
    /// so when the cap bites it keeps what matters most.
    func features(inLon lonRange: ClosedRange<Float>, lat latRange: ClosedRange<Float>,
                  limit: Int = 24) -> [Place] {
        places[firstFeatureIndex...].lazy
            .filter { lonRange.contains($0.lon) && latRange.contains($0.lat) }
            .prefix(limit)
            .map { $0 }
    }

    /// The nearest water of any kind, which in a survival context is often the
    /// only question that matters.
    func nearestWater(to coord: CLLocationCoordinate2D) -> (place: Place, distance: CLLocationDistance)? {
        nearest(to: coord, in: places[firstFeatureIndex...]) { $0.kind.isWater }
    }

    // Deliberately no "guess the user's location" helper here. An earlier
    // version centred the map on the city in the phone's time zone, which put
    // someone in Los Angeles who wasn't there. A map centred on a place you
    // are not is worse than no map: the whole point of this screen is trust.

    /// The nearest town to a position — "you are 23 km south-east of Boulder"
    /// is more use than a coordinate when you're trying to get out.
    /// Two passes on purpose. There are 172,000 places, and building two
    /// CLLocation objects for each — inside a SwiftUI body that re-renders on
    /// every heading tick — would jank the whole screen. So: find the winner
    /// with flat float arithmetic, then pay for one accurate distance.
    func nearestPlace(to coord: CLLocationCoordinate2D) -> (place: Place, distance: CLLocationDistance)? {
        nearest(to: coord, in: places[..<firstFeatureIndex]) { _ in true }
    }

    /// Two passes on purpose. There are nearly 700,000 points, and building two
    /// CLLocation objects for each — inside a SwiftUI body that re-renders on
    /// every heading tick — would jank the whole screen. So: find the winner
    /// with flat float arithmetic, then pay for one accurate distance.
    private func nearest(to coord: CLLocationCoordinate2D,
                         in slice: ArraySlice<Place>,
                         where matches: (Place) -> Bool) -> (place: Place, distance: CLLocationDistance)? {
        let lat = Float(coord.latitude), lon = Float(coord.longitude)
        // Degrees of longitude shrink towards the poles; without this the
        // "nearest" place at high latitude is wrong.
        let lonScale = Float(cos(coord.latitude * .pi / 180))

        var best: Place?
        var bestScore = Float.greatestFiniteMagnitude
        for p in slice where matches(p) {
            let dLat = p.lat - lat
            let dLon = (p.lon - lon) * lonScale
            let score = dLat * dLat + dLon * dLon   // squared: no sqrt needed
            if score < bestScore { bestScore = score; best = p }
        }
        guard let place = best else { return nil }

        let here = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
        let there = CLLocation(latitude: Double(place.lat), longitude: Double(place.lon))
        return (place: place, distance: here.distance(from: there))
    }
}
