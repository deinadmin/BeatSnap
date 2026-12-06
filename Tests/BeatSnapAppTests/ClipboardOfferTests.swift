import Foundation
import Testing
@testable import BeatSnapApp

@MainActor
struct ClipboardOfferTests {
    @Test(arguments: ["hello", "https://example.com/page", "https://www.youtube.com/@someone",
                      "https://www.youtube.com/playlist?list=abc"])
    func ignoresTextThatIsNotASingleMediaLink(_ text: String) {
        #expect(ClipboardOffer(text: text) == nil)
    }

    @Test func fileLinksTakeTheirTitleFromTheName() throws {
        let offer = try #require(ClipboardOffer(text: " https://example.com/Night%20Drive.mp3\n"))
        #expect(offer.title == "Night Drive")
        #expect(!offer.isLoadingTitle)
    }

    @Test func driveTitleComesFromThePage() {
        let html = #"<head><meta property="og:title" content="Rock &amp; Roll &#39;99.wav"></head>"#
        #expect(DriveTitle.parse(html) == "Rock & Roll '99")
        #expect(DriveTitle.parse("<title>Sign in</title>") == nil)
    }

    @Test func looksUpTheTitleAndOffersEachCopyOnce() async throws {
        let library = makeLibrary(duration: 125)
        let link = "https://youtu.be/abc123"
        library.offerClipboardLink(link, changeCount: 1)
        #expect(library.clipboardOffer?.isLoadingTitle == true)
        #expect(library.urlText.isEmpty)
        try await wait { library.clipboardOffer?.isLoadingTitle == false }
        #expect(library.clipboardOffer?.title == "A Beat")
        library.dismissClipboardOffer()
        library.offerClipboardLink(link, changeCount: 1)
        #expect(library.clipboardOffer == nil)
        library.offerClipboardLink(link, changeCount: 2)
        #expect(library.clipboardOffer != nil)
        library.offerClipboardLink("just text", changeCount: 3)
        #expect(library.clipboardOffer == nil)
    }

    @Test func acceptingBeforeTheLengthIsShownStillAsksAboutLongVideos() async {
        let library = makeLibrary(duration: 900)
        library.offerClipboardLink("https://youtu.be/abc123", changeCount: 1)
        await library.acceptClipboardOffer()
        #expect(library.clipboardOffer == nil)
        #expect(library.pendingLongVideo?.info.title == "A Beat")
        #expect(library.queue.isEmpty)
        #expect(library.urlText.isEmpty)
    }

    private func makeLibrary(duration: Int) -> BeatLibrary {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let library = BeatLibrary(store: BeatStore(directoryOverride: directory))
        library.canUseLibrary = { true }
        library.lookUpVideo = { _ in VideoInfo(id: "abc123", title: "A Beat", durationSec: duration) }
        return library
    }

    private func wait(_ condition: () -> Bool) async throws {
        for _ in 0..<200 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(condition())
    }
}
