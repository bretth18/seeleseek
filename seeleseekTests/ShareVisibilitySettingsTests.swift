import Testing
import Foundation
@testable import SeeleseekCore

@MainActor
@Suite("Browse and hidden-file settings", .serialized, .timeLimit(.minutes(1)))
struct ShareVisibilitySettingsTests {

    @Test("With browsing off, a browse request gets an empty list")
    func browsingOff() async throws {
        let client = await clientSharing("Music\\a.mp3")
        await client.setAllowBrowsing(false)
        let peer = try await LoopbackPeer.make(username: "bob", reading: true)
        defer { Task { await peer.close() } }

        await client.handleSharesRequest(username: "bob", connection: peer.connection)

        #expect(await peer.waitToReceive(MessageBuilder.sharesReplyMessage(files: [], privateFiles: [])))
    }

    @Test("With browsing on, a browse request gets the shares")
    func browsingOn() async throws {
        let client = await clientSharing("Music\\a.mp3")
        let peer = try await LoopbackPeer.make(username: "bob", reading: true)
        defer { Task { await peer.close() } }

        await client.handleSharesRequest(username: "bob", connection: peer.connection)

        let expected = MessageBuilder.sharesReplyMessage(
            files: [(directory: "Music", files: [(filename: "a.mp3", size: 100, bitrate: nil, duration: nil)])],
            privateFiles: []
        )
        #expect(await peer.waitToReceive(expected))
    }

    @Test("Hidden files are indexed only while the setting is on, and a change rescans")
    func hiddenFiles() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("hidden-\(UUID().uuidString)")
        try fm.createDirectory(at: root.appendingPathComponent(".secret"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        for path in ["song.mp3", ".hidden.mp3", ".secret/deep.mp3"] {
            try Data("x".utf8).write(to: root.appendingPathComponent(path))
        }

        let shares = ShareManager(defaults: TestDefaults.isolated())
        await shares.addFolder(root)
        #expect(await indexedNames(shares, becomes: ["song.mp3"]))

        await shares.setShareHiddenFiles(true)
        #expect(await indexedNames(shares, becomes: [".hidden.mp3", "deep.mp3", "song.mp3"]))

        await shares.setShareHiddenFiles(false)
        #expect(await indexedNames(shares, becomes: ["song.mp3"]))
    }

    // MARK: - Helpers

    private func clientSharing(_ sharedPath: String) async -> NetworkClient {
        let client = NetworkClient()
        await client.shareManager._seedFileIndexForTest([
            ShareManager.IndexedFile(localPath: "/tmp/a.mp3", sharedPath: sharedPath, size: 100, folderID: UUID())
        ])
        return client
    }

    private func indexedNames(_ shares: ShareManager, becomes expected: Set<String>) async -> Bool {
        let deadline = ContinuousClock.now + .seconds(10)
        while ContinuousClock.now < deadline {
            let names = Set(await shares.fileIndex.map { URL(fileURLWithPath: $0.localPath).lastPathComponent })
            if names == expected { return true }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return false
    }
}
