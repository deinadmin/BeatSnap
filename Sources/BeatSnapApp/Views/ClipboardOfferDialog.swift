import SwiftUI

/// "Download & Analyze?" for a link found on the clipboard. Drawn in the panel rather than
/// as a system alert, whose text can't change once the title arrives from online.
struct ClipboardOfferDialog: View {
    let offer: ClipboardOffer
    let onAccept: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Design.modalScrim)
                // Swallow clicks meant for the list underneath.
                .contentShape(Rectangle())
                .onTapGesture {}

            VStack(spacing: 10) {
                Image(systemName: "link.badge.plus")
                    .font(.system(size: 26))
                    .foregroundStyle(Design.bpmTint)
                Text("Download & Analyze?")
                    .font(.system(size: 14, weight: .semibold))

                titleLine
                    .frame(maxWidth: .infinity, minHeight: 32)

                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 6) {
                    AccentButton(title: "Download & Analyze", action: onAccept, isBig: true)
                        .keyboardShortcut(.defaultAction)
                    Button(action: onDismiss) {
                        Text("Not Now")
                            .font(.system(size: 13, weight: .medium))
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
                    .keyboardShortcut(.cancelAction)
                }
                .padding(.top, 4)
            }
            .padding(20)
            .frame(width: 290)
            .modalCardSurface(cornerRadius: 18)
            .shadow(color: .black.opacity(0.18), radius: 14, y: 4)
            .accessibilityAddTraits(.isModal)
            .modalCardMotion()
        }
    }

    @ViewBuilder
    private var titleLine: some View {
        if offer.isLoadingTitle {
            HStack(spacing: 7) {
                TwoToneSpinner(label: "Looking up the title")
                    .accessibilityHidden(true)
                Text("Looking up the title…")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        } else {
            Text(offer.title ?? "Title unavailable")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(offer.title == nil ? .secondary : .primary)
                .lineLimit(2)
                .truncationMode(.tail)
                .multilineTextAlignment(.center)
                .help(offer.title ?? offer.text)
        }
    }

    private var detail: String {
        let source = switch offer.link.kind {
        case .youtube: "YouTube"
        case .googleDrive: "Google Drive"
        case .dropbox: "Dropbox"
        case .direct: offer.link.originalURL.host ?? "Audio file"
        }
        guard let video = offer.video, video.durationSec > 0 else { return "\(source) link from your clipboard" }
        let length = String(format: "%d:%02d", video.durationSec / 60, video.durationSec % 60)
        // Accepting answers the long-video question too, so say it here.
        return video.durationSec > BeatLibrary.longVideoSeconds
            ? "\(source) · \(length)\nThis video is longer than 10 minutes."
            : "\(source) · \(length)"
    }
}
