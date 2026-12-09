import Foundation
import CoreLocation

/// Sun and moon times, computed from your position and the date.
///
/// Nothing is downloaded and nothing is looked up — this is arithmetic, so it
/// works in a cave with the radios off, for any date, anywhere on earth. For an
/// app about being off-grid, "how long until dark" is among the most useful
/// numbers there is, and it would be absurd to need a connection for it.
///
/// Uses the standard NOAA solar position algorithm. Accurate to roughly a
/// minute, which is far better than the precision anyone needs when deciding
/// whether to push on or make camp.
enum SkyCalc {

    struct Day {
        let sunrise: Date?
        let sunset: Date?
        let solarNoon: Date?
        /// First light: the sun is 6° below the horizon and you can see to move.
        let dawn: Date?
        /// Last usable light after sunset, same 6° definition.
        let dusk: Date?
        /// True when the sun never rises or never sets — polar regions.
        let alwaysUp: Bool
        let alwaysDown: Bool
    }

    struct Moon {
        /// 0 = new, 0.25 = first quarter, 0.5 = full, 0.75 = last quarter.
        let phase: Double
        /// Fraction of the disc lit, 0 to 1.
        let illumination: Double
        let name: String
    }

    // MARK: Sun

    static func day(for coord: CLLocationCoordinate2D, on date: Date = Date()) -> Day {
        Day(sunrise: event(.rise, altitude: -0.833, coord: coord, date: date),
            sunset:  event(.set,  altitude: -0.833, coord: coord, date: date),
            solarNoon: event(.noon, altitude: 0, coord: coord, date: date),
            dawn:    event(.rise, altitude: -6, coord: coord, date: date),
            dusk:    event(.set,  altitude: -6, coord: coord, date: date),
            alwaysUp: isAlways(.up, coord: coord, date: date),
            alwaysDown: isAlways(.down, coord: coord, date: date))
    }

    private enum Event { case rise, set, noon }
    private enum Polar { case up, down }

    /// Julian day number for midnight UTC of the given date.
    private static func julian(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86400 + 2440587.5
    }

    private static func solarTerms(_ coord: CLLocationCoordinate2D, _ date: Date)
        -> (jTransit: Double, declination: Double, latRad: Double) {
        // Longitude correction INSIDE the rounding, or the day number follows
        // UTC rather than where you are: at 8pm in San Francisco it is already
        // tomorrow in UTC, and the algorithm returned tomorrow's sunset —
        // "20 h of daylight left" at nightfall.
        let n = (julian(date) - 2451545.0 + 0.0008 + coord.longitude / 360).rounded()
        let jStar = n - coord.longitude / 360
        let m = (357.5291 + 0.98560028 * jStar).truncatingRemainder(dividingBy: 360)
        let mRad = m * .pi / 180
        let c = 1.9148 * sin(mRad) + 0.0200 * sin(2 * mRad) + 0.0003 * sin(3 * mRad)
        let lambda = (m + c + 180 + 102.9372).truncatingRemainder(dividingBy: 360)
        let lRad = lambda * .pi / 180
        let jTransit = 2451545.0 + jStar + 0.0053 * sin(mRad) - 0.0069 * sin(2 * lRad)
        let declination = asin(sin(lRad) * sin(23.44 * .pi / 180))
        return (jTransit, declination, coord.latitude * .pi / 180)
    }

    private static func event(_ kind: Event, altitude: Double,
                              coord: CLLocationCoordinate2D, date: Date) -> Date? {
        let t = solarTerms(coord, date)
        if kind == .noon { return dateFrom(julian: t.jTransit) }

        let numerator = sin(altitude * .pi / 180) - sin(t.latRad) * sin(t.declination)
        let denominator = cos(t.latRad) * cos(t.declination)
        let cosOmega = numerator / denominator
        // Out of range means the sun doesn't cross that altitude today.
        guard cosOmega >= -1, cosOmega <= 1 else { return nil }

        let omega = acos(cosOmega) * 180 / .pi
        return dateFrom(julian: kind == .rise ? t.jTransit - omega / 360
                                              : t.jTransit + omega / 360)
    }

    private static func isAlways(_ which: Polar, coord: CLLocationCoordinate2D, date: Date) -> Bool {
        let t = solarTerms(coord, date)
        let cosOmega = (sin(-0.833 * .pi / 180) - sin(t.latRad) * sin(t.declination))
            / (cos(t.latRad) * cos(t.declination))
        // < -1: the sun never gets that low (midnight sun).
        // >  1: it never gets that high (polar night).
        return which == .up ? cosOmega < -1 : cosOmega > 1
    }

    private static func dateFrom(julian jd: Double) -> Date {
        Date(timeIntervalSince1970: (jd - 2440587.5) * 86400)
    }

    // MARK: Moon

    private static let synodicMonth = 29.530588853
    /// A known new moon: 2000-01-06 18:14 UTC.
    private static let knownNewMoon = 2451550.1

    static func moon(on date: Date = Date()) -> Moon {
        var phase = ((julian(date) - knownNewMoon) / synodicMonth)
            .truncatingRemainder(dividingBy: 1)
        if phase < 0 { phase += 1 }
        let illumination = (1 - cos(2 * .pi * phase)) / 2
        return Moon(phase: phase, illumination: illumination, name: name(for: phase))
    }

    private static func name(for phase: Double) -> String {
        switch phase {
        case ..<0.03, 0.97...: return "New moon"
        case ..<0.22: return "Waxing crescent"
        case ..<0.28: return "First quarter"
        case ..<0.47: return "Waxing gibbous"
        case ..<0.53: return "Full moon"
        case ..<0.72: return "Waning gibbous"
        case ..<0.78: return "Last quarter"
        default: return "Waning crescent"
        }
    }

    // MARK: Helpers for the screen

    /// "2 h 14 m" until the given moment, or nil if it has passed.
    static func countdown(to moment: Date?, from now: Date = Date()) -> String? {
        guard let moment, moment > now else { return nil }
        let seconds = Int(moment.timeIntervalSince(now))
        let hours = seconds / 3600, minutes = (seconds % 3600) / 60
        // "10h 59m", not "10 h 59 m": the unit belongs to the number beside it,
        // and the spaced form reads as four separate things.
        return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
    }

    static func clock(_ date: Date?) -> String {
        guard let date else { return "—" }
        let f = DateFormatter()
        f.timeStyle = .short
        f.dateStyle = .none
        return f.string(from: date)
    }
}
