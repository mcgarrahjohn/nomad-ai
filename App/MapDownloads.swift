import SwiftUI
import CoreLocation

/// Models → Maps. One place to choose a destination and pull down extra map
/// detail for it, sitting alongside the model downloads because that is where
/// people already expect "things you download" to live.
///
/// Two kinds, same flow: terrain (shape of the land) and streets (roads and
/// trails). Both are optional — the bundled map works everywhere without them.
struct MapDownloadsSection: View {
    @StateObject private var terrain = TerrainStore.shared
    @StateObject private var streets = StreetDownloader.shared
    @StateObject private var location = LocationService.shared

    @State private var query = ""
    @State private var destination: Basemap.Place?
    @State private var radiusKm: Double = 25

    private var centre: CLLocationCoordinate2D? {
        if let d = destination {
            return CLLocationCoordinate2D(latitude: Double(d.lat), longitude: Double(d.lon))
        }
        return location.coordinate
    }
    private var centreName: String { destination?.fullName ?? "my position" }

    var body: some View {
        VStack(spacing: 14) {
            destinationCard
            if centre != nil {
                terrainCard
                streetsCard
            }
            storageLine
        }
    }

    // MARK: Where

    private var destinationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            label("WHERE ARE YOU GOING?")

            HStack(spacing: 10) {
                // Slate, not faint. Matching the glass fixed the MISMATCH but
                // left both too pale to read at a glance — the prompt that
                // tells you what to type shouldn't be the dimmest thing in the
                // card. Icon and text move together so they still agree.
                Image(systemName: "magnifyingglass").foregroundStyle(Nomad.slate)
                // Same fix as the Guides search: SwiftUI renders a
                // placeholder in its own tertiary grey and gives no way to
                // colour it, so the words came out far dimmer than the
                // magnifying glass beside them. Drawn as an overlay instead.
                TextField("", text: $query)
                    .autocorrectionDisabled()
                    .font(.system(size: 15))
                    .overlay(alignment: .leading) {
                        if query.isEmpty {
                            Text("Town, city — try \"boulder co\"")
                                .font(.system(size: 15))
                                .foregroundStyle(Nomad.slate)
                                .allowsHitTesting(false)
                        }
                    }
                if !query.isEmpty || destination != nil {
                    Button {
                        query = ""; destination = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Nomad.faint)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(12)
            .background(Nomad.well, in: RoundedRectangle(cornerRadius: 10))

            ForEach(Array(Basemap.shared.searchPlaces(query).enumerated()), id: \.offset) { _, place in
                Button {
                    destination = place; query = ""
                } label: {
                    HStack {
                        Text(place.fullName)
                            .font(.system(size: 14))
                            .foregroundStyle(Nomad.ink)
                        Spacer()
                        if place.population > 0 {
                            Text(place.population.formatted())
                                .font(.system(size: 11))
                                .foregroundStyle(Nomad.faint)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }

            if query.isEmpty {
                HStack {
                    // "Radius", because the row above it is about CHOOSING a
                    // place and this one is about how much of it to take. You
                    // read "Around my position" as a statement of where the
                    // download is centred and skipped past the slider; naming
                    // the number makes the slider the point of the line.
                    Text(destination == nil
                         ? "Radius around my position"
                         : "Radius around \(centreName)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Nomad.ink)
                    Spacer()
                    Text("\(Int(radiusKm)) km")
                        .font(.system(size: 14, design: .monospaced))
                        .foregroundStyle(Nomad.slate)
                }
                Slider(value: $radiusKm, in: 10...200, step: 5)
                    .tint(Nomad.ember)
                if centre == nil {
                    Text("No position yet — search for a place above.")
                        .font(.system(size: 12))
                        .foregroundStyle(Nomad.ember)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Nomad.card, in: RoundedRectangle(cornerRadius: Nomad.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Nomad.cardRadius).strokeBorder(Nomad.hairline))
    }

    // MARK: Terrain

    private var terrainCard: some View {
        let squares = centre.map { terrain.squares(around: $0, radiusKm: radiusKm) } ?? []
        let fresh = squares.filter { !terrain.installed.contains("\($0.lon),\($0.lat)") }.count

        return VStack(alignment: .leading, spacing: 10) {
            cardHead("Terrain", icon: "mountain.2.fill",
                     detail: "Ridges and valleys at 55 m — about forty times finer than the map's built-in relief.")

            switch terrain.phase {
            case .working(let done, let total):
                progress(value: Double(done), total: Double(total),
                         text: "Building terrain — \(done) of \(total)")
            case .failed(let why):
                Text(why).font(.system(size: 12)).foregroundStyle(Nomad.ember)
            case .idle:
                if fresh == 0 {
                    done("Already downloaded for this area")
                } else {
                    downloadButton("\(fresh) area\(fresh == 1 ? "" : "s") · about \(TerrainStore.estimate(squares: fresh))") {
                        if let c = centre { terrain.download(around: c, radiusKm: radiusKm) }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Nomad.card, in: RoundedRectangle(cornerRadius: Nomad.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Nomad.cardRadius).strokeBorder(Nomad.hairline))
    }

    // MARK: Streets

    private var streetsCard: some View {
        let needed = centre.map { streets.tilesNeeded(around: $0, radiusKm: radiusKm) } ?? []

        return VStack(alignment: .leading, spacing: 10) {
            cardHead("Streets & Trails", icon: "point.topleft.down.curvedto.point.bottomright.up",
                     detail: "Roads, footpaths and tracks from OpenStreetMap. Trails are drawn dashed, so a path is never mistaken for a road.")

            switch streets.phase {
            case .working(let done, let total, let failed):
                VStack(alignment: .leading, spacing: 6) {
                    progress(value: Double(done + failed), total: Double(total),
                             text: "\(done) of \(total) areas" + (failed > 0 ? " · \(failed) failed" : ""))
                    Button("Stop") { streets.stop() }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Nomad.ember)
                }
            case .stopped(let done, let failed):
                Text("Stopped after \(done) area\(done == 1 ? "" : "s")\(failed > 0 ? ", \(failed) failed" : ""). Downloading again picks up where it left off.")
                    .font(.system(size: 12))
                    .foregroundStyle(Nomad.slate)
            case .idle:
                if needed.isEmpty {
                    done("Already downloaded for this area")
                } else {
                    downloadButton("\(needed.count) area\(needed.count == 1 ? "" : "s") · a few minutes") {
                        if let c = centre { streets.download(around: c, radiusKm: radiusKm) }
                    }
                    Text("Comes from a free shared service, so it's slow and some areas may fail. It resumes where it stopped.")
                        .font(.system(size: 11))
                        .foregroundStyle(Nomad.faint)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Nomad.card, in: RoundedRectangle(cornerRadius: Nomad.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Nomad.cardRadius).strokeBorder(Nomad.hairline))
    }

    // MARK: Storage

    private var storageLine: some View {
        let total = terrain.bytesOnDisk() + StreetTiles.shared.bytesOnDisk()
        return VStack(spacing: 8) {
            HStack {
                Text("On this phone")
                    .font(.system(size: 13))
                    .foregroundStyle(Nomad.slate)
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(Nomad.ink)
            }
            if total > 0 {
                Button("Delete downloaded map data", role: .destructive) {
                    terrain.deleteAll()
                    StreetTiles.shared.deleteAll()
                }
                .font(.system(size: 13))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Text("Elevation from AWS Terrain Tiles (SRTM, NED). Streets and trails © OpenStreetMap contributors.")
                .font(.system(size: 11))
                .foregroundStyle(Nomad.faint)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .background(Nomad.card, in: RoundedRectangle(cornerRadius: Nomad.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: Nomad.cardRadius).strokeBorder(Nomad.hairline))
    }

    // MARK: Bits

    private func label(_ text: String) -> some View {
        Text(text)
            .font(Nomad.label(11)).tracking(1.5)
            .foregroundStyle(Nomad.faint)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cardHead(_ title: String, icon: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(Nomad.ember)
                Text(title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Nomad.ink)
            }
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Nomad.slate)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func progress(value: Double, total: Double, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ProgressView(value: value, total: max(total, 1)).tint(Nomad.ember)
            Text(text).font(.system(size: 12)).foregroundStyle(Nomad.slate)
        }
    }

    private func done(_ text: String) -> some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.system(size: 13))
            .foregroundStyle(Nomad.meadow)
    }

    private func downloadButton(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(text, systemImage: "arrow.down.circle.fill")
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 44)
        }
        .background(Nomad.ember, in: Capsule())
        .foregroundStyle(.white)
    }
}
