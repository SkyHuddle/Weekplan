import SwiftUI

/// Use these for discrete changes. During direct manipulation the gesture owns position,
/// without interpolation. Under Reduce Motion change opacity only, never animate travel.
enum TodayMotion {
    static let hold: Duration = .milliseconds(600)
    static let routineTickHold = hold
    static let fade = Animation.easeInOut(duration: 0.25)

    static func tap(_ reduced: Bool) -> Animation {
        reduced ? fade : .snappy(duration: 0.30)
    }

    /// Pressing scales toward the finger without any rebound beyond the original size.
    static func press(_ reduced: Bool) -> Animation? {
        reduced ? nil : .smooth(duration: 0.30)
    }

    static func settle(_ reduced: Bool) -> Animation {
        reduced ? fade : .smooth(duration: 0.42)
    }

    static func glide(_ reduced: Bool) -> Animation {
        reduced ? fade : .snappy(duration: 0.46)
    }

    static func exit(_ reduced: Bool) -> Animation {
        reduced ? fade : .easeIn(duration: 0.14)
    }

    static func enter(_ reduced: Bool) -> Animation {
        reduced ? fade : .timingCurve(0.16, 1, 0.3, 1, duration: 0.24)
    }

    static func check(_ reduced: Bool) -> Animation {
        reduced ? fade : .easeOut(duration: 0.15)
    }

    static func strike(_ reduced: Bool) -> Animation {
        reduced ? fade : .easeInOut(duration: 0.20)
    }

    static func relocate(_ reduced: Bool) -> Animation {
        reduced ? fade : .smooth(duration: 0.25)
    }

    static func handoff(_ reduced: Bool) -> Animation {
        reduced ? fade : .smooth(duration: 0.225)
    }

    /// Slate's body is the only view allowed to overshoot.
    static func slate(_ reduced: Bool) -> Animation {
        reduced ? fade : .spring(duration: 0.44, bounce: 0.28)
    }

    static func standard(_ reduced: Bool) -> Animation? { settle(reduced) }
    static func header(_ reduced: Bool) -> Animation? { reduced ? nil : .smooth(duration: 0.20) }
}

enum DayseraFeedback {
    case light, soft, success, selection

    fileprivate var sensory: SensoryFeedback {
        switch self {
        case .light: return .impact(weight: .light, intensity: 0.65)
        case .soft: return .impact(weight: .light, intensity: 0.5)
        case .success: return .success
        case .selection: return .selection
        }
    }
}

extension View {
    /// One emitter at the action owner. Change the trigger only after a confirmed write,
    /// never when rendering, entering a hold, or relocating a row.
    func dayseraFeedback<T: Equatable>(_ intent: DayseraFeedback, trigger: T) -> some View {
        sensoryFeedback(intent.sensory, trigger: trigger)
    }
}

#if DEBUG
enum DayseraPreview {
    private static let arguments = Set(ProcessInfo.processInfo.arguments)

    static func enabled(_ argument: String) -> Bool {
        arguments.contains("--demo") && arguments.contains(argument)
    }
}
#endif

// The system accessibility values are read-only. Preview flags can only add accommodations.
// Read the live values here so updates while a sheet is presented reach its controls too.
extension EnvironmentValues {
    var dayseraReduceMotion: Bool {
        #if DEBUG
        if DayseraPreview.enabled("--preview-reduce-motion") { return true }
        #endif
        return accessibilityReduceMotion
    }

    var dayseraContrast: ColorSchemeContrast {
        #if DEBUG
        if DayseraPreview.enabled("--preview-increase-contrast") { return .increased }
        #endif
        return colorSchemeContrast
    }

    var dayseraReduceTransparency: Bool {
        accessibilityReduceTransparency || weekplanSolidGlass
    }
}

/// ButtonStyle keeps cancellation with the native button. No gesture competing for a scroll
/// or swipe, no delayed reset, and no feedback for a cancelled press.
struct TodayPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var pressChanged: ((Bool) -> Void)? = nil
    @Environment(\.dayseraReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let pressed = enabled && configuration.isPressed
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? scale : 1)
            .brightness(pressed ? 0.05 : 0)
            .animation(TodayMotion.press(reduceMotion), value: pressed)
            .onChange(of: pressed) { _, value in pressChanged?(value) }
            .onDisappear { if pressed { pressChanged?(false) } }
    }
}
