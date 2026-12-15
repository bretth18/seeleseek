import Testing
import Foundation
@testable import SeeleseekCore

@Suite("Receive timing")
struct ReceiveTimingTests {
    @Test("Time not spent on the socket or pacing is reported as other")
    func splitsTime() {
        let start = ContinuousClock.now
        var timing = ReceiveTiming(path: "inbound", start: start)
        timing.recordChunk(16_384, waited: .seconds(1))
        timing.recordChunk(4_096, waited: .seconds(2))
        timing.recordPacing(.milliseconds(500))

        let line = timing.summary(bytes: 20_480, now: start + .seconds(5))

        #expect(line == "path=inbound bytes=20480 secs=5.00 KBps=4.00 socketWait=3.00 paced=0.50 other=1.50 chunks=2 avgChunk=10240 maxChunk=16384 longestWait=2.00")
    }
}
