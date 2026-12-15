import Testing
import Foundation
@testable import SeeleseekCore

@Suite("Transfer rate limiter")
struct TransferRateLimiterTests {
    @Test("Unlimited never asks to wait")
    func unlimited() {
        let limiter = TransferRateLimiter()
        #expect(limiter.consume(50 << 20) == .zero)
        #expect(limiter.maxChunk == 1 << 20)
    }

    @Test("Callers share one budget")
    func sharedBudget() {
        let limiter = TransferRateLimiter()
        limiter.setLimit(bytesPerSecond: 1 << 20)
        _ = limiter.consume(1 << 20)       // first caller: 1 s of budget
        let wait = limiter.consume(1 << 20) // second caller queues behind it
        #expect(wait > .milliseconds(1600) && wait <= .milliseconds(1750), "\(wait)")
    }

    @Test("Idle time does not bank credit for a later burst")
    func noBankedCredit() async throws {
        let limiter = TransferRateLimiter()
        limiter.setLimit(bytesPerSecond: 1 << 20)
        try await Task.sleep(for: .milliseconds(300))
        let wait = limiter.consume(2 << 20)
        #expect(wait > .milliseconds(1600), "\(wait)")
    }

    @Test("Reads shrink under a low limit")
    func chunkFollowsLimit() {
        let limiter = TransferRateLimiter()
        limiter.setLimit(bytesPerSecond: 40 * 1024)
        #expect(limiter.maxChunk == 10 * 1024)
        limiter.setLimit(bytesPerSecond: 1024)
        #expect(limiter.maxChunk == 4 * 1024)
    }
}
