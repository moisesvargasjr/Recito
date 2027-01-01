//
//  TimeFormat.swift
//  Recito
//
//  Clock formatting for timers ("12:30", "30:00").
//

import Foundation

extension TimeInterval {
    /// Minutes:seconds, e.g. 750 → "12:30".
    var clockString: String {
        let total = Int(rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

enum TimeFormat {
    /// "4:07", or "1:02:09" past an hour.
    static func elapsed(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        guard total >= 3600 else { return String(format: "%d:%02d", total / 60, total % 60) }
        return String(format: "%d:%02d:%02d", total / 3600, total % 3600 / 60, total % 60)
    }
}
