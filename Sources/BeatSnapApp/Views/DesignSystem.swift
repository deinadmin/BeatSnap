import AppKit
import SwiftUI

/// Shared colours, metrics and small building blocks for the BeatSnap UI.
enum Design {
    static let rowCorner: CGFloat = 9
    // A smaller visible curve on the inset tile keeps the row and window radii intact.
    static let tileCorner: CGFloat = 6
    static let tileSize: CGFloat = 36
    static let rowContentHeight: CGFloat = 40
    /// Inset from the window edges for header and download-bar content.
    ///
    /// Chosen to equal the header button's vertical inset: `.buttonStyle(.glass)` grows a
    /// 20pt icon to a 28pt footprint, which the 52pt band centres with (52-28)/2 = 12pt
    /// above it. Matching the horizontal inset keeps the button equidistant from the top
    /// and right edges, and lines its right edge up with the Download button below.
    static let panelPadding: CGFloat = 12
    /// Icon frame inside the header's circular glass button.
    static let headerIconSize: CGFloat = 20
    /// Height of the band the traffic lights sit in. They are centred 26pt below the
    /// window top, so a 52pt band centres header content on the same line.
    static let titlebarBand: CGFloat = 52

    /// Behind a modal over the library: darkened, and soft enough that the list stays
    /// recognisable. A system material would wash it out completely.
    /// Light mode needs far less black than dark mode to read as dimmed.
    static let modalScrim = Color(nsColor: NSColor(name: nil) { appearance in
        let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        return NSColor.black.withAlphaComponent(isDark ? 0.22 : 0.09)
    })
    static let modalBlur: CGFloat = 1.8
    /// How much of the window colour backs a modal card's glass.
    static let modalCardOpacity = 0.7

    static let bpmTint = Color(red: 0.04, green: 0.52, blue: 1.0)
    static let keyTint = Color(red: 0.60, green: 0.30, blue: 0.95)
}

extension View {
    /// The surface of a modal card: glass, backed so that little shows through it.
    func modalCardSurface(cornerRadius: CGFloat) -> some View {
        background(Color(nsColor: .windowBackgroundColor).opacity(Design.modalCardOpacity),
                   in: .rect(cornerRadius: cornerRadius))
            .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }
}

/// A small tinted capsule, used for BPM and key.
struct Badge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

/// Circular icon button used in the header.
struct CircleIconButton: View {
    let systemName: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12.5, weight: .medium))
                .frame(width: Design.headerIconSize, height: Design.headerIconSize)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .help(help)
    }
}

/// Borderless icon button revealed on row hover.
struct RowIconButton: View {
    let systemName: String
    let help: String
    var role: ButtonRole?
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(role: role, action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(role == .destructive && isHovering ? Color.red : Color.secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(.quaternary.opacity(isHovering ? 0.9 : 0))
                )
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(help)
    }
}

/// Accent pill button (the Download action).
struct AccentButton: View {
    let title: String
    var isBusy = false
    var isEnabled = true
    let action: () -> Void
    var isBig = false


    var body: some View {
        Button(action: action) {
            if isBig {
                HStack(spacing: 6) {
                    if isBusy {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.7)
                            .frame(width: 12, height: 12)
                    }
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                }
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
            } else {
                HStack(spacing: 6) {
                    if isBusy {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.7)
                            .frame(width: 12, height: 12)
                    }
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
            }
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .tint(Design.bpmTint)
        .disabled(!isEnabled)
    }
}

struct TwoToneSpinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rotating = false
    var label = "Downloading"

    var body: some View {
        ZStack {
            Circle().stroke(Design.bpmTint.opacity(0.22), lineWidth: 2)
            Circle()
                .trim(from: 0, to: 0.28)
                .stroke(Design.bpmTint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(rotating && !reduceMotion ? 270 : -90))
                .animation(reduceMotion ? nil : .linear(duration: 0.85).repeatForever(autoreverses: false),
                           value: rotating)
        }
        .frame(width: 15, height: 15)
        .onAppear { rotating = true }
        .accessibilityLabel(label)
    }
}
