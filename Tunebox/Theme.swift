import SwiftUI

enum Theme {
    static let accent = Color(red: 1.0, green: 0.42, blue: 0.29)
    static let bg = Color(red: 0.04, green: 0.04, blue: 0.055)
}

enum LoadState: Equatable {
    case idle
    case loading
    case failed(String)
}

func formatTime(_ seconds: Double) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let t = Int(seconds)
    return String(format: "%d:%02d", t / 60, t % 60)
}

/// Deterministic hash (Swift's hashValue changes every launch), used for placeholder artwork colors.
func stableHash(_ s: String) -> UInt32 {
    s.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
}
