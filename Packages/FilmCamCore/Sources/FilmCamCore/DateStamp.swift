import Foundation

public enum DateStamp {

    /// Like the clock in a 1990s compact camera: `'98  7 24`.
    public static func text(for date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "'%02d %2d %2d", c.year! % 100, c.month!, c.day!)
    }
}
