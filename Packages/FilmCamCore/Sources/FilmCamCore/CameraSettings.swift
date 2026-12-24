import Foundation

public extension CaseIterable where Self: Equatable {
    /// The following case, back to the first after the last.
    var next: Self {
        let all = Array(Self.allCases)
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }
}

public enum FlashMode: String, Codable, CaseIterable {
    case off, auto, on
}

/// Raw value: seconds.
public enum SelfTimer: Int, Codable, CaseIterable {
    case off = 0, three = 3, ten = 10
}

/// What the app remembers between launches.
public struct CameraSettings: Codable, Equatable {
    public var flash = FlashMode.off
    public var timer = SelfTimer.off
    public var aspect = AspectRatio.fourThree
    public var showsGrid = false
    public var lookName = FilmLookParams.original.name
    public var lookStrength = 1.0
    public var favorites: Set<String> = []

    public init() {}

    /// Defaults when `data` is missing or from an incompatible version.
    public init(data: Data?) {
        self = data.flatMap { try? JSONDecoder().decode(CameraSettings.self, from: $0) } ?? CameraSettings()
    }

    public var data: Data? { return try? JSONEncoder().encode(self) }

    public var look: FilmLookParams { return .named(lookName) }

    /// Original, then favourites, then the rest.
    public var orderedLooks: [FilmLookParams] {
        let looks = FilmLookParams.presets.dropFirst()
        return [.original] + looks.filter { favorites.contains($0.name) } + looks.filter { !favorites.contains($0.name) }
    }

    public mutating func toggleFavorite(_ name: String) {
        if favorites.remove(name) == nil { favorites.insert(name) }
    }
}
