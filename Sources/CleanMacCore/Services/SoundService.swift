import Foundation
#if canImport(AppKit)
import AppKit
#endif

/// Subtle, user-toggleable system sound feedback for key maintenance events.
@MainActor
public final class SoundService {
    public enum Event: Sendable {
        case scanStart
        case scanComplete
        case cleanComplete
        case warning

        var systemSoundName: String {
            switch self {
            case .scanStart: return "Pop"
            case .scanComplete: return "Glass"
            case .cleanComplete: return "Hero"
            case .warning: return "Basso"
            }
        }
    }

    public var isEnabled: Bool

    public init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
    }

    public func play(_ event: Event) {
        guard isEnabled else { return }
        #if canImport(AppKit)
        if let sound = NSSound(named: NSSound.Name(event.systemSoundName)) {
            sound.volume = 0.45
            sound.play()
        }
        #endif
    }
}
