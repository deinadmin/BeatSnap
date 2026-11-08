import Foundation

/// Hands a key to running Auto-Tune instances (with "Auto-Key Listen" on) the same way
/// Antares' Auto-Key does: by atomically replacing a small JUCE `PropertiesFile` XML at a
/// path hardcoded in both plugins, regardless of host.
enum AutoTuneLink {
    enum LinkError: LocalizedError {
        case unknownKey(String)

        var errorDescription: String? {
            switch self {
            case .unknownKey(let key): "“\(key)” is not a key Auto-Tune understands."
            }
        }
    }

    static var handoffURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Music/Audio Music Apps/Temp/Auto-Key.handoff")
    }

    /// Root pitch class with C = 0. `BeatKey.tonics` is chromatic starting from A.
    static func pitchClass(of key: BeatKey) -> Int? {
        BeatKey.tonics.firstIndex(of: key.tonic).map { ($0 + 9) % 12 }
    }

    /// The exact bytes Auto-Key writes: CRLF line endings, integer values.
    static func contents(pitchClass: Int, minor: Bool, referenceHz: Int = 440, bpm: Int?) -> String {
        [
            #"<?xml version="1.0" encoding="UTF-8"?>"#,
            "",
            "<PROPERTIES>",
            #"  <VALUE name="KeyClass" val="\#(pitchClass)"/>"#,
            #"  <VALUE name="KeyType" val="\#(minor ? 1 : 0)"/>"#,
            #"  <VALUE name="ReferencePitch" val="\#(referenceHz)"/>"#,
            #"  <VALUE name="TempoBPM" val="\#(bpm.map { $0 > 0 ? $0 : -1 } ?? -1)"/>"#,
            "</PROPERTIES>",
            "",
        ].joined(separator: "\r\n")
    }

    /// Writes a temp file next to the target, then renames it over `Auto-Key.handoff` so a
    /// listening plugin never reads a half-written file.
    static func send(_ key: BeatKey, bpm: Int?) throws {
        guard let pitchClass = pitchClass(of: key) else {
            throw LinkError.unknownKey(key.displayName)
        }
        let target = handoffURL
        let directory = target.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let temp = directory.appendingPathComponent(
            "Auto-Key_temp\(String(UInt32.random(in: .min ... .max), radix: 16)).handoff"
        )
        let text = contents(pitchClass: pitchClass, minor: key.mode == .minor, bpm: bpm)
        try Data(text.utf8).write(to: temp)
        guard rename(temp.path, target.path) == 0 else {
            let code = errno
            try? FileManager.default.removeItem(at: temp)
            throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
    }
}
