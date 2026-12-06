import Foundation

/// `beatsnap://add?url=<percent-encoded link>` — how a browser extension (or anything else)
/// hands BeatSnap a link to download and analyse.
///
/// Any web page can open a `beatsnap://` URL, so this only extracts the link; the caller still
/// runs it through `DownloadLink`, which accepts nothing but plain HTTP(S) links.
enum BeatSnapURL {
    static let scheme = "beatsnap"

    static func isBeatSnapURL(_ url: URL) -> Bool {
        url.scheme?.lowercased() == scheme
    }

    /// The link carried by an `add` URL, or nil when this isn't one.
    static func link(from url: URL) -> String? {
        guard isBeatSnapURL(url),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        // `beatsnap://add?url=…` puts "add" in the host; `beatsnap:add?url=…` in the path.
        let action = (parts.host ?? parts.path).lowercased()
        guard action == "add",
              let link = parts.queryItems?.first(where: { $0.name == "url" })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines),
              !link.isEmpty else { return nil }
        return link
    }
}
