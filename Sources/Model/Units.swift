import Foundation

/// Everything the app shows is miles per hour.
///
/// The pipeline measures in km/h, because that is the unit the sports-science
/// work the metrics come from uses and it is the one the formulas were checked
/// against. The conversion happens once, at the point a number becomes a
/// `Measurement` — not scattered through the views, where half of them would
/// eventually miss it.
nonisolated enum Pace {
    static func mph(fromKMH kmh: Double) -> Double { kmh * 0.621371 }
}
