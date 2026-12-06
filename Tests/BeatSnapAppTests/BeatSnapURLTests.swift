import Foundation
import Testing
@testable import BeatSnapApp

struct BeatSnapURLTests {
    @Test func addURLCarriesTheEncodedLink() throws {
        let link = "https://www.youtube.com/watch?v=abc123&t=42"
        let encoded = try #require(link.addingPercentEncoding(withAllowedCharacters: .alphanumerics))
        let url = try #require(URL(string: "beatsnap://add?url=\(encoded)"))
        #expect(BeatSnapURL.link(from: url) == link)
    }

    @Test(arguments: ["beatsnap:add?url=https%3A%2F%2Fexample.com%2Fbeat.wav",
                      "BeatSnap://ADD?url=https%3A%2F%2Fexample.com%2Fbeat.wav"])
    func acceptsPathFormAndAnyCase(_ text: String) throws {
        let url = try #require(URL(string: text))
        #expect(BeatSnapURL.link(from: url) == "https://example.com/beat.wav")
    }

    @Test(arguments: ["beatsnap://add",
                      "beatsnap://add?url=",
                      "beatsnap://add?link=https%3A%2F%2Fexample.com",
                      "beatsnap://delete?url=https%3A%2F%2Fexample.com",
                      "https://add?url=https%3A%2F%2Fexample.com",
                      "file:///tmp/beat.wav"])
    func ignoresAnythingElse(_ text: String) throws {
        let url = try #require(URL(string: text))
        #expect(BeatSnapURL.link(from: url) == nil)
    }

    /// The scheme only extracts; `DownloadLink` is what keeps non-HTTP links out.
    @Test func extractedLinksStillGoThroughDownloadLink() throws {
        let url = try #require(URL(string: "beatsnap://add?url=file%3A%2F%2F%2Fetc%2Fpasswd"))
        let link = try #require(BeatSnapURL.link(from: url))
        #expect(throws: DownloadLink.LinkError.self) { try DownloadLink(link) }
    }
}
