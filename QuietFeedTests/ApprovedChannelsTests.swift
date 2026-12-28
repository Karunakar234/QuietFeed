import Foundation
import Testing
@testable import QuietFeed

@MainActor
@Suite struct ApprovedChannelsTests {
    private let idA = "UC" + String(repeating: "a", count: 22)
    private let idB = "UC" + String(repeating: "b", count: 22)

    /// Stands in for the system prompt.
    private final class Owner {
        var answer = ApprovedChannelsStore.OwnerCheck.confirmed
        var asks = 0
        var clock = Date(timeIntervalSince1970: 1_800_000_000)
    }

    private func makeStore(_ defaults: UserDefaults, _ owner: Owner) -> ApprovedChannelsStore {
        ApprovedChannelsStore(defaults: defaults, now: { owner.clock }) { _ in
            owner.asks += 1
            return owner.answer
        }
    }

    private func channel(_ text: String) throws -> ApprovedChannel { try ApprovedChannel.parse(text).get() }

    private func parseError(_ text: String) -> ApprovedChannel.InputError? {
        if case .failure(let error) = ApprovedChannel.parse(text) { return error }
        return nil
    }

    @Test func readsHandlesLinksAndIDs() throws {
        for text in ["@SesameStreet", "  youtube.com/@SesameStreet ", "https://m.youtube.com/@sesamestreet/videos"] {
            #expect(try channel(text).handle == "sesamestreet")
        }
        for text in [idA, "youtube.com/channel/\(idA)", "https://www.youtube.com/channel/\(idA)/videos"] {
            #expect(try channel(text).channelID == idA)
        }
    }

    @Test func refusesEverythingElseWithAReason() {
        #expect(parseError(" ") == .empty)
        for text in ["https://youtu.be/abc", "youtube.com/watch?v=1", "https://m.youtube.com/shorts/x"] {
            #expect(parseError(text) == .videoLink)
        }
        for text in ["https://youtube.com.evil.com/@abc", "https://youtube.com@evil.com/@abc", "https://xyoutube.com/@abc",
                     "https://music.youtube.com/channel/\(idA)"] {
            #expect(parseError(text) == .otherSite)
        }
        #expect(parseError("youtube.com/c/Name") == .namedLink)
        for text in ["Sesame Street", "@ab", "@séz", "UCshort", idA + "a", "@abc\n@def"] {
            #expect(parseError(text) == .unreadable)
        }
    }

    @Test func offByDefaultAndTurningOffNeedsTheOwner() async {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = Owner(), store = makeStore(defaults, owner)
        #expect(!store.isEnabled)
        await store.setEnabled(true)
        #expect(store.isEnabled && owner.asks == 0)
        owner.answer = .refused
        #expect(await store.setEnabled(false) == false)
        #expect(store.isEnabled)
        #expect(await store.confirmReset() == false)
        owner.answer = .confirmed
        await store.setEnabled(false)
        #expect(!makeStore(defaults, owner).isEnabled)
    }

    @Test func editsShareOneCheckForAShortTime() async throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = Owner(), store = makeStore(defaults, owner)
        #expect(await store.add(try channel("@one")) == .added)
        #expect(await store.add(try channel("@ONE")) == .alreadyListed)
        #expect(await store.add(try channel("@two")) == .added)
        #expect(owner.asks == 1)
        owner.answer = .refused
        owner.clock += ApprovedChannelsStore.editingWindow + 1
        #expect(await store.remove(store.channels[0]) == false)
        #expect(await store.add(try channel("@three")) == .refused)
        #expect(store.channels.count == 2)
    }

    @Test func aPageRequestAlwaysNeedsAFreshRealCheck() async throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = Owner(), store = makeStore(defaults, owner)
        _ = await store.add(try channel("@one"))
        owner.answer = .refused
        #expect(await store.addFromPage(try channel(idB)) == .refused)
        owner.answer = .noPasscode
        #expect(await store.addFromPage(try channel(idB)) == .noPasscode)
        #expect(store.channels.count == 1)
        owner.answer = .confirmed
        let full = try #require(ApprovedChannel(channelID: idA, handle: "One"))
        #expect(await store.addFromPage(full) == .added)
        #expect(store.channels == [full], "the fuller entry replaces the handle-only one")
        #expect(ApprovedChannel(channelID: idA, handle: "not a handle") == nil)
    }

    @Test func capsTheListAndPersists() async throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = Owner(), store = makeStore(defaults, owner)
        for index in 0..<205 { _ = await store.add(try channel("@channel\(index)")) }
        #expect(store.channels.count == ApprovedChannelsStore.limit)
        #expect(await store.add(try channel("@more")) == .full)
        #expect(makeStore(defaults, owner).channels == store.channels)
    }

    @Test func damagedDataNeverTurnsItOff() async {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = Owner()
        await makeStore(defaults, owner).setEnabled(true)
        defaults.set("junk", forKey: "approvedChannelsList")
        #expect(makeStore(defaults, owner).isEnabled)
        #expect(makeStore(defaults, owner).channels.isEmpty)
        defaults.set(Data(#"[{"handle":"fine"},{"handle":"b a d"},7]"#.utf8), forKey: "approvedChannelsList")
        #expect(makeStore(defaults, owner).channels.map(\.title) == ["@fine"])
        defaults.set(["x"], forKey: "approvedChannelsEnabled")
        #expect(makeStore(defaults, owner).isEnabled)
    }

    @Test func onlyCheckedYouTubeHostsOpenWhileOn() {
        for host in ["m.youtube.com", "www.youtube.com", "accounts.google.com", "accounts.youtube.com"] {
            #expect(ApprovedChannelsStore.allowsHost(host))
        }
        for host in ["tv.youtube.com", "music.youtube.com", "kids.youtube.com"] {
            #expect(!ApprovedChannelsStore.allowsHost(host))
        }
    }
}
