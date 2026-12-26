import AppKit

@MainActor
final class HapticEngine {
    var isEnabled: Bool = true
    var reduceMotion: Bool = false

    func triggerCrossing() {
        guard isEnabled, !reduceMotion else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    func triggerDetent() {
        guard isEnabled, !reduceMotion else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
}
