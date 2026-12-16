import SwiftUI
import CoreLocation

/// Where am I, which way am I facing, and where have I walked — all from the
/// phone's own sensors, so it works with no signal. A downloaded basemap can
/// render beneath the grid later; nothing here depends on one.
struct NavigateView: View {
    @StateObject private var location = LocationService.shared
    /// Whether the compass and the saved-place bearings quote true north.
    ///
    /// Off by default, to match the iOS Compass app and a handheld baseplate
    /// compass — the two things a user is likely to check us against. Saved
    /// places and the nearest-water line follow the same setting, so nothing
    /// on this screen is ever quoted in a different north from the dial.
    @AppStorage("compassTrueNorth") private var trueNorth = false
    /// Which part of the compass is nailed down.
    ///
    /// true (default) — the card turns so N points at real north and the
    /// needle is pinned upright, the way the iPhone's own Compass behaves.
    /// false — the card is fixed N-up and the needle swings to your bearing,
    /// which agrees with the map below, always drawn north-up. The map is
    /// deliberately NOT bound to this: a floating card read against a
    /// north-up chart is how map-and-compass work has always been done, and
    /// turning the map costs about twice the drawing for no real gain.
    /// Defaults to the floating card. Both things a person brings to this
    /// screen behave that way — the iPhone's own Compass, and a real compass,
    /// where the needle holds north and the housing turns around it. Locking
    /// north to the top is the unusual one, so it is the one you opt into.
    @AppStorage("compassHeadingUp") private var headingUpSetting = true
    /// `--heading-up` forces the floating card on, so both states can be
    /// screenshotted without fighting the simulator's preference cache.
    private var headingUp: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--heading-up") { return true }
        #endif
        return headingUpSetting
    }
    // 42km across on a fresh install. 100km was wide enough to orient — the
    // nearest towns and which way they lie — but it showed nothing of where
    // you are standing, and streets only start drawing below 8km. 42 keeps
    // the neighbouring towns in frame while putting your own surroundings on
    // a readable scale. Sticky afterwards: `@AppStorage` keeps whatever you
    // last pinched to, which is what you want on the next trip.
    @AppStorage("mapSpanKm") private var spanKm = 42.0
    @State private var waypoints: [Waypoint] = Waypoint.load()
    /// Naming a place, either a new one or a rename of an existing row.
    @State private var namingPlace = false
    @State private var pendingName = ""
    /// The default name, shown as a PLACEHOLDER rather than pre-typed text —
    /// a filled-in value has to be deleted before you can type, and reads as
    /// something you entered rather than something offered.
    @State private var pendingSuggestion = "Place 1"
    @State private var pendingCoordinate: CLLocationCoordinate2D?
    @State private var pendingFixAge: Double?
    @State private var renamingID: UUID?
    /// Raised when the only position we have is already going cold.
    @State private var confirmStaleSave = false
    /// False until the basemap has finished parsing on a background thread.
    @State private var mapReady = Basemap.isReady

    // A "nearest town" line used to sit here — "4 km E of San Francisco". It
    // was removed rather than fixed: gazetteer entries are single POINTS with
    // no extent, so a large city is one dot at its nominal centre, and standing
    // in the middle of San Francisco read as being 4 km outside it. The line
    // only made sense out in open country, and the map and coordinates already
    // answer "where am I" there.
    //
    // `Basemap.nearestPlace` is kept — the Maps download search uses it.

    /// "Spring — 3.2 km NW". The question that matters most off-grid.
    private var nearestWaterText: String? {
        // mapReady gates every Basemap access on this screen, not just the map
        // itself — reaching for `shared` before it's built does the parsing
        // right here, on the main thread, which is what we're avoiding.
        guard mapReady, let here = location.coordinate,
              let found = Basemap.shared.nearestWater(to: here),
              found.distance < 60_000,          // beyond that it isn't useful
              let v = location.vector(to: CLLocationCoordinate2D(
                latitude: Double(found.place.lat), longitude: Double(found.place.lon)))
        else { return nil }
        let km = found.distance / 1000
        let distance = km >= 1 ? String(format: "%.1f km", km) : String(format: "%.0f m", found.distance)
        let name = found.place.name.isEmpty ? "Water" : found.place.name
        return "\(name) — \(distance) \(LocationService.cardinal(for: displayBearing(v.bearing)))"
    }

    /// Icon and text at a gap that reads the same from one readout to the next.
    ///
    /// `Label` can't do this: SF Symbols fill their layout box by different
    /// amounts, so `mountain.2` (ink edge to edge) sat tight against its text
    /// while `scope` (a circle with air around it) looked spaced out, even
    /// though both labels had identical spacing. Fixing the box width and
    /// pushing the glyph to its trailing edge aligns the ink, not the box.
    private func readout(_ text: String, symbol: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .frame(width: 15, alignment: .trailing)
            Text(text)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // The same header as every other tab. This screen's design was
                // the one the user picked it from, so the status reads GPS.
                NomadHeader(status: location.coordinate == nil ? "SEARCHING" : "OFFLINE GPS",
                            statusDot: location.coordinate == nil ? Nomad.ember : Nomad.meadow)
                ScrollViewReader { scroller in
                ScrollView {
                    VStack(spacing: 14) {
                        compass
                        position
                        daylight
                        grid.id("map")
                        waypointSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 24)
                }
                #if DEBUG
                // `--screen 1 --map` scrolls to the map, so map work can be
                // screenshotted from the command line; without `--map` the
                // screen stays at the top for the compass and telemetry. The
                // map is below the fold and a simulator can't be scrolled
                // from a script.
                .onChange(of: mapReady) {
                    guard screenshotTab == 1, mapReady,
                          ProcessInfo.processInfo.arguments.contains("--map") else { return }
                    withAnimation { scroller.scrollTo("map", anchor: .top) }
                }
                #endif
                }
            }
            .background(Nomad.canvas)
            .navigationBarHidden(true)
            .tint(Nomad.ember)
        }
        // The compass follows this screen, not the app: it is read nowhere else,
        // and the magnetometer runs continuously once started.
        .onAppear {
            #if DEBUG
            // `--name-place` opens the naming sheet on launch; it is otherwise
            // only reachable by pressing a button, which a script cannot do.
            if ProcessInfo.processInfo.arguments.contains("--name-place") {
                // Uses the real suggestion, not a hardcoded one — a debug
                // hook that invents its own value tests nothing.
                pendingName = ""
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    pendingSuggestion = nextPlaceName()
                    namingPlace = true
                }
            }
            #endif
            location.start()
            location.startHeading()
            // The compass and position card are what you see first; the map is
            // below the fold. So the tab opens straight away and the map fills
            // in a moment later, rather than the tab waiting on it.
            Basemap.prepare { mapReady = true }
        }
        .onDisappear { location.stopHeading() }
    }

    // MARK: Compass

    private var compass: some View {
        VStack(spacing: 10) {
            HStack {
                Text("TACTICAL COMPASS")
                    .font(Nomad.labelMD)
                    .tracking(Nomad.labelMDTracking)
                    .foregroundStyle(Nomad.slate)
                Spacer()
                // Tappable: it says which north you are reading and switches
                // between them. Inert with no fix, where magnetic is all the
                // hardware can give.
                Button {
                    guard location.headingIsTrue else { return }
                    trueNorth.toggle()
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    // Switch arrows, not the status dot. With `icon: nil` the
                    // badge falls back to a dot, which is what every readout
                    // chip in the app wears — so this looked like something
                    // being reported rather than something to press.
                    //
                    // The dot comes back when there is no fix, because then
                    // the button really is inert: true north is computed from
                    // position, so without one there is nothing to switch to.
                    NomadBadge(text: usingTrueNorth ? "TRUE NORTH" : "MAGNETIC NORTH",
                               tint: Nomad.glacial,
                               icon: location.headingIsTrue ? "arrow.left.arrow.right" : nil)
                }
                .buttonStyle(.plain)

                // Locks the card N-up, or lets it float to north. The pin is
                // filled while the card is locked, which is the state it acts
                // on, not the one it would switch to.
                Button {
                    headingUpSetting.toggle()
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: headingUp ? "pin.slash" : "pin.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(headingUp ? Nomad.slate : Nomad.ember)
                        .frame(width: 30, height: 26)
                        .background(headingUp ? Nomad.tile : Nomad.emberPale, in: Capsule())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(headingUp ? "North floats. Lock north to the top."
                                              : "North locked to the top. Let it float.")
            }

            ZStack {
                // Two rings, as the design has: a thin outer dial ring and an
                // inset face a shade cooler than the card it sits on.
                Circle()
                    .strokeBorder(Nomad.divider, lineWidth: 1.5)
                    .frame(width: 230, height: 230)

                Circle()
                    .fill(Nomad.canvas)
                    .overlay(Circle().strokeBorder(Nomad.tile, lineWidth: 1))
                    .frame(width: 198, height: 198)

                // Ticks every 15°, barely longer at the cardinals. These used
                // to be heavy ink marks; the design's are hairlines that let
                // the needle be the only strong thing on the face.
                // The ring turns with the lettering when the card floats: the
                // marks at the cardinals are longer than the rest, so leaving
                // them put would have stranded four long ticks at screen
                // N/E/S/W while the letters moved away from them.
                ZStack {
                    ForEach(0..<24, id: \.self) { i in
                        let isCardinal = i % 6 == 0
                        Capsule()
                            .fill(Nomad.faint.opacity(0.55))
                            .frame(width: 1.2, height: isCardinal ? 8 : 5)
                            .offset(y: isCardinal ? -108 : -110)
                            .rotationEffect(.degrees(Double(i) * 15))
                    }
                }
                .rotationEffect(.degrees(headingUp ? -dialAngle : 0))

                // A compass needle, not an arrow glyph: an ember point and a
                // pale counterweight on the far side of the pivot. It reaches
                // the inner ring, as the design's does.
                ZStack {
                    CompassNeedle(pointingUp: true, halfWidth: 6, reach: 99, notch: 11)
                        .fill(Nomad.ember)
                    CompassNeedle(pointingUp: false, halfWidth: 4.5, reach: 99, notch: 9)
                        .fill(Nomad.keyline)
                }
                .frame(width: 248, height: 248)
                // LOCKED: the card is fixed N-up and the needle carries the
                // bearing, so the ember point shows the way you are facing.
                // This is a heading indicator, not a magnetic needle — a
                // needle in your hand holds north and the housing turns around
                // it, which is the other mode.
                //
                // FLOATING: the needle is pinned up and the card turns under
                // it, which is what the iPhone's Compass does.
                //
                // This modifier belongs to the NEEDLE. It once slipped onto
                // the labels below, which froze the needle and set the
                // lettering spinning — facing west put E at the top.
                .rotationEffect(.degrees(headingUp ? 0 : dialAngle))

                // Drawn AFTER the needle, so a needle swinging past a letter
                // passes behind it and the letter stays readable.
                //
                // Locked, each letter is simply offset into place and sits
                // upright. Floating, the whole ring turns by -dialAngle and
                // every letter turns back by the same amount, so N travels
                // round to true north while staying the right way up —
                // rotating them without that counter-turn put E on its side
                // and S upside down.
                ZStack {
                    ForEach(Array(Self.cardinalLabels.enumerated()), id: \.offset) { _, item in
                        Text(item.text)
                            .font(Nomad.label(item.size, weight: item.weight))
                            .foregroundStyle(item.colour)
                            .rotationEffect(.degrees(headingUp ? dialAngle : 0))
                            .offset(x: item.x, y: item.y)
                    }
                }
                .rotationEffect(.degrees(headingUp ? -dialAngle : 0))
            }
            // Linear, not easeOut: each update ease-outs to a stop, and a
            // stream of them reads as a series of little arrivals rather than
            // one continuous turn.
            .animation(.linear(duration: 0.12), value: dialAngle)
            .frame(width: 248, height: 248)
            // The cap and the readout sit OUTSIDE the rotating dial, so the
            // number stays upright however the face is turned.
            .overlay {
                ZStack {
                    // 78 on a 248 dial keeps the design's ratio between cap and
                    // face; at 68 the cap had shrunk relative to the dial and
                    // the number was touching its edge.
                    Circle()
                        .fill(Nomad.card)
                        .overlay(Circle().strokeBorder(Nomad.tile, lineWidth: 1.5))
                        .frame(width: 78, height: 78)

                    VStack(spacing: 1) {
                        // 20, not the ramp's 22: Space Grotesk Bold is heavier
                        // than the design's 600 weight, so the same size runs
                        // wider and left no air inside the cap.
                        Text(headingText)
                            .font(Nomad.headline(20))
                            .foregroundStyle(Nomad.ink)
                            .monospacedDigit()
                        // The design sets this at 10 inside a 68 cap. Ours is
                        // 78 across, so 10 left it looking shrunken against
                        // the face — 11.5 is the same share of the cap.
                        Text(heading.map { LocationService.cardinal(for: $0) } ?? "—")
                            .font(Nomad.label(11.5, weight: .semibold))
                            .tracking(0.69)      // 0.06em, as labelSM is at 10
                            .foregroundStyle(Nomad.ember)
                    }
                }
            }

            NomadDivider()

            // The design's declination note. It is the footnote to the chip
            // above: the reason our reading and a true-north one differ, in
            // the number of degrees, measured here rather than looked up.
            if location.headingIsTrue, abs(location.magneticDeclination) >= 0.1 {
                HStack(spacing: 6) {
                    Image(systemName: "safari")
                        .font(.system(size: 12))
                    Text(declinationText)
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                }
                .foregroundStyle(Nomad.faint)
                .frame(maxWidth: .infinity)
            }

        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .nomadCard()
    }

    #if DEBUG
    /// `--heading 270` pins the compass to a known bearing. A simulator has no
    /// magnetometer, so without this the dial can only ever be screenshotted
    /// reading "—" and nothing about its rotation can be checked.
    private static let fixedHeading: CLLocationDirection? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "--heading"), i + 1 < args.count else { return nil }
        return Double(args[i + 1])
    }()
    #endif

    /// Which north the screen is quoting. True by default, because every other
    /// bearing in the app — waypoints, the map — is true north, and a compass
    /// that disagreed with them by the declination would send someone the
    /// wrong way. Tapping the chip switches it, for anyone reconciling with a
    /// handheld compass or with the iOS Compass app, which defaults to magnetic.
    ///
    /// Falls back to magnetic whichever way it is set when there is no fix:
    /// true north is computed from position, so without one it doesn't exist.
    private var usingTrueNorth: Bool { trueNorth && location.headingIsTrue }

    /// Where the phone is facing, 0–360, for the readout and the letters.
    private var heading: CLLocationDirection? {
        #if DEBUG
        if let fixed = Self.fixedHeading { return fixed }
        #endif
        guard let value = location.heading else { return nil }
        guard !usingTrueNorth else { return value }
        return (value - location.magneticDeclination + 360).truncatingRemainder(dividingBy: 360)
    }

    /// What the MAP is rotated by in heading-up: always TRUE north, because
    /// the map itself is drawn true-north-up — turning it by a magnetic
    /// heading would leave it the declination out against the ground.
    private var mapHeading: CLLocationDirection {
        #if DEBUG
        if let fixed = Self.fixedHeading { return fixed }
        #endif
        return location.headingTurned
    }

    /// The same bearing, but accumulated so the dial turns the short way round
    /// when it crosses north.
    private var dialAngle: CLLocationDirection {
        #if DEBUG
        if let fixed = Self.fixedHeading { return fixed }
        #endif
        return usingTrueNorth
            ? location.headingTurned
            : location.headingTurned - location.magneticDeclination
    }

    /// A true bearing shown in whichever north the user has chosen, so the
    /// number on a saved place matches the number on the dial.
    private func displayBearing(_ trueBearing: Double) -> Double {
        usingTrueNorth
            ? trueBearing
            : (trueBearing - location.magneticDeclination + 360).truncatingRemainder(dividingBy: 360)
    }

    private var headingText: String {
        guard let h = heading else { return "—" }
        return String(format: "%.0f°", h)
    }

    /// "MAGNETIC DECLINATION 13.2° E" — east when true north is clockwise of
    /// magnetic, which is the convention on every chart that prints it.
    private var declinationText: String {
        let d = location.magneticDeclination
        return String(format: "MAGNETIC DECLINATION %.1f° %@", abs(d), d >= 0 ? "E" : "W")
    }

    /// The dial's lettering: cardinals large, intercardinals small and quiet,
    /// each at its own place on a circle of radius 78.
    private static let cardinalLabels: [(text: String, x: CGFloat, y: CGFloat,
                                         size: CGFloat, weight: Font.Weight, colour: Color)] = {
        let r: CGFloat = 88
        let d = r * 0.707
        return [
            ("N", 0, -r, 12, .semibold, Nomad.ember),
            ("E", r, 0, 11, .medium, Nomad.ink),
            ("S", 0, r, 11, .medium, Nomad.ink),
            ("W", -r, 0, 11, .medium, Nomad.ink),
            ("NE", d, -d, 9, .regular, Nomad.faint),
            ("SE", d, d, 9, .regular, Nomad.faint),
            ("SW", -d, d, 9, .regular, Nomad.faint),
            ("NW", -d, -d, 9, .regular, Nomad.faint),
        ]
    }()

    // MARK: Position

    private var position: some View {
        VStack(alignment: .leading, spacing: 12) {
            if location.authorization == .denied || location.authorization == .restricted {
                sectionLabel("POSITION TELEMETRY")
                Text("Location is turned off for Nomad AI. Turn it on in iOS Settings to see where you are.")
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.slate)
            } else if let dms = location.coordinateText {
                // The whole card ticks, because the HEADING changes with age:
                // a seven-minute-old coordinate under the word "POSITION" is a
                // lie. Once stale it becomes "LAST KNOWN POSITION" and the
                // search status appears underneath — the phone is still trying,
                // and the user should be able to see that.
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let age = location.lastFixAt.map { Int(ctx.date.timeIntervalSince($0)) } ?? 0
                    let isLive = age <= 10

                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            sectionLabel(isLive ? "POSITION TELEMETRY" : "LAST KNOWN POSITION")
                            Spacer()
                            if let acc = location.horizontalAccuracy, acc > 0 {
                                NomadBadge(text: String(format: "ACCURATE TO %.0f M", acc),
                                           tint: isLive ? Nomad.meadow : Nomad.faint,
                                           fill: (isLive ? Nomad.meadow : Nomad.faint).opacity(0.14),
                                           icon: nil)
                            }
                        }

                        // Latitude, longitude and altitude in their own boxes,
                        // as the design has them: three numbers you read one at
                        // a time, not one run-on line.
                        HStack(spacing: 8) {
                            telemetryTile("LATITUDE", latitudeText, live: isLive)
                            telemetryTile("LONGITUDE", longitudeText, live: isLive)
                            telemetryTile("ALTITUDE", altitudeText, live: isLive)
                        }

                        // Degrees-minutes-seconds stays: it is the form you read
                        // off a paper map or give over a radio.
                        Text(dms)
                            .font(Nomad.labelMD)
                            .tracking(Nomad.labelMDTracking)
                            .foregroundStyle(isLive ? Nomad.slate : Nomad.faint)
                            .textSelection(.enabled)

                        if isLive {
                            Text("Updating live")
                                .font(Nomad.label(12, weight: .medium))
                                .foregroundStyle(Nomad.meadow)
                        } else {
                            NomadDivider()
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("Locking on to GPS satellites…")
                                    .font(Nomad.body(13, weight: .medium))
                                    .foregroundStyle(Nomad.ink)
                                Spacer()
                                Text("\(ageText(age)) ago")
                                    .font(Nomad.labelSM)
                                    .tracking(Nomad.labelSMTracking)
                                    .foregroundStyle(Nomad.ember)
                            }
                            Text("GPS has to see the sky to find you. Step outside with an open view and leave this screen open.")
                                .font(Nomad.bodySM)
                                .foregroundStyle(Nomad.slate)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            } else {
                sectionLabel("POSITION TELEMETRY")
                // Shown until the receiver locks on. A cold fix with no network
                // genuinely takes minutes, so say what's happening and show the
                // clock — otherwise a user off-grid assumes it's broken.
                TimelineView(.periodic(from: .now, by: 1)) { ctx in
                    let elapsed = Int(ctx.date.timeIntervalSince(location.searchStartedAt ?? ctx.date))
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text(searchHeadline(elapsed))
                                .font(Nomad.body(13, weight: .medium))
                                .foregroundStyle(Nomad.ink)
                            Spacer()
                            Text(ageText(elapsed))
                                .font(Nomad.labelSM)
                                .tracking(Nomad.labelSMTracking)
                                .foregroundStyle(Nomad.faint)
                        }
                        Text(searchDetail(elapsed))
                            .font(Nomad.bodySM)
                            .foregroundStyle(Nomad.slate)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .nomadCard()
    }

    /// One boxed number from the telemetry row.
    private func telemetryTile(_ label: String, _ value: String, live: Bool) -> some View {
        // 5, not 3: the design leaves a clear gap under the caption, and at 3
        // the caption and the number read as one block of text.
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(Nomad.labelSM)
                .tracking(Nomad.labelSMTracking)
                .foregroundStyle(Nomad.faint)
            Text(value)
                .font(Nomad.label(12, weight: .semibold))
                .foregroundStyle(live ? Nomad.ink : Nomad.slate)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
    }

    /// Signed degrees with a hemisphere letter — "44.4280° N", the form the
    /// design shows and the one that reads at a glance.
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

    // MARK: Daylight

    /// How long until dark, which off-grid is often the question that decides
    /// everything else. Pure arithmetic from position and date — no download,
    /// no signal, works for any date anywhere.
    private var daylight: some View {
        TimelineView(.periodic(from: .now, by: 30)) { ctx in
            // Sun times need a real position. Guessing one (the equator, say)
            // would produce confident, wrong answers about when it gets dark —
            // exactly the kind of thing this app must not do.
            let day = location.coordinate.map { SkyCalc.day(for: $0, on: ctx.date) }
            let moon = SkyCalc.moon(on: ctx.date)

            VStack(alignment: .leading, spacing: 12) {
                // The countdown rides in the header as a chip, where the design
                // puts it, instead of as a headline inside the card.
                HStack(alignment: .firstTextBaseline) {
                    sectionLabel("DAYLIGHT & MOON")
                    Spacer(minLength: 8)
                    Text(lightSummary(day, now: ctx.date))
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                        .foregroundStyle(Nomad.ember)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Nomad.emberPale, in: Capsule())
                }

                if let day {
                HStack(spacing: 8) {
                    skyTile("SUNRISE", SkyCalc.clock(day.sunrise),
                            symbol: "sunrise.fill", tint: Nomad.ember)
                    skyTile("SUNSET", SkyCalc.clock(day.sunset),
                            symbol: "sunset.fill", tint: Nomad.glacial)
                }
                // Kept, because civil twilight is when you can still work
                // without a torch — but demoted to one quiet line.
                if let dusk = SkyCalc.countdown(to: day.dusk, from: ctx.date),
                   SkyCalc.countdown(to: day.sunset, from: ctx.date) != nil {
                    Text("Usable light for about \(dusk)")
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.slate)
                }
                } else {
                    Text("Sun times need a position. The moon doesn't.")
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.slate)
                }

                // The moon on one row, as the design has it: how much of it is
                // lit is the part that decides whether you can walk at night.
                HStack(spacing: 8) {
                    Image(systemName: "moon.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(Nomad.slate)
                    Text("\(Int(moon.illumination * 100))% lit · \(moon.name)")
                        .font(Nomad.body(13, weight: .medium))
                        .foregroundStyle(Nomad.ink)
                    Spacer(minLength: 8)
                    Text("ILLUM")
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                        .foregroundStyle(Nomad.faint)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .nomadCard()
        }
    }

    /// The one line that decides the evening, short enough for a chip: how
    /// much light is left, or how long until there is any.
    private func lightSummary(_ day: SkyCalc.Day?, now: Date) -> String {
        guard let day else { return "Needs a position" }
        if day.alwaysUp { return "Sun doesn't set today" }
        if day.alwaysDown { return "Sun doesn't rise today" }
        if let left = SkyCalc.countdown(to: day.sunset, from: now) {
            return "\(left) of light left"
        }
        // After dusk today's dawn is behind us too, so count to TOMORROW's —
        // "Dark" with no number is useless at 3am.
        let tomorrow = now.addingTimeInterval(86_400)
        let next = location.coordinate.map { SkyCalc.day(for: $0, on: tomorrow) }
        if let untilDawn = SkyCalc.countdown(to: day.dawn, from: now)
            ?? SkyCalc.countdown(to: next?.dawn, from: now) {
            return "First light in \(untilDawn)"
        }
        return "Dark"
    }

    /// Sunrise or sunset, boxed with its own icon.
    private func skyTile(_ label: String, _ value: String,
                         symbol: String, tint: Color) -> some View {
        HStack(spacing: 9) {
            // 21, not 16: the design's Material icons are 24px in these tiles,
            // and at 16 ours read as decoration rather than as the thing that
            // tells you which tile is sunrise and which is sunset.
            Image(systemName: symbol)
                .font(.system(size: 21))
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
                Text(value)
                    .font(Nomad.label(13, weight: .semibold))
                    .foregroundStyle(Nomad.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
    }

    // MARK: Grid + trail

    private var grid: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel("OFFLINE MAP")
                Spacer()
                NomadBadge(text: "STORED ON PHONE", tint: Nomad.meadow,
                           fill: Nomad.meadow.opacity(0.14))
            }
            if mapReady {
                TrailGrid(trail: location.trail,
                          // Unwrapped, for the same reason as the dial: the map
                          // and the arrow are rotated, not read.
                          heading: mapHeading,
                          waypoints: waypoints,
                          centre: location.coordinate,
                          spanKm: $spanKm)
                    .frame(height: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .transition(.opacity)
            } else {
                // Same height as the map, so nothing jumps when it arrives.
                RoundedRectangle(cornerRadius: 12)
                    .fill(Nomad.well)
                    .frame(height: 300)
                    .overlay(
                        Label("Loading map", systemImage: "map")
                            .font(Nomad.bodySM)
                            .foregroundStyle(Nomad.faint)
                    )
            }
            if let water = nearestWaterText {
                // Named, not just a droplet. On its own the icon reads as a
                // tear, and "Lily Pond — 954 m S" could be any landmark.
                Label("Nearest water: \(water)", systemImage: "drop.fill")
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.glacial)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Text(trailSummary)
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.faint)
                Spacer()
                if !location.trail.isEmpty {
                    Button("Clear path") { location.clearTrail() }
                        .font(Nomad.body(13, weight: .medium))
                        .foregroundStyle(Nomad.ember)
                }
            }

            NomadDivider()

            // Says what it costs as well as what it does. The blue indicator is
            // going to appear either way, and a user who doesn't know why is a
            // user who assumes the app is misbehaving.
            // NOT `Toggle(isOn:) { label }`: SwiftUI only hit-tests the switch
            // itself, so tapping the words — which is most of the row — does
            // nothing at all. Same trap as the guide rows needing
            // `.contentShape(Rectangle())`.
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    // Says "path" because that is what the rest of this card
                    // calls it — "Clear path", "your path appears here". A
                    // toggle about recording, with no noun, reads like it might
                    // mean the microphone.
                    Text("Keep recording my path")
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.ink)
                    // Fixed wording. It used to swap between two sentences as
                    // the switch moved, which made the label itself look like
                    // it was reacting to the tap rather than describing what
                    // the switch does.
                    Text("Keeps recording when the phone is pocketed.")
                        .font(Nomad.bodySM)
                        .foregroundStyle(Nomad.slate)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle("Keep recording my path", isOn: $location.recordingTrail)
                    .labelsHidden()
                    .tint(Nomad.ember)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                location.recordingTrail.toggle()
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }

            // The explanation the blue indicator needs, kept out of the label
            // and shown only when it's actually on screen to explain.
            if location.recordingTrail {
                Label("The blue arrow in the status bar means GPS is running.",
                      systemImage: "location.fill")
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.faint)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .nomadCard()
    }

    private var trailSummary: String {
        guard location.trail.count > 1 else { return "Start walking and your path appears here." }
        var metres: CLLocationDistance = 0
        for i in 1..<location.trail.count {
            let a = location.trail[i - 1], b = location.trail[i]
            // Skip the same gaps the drawing skips, or "distance walked" counts
            // a drive home as a walk.
            guard b.at.timeIntervalSince(a.at) <= TrailGrid.trailGapSeconds else { continue }
            metres += CLLocation(latitude: a.latitude, longitude: a.longitude)
                .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
        }
        return metres >= 1000
            ? String(format: "%.2f km walked", metres / 1000)
            : String(format: "%.0f m walked", metres)
    }

    // MARK: Waypoints

    private var waypointSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel("SAVED PLACES")
                Spacer()
                Text("\(waypoints.count) SAVED")
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
            }
            ForEach(waypoints) { point in
                HStack(spacing: 10) {
                    Image(systemName: "mappin.circle.fill")
                        .foregroundStyle(Nomad.ember)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(point.name)
                            .font(Nomad.body(15, weight: .semibold))
                            .foregroundStyle(Nomad.ink)
                        if let v = location.vector(to: point.coordinate) {
                            // Shown in the same north as the dial above, so you
                            // can turn to the number without converting.
                            let bearing = displayBearing(v.bearing)
                            Text("\(formatted(v.distance)) · \(String(format: "%.0f°", bearing)) \(LocationService.cardinal(for: bearing))")
                                .font(Nomad.labelSM)
                                .tracking(Nomad.labelSMTracking)
                                .foregroundStyle(Nomad.slate)
                        }
                        // Says so on the row as well as on the map, because by
                        // the time you are walking back to it you will not
                        // remember that you saved it indoors.
                        if point.fromStaleFix, let age = point.fixAgeSeconds {
                            Label("Saved from a \(ageText(Int(min(age, 86_400)))) old fix",
                                  systemImage: "exclamationmark.triangle.fill")
                                .font(Nomad.labelSM)
                                .tracking(Nomad.labelSMTracking)
                                .foregroundStyle(Nomad.onAlert)
                        }
                    }
                    Spacer()
                    Button {
                        waypoints.removeAll { $0.id == point.id }
                        Waypoint.save(waypoints)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(Nomad.faint)
                    }
                    .buttonStyle(.borderless)
                }
                .padding(.vertical, 6)
                // The whole row renames, so a place can stop being "Place 2"
                // without hunting for an edit button.
                .contentShape(Rectangle())
                .onTapGesture {
                    renamingID = point.id
                    pendingSuggestion = point.name
                    pendingName = ""
                    namingPlace = true
                }
                if point.id != waypoints.last?.id { NomadDivider() }
            }
            if waypoints.isEmpty {
                Text("Save where you parked, where camp is, or where you found water.")
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.slate)
            }
            Button {
                guard location.coordinate != nil else { return }
                // A position you walked away from is worse than none, because
                // it looks exactly as authoritative. Ask first.
                if fixAge > 30 {
                    confirmStaleSave = true
                } else {
                    beginSaving()
                }
            } label: {
                // 52pt and full width, as the design's primary action is —
                // this is the one thing on the screen you press with gloves on.
                Label("Save Where I Am", systemImage: "mappin.and.ellipse")
                    .font(Nomad.headlineSM)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .background(Nomad.ember, in: Capsule())
            .foregroundStyle(.white)
            .disabled(location.coordinate == nil)
            .opacity(location.coordinate == nil ? 0.5 : 1)
            .padding(.top, 4)
        }
        .padding(16)
        .nomadCard()
        .confirmationDialog("Save an old position?",
                            isPresented: $confirmStaleSave, titleVisibility: .visible) {
            Button("Save it anyway") { beginSaving() }
            Button("Cancel", role: .cancel) {}
        } message: {
            // Clamped: `fixAge` is `.greatestFiniteMagnitude` when there has
            // never been a fix, and `Int(_:)` TRAPS on that. SwiftUI builds a
            // dialog's message eagerly, so the unclamped version crashed the
            // tab on launch — before any fix had arrived — rather than only
            // when the dialog was shown.
            Text("The last fix is \(ageText(Int(min(fixAge, 86_400)))) old, so this may not be where you are now. Step outside with a clear view of the sky for a fresh one.")
        }
        // Our own sheet, not `.alert`: an alert's text field takes iOS's own
        // styling, so its placeholder came out near-black inside a grey well
        // and read as typed text rather than a prompt.
        .sheet(isPresented: $namingPlace) {
            NamePlaceSheet(title: renamingID == nil ? "Name this place" : "Rename place",
                           hint: renamingID == nil
                                 ? "Something you will recognise later, ie. \"Car\", \"Water\", \"Trailhead\"."
                                 : "",
                           suggestion: pendingSuggestion,
                           name: $pendingName,
                           onSave: commitName,
                           onCancel: clearPending)
                .presentationDetents([.height(280)])
                .presentationDragIndicator(.hidden)
        }
    }

    /// How old the current fix is, in seconds.
    private var fixAge: Double {
        guard let last = location.lastFixAt else { return .greatestFiniteMagnitude }
        return Date().timeIntervalSince(last)
    }

    /// Holds the position NOW, then asks what to call it — so the name you
    /// type doesn't change which spot gets saved.
    private func beginSaving() {
        guard let here = location.coordinate else { return }
        pendingCoordinate = here
        pendingFixAge = fixAge
        renamingID = nil
        pendingSuggestion = nextPlaceName()
        pendingName = ""
        namingPlace = true
    }

    private func commitName() {
        let typed = pendingName.trimmingCharacters(in: .whitespacesAndNewlines)
        // Nothing typed means "keep what the placeholder offered" — the
        // suggested name for a new place, the existing one for a rename.
        let name = typed.isEmpty ? pendingSuggestion : typed
        if let id = renamingID {
            if let index = waypoints.firstIndex(where: { $0.id == id }) {
                waypoints[index].name = name
            }
        } else if let here = pendingCoordinate {
            waypoints.append(Waypoint(name: name,
                                      coordinate: here,
                                      fixAgeSeconds: pendingFixAge))
        }
        Waypoint.save(waypoints)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        clearPending()
    }

    private func clearPending() {
        renamingID = nil
        pendingCoordinate = nil
        pendingFixAge = nil
        pendingName = ""
    }

    /// The offered name: "Camp".
    ///
    /// It has to stay unique, since the placeholder doubles as the default —
    /// press Save twice without typing and you would otherwise end up with two
    /// places both called Camp. Numbered from the highest in use rather than
    /// from the count, so deleting Camp 2 of 3 and saving again doesn't make a
    /// second Camp 3.
    private func nextPlaceName() -> String {
        let base = "Camp"
        guard waypoints.contains(where: { $0.name == base }) else { return base }
        let used = waypoints.compactMap { point -> Int? in
            guard point.name.hasPrefix(base + " ") else { return nil }
            return Int(point.name.dropFirst(base.count + 1))
        }
        return "\(base) \(max(used.max() ?? 1, 1) + 1)"
    }

    /// What the phone is doing, in plain words, as the search goes on.
    private func searchHeadline(_ elapsed: Int) -> String {
        if elapsed < 10 { return "Finding your position…" }
        if elapsed < 120 { return "Locking on to GPS satellites…" }
        return "Still locking on to satellites…"
    }

    /// Why it's slow, escalating to what the user should actually do about it.
    private func searchDetail(_ elapsed: Int) -> String {
        if elapsed < 10 {
            return "Reading the phone's GPS. No connection needed."
        }
        if elapsed < 120 {
            return "With no connection your phone reads orbital data straight from the satellites, which is slow. The first fix usually takes 2–5 minutes. Keep this screen open with a clear view of the sky."
        }
        return "Still nothing. GPS can't see satellites indoors, in a vehicle, or under heavy cover — step outside with an open view of the sky and leave this screen open. Once it locks on, later fixes take seconds."
    }

    /// "12s", "4 mins", "2 hrs" — short enough to sit inline, pluralised so a
    /// single minute doesn't read as "1 mins".
    private func ageText(_ seconds: Int) -> String {
        if seconds < 60 { return "\(seconds)s" }
        if seconds < 3600 {
            let mins = seconds / 60
            return "\(mins) \(mins == 1 ? "min" : "mins")"
        }
        let hrs = seconds / 3600
        return "\(hrs) \(hrs == 1 ? "hr" : "hrs")"
    }

    private func formatted(_ metres: CLLocationDistance) -> String {
        metres >= 1000 ? String(format: "%.2f km", metres / 1000) : String(format: "%.0f m", metres)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Nomad.labelMD)
            .tracking(Nomad.labelMDTracking)
            .foregroundStyle(Nomad.slate)
    }
}

/// Half a compass needle: a long narrow spike from the pivot to the rim, with
/// a notch at the base so the two halves meet as a point rather than a bar.
///
/// Two of these make the needle — an ember one pointing at the heading and a
/// pale, shorter-waisted one behind it. A single arrow glyph can't do this:
/// the counterweight is what makes it read as an instrument.
struct CompassNeedle: Shape {
    /// Which side of the pivot this half occupies.
    let pointingUp: Bool
    /// Width at the pivot, where the spike is widest.
    let halfWidth: CGFloat
    /// Distance from the pivot to the tip.
    let reach: CGFloat
    /// How far the inner notch sits from the pivot.
    let notch: CGFloat

    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let direction: CGFloat = pointingUp ? -1 : 1
        var path = Path()
        path.move(to: CGPoint(x: centre.x, y: centre.y + direction * reach))
        path.addLine(to: CGPoint(x: centre.x + halfWidth, y: centre.y))
        path.addLine(to: CGPoint(x: centre.x, y: centre.y + direction * notch))
        path.addLine(to: CGPoint(x: centre.x - halfWidth, y: centre.y))
        path.closeSubpath()
        return path
    }
}

/// Naming a place, or renaming one.
///
/// Built rather than borrowed from `.alert` so the field matches the rest of
/// the app: a `Nomad.tile` well, and the placeholder drawn as our own overlay
/// in `Nomad.faint` — SwiftUI gives no way to colour a placeholder, which is
/// why the same trick is used on the Guides search box.
struct NamePlaceSheet: View {
    let title: String
    let hint: String
    /// Shown in the field until something is typed, and used as-is on Save.
    let suggestion: String
    @Binding var name: String
    let onSave: () -> Void
    let onCancel: () -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(Nomad.headlineSM)
                .foregroundStyle(Nomad.ink)

            if !hint.isEmpty {
                Text(hint)
                    .font(Nomad.bodySM)
                    .foregroundStyle(Nomad.slate)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TextField("", text: $name)
                .font(Nomad.bodyMD)
                .foregroundStyle(Nomad.ink)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { save() }
                .overlay(alignment: .leading) {
                    if name.isEmpty {
                        Text(suggestion)
                            .font(Nomad.bodyMD)
                            .foregroundStyle(Nomad.faint)
                            .allowsHitTesting(false)
                    }
                }
                .padding(12)
                .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
                .overlay(RoundedRectangle(cornerRadius: Nomad.chipRadius)
                    .strokeBorder(Nomad.keyline, lineWidth: 1))

            HStack(spacing: 10) {
                Button {
                    onCancel()
                    dismiss()
                } label: {
                    Text("Cancel")
                        .font(Nomad.body(15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .background(Nomad.tile, in: Capsule())
                .overlay(Capsule().strokeBorder(Nomad.keyline, lineWidth: 1))
                .foregroundStyle(Nomad.ink)

                Button { save() } label: {
                    Text("Save")
                        .font(Nomad.body(15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .background(Nomad.ember, in: Capsule())
                .foregroundStyle(.white)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Nomad.canvas)
        .onAppear { focused = true }
    }

    private func save() {
        onSave()
        dismiss()
    }
}

/// A saved place, kept on the phone.
/// The drawn map, isolated from anything it doesn't actually draw with.
///
/// `Canvas` can't tell SwiftUI that its contents are unchanged, so it redraws
/// whenever its enclosing view is re-evaluated — and `TrailGrid` takes
/// `heading`, which changes every 2 degrees as you turn. The whole basemap,
/// relief and street network was being re-rendered several times a second for
/// a value the drawing code never reads, which is what made the compass dial
/// stutter: the two were competing for the same frames.
///
/// Declaring the inputs the drawing DOES depend on, and comparing them, lets
/// SwiftUI skip the redraw. The trail is compared by count and last point
/// rather than element by element — it only ever grows or is cleared.
///
/// ⚠️ If the drawing starts using a new piece of state, add it here, or the map
/// will quietly stop refreshing when that state changes.
private struct MapCanvas: View, Equatable {
    let trailCount: Int
    /// Waypoints are drawn inside the canvas, so a change to them has to show
    /// up here — `Canvas` cannot tell SwiftUI its contents moved, and without
    /// this a place saved while the map was on screen simply never appeared.
    let waypointSignature: Int
    let lastPoint: TrailPoint?
    let centreLat: Double?
    let centreLon: Double?
    let spanKm: Double
    let dark: Bool
    let draw: (inout GraphicsContext, CGSize) -> Void

    static func == (a: MapCanvas, b: MapCanvas) -> Bool {
        a.trailCount == b.trailCount
            && a.waypointSignature == b.waypointSignature
            && a.lastPoint == b.lastPoint
            && a.centreLat == b.centreLat
            && a.centreLon == b.centreLon
            && a.spanKm == b.spanKm
            && a.dark == b.dark
    }

    var body: some View {
        Canvas { context, size in draw(&context, size) }
    }
}

struct Waypoint: Identifiable, Codable {
    var id = UUID()
    var name: String
    var latitude: Double
    var longitude: Double
    /// When it was saved, and how old the GPS fix already was at that moment.
    ///
    /// Both optional so places saved before these existed still decode —
    /// Swift's synthesised decoder throws on a missing key for a non-optional,
    /// which would lose every waypoint someone had already saved.
    var savedAt: Date?
    var fixAgeSeconds: Double?

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// True when the fix behind this place was already going cold. The map and
    /// the list both say so, because a position you walked away from ten
    /// minutes before saving it is not where you think it is.
    var fromStaleFix: Bool { (fixAgeSeconds ?? 0) > 30 }

    init(name: String, coordinate: CLLocationCoordinate2D, fixAgeSeconds: Double? = nil) {
        self.name = name
        self.latitude = coordinate.latitude
        self.longitude = coordinate.longitude
        self.savedAt = Date()
        self.fixAgeSeconds = fixAgeSeconds
    }

    private static let key = "waypoints"

    static func load() -> [Waypoint] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([Waypoint].self, from: data) else { return [] }
        return list
    }

    static func save(_ list: [Waypoint]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// The map: bundled world geography underneath, your walked path and position
/// on top. Everything is drawn from data inside the app, so it works with no
/// connection and nothing to download.
struct TrailGrid: View {
    let trail: [TrailPoint]
    let heading: CLLocationDirection
    /// Saved places, drawn as pins. The whole point of saving one is to walk
    /// back to it, which needs it ON the map and not only in a list.
    var waypoints: [Waypoint] = []
    var centre: CLLocationCoordinate2D?
    /// How far across the view is, in kilometres. Pinch to change.
    @Binding var spanKm: Double

    /// Zoom limits. 8000 km used to be the ceiling, which showed most of a
    /// hemisphere — nothing you can navigate by, and easy to fly out into by
    /// accident. 600 km still covers a long drive; 0.4 km is tight enough to
    /// place yourself against a nearby feature.
    static let maxSpanKm: Double = 600
    static let minSpanKm: Double = 0.4

    /// Where downloaded OpenStreetMap streets stop being drawn.
    ///
    /// This was 40 km, which was wrong twice over. A 0.1-degree tile over a city
    /// holds thousands of ways and ALL of them are rebuilt into paths on every
    /// frame, so a 40 km view meant roughly a hundred thousand ways per redraw —
    /// that is the pinch-zoom stutter. It also wasn't showing anything: at 40 km
    /// one point is about 100 metres, so a city block is a single point and the
    /// whole street grid collapses into a grey smear.
    ///
    /// At 8 km a block is a handful of points, still readable, and the view spans
    /// one or two tiles. Wider than this the Natural Earth road layer takes over,
    /// which is what it is for.
    static let streetSpanKm: Double = 8
    /// Above this, only the roads worth navigating by. Residential streets and
    /// service roads are the bulk of the way count in any city and the first
    /// thing to stop being legible, so they go first.
    static let streetDetailSpanKm: Double = 3
    /// A pause longer than this means the trail stopped being recorded, not
    /// that you stood still — so the line breaks rather than spanning it.
    /// Five minutes is well past the gap between fixes in any normal walk.
    static let trailGapSeconds: TimeInterval = 300

    @GestureState private var pinch: CGFloat = 1
    @Environment(\.colorScheme) private var scheme

    private let map = Basemap.shared

    /// Water feature names. Darker and more saturated than the dots, because
    /// the names have to survive being drawn over pale hillshade.
    private var waterLabel: Color {
        scheme == .dark
            ? Color(red: 0.102, green: 0.455, blue: 0.675)
            : Color(red: 0.047, green: 0.302, blue: 0.482)
    }

    /// A real sea colour, not a tint. A low-opacity blue composited over the
    /// near-black Blackout canvas just comes out grey, which is how this
    /// started: ocean and land looked identical.
    private var seaColor: Color {
        scheme == .dark
            ? Color(red: 0.047, green: 0.149, blue: 0.247)
            : Color(red: 0.792, green: 0.886, blue: 0.953)
    }

    /// Light mode is 0.15, not 0.9.
    ///
    /// The relief tiles DARKEN ONLY — flat ground sits at mid-grey (128) and
    /// every slope goes below it, measured mean 84 across all 439 bundled
    /// tiles. In `.overlay` blend that means the hillshade can only ever take
    /// light away from the ground, never add it. At 0.9 it removed so much that
    /// the land read as mid-grey whatever colour was underneath — which is why
    /// setting the land fill to #F5F4F4 appeared to do nothing at all.
    ///
    /// Dark mode keeps 0.85 because there the tiles are inverted, so the same
    /// shading adds light to a dark ground instead.
    private var reliefOpacity: Double { scheme == .dark ? 0.85 : 0.15 }
    /// Dark theme needs the shading to lighten rather than darken.
    private var reliefInverted: Bool { scheme == .dark }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // The map's base IS the sea. Land is filled over it, so the
                // two read as different things instead of one grey field.
                seaColor
                // The map is always drawn north-up, like Apple Maps and
                // Google Maps when you are not actively navigating. A
                // heading-up mode existed and was removed: a rectangle turned
                // inside its own frame sweeps its corners out of view, so the
                // drawing read as a tilted square floating in the card, and
                // covering that needs a canvas about twice the area to draw.
                MapCanvas(trailCount: trail.count,
                          waypointSignature: waypointSignature,
                          lastPoint: trail.last,
                          centreLat: centre?.latitude,
                          centreLon: centre?.longitude,
                          spanKm: liveSpanKm,
                          dark: scheme == .dark,
                          draw: { context, size in draw(in: &context, size: size) })
                    .equatable()

                // You are here, pointing where you're facing.
                Image(systemName: "location.north.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Nomad.ember)
                    .shadow(color: .black.opacity(0.35), radius: 2)
                    .rotationEffect(.degrees(heading))
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)

                scaleBar(width: geo.size.width)
            }
            .contentShape(Rectangle())
            .gesture(
                MagnificationGesture()
                    .updating($pinch) { value, state, _ in state = value }
                    .onEnded { value in
                        spanKm = min(Self.maxSpanKm, max(Self.minSpanKm, spanKm / Double(value)))
                    }
            )
        }
    }

    /// Changes whenever a place is added, removed or renamed.
    private var waypointSignature: Int {
        var hasher = Hasher()
        for point in waypoints {
            hasher.combine(point.id)
            hasher.combine(point.name)
        }
        return hasher.finalize()
    }

    /// Visible span, including the live pinch so zooming feels immediate.
    private var liveSpanKm: Double {
        min(Self.maxSpanKm, max(Self.minSpanKm, spanKm / Double(pinch)))
    }

    /// A map label. No halo behind it — it was tried and looked like a smudge.
    /// Colour alone carries the contrast: towns in ember, water in glacial.
    private func label(_ text: String, at point: CGPoint, size: CGFloat,
                       color: Color, in context: inout GraphicsContext) {
        context.draw(Text(text)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(color), at: point)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        guard let here = centre ?? trail.last?.coordinate else { return }

        let kmPerDegLat = 111.32
        let kmPerDegLon = 111.32 * cos(here.latitude * .pi / 180)
        let halfLat = (liveSpanKm / 2) / kmPerDegLat
        let halfLon = (liveSpanKm / 2) / max(0.0001, kmPerDegLon)
        let pointsPerDegLon = size.width / (halfLon * 2)
        let pointsPerDegLat = size.height / (halfLat * 2)
        let centrePoint = CGPoint(x: size.width / 2, y: size.height / 2)

        func project(lon: Double, lat: Double) -> CGPoint {
            CGPoint(x: centrePoint.x + (lon - here.longitude) * pointsPerDegLon,
                    y: centrePoint.y - (lat - here.latitude) * pointsPerDegLat)
        }

        let lonRange = Float(here.longitude - halfLon)...Float(here.longitude + halfLon)
        let latRange = Float(here.latitude - halfLat)...Float(here.latitude + halfLat)

        // Coarse geography first, detail over it.
        func stroke(_ layer: Basemap.Layer, color: Color, width: CGFloat) {
            var path = Path()
            for shape in map.shapes(layer, inLon: lonRange, lat: latRange) {
                guard let first = shape.points.first else { continue }
                path.move(to: project(lon: Double(first.x), lat: Double(first.y)))
                for p in shape.points.dropFirst() {
                    path.addLine(to: project(lon: Double(p.x), lat: Double(p.y)))
                }
            }
            context.stroke(path, with: .color(color), lineWidth: width)
        }

        // Shaded relief underneath everything, so the map reads as terrain
        // rather than as lines on a blank field. Kept subtle on purpose: it is
        // context, and the vector work above it has to stay legible.
        func drawRelief(_ cg: CGImage, west: Double, north: Double, span: Double,
                        into target: inout GraphicsContext) {
            let topLeft = project(lon: west, lat: north)
            let bottomRight = project(lon: west + span, lat: north - span)
            let rect = CGRect(x: topLeft.x, y: topLeft.y,
                              width: bottomRight.x - topLeft.x,
                              height: bottomRight.y - topLeft.y)
            guard rect.width > 0, rect.height > 0 else { return }
            target.drawLayer { layer in
                // Overlay: mid-grey leaves the map untouched, shading modulates
                // it. Works on both themes, where a plain draw just washed the
                // whole map out with a near-white image.
                layer.blendMode = .overlay
                layer.opacity = reliefOpacity
                layer.draw(Image(decorative: cg, scale: 1), in: rect)
            }
        }

        func pathFor(_ layer: Basemap.Layer) -> Path {
            var path = Path()
            for shape in map.shapes(layer, inLon: lonRange, lat: latRange) {
                guard let first = shape.points.first else { continue }
                path.move(to: project(lon: Double(first.x), lat: Double(first.y)))
                for p in shape.points.dropFirst() {
                    path.addLine(to: project(lon: Double(p.x), lat: Double(p.y)))
                }
                path.closeSubpath()
            }
            return path
        }
        func fill(_ layer: Basemap.Layer, color: Color) {
            context.fill(pathFor(layer), with: .color(color))
        }

        // ORDER MATTERS, and getting it wrong is what made the sea grey and the
        // land flat: land is an OPAQUE fill, so relief drawn before it was
        // hidden under the land and left visible only over the ocean, washing
        // the sea out. Land goes down first, then relief CLIPPED TO THE LAND —
        // terrain shades the ground, and the sea stays sea.
        let landPath = pathFor(.land)
        context.fill(landPath, with: .color(Nomad.land))

        context.drawLayer { shaded in
            shaded.clip(to: landPath)

            // Coarse world relief first, then any downloaded high-resolution
            // pack painted over the top: a pack covering part of the view
            // simply replaces the blurry version there — no seam logic, and a
            // partial download degrades cleanly at its edge.
            let step = Double(ReliefTiles.step)
            for idx in ReliefTiles.indices(lonRange: (here.longitude - halfLon)...(here.longitude + halfLon),
                                           latRange: (here.latitude - halfLat)...(here.latitude + halfLat)) {
                guard let cg = ReliefTiles.shared.tile(x: idx.x, y: idx.y, inverted: reliefInverted) else { continue }
                let o = ReliefTiles.origin(x: idx.x, y: idx.y)
                drawRelief(cg, west: o.lon, north: o.lat, span: step, into: &shaded)
            }

            // Only worth reading for when zoomed in far enough to see it, and
            // this also bounds how many 1-degree tiles we touch per frame.
            if liveSpanKm < 600 {
                for lon in Int(floor(here.longitude - halfLon))...Int(floor(here.longitude + halfLon)) {
                    for lat in Int(floor(here.latitude - halfLat))...Int(floor(here.latitude + halfLat)) {
                        guard let cg = ReliefTiles.shared.detailTile(lon: lon, lat: lat, inverted: reliefInverted) else { continue }
                        drawRelief(cg, west: Double(lon), north: Double(lat + 1), span: 1, into: &shaded)
                    }
                }
            }
        }

        fill(.glacier, color: Nomad.glacial.opacity(0.14))
        fill(.parks, color: Nomad.meadow.opacity(0.16))
        fill(.urban, color: Nomad.faint.opacity(0.18))
        // Protected land gets a drawn boundary, not just a wash — the edge is
        // the information. Where the national forest starts is what you want
        // to know, not roughly where its middle is.
        stroke(.parks, color: Nomad.meadow.opacity(0.75), width: 1.2)

        // The coastline used to be stroked in slate at 85%, which drew a nearly
        // black outline around every landmass. It was there to separate land
        // from sea back when both were much closer in tone; now that land is a
        // warm near-white against glacial water, the fills do that job and the
        // line only made the map look like a printed atlas. Kept faint on the
        // dark theme, where the two fills are close enough to need an edge.
        if scheme == .dark {
            stroke(.coastline, color: Nomad.slate.opacity(0.5), width: 1.2)
        }
        // Country borders read heavier than internal state lines.
        stroke(.countries, color: Nomad.slate.opacity(0.7), width: 1.4)
        stroke(.borders, color: Nomad.faint.opacity(0.55), width: 1)
        stroke(.lakes, color: Nomad.glacial.opacity(0.75), width: 1.2)
        stroke(.lakesNA, color: Nomad.glacial.opacity(0.7), width: 1)
        stroke(.rivers, color: Nomad.glacial.opacity(0.65), width: 1)
        stroke(.riversNA, color: Nomad.glacial.opacity(0.55), width: 0.9)
        // Railways: faint, and a line you can actually follow on foot.
        stroke(.rail, color: Nomad.faint.opacity(0.65), width: 0.9)
        // Roads last of the line work, in ember, because "which way is the
        // highway" is the question this map most often has to answer.
        stroke(.roads, color: Nomad.ember.opacity(0.5), width: 1.2)

        // Downloaded OpenStreetMap streets and trails, drawn over the coarse
        // Natural Earth roads. Close zoom only — see streetSpanKm for why the
        // cut-off is where it is.
        if liveSpanKm < Self.streetSpanKm {
            let osm = StreetTiles.shared.ways(
                inLon: (here.longitude - halfLon)...(here.longitude + halfLon),
                lat: (here.latitude - halfLat)...(here.latitude + halfLat))
            if !osm.isEmpty {
                let trunkOnly = liveSpanKm > Self.streetDetailSpanKm
                var byKind: [StreetTiles.Kind: Path] = [:]
                for way in osm {
                    if trunkOnly, way.kind == .minor || way.kind == .other { continue }
                    // Anything that projects to less than two points is a
                    // driveway or a kerb radius: invisible, but not free — it
                    // still costs a path append and a stroke.
                    let wide = Double(way.maxLon - way.minLon) * pointsPerDegLon
                    let tall = Double(way.maxLat - way.minLat) * pointsPerDegLat
                    if max(wide, tall) < 2 { continue }
                    guard let first = way.points.first else { continue }
                    var path = byKind[way.kind] ?? Path()
                    path.move(to: project(lon: Double(first.x), lat: Double(first.y)))
                    for pt in way.points.dropFirst() {
                        path.addLine(to: project(lon: Double(pt.x), lat: Double(pt.y)))
                    }
                    byKind[way.kind] = path
                }
                // Quietest first so the roads you'd actually walk out on sit on top.
                for kind in [StreetTiles.Kind.other, .minor, .path, .major, .motorway] {
                    guard let path = byKind[kind] else { continue }
                    let colour: Color
                    switch kind {
                    case .motorway, .major: colour = Nomad.ember.opacity(0.85)
                    case .minor, .other:    colour = Nomad.slate.opacity(0.55)
                    case .path:             colour = Nomad.meadow.opacity(0.9)
                    }
                    if kind == .path {
                        // Dashed, because a trail is not a road and shouldn't
                        // be mistaken for one when you're deciding a route.
                        context.stroke(path, with: .color(colour),
                                       style: StrokeStyle(lineWidth: kind.width,
                                                          lineCap: .round, dash: [3, 2.5]))
                    } else {
                        context.stroke(path, with: .color(colour), lineWidth: kind.width)
                    }
                }
            }
        }

        // Natural features, only once you're zoomed in enough for them to mean
        // something. Water is drawn in glacial blue and everything else in
        // slate, so a spring is never mistaken for a summit.
        if liveSpanKm < 80 {
            for f in map.features(inLon: lonRange, lat: latRange) {
                let p = project(lon: Double(f.lon), lat: Double(f.lat))
                let tint = f.kind.isWater ? Nomad.glacial : Nomad.slate
                var mark = Path()
                switch f.kind {
                case .peak, .range:
                    // Triangle, like a summit on a paper map.
                    mark.move(to: CGPoint(x: p.x, y: p.y - 4))
                    mark.addLine(to: CGPoint(x: p.x + 4, y: p.y + 3))
                    mark.addLine(to: CGPoint(x: p.x - 4, y: p.y + 3))
                    mark.closeSubpath()
                case .pass:
                    // Two slopes meeting — the gap between them is the pass.
                    mark.move(to: CGPoint(x: p.x - 5, y: p.y + 3))
                    mark.addLine(to: CGPoint(x: p.x - 1, y: p.y - 2))
                    mark.move(to: CGPoint(x: p.x + 5, y: p.y + 3))
                    mark.addLine(to: CGPoint(x: p.x + 1, y: p.y - 2))
                default:
                    mark = Path(ellipseIn: CGRect(x: p.x - 3, y: p.y - 3, width: 6, height: 6))
                }
                if f.kind == .pass {
                    context.stroke(mark, with: .color(tint), lineWidth: 1.5)
                } else {
                    context.fill(mark, with: .color(tint.opacity(0.9)))
                }
                if liveSpanKm < 25 {
                    // Water keeps its blue, which reads on either theme. Land
                    // features take the adaptive ink colour — slate was too
                    // close to the Blackout background to read.
                    // Deeper than the marker dots. Labels sit over the light
                    // grey of the relief shading, where bright cyan washes out;
                    // a saturated deep blue reads against both that and the
                    // dark land fill.
                    label(f.name, at: CGPoint(x: p.x, y: p.y + 11), size: 9,
                          color: f.kind.isWater ? waterLabel : Nomad.ink.opacity(0.85),
                          in: &context)
                }
            }
        }

        // Towns, with names once we're zoomed in enough to read them.
        for place in map.places(inLon: lonRange, lat: latRange) {
            let p = project(lon: Double(place.lon), lat: Double(place.lat))
            let dot = Path(ellipseIn: CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5))
            context.fill(dot, with: .color(Nomad.ink.opacity(0.7)))
            if liveSpanKm < 1500 {
                // Ember: towns are what you navigate towards, so they should be
                // the first thing the eye finds on the map.
                label(place.name, at: CGPoint(x: p.x, y: p.y - 9), size: 10,
                      color: Nomad.ember, in: &context)
            }
        }

        // Where you've walked. The line BREAKS wherever recording stopped for a
        // while — app killed, location refused, phone off. Joining across a gap
        // draws a confident straight line over ground you never covered, which
        // on a navigation screen is worse than drawing nothing.
        if trail.count > 1 {
            var path = Path()
            var pen = false
            for (index, point) in trail.enumerated() {
                let gap = index > 0 ? point.at.timeIntervalSince(trail[index - 1].at) : 0
                let here = project(lon: point.longitude, lat: point.latitude)
                if !pen || gap > Self.trailGapSeconds {
                    path.move(to: here)
                    pen = true
                } else {
                    path.addLine(to: here)
                }
            }
            context.stroke(path, with: .color(Nomad.ember),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }

        // Saved places last, so a pin is never buried under the trail it sits
        // on. White ring first: an ember dot alone disappears against the
        // ember trail and against the orange roads.
        for place in waypoints {
            let at = project(lon: place.longitude, lat: place.latitude)
            guard at.x > -30, at.x < size.width + 30,
                  at.y > -30, at.y < size.height + 30 else { continue }
            let radius: CGFloat = 6
            context.fill(Path(ellipseIn: CGRect(x: at.x - radius, y: at.y - radius,
                                                width: radius * 2, height: radius * 2)),
                         with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(x: at.x - radius + 2, y: at.y - radius + 2,
                                                width: (radius - 2) * 2, height: (radius - 2) * 2)),
                         with: .color(place.fromStaleFix ? Nomad.faint : Nomad.ember))
            label(place.name, at: CGPoint(x: at.x, y: at.y - 15), size: 11,
                  color: Nomad.ink, in: &context)
        }
    }

    private func scaleBar(width: CGFloat) -> some View {
        let km = liveSpanKm / 4
        let label = km >= 1 ? String(format: "%.0f km", km) : String(format: "%.0f m", km * 1000)
        return VStack {
            Spacer()
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Rectangle()
                        .fill(Nomad.ink.opacity(0.75))
                        .frame(width: width / 4, height: 2)
                    Text(label)
                        .font(Nomad.label(10))
                        .foregroundStyle(Nomad.ink.opacity(0.75))
                }
                // Carried on its own plate rather than drawn straight onto the
                // map. A scale bar has to be readable wherever it happens to
                // land, and it has no say in what is underneath it — in dark
                // mode it sat light-on-light over the ground and vanished. One
                // colour can't win against both land and sea; a backing means
                // it doesn't have to.
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Nomad.canvas.opacity(0.72),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Spacer()
            }
            .padding(10)
        }
    }
}
