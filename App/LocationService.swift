import Foundation
import CoreLocation
import Combine
import UIKit

/// One point on the walked path, with the time it was measured.
///
/// The time is not decoration. The path is drawn as a single line, so any gap
/// in recording — the app killed under memory pressure, location refused — gets
/// drawn as a straight line across ground you never walked. Knowing when each
/// point was taken lets the drawing break the line instead of inventing a route.
struct TrailPoint: Codable, Equatable {
    let latitude: Double
    let longitude: Double
    let at: Date

    init(_ coordinate: CLLocationCoordinate2D, at: Date) {
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        self.at = at
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// Position and heading from the phone's own sensors. None of this needs a
/// connection: GPS is satellites and the compass is a magnetometer, so the
/// navigation screen keeps working with no signal at all.
@MainActor
final class LocationService: NSObject, ObservableObject {
    static let shared = LocationService()

    @Published private(set) var coordinate: CLLocationCoordinate2D?
    @Published private(set) var altitude: CLLocationDistance?
    @Published private(set) var horizontalAccuracy: CLLocationAccuracy?
    /// Degrees from true north, falling back to magnetic when true is unavailable.
    @Published private(set) var heading: CLLocationDirection?
    /// The same heading, unwrapped so it never jumps 359° → 1°. Use this to
    /// rotate anything; use `heading` to display a number.
    @Published private(set) var headingTurned: CLLocationDirection = 0
    @Published private(set) var headingIsTrue = false
    /// How far true north is from magnetic north here, east-positive — 13° in
    /// San Francisco, 0 until there is a fix (true north needs a position).
    /// Lets a magnetic reading be derived from the true one without asking the
    /// hardware twice, and it is what makes our numbers reconcilable with a
    /// baseplate compass or with the iOS Compass app's magnetic default.
    @Published private(set) var magneticDeclination: CLLocationDirection = 0
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined
    /// Where we've been, for the breadcrumb trail. Restored from disk on
    /// launch: this used to live only in memory, so a walk was lost the moment
    /// iOS reclaimed the app — which with a 5 GB model loaded is not rare.
    @Published private(set) var trail: [TrailPoint] = LocationService.loadTrail()
    /// When the last real fix arrived. A position with no age next to it is a
    /// lie waiting to happen: indoors or under cover the number on screen can
    /// be an hour old, and you'd never know.
    @Published private(set) var lastFixAt: Date?
    /// How many fixes we've received this session.
    @Published private(set) var fixCount = 0
    /// When we started looking, so the screen can show elapsed time and explain
    /// that a first fix with no network legitimately takes minutes.
    @Published private(set) var searchStartedAt: Date?

    /// Whether to keep recording the path once the phone is pocketed.
    ///
    /// OFF by default, and that default is the point. Background location is
    /// the difference between a path that follows the trail you walked and one
    /// that cuts a straight line from where you put the phone away to where you
    /// took it out — but it also means the GPS runs continuously and the blue
    /// indicator sits in the status bar while you use other apps.
    ///
    /// Opening the Navigate tab is not consent to that. Automatic alternatives
    /// were considered — start when you seem to be moving, stop when you don't
    /// — but they guess at intent, and guessing wrong either loses the walk you
    /// wanted or spends battery you never agreed to. A switch you flip before
    /// leaving the car is predictable, and the indicator then means something
    /// true: the app really is recording.
    @Published var recordingTrail: Bool = UserDefaults.standard.bool(forKey: LocationService.recordKey) {
        didSet {
            UserDefaults.standard.set(recordingTrail, forKey: Self.recordKey)
            applyRecordingMode()
        }
    }

    private let manager = CLLocationManager()
    private var running = false
    /// Appends since the trail was last written, so a point every 5 metres
    /// doesn't mean a file write every 5 metres.
    private var unsavedPoints = 0
    private var inBackground = false
    /// True once tracking has wound down to its low-power idle state.
    private var idling = false
    private var lastMovementAt = Date()
    private var idleTimer: Timer?
    /// Whether the Navigate screen is on show and wants a compass.
    private var headingWanted = false
    private static let recordKey = "recordTrail"
    /// How long stationary in the background before winding down.
    private static let idleAfter: TimeInterval = 1800

    override private init() {
        super.init()
        manager.delegate = self
        observeAppState()
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // Deliver every fix (roughly one a second) rather than only after 5
        // metres of travel: the readout should move when you move. The trail is
        // thinned separately, in the delegate, so this doesn't bloat it.
        manager.distanceFilter = kCLDistanceFilterNone
        // iOS defaults this to true and will quietly SUSPEND updates when it
        // decides you've stopped moving — which on a navigation screen reads as
        // a frozen position. We always want the live feed.
        manager.pausesLocationUpdatesAutomatically = false
        // Tells Core Location this is someone on foot, which tunes its filtering.
        manager.activityType = .fitness
        // Every heading the magnetometer produces, not one per 2° turned. At 2°
        // the dial visibly stepped — you could watch it jump. The cost that
        // made a coarse filter look sensible was the map redrawing on every
        // update, and the map no longer does (see MapCanvas).
        manager.headingFilter = kCLHeadingFilterNone
        authorization = manager.authorizationStatus
    }

    func start() {
        guard !running else { return }
        running = true
        if coordinate == nil { searchStartedAt = Date() }
        if authorization == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        allowBackgroundUpdates()
        manager.startUpdatingLocation()
    }

    /// Keeps fixes coming while the phone is in a pocket.
    ///
    /// Without this iOS suspends the app the moment it leaves the screen, and
    /// the walked path jumps from wherever you put the phone away to wherever
    /// you took it out — one straight line across everything in between.
    ///
    /// "When In Use" is enough; "Always" is not needed and would be a bigger
    /// ask for no gain. iOS shows the blue status-bar indicator the whole time,
    /// which is correct — the GPS really is running.
    ///
    /// ⚠️ Setting this without `UIBackgroundModes = location` in the Info.plist
    /// throws. That key is set in the project's INFOPLIST_KEY build settings.
    private func allowBackgroundUpdates() {
        guard authorization == .authorizedWhenInUse || authorization == .authorizedAlways,
              manager.allowsBackgroundLocationUpdates != recordingTrail else { return }
        manager.allowsBackgroundLocationUpdates = recordingTrail
        manager.showsBackgroundLocationIndicator = recordingTrail
    }

    /// Applied the moment the switch is flipped, not at the next app state
    /// change — turning recording off while the phone is in a pocket has to
    /// stop the GPS there and then, or the switch is a lie.
    private func applyRecordingMode() {
        allowBackgroundUpdates()
        if recordingTrail {
            if !running { start() }
        } else if inBackground {
            stop()
        }
    }

    private func observeAppState() {
        let centre = NotificationCenter.default
        centre.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.enterBackgroundMode() }
        }
        centre.addObserver(forName: UIApplication.willEnterForegroundNotification,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.enterForegroundMode() }
        }
        centre.addObserver(forName: UIApplication.willTerminateNotification,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.saveTrail(force: true) }
        }
        centre.addObserver(forName: Notification.Name.NSProcessInfoPowerStateDidChange,
                           object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.powerStateChanged() }
        }
    }

    /// In a pocket, a fix a second at full accuracy is pure battery cost — the
    /// trail is thinned to a point every 5 metres anyway, so nothing drawn is
    /// lost by asking for less. The compass is stopped outright: it can't be
    /// read from inside a coat.
    private func enterBackgroundMode() {
        inBackground = true
        saveTrail(force: true)
        guard running else { return }
        // Not recording: shut the receiver down and let iOS suspend us, which
        // is how this behaved before background updates existed. No indicator
        // in the status bar, no drain while you're in other apps.
        guard recordingTrail else {
            stop()
            return
        }
        applyBackgroundAccuracy()
        manager.stopUpdatingHeading()
        startIdleTimer()
    }

    private func enterForegroundMode() {
        inBackground = false
        idling = false
        stopIdleTimer()
        // Restart what backgrounding shut down, but only if Navigate is the
        // screen being looked at — coming back to Chat needs no GPS.
        if !running && headingWanted { start() }
        guard running else { return }
        applyForegroundAccuracy()
        if headingWanted { startHeading() }
    }

    private func applyForegroundAccuracy() {
        // Left at full accuracy even in Low Power Mode: you're looking at the
        // readout, and the screen is costing more than the receiver anyway.
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
    }

    /// 25 metres, not 10. At walking pace the drawn path is indistinguishable
    /// between the two, and it's a quarter of the wakeups.
    ///
    /// In Low Power Mode it drops further still. Someone who has turned that on
    /// is watching their battery fall, and an app that ignores it is choosing
    /// its own priorities over theirs.
    private func applyBackgroundAccuracy() {
        if ProcessInfo.processInfo.isLowPowerModeEnabled {
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.distanceFilter = 50
        } else {
            manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
            manager.distanceFilter = 25
        }
    }

    private func powerStateChanged() {
        guard running, inBackground, !idling else { return }
        applyBackgroundAccuracy()
    }

    /// Standing still in the background for half an hour is a phone on a table
    /// at camp, not a walk.
    ///
    /// Loosened rather than stopped, deliberately. Stopping would save the most
    /// power and then fail to notice you walking again — and the usual answer
    /// to that, significant-location-change monitoring, runs off cell towers,
    /// so it does nothing in airplane mode. At hundred-metre accuracy with a
    /// 50 m filter the receiver costs a fraction of what it did and still wakes
    /// up when you move, at the price of the first 50 m of a resumed walk.
    private func windDownIfIdle() {
        guard inBackground, !idling, running,
              Date().timeIntervalSince(lastMovementAt) >= Self.idleAfter else { return }
        idling = true
        stopIdleTimer()
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 50
    }

    private func resumeFullTracking() {
        guard idling else { return }
        idling = false
        if inBackground {
            applyBackgroundAccuracy()
            startIdleTimer()
        } else {
            applyForegroundAccuracy()
        }
    }

    /// The idle check used to run only when a fix arrived — but with a distance
    /// filter in place, standing still means NO fixes arrive, so the one
    /// situation it exists for was the one that could never trigger it. A timer
    /// is sound here: an app with active background location updates is not
    /// suspended, so it really does fire.
    private func startIdleTimer() {
        stopIdleTimer()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.windDownIfIdle() }
        }
    }

    private func stopIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = nil
    }

    // MARK: Compass
    //
    // The magnetometer and its sensor fusion run continuously once started, and
    // the heading is only ever READ on the Navigate screen — it isn't used by
    // the map drawing, the trail, or anything in Chat. So it follows that
    // screen rather than the app: started when Navigate appears, stopped when
    // you switch tabs or background the phone.

    func startHeading() {
        headingWanted = true
        guard CLLocationManager.headingAvailable() else { return }
        manager.startUpdatingHeading()
    }

    func stopHeading() {
        headingWanted = false
        manager.stopUpdatingHeading()
    }

    // No manual "re-request location" here, deliberately. Tried it and tested
    // it on device: stop+startUpdatingLocation returns iOS's CACHED fix with
    // its original timestamp, so pressing it where there's no signal changes
    // nothing (user pressed ~14 times, no effect). Once the receiver locks on,
    // fixes stream about once a second by themselves. Don't re-add it.

    func stop() {
        running = false
        stopIdleTimer()
        manager.stopUpdatingLocation()
        manager.stopUpdatingHeading()
    }

    func clearTrail() {
        trail.removeAll()
        unsavedPoints = 0
        try? FileManager.default.removeItem(at: Self.trailURL)
    }

    // MARK: Trail on disk

    private static var trailURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("trail.json")
    }

    private static func loadTrail() -> [TrailPoint] {
        guard let data = try? Data(contentsOf: trailURL),
              let points = try? JSONDecoder().decode([TrailPoint].self, from: data)
        else { return [] }
        return points
    }

    /// Written every 10 points rather than on every one: 2,000 points is about
    /// 150 KB, and rewriting that each time you take five paces is needless
    /// flash wear for a file that only matters if the app dies.
    private func saveTrail(force: Bool = false) {
        guard force || unsavedPoints >= 10 else { return }
        unsavedPoints = 0
        guard !trail.isEmpty else { return }
        if let data = try? JSONEncoder().encode(trail) {
            try? data.write(to: Self.trailURL, options: .atomic)
        }
    }

    /// Position as degrees-minutes-seconds, the form most paper maps and
    /// rescue services expect.
    var coordinateText: String? {
        guard let c = coordinate else { return nil }
        func dms(_ value: Double, positive: String, negative: String) -> String {
            let hemisphere = value >= 0 ? positive : negative
            let abs = Swift.abs(value)
            let degrees = Int(abs)
            let minutesWhole = (abs - Double(degrees)) * 60
            let minutes = Int(minutesWhole)
            let seconds = (minutesWhole - Double(minutes)) * 60
            return String(format: "%d°%02d'%04.1f\"%@", degrees, minutes, seconds, hemisphere)
        }
        return "\(dms(c.latitude, positive: "N", negative: "S"))  \(dms(c.longitude, positive: "E", negative: "W"))"
    }

    /// Plain decimal degrees, for sharing or typing into another device.
    var decimalText: String? {
        guard let c = coordinate else { return nil }
        return String(format: "%.5f, %.5f", c.latitude, c.longitude)
    }

    /// Compass point for the current heading — "NE", "SSW" and so on.
    static func cardinal(for degrees: CLLocationDirection) -> String {
        let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                      "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let index = Int((degrees / 22.5).rounded()) % 16
        return points[(index + 16) % 16]
    }

    /// Distance and bearing from here to a saved point.
    func vector(to target: CLLocationCoordinate2D) -> (distance: CLLocationDistance, bearing: Double)? {
        guard let from = coordinate else { return nil }
        let here = CLLocation(latitude: from.latitude, longitude: from.longitude)
        let there = CLLocation(latitude: target.latitude, longitude: target.longitude)

        let lat1 = from.latitude * .pi / 180
        let lat2 = target.latitude * .pi / 180
        let dLon = (target.longitude - from.longitude) * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let bearing = (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)

        return (here.distance(from: there), bearing)
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        // A negative accuracy means the fix is invalid, not merely imprecise.
        guard last.horizontalAccuracy >= 0 else { return }
        let coord = last.coordinate
        let alt = last.altitude
        let acc = last.horizontalAccuracy
        let measuredAt = last.timestamp
        Task { @MainActor in
            // The readout always takes the newest fix, so it tracks you live.
            self.coordinate = coord
            self.altitude = alt
            self.horizontalAccuracy = acc
            // Core Location's OWN timestamp, not the moment it reached us. The
            // first location after startUpdatingLocation() is usually a CACHED
            // one — it arrives instantly but may have been measured long ago.
            // Using Date() here made a stale cached fix read "Updating live".
            self.lastFixAt = measuredAt
            self.fixCount += 1
            self.searchStartedAt = nil      // locked on; stop showing the search

            print(String(format: "[NAV] fix #%d %.5f,%.5f ±%.0fm measured %.0fs ago",
                         self.fixCount, coord.latitude, coord.longitude, acc,
                         Date().timeIntervalSince(measuredAt)))

            // The trail is thinned here instead: a point every 5 metres keeps
            // the drawn path honest without storing a thousand points of
            // standing still.
            var moved = true
            if let previous = self.trail.last {
                let distance = CLLocation(latitude: previous.latitude, longitude: previous.longitude)
                    .distance(from: CLLocation(latitude: coord.latitude, longitude: coord.longitude))
                moved = distance >= 5
            }
            guard moved else {
                // Standing still is the signal to wind power down, so this has
                // to be reached rather than returned past.
                self.windDownIfIdle()
                return
            }
            // Keep the trail bounded; a long walk shouldn't grow without limit.
            if self.trail.count >= 2000 { self.trail.removeFirst(500) }
            self.trail.append(TrailPoint(coord, at: measuredAt))
            self.unsavedPoints += 1
            self.saveTrail()
            self.lastMovementAt = Date()
            self.resumeFullTracking()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        // True north needs a location fix; magnetic always works.
        let useTrue = newHeading.trueHeading >= 0
        let value = useTrue ? newHeading.trueHeading : newHeading.magneticHeading
        Task { @MainActor in
            // `heading` stays 0–360 for the readout and the cardinal letters.
            // `headingTurned` accumulates the SHORTEST turn each time, so it
            // can run past 360 or below 0 — because rotating a view to 1° from
            // 359° takes the long way round and spins the dial almost a full
            // circle backwards. Crossing north is the one direction a compass
            // has to handle well.
            if let previous = self.heading {
                let delta = ((value - previous + 540)
                    .truncatingRemainder(dividingBy: 360)) - 180
                self.headingTurned += delta
            } else {
                self.headingTurned = value
            }
            self.heading = value
            self.headingIsTrue = useTrue
            if useTrue {
                // Signed, shortest way round, so a declination either side of
                // north doesn't come out as ~359°.
                self.magneticDeclination = ((newHeading.trueHeading - newHeading.magneticHeading + 540)
                    .truncatingRemainder(dividingBy: 360)) - 180
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorization = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.allowBackgroundUpdates()
                manager.startUpdatingLocation()
                // Only if Navigate is the screen being looked at.
                if self.headingWanted { self.startHeading() }
            }
        }
    }
}
