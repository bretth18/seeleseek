import Testing
import Foundation
import Network
import Synchronization
@testable import SeeleseekCore
@testable import seeleseek

/// Drives the real inbound F-connection path (`handleFileTransferConnection`
/// → `receiveFileDataFromPeer`) with the real `TransferState`, against a
/// loopback uploader paced like a WAN link.
@MainActor
@Suite("Download throughput", .serialized, .timeLimit(.minutes(3)))
struct DownloadThroughputTests {

    @Test("A blocked main thread does not throttle an inbound download")
    func blockedMainThread() async throws {
        let rate = 4 << 20          // offered bytes/s per upload
        let size = 12 << 20

        let idle = try await run(name: "idle", uploads: 1, size: size, rate: rate).mbps
        let hog = try await run(name: "main blocked 1.5s/2s", uploads: 1, size: size, rate: rate, load: {
            Task { @MainActor in
                while !Task.isCancelled {
                    blockMainThread(seconds: 1.5)
                    try? await Task.sleep(for: .milliseconds(500))
                }
            }
        }).mbps
        #expect(hog > idle * 0.8, "a busy main thread must not throttle socket reads")
    }

    @Test("The download speed limit caps the total rate across downloads")
    func speedLimitCapsTotal() async throws {
        let limitKB = 1024
        let configure: (DownloadManager) async -> Void = { await $0.setDownloadSpeedLimit(kbPerSecond: limitKB) }

        let one = try await run(name: "1 MB/s limit, 1 download", uploads: 1, size: 4 << 20, rate: 8 << 20, configure: configure)
        let two = try await run(name: "1 MB/s limit, 2 downloads", uploads: 2, size: 2 << 20, rate: 8 << 20, configure: configure)

        // 4 MB total at 1 MB/s, less the 250 ms burst allowance.
        for wall in [one.wall, two.wall] {
            #expect(wall > 3.4, "limit not enforced: \(wall)s")
            #expect(wall < 6, "limit over-throttles: \(wall)s")
        }
    }

    @Test("Unlimited by default")
    func noLimitByDefault() async throws {
        let result = try await run(name: "no limit", uploads: 1, size: 4 << 20, rate: 8 << 20)
        #expect(result.wall < 2)
    }

    @Test("Posted progress lands on a transferring row and never on a finished one")
    func postedProgressRespectsStatus() async throws {
        let state = TransferState()
        let live = Transfer(username: "a", filename: "x", size: 100, direction: .download, status: .transferring, bytesTransferred: 80)
        let done = Transfer(username: "a", filename: "y", size: 100, direction: .download, status: .completed, bytesTransferred: 100)
        state.addDownload(live)
        state.addDownload(done)

        state.postProgress(id: live.id, bytes: 10, speed: 5)
        state.postProgress(id: done.id, bytes: 40, speed: 5)
        await Task.yield()
        try await Task.sleep(for: .milliseconds(50))

        #expect(state.getTransfer(id: live.id)?.bytesTransferred == 10, "a restart from 0 must not freeze progress")
        #expect(state.getTransfer(id: done.id)?.bytesTransferred == 100)
        #expect(state.getTransfer(id: done.id)?.speed == 0)
    }

    // MARK: - Harness

    private func blockMainThread(seconds: Double) {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {}
    }

    /// Returns aggregate MB/s.
    private func run(
        name: String,
        uploads: Int,
        size: Int,
        rate: Int,
        load: (() -> Task<Void, Never>)? = nil,
        configure: ((DownloadManager) async -> Void)? = nil
    ) async throws -> (mbps: Double, wall: Double) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("tp-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let dm = DownloadManager()
        let state = TransferState()
        await dm._setTransferStateForTest(state)
        await dm._setSettingsForTest(DownloadSettingsSnapshot(from: MockDownloadSettings(downloadLocation: root)))
        await configure?(dm)

        let listener = try NWListener(using: .tcp, on: .any)
        let (accepted, acceptedCont) = AsyncStream<NWConnection>.makeStream()
        listener.newConnectionHandler = { acceptedCont.yield($0) }
        listener.start(queue: .global())
        defer { listener.cancel() }
        while listener.port == nil || listener.port?.rawValue == 0 { try await Task.sleep(for: .milliseconds(5)) }
        let port = listener.port!

        var ids: [UUID] = []
        for i in 0..<uploads {
            let t = Transfer(username: "u\(i)", filename: "Music\\Album\\\(i).flac", size: UInt64(size), direction: .download, status: .transferring)
            state.addDownload(t)
            ids.append(t.id)
            await dm._registerPendingFileTransferForTest(.init(
                transferId: t.id, username: "u\(i)", filename: t.filename, size: UInt64(size),
                downloadToken: UInt32(100 + i), transferToken: UInt32(500 + i), offset: 0))
        }

        let loadTask = load?()
        // Measured on the uploader's side, over the data phase only: the
        // rate the peer sees, excluding fixed MainActor waits at setup and
        // completion.
        let wallStart = ContinuousClock.now
        let secs = try await withThrowingTaskGroup(of: Double?.self) { group in
            var iterator = accepted.makeAsyncIterator()
            for i in 0..<uploads {
                group.addTask { try await PacedUploader.run(port: port, token: UInt32(500 + i), size: size, rate: rate) }
                guard let raw = await iterator.next() else { throw CancellationError() }
                let peer = PeerConnection(connection: raw, isIncoming: true, autoStartReceiving: false)
                try await peer.accept()
                group.addTask {
                    await dm.handleFileTransferConnection(username: "u\(i)", token: 0, connection: peer)
                    return nil
                }
            }
            var longest = 0.0
            for try await streamed in group { longest = max(longest, streamed ?? 0) }
            return longest
        }
        let wall = (ContinuousClock.now - wallStart) / .seconds(1)
        loadTask?.cancel()

        for id in ids {
            #expect(state.getTransfer(id: id)?.status == .completed, "\(name): \(String(describing: state.getTransfer(id: id)?.error))")
        }
        let mbps = Double(size * uploads) / secs / 1_048_576
        let offered = Double(rate * uploads) / 1_048_576
        print("THROUGHPUT [\(name)] \(String(format: "%.2f", mbps)) MB/s of \(String(format: "%.2f", offered)) offered, data \(String(format: "%.2f", secs))s, wall \(String(format: "%.2f", wall))s")
        return (mbps, wall)
    }
}

/// Uploader side of an F connection: sends FileTransferInit, reads the
/// 8-byte offset, then streams `size` bytes in 1448-byte segments paced to
/// `rate`. Each send awaits the kernel, so a receiver that stops reading
/// stalls it the way TCP flow control stalls a real uploader.
nonisolated enum PacedUploader {
    /// Returns seconds from the first data byte to the last send completing.
    @concurrent static func run(port: NWEndpoint.Port, token: UInt32, size: Int, rate: Int) async throws -> Double {
        let conn = NWConnection(host: "127.0.0.1", port: port, using: .tcp)
        conn.start(queue: .global())
        defer { conn.cancel() }

        var tokenData = Data()
        tokenData.appendUInt32(token)
        try await send(conn, tokenData)
        _ = try await receive(conn, 8)

        let segment = Data(count: 1448)
        let tick = 0.005
        let perTick = max(1, Int(Double(rate) * tick) / segment.count)
        var sent = 0
        let clock = ContinuousClock()
        var next = clock.now
        let started = next
        while sent < size {
            for _ in 0..<perTick where sent < size {
                let n = min(segment.count, size - sent)
                try await send(conn, segment.prefix(n))
                sent += n
            }
            next += .milliseconds(5)
            if next > clock.now { try await Task.sleep(until: next, clock: clock) } else { next = clock.now }
        }
        let streamed = (clock.now - started) / .seconds(1)
        // The downloader closes once it has every byte.
        _ = try? await receive(conn, 1)
        return streamed
    }

    private static func send(_ conn: NWConnection, _ data: Data) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            conn.send(content: data, completion: .contentProcessed { error in
                if let error { c.resume(throwing: error) } else { c.resume() }
            })
        }
    }

    private static func receive(_ conn: NWConnection, _ count: Int) async throws -> Data {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Data, Error>) in
            conn.receive(minimumIncompleteLength: count, maximumLength: count) { data, _, _, error in
                if let error { c.resume(throwing: error) } else { c.resume(returning: data ?? Data()) }
            }
        }
    }
}
