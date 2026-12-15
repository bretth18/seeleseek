import Foundation
import Synchronization

/// One budget shared by every transfer it is handed to, so the limit caps
/// the total rate rather than each transfer's rate. Callers pace the socket
/// by waiting before their next read, which lets TCP flow control slow the
/// peer down.
public final class TransferRateLimiter: Sendable {
    private struct State {
        var bytesPerSecond: Int64 = 0
        /// When the budget already handed out runs out.
        var budgetEnd: ContinuousClock.Instant?
    }

    private let state = Mutex(State())
    private static let burst: Duration = .milliseconds(250)
    private static let unlimitedChunk = 1024 * 1024

    public init() {}

    /// 0 = unlimited.
    public func setLimit(bytesPerSecond: Int64) {
        state.withLock {
            $0.bytesPerSecond = max(0, bytesPerSecond)
            $0.budgetEnd = nil
        }
    }

    /// Accounts for `bytes` just transferred; returns how long to wait
    /// before the next read.
    public func consume(_ bytes: Int) -> Duration {
        state.withLock { s in
            guard s.bytesPerSecond > 0, bytes > 0 else { return .zero }
            let now = ContinuousClock.now
            let start = max(s.budgetEnd ?? now, now)
            let end = start + .seconds(Double(bytes) / Double(s.bytesPerSecond))
            s.budgetEnd = end
            let wait = end - now - Self.burst
            return wait > .zero ? wait : .zero
        }
    }

    /// Largest read or write to ask for. Under a limit this keeps each
    /// transfer's turn short, so one waiting behind several others is not
    /// silent long enough for the peer to drop it.
    public var maxChunk: Int {
        let rate = state.withLock { $0.bytesPerSecond }
        guard rate > 0 else { return Self.unlimitedChunk }
        return Int(min(Int64(Self.unlimitedChunk), max(4 * 1024, rate / 4)))
    }
}
