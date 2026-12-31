import Foundation

/// Hands values to another queue without a jam: while one waits to be picked up, a newer one takes its place.
public final class Latest<Value> {

    private let lock = NSLock()
    private var value: Value?

    public init() {}

    /// Whether somebody must be sent to `take` it; false if one is on the way already.
    public func put(_ new: Value) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let wasEmpty = value == nil
        value = new
        return wasEmpty
    }

    public func take() -> Value? {
        lock.lock()
        defer { lock.unlock() }
        let taken = value
        value = nil
        return taken
    }
}
