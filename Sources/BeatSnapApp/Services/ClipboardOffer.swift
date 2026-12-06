import Foundation

/// A media link found on the clipboard, waiting for "Download & Analyze?".
struct ClipboardOffer: Identifiable {
    let id = UUID()
    let text: String
    let link: DownloadLink
    /// The beat's name. Nil while it is being looked up, or when the source wouldn't say.
    var title: String?
    var isLoadingTitle: Bool
    /// Filled in for YouTube once yt-dlp answers, and reused when the offer is accepted.
    var video: VideoInfo?

    /// Nil unless the text is a link to a single piece of media. Stricter than a manual
    /// paste: nobody asked for this, so channel or playlist pages don't interrupt.
    init?(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let link = try? DownloadLink(trimmed), link.canSuggestFromClipboard else { return nil }
        if link.kind == .youtube, YouTubeDownloader.youtubeID(from: trimmed) == nil { return nil }
        self.text = trimmed
        self.link = link
        switch link.kind {
        case .youtube, .googleDrive:
            isLoadingTitle = true
        case .direct, .dropbox:
            // The file name in the link is the title; no request needed.
            title = link.title
            isLoadingTitle = false
        }
    }
}

/// A Drive link only carries a file id, so the name comes from the file's public page.
enum DriveTitle {
    static func fetch(id: String, link: DownloadLink) async -> String? {
        var parts = URLComponents(string: "https://drive.google.com/file/d/\(id)/view")
        parts?.queryItems = URLComponents(url: link.downloadURL, resolvingAgainstBaseURL: false)?
            .queryItems?.filter { $0.name == "resourcekey" }
        if parts?.queryItems?.isEmpty == true { parts?.queryItems = nil }
        guard let url = parts?.url else { return nil }
        let request = URLRequest(url: url, timeoutInterval: 10)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return parse(String(decoding: data, as: UTF8.self))
    }

    /// The `og:title` of a public file page, without its audio extension. Sign-in and error
    /// pages carry none.
    static func parse(_ html: String) -> String? {
        let pattern = #"<meta\s+property="og:title"\s+content="([^"]*)""#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
              let range = Range(match.range(at: 1), in: html) else { return nil }
        var name = String(html[range])
        // "&amp;" last, so an escaped entity isn't decoded twice.
        for (entity, character) in [("&quot;", "\""), ("&#39;", "'"), ("&lt;", "<"),
                                    ("&gt;", ">"), ("&amp;", "&")] {
            name = name.replacingOccurrences(of: entity, with: character)
        }
        let ext = (name as NSString).pathExtension.lowercased()
        if ["wav", "mp3", "m4a", "aif", "aiff", "flac", "aac", "caf", "ogg"].contains(ext) {
            name = (name as NSString).deletingPathExtension
        }
        name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }
}
