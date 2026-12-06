import SwiftUI

/// How a modal arrives and leaves: the backdrop only fades, while its card also rises from
/// below and comes into focus. It leaves by sinking and fading, staying sharp.
///
/// One transition goes on the whole overlay, because SwiftUI ignores transitions on views
/// nested inside the one being inserted. The card picks up its extra motion through the
/// environment, with `modalCardMotion()`.
///
/// An overlay in a `ZStack` also needs an explicit `zIndex`, or it can drop behind its
/// siblings the moment it is removed, and the exit plays underneath the library.
struct ModalTransition: Transition {
    static let opening = Animation.snappy(duration: 0.32)
    /// Gentler than the opening: a spring covers most of its distance at once, which on
    /// the way out uncovers the library before the card has visibly left.
    static let closing = Animation.easeInOut(duration: 0.3)

    static var overlay: AnyTransition {
        .asymmetric(insertion: AnyTransition(ModalTransition()).animation(opening),
                    removal: AnyTransition(ModalTransition()).animation(closing))
    }

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .environment(\.modalPhase, phase)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

extension View {
    /// Marks the card inside an overlay that uses `ModalTransition`.
    func modalCardMotion() -> some View { modifier(ModalCardMotion()) }
}

private struct ModalCardMotion: ViewModifier {
    @Environment(\.modalPhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .blur(radius: phase == .willAppear && !reduceMotion ? 10 : 0)
            .offset(y: !phase.isIdentity && !reduceMotion ? 44 : 0)
    }
}

extension EnvironmentValues {
    @Entry var modalPhase = TransitionPhase.identity
}
