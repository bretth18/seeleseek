import Foundation

/// Splits a download's time into waiting on the socket, pacing for the speed
/// limit, and everything else (our own per-chunk work). A slow transfer with
/// a large "other" share is slow on our side; one that is nearly all socket
/// wait is slow on the network or the peer.
struct ReceiveTiming {
    let path: String
    private let start: ContinuousClock.Instant
    private var socketWait: Duration = .zero
    private var paced: Duration = .zero
    private var longestWait: Duration = .zero
    private var chunks = 0
    private var largestChunk = 0

    init(path: String, start: ContinuousClock.Instant = .now) {
        self.path = path
        self.start = start
    }

    mutating func recordChunk(_ bytes: Int, waited: Duration) {
        chunks += 1
        largestChunk = max(largestChunk, bytes)
        socketWait += waited
        longestWait = max(longestWait, waited)
    }

    mutating func recordPacing(_ slept: Duration) {
        paced += slept
    }

    func summary(bytes: UInt64, now: ContinuousClock.Instant = .now) -> String {
        let total = now - start
        let other = max(.zero, total - socketWait - paced)
        let seconds = Self.seconds(total)
        let rate = seconds > 0 ? Double(bytes) / seconds / 1024 : 0
        return "path=\(path) bytes=\(bytes) secs=\(Self.fmt(seconds)) KBps=\(Self.fmt(rate)) "
            + "socketWait=\(Self.fmt(Self.seconds(socketWait))) paced=\(Self.fmt(Self.seconds(paced))) "
            + "other=\(Self.fmt(Self.seconds(other))) chunks=\(chunks) "
            + "avgChunk=\(chunks > 0 ? Int(bytes) / chunks : 0) maxChunk=\(largestChunk) "
            + "longestWait=\(Self.fmt(Self.seconds(longestWait)))"
    }

    private static func seconds(_ d: Duration) -> Double {
        Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
    }

    private static func fmt(_ v: Double) -> String {
        String(format: "%.2f", v)
    }
}
