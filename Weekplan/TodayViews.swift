import CoreText
import SwiftUI
#if DEBUG
import UIKit
#endif

// Building blocks for the Plan tab's Today screen. Sizes come from the approved mock (version 9),
// drawn at 0.8 scale of a 402 x 874 pt iPhone, so the mock's pixels are divided by 0.8 here.

/// Animations on Today live here so the motion pass can replace them in one place.
/// Tokens follow the motion spec: Tap for presses and checks, Settle for layout changes,
/// and one gentle ease in place of every spring when Reduce Motion is on.
enum TodayMotion {
    static func tap(_ reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .snappy(duration: 0.3)
    }

    static func settle(_ reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeInOut(duration: 0.25) : .smooth(duration: 0.42)
    }

    static func standard(_ reduceMotion: Bool) -> Animation? {
        settle(reduceMotion)
    }

    /// The header snaps between open and compact rather than easing.
    static func header(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.2)
    }

    /// How long a ticked routine circle stays checked before it empties for the next step.
    static let routineTickHold: Duration = .milliseconds(600)
}

/// Touch-down feedback for rows and controls on Today: a small shrink and a lighter fill.
struct TodayPressStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .brightness(configuration.isPressed ? 0.05 : 0)
            .animation(TodayMotion.tap(reduceMotion), value: configuration.isPressed)
    }
}

/// A filled control inside a card (the routine arrow, Reschedule): the third surface level with a faint top edge.
struct TodayControlSurface<S: InsettableShape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        content
            .background(Theme.todayControl, in: shape)
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.10), .clear],
                                                  startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.3)),
                                   lineWidth: 0.5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

/// Routine progress: one slim segment per step, done segments cobalt.
struct TodayStepSegments: View {
    let done: Int
    let total: Int
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let large = dynamicTypeSize.isAccessibilitySize
        let width: CGFloat = large ? 20 : 11.25
        let height: CGFloat = large ? 7.5 : 5
        Group {
            if total <= 10 {
                HStack(spacing: large ? 3.75 : 2.5) {
                    ForEach(0..<total, id: \.self) { index in
                        Capsule().fill(index < done ? Theme.dayBlue : Theme.todayControl)
                            .frame(width: width, height: height)
                    }
                }
            } else {
                Capsule().fill(Theme.todayControl)
                    .frame(width: 64, height: height)
                    .overlay(alignment: .leading) {
                        Capsule().fill(Theme.dayBlue)
                            .frame(width: 64 * CGFloat(done) / CGFloat(max(total, 1)), height: height)
                    }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A quiet dashed row that closes the day: "Nothing after 7:00 PM".
struct TodayDayEndRow: View {
    let time: String
    /// Starts adding a task for the evening.
    let add: () -> Void

    var body: some View {
        Button(action: add) {
            HStack(spacing: 8) {
                (Text("Nothing after ").foregroundStyle(Theme.todayDim)
                    + Text(verbatim: time).fontWeight(.semibold).foregroundStyle(.white))
                    .font(.subheadline)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 44, height: 44)
            }
            .padding(.leading, 15)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .accessibilityHidden(true)
            }
            .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        }
        .buttonStyle(TodayPressStyle(scale: 0.98))
        .padding(.horizontal, 12.5)
        .padding(.top, 2.5)
        .padding(.bottom, 12.5)
        .accessibilityLabel("Add a task this evening")
        .accessibilityValue("Nothing after \(time)")
        .accessibilityIdentifier("plan.dayEnd")
    }
}
enum TodayMetrics {
    static let sideInset: CGFloat = 19
    static let rowInset: CGFloat = 15
    static let leadingColumn: CGFloat = 55
    static let cardRadius: CGFloat = 25
    static let cardSpacing: CGFloat = 10
    static let rowHeight: CGFloat = 50
    static let controlSize: CGFloat = 45
    static let topBarLift: CGFloat = 6
    static let stripHeight: CGFloat = 55
    static let slimStripHeight: CGFloat = 50
    static let slimStripGap: CGFloat = 10
    /// The tab bar's height, as in the mock (64 pt) less a point for Slate's 65 pt tile beside it.
    static let dockBarHeight: CGFloat = 63
    /// Space from the bottom edge of the screen to the bottom of the dock (Slate's tile), so the bar ends
    /// about 31 pt above the edge as in the mock.
    static let dockBottomInset: CGFloat = 30
}

/// The bundled display face. Only the date line on Today uses it.
enum DisplayFace {
    private static let base: CTFontDescriptor? = {
        guard let url = Bundle.main.url(forResource: "Archivo-Variable", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]
        else { return nil }
        return descriptors.first
    }()

    private static var cache: [String: CTFontDescriptor] = [:]

    /// `wght` and `wdth` are the font's variation axes, set through Core Text.
    static func archivo(weight: Double, width: Double, size: CGFloat) -> Font? {
        guard let base else { return nil }
        let key = "\(weight)-\(width)"
        let descriptor: CTFontDescriptor
        if let cached = cache[key] {
            descriptor = cached
        } else {
            let axes: [NSNumber: NSNumber] = [
                NSNumber(value: 0x7767_6874): NSNumber(value: weight), // 'wght'
                NSNumber(value: 0x7764_7468): NSNumber(value: width)   // 'wdth'
            ]
            let attributes = [kCTFontVariationAttribute as String: axes] as CFDictionary
            descriptor = CTFontDescriptorCreateCopyWithAttributes(base, attributes)
            cache[key] = descriptor
        }
        return Font(CTFontCreateWithFontDescriptor(descriptor, size, nil))
    }
}

private struct WeekplanSolidGlassKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Forces the solid fallback used for Reduce Transparency. Screenshots use it.
    var weekplanSolidGlass: Bool {
        get { self[WeekplanSolidGlassKey.self] }
        set { self[WeekplanSolidGlassKey.self] = newValue }
    }
}

/// A solid card for one part of the day. Cards are content, never glass.
struct TodayCard<Content: View>: View {
    @ViewBuilder var content: () -> Content
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: TodayMetrics.cardRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 0, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.todayCard, in: shape)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: [.white.opacity(contrast == .increased ? 0.45 : 0.16),
                                            .white.opacity(contrast == .increased ? 0.30 : 0.04)],
                                   startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.12)),
                    lineWidth: 0.5)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

/// The open circle of a task or routine, or the cobalt check once it is done.
struct TodayCircle: View {
    let completed: Bool
    var size: CGFloat = 25
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if completed {
                Circle().fill(contrast == .increased ? Theme.strongDayBlue : Theme.dayBlue)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.48, weight: .bold))
                    .foregroundStyle(.white)
                    .transition(reduceMotion ? .identity : .scale(scale: 0.7).combined(with: .opacity))
            } else {
                Circle().strokeBorder(.white.opacity(contrast == .increased ? 1 : 0.55),
                                      lineWidth: contrast == .increased ? 2 : 1.9)
            }
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.18), value: completed)
        .accessibilityHidden(true)
    }
}

/// Round glass button for the top bar: search, add and settings.
struct TodayGlassButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: TodayMetrics.controlSize, height: TodayMetrics.controlSize)
                .contentShape(Circle())
                .weekplanGlass(in: Circle(), fallback: Theme.todaySolidControl)
        }
        .accessibilityLabel(label)
        .accessibilityShowsLargeContentViewer { Label(label, systemImage: systemImage) }
    }
}

/// The cobalt bleed at the top of Today. It fades flat into black.
struct TodayBleed: View {
    var height: CGFloat = 375
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let blue = contrast == .increased ? Theme.strongDayBlue : Theme.dayBlue
        let stops: [(Double, Double)] = [(0.12, 1), (0.21, 0.88), (0.30, 0.78), (0.41, 0.60), (0.52, 0.42),
                                         (0.63, 0.28), (0.74, 0.16), (0.82, 0.085), (0.90, 0.04),
                                         (0.96, 0.012), (1, 0)]
        ZStack(alignment: .top) {
            let gradient: [Gradient.Stop] = [Gradient.Stop(color: Color(red: 10 / 255, green: 99 / 255, blue: 1), location: 0)]
                + stops.map { Gradient.Stop(color: blue.opacity($0.1), location: CGFloat($0.0)) }
            LinearGradient(stops: gradient, startPoint: .top, endPoint: .bottom)
            EllipticalGradient(colors: [Color(red: 120 / 255, green: 176 / 255, blue: 1).opacity(0.16), .clear],
                               center: .top, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(height: height * 0.68)
                .scaleEffect(x: 1.4, y: 1, anchor: .top)
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The pinned band once Today scrolls: solid cobalt from the top of the screen to just below the top row,
/// ending in a short soft edge. Cards scroll beneath it; no blue shows below it.
struct TodayCompactBand: View {
    let height: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let blue = contrast == .increased ? Theme.strongDayBlue : Theme.dayBlue
        let edge: CGFloat = 4
        VStack(spacing: 0) {
            Rectangle().fill(blue).frame(height: height)
            LinearGradient(colors: [blue, blue.opacity(0)], startPoint: .top, endPoint: .bottom)
                .frame(height: edge)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
/// Content scrolls under the dock; a dark fade down to the bottom edge of the screen keeps the dock readable
/// and the rows under it unreadable.
struct TodayDockScrim: View {
    /// 162 pt above the bottom safe area, plus the safe area itself.
    var height: CGFloat = 162
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let solid: [Gradient.Stop] = [Gradient.Stop(color: .clear, location: 0),
                                      Gradient.Stop(color: Color.black.opacity(0.85), location: 0.6),
                                      Gradient.Stop(color: Color.black.opacity(0.92), location: 1)]
        let soft: [Gradient.Stop] = [Gradient.Stop(color: .clear, location: 0),
                                     Gradient.Stop(color: Color.black.opacity(0.22), location: 0.3),
                                     Gradient.Stop(color: Color.black.opacity(0.5), location: 0.55),
                                     Gradient.Stop(color: Color.black.opacity(0.75), location: 0.75),
                                     Gradient.Stop(color: Color.black.opacity(0.85), location: 1)]
        LinearGradient(stops: reduceTransparency ? solid : soft, startPoint: .top, endPoint: .bottom)
            .frame(height: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#if DEBUG
/// Test only: the UIKit scroll view behind Today, and every content size and inset it has had, so a UI test can
/// compare the range UIKit scrolls with the content SwiftUI lays out.
final class TodayScrollRecorder: ObservableObject {
    @Published var uikit = "UIKit not attached"
    private weak var scrollView: UIScrollView?
    private var observations: [NSKeyValueObservation] = []
    private var history: [String] = []
    private let start = Date()

    func update() {
        if scrollView == nil {
            let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            if let found = windows.lazy.compactMap({ Self.verticalScrollView(in: $0) }).first {
                scrollView = found
                observations = [
                    found.observe(\.contentSize) { [weak self] _, _ in DispatchQueue.main.async { self?.update() } },
                    found.observe(\.contentInset) { [weak self] _, _ in DispatchQueue.main.async { self?.update() } },
                    found.observe(\.bounds) { [weak self] _, _ in DispatchQueue.main.async { self?.update() } }
                ]
            }
        }
        guard let scroll = scrollView else { return }
        let entry = String(format: "size %.1f inset %.1f/%.1f adjusted %.1f/%.1f height %.1f",
                           scroll.contentSize.height, scroll.contentInset.top, scroll.contentInset.bottom,
                           scroll.adjustedContentInset.top, scroll.adjustedContentInset.bottom, scroll.bounds.height)
        if history.last?.hasSuffix(entry) != true {
            history.append(String(format: "%.1fs ", Date().timeIntervalSince(start)) + entry)
            if history.count > 30 { history.removeFirst() }
        }
        let maximum = scroll.contentSize.height + scroll.adjustedContentInset.bottom - scroll.bounds.height
        uikit = String(format: "UIKit offset %.1f of %.1f; ", scroll.contentOffset.y, maximum)
            + history.joined(separator: " | ")
    }

    private static func verticalScrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView, scroll.bounds.height > 500, scroll.contentSize.height > scroll.bounds.height {
            return scroll
        }
        for subview in view.subviews {
            if let found = verticalScrollView(in: subview) { return found }
        }
        return nil
    }
}

/// Test only: with `--probe-scroll`, the Today scroll view's geometry is readable as an accessibility value,
/// so a UI test can tell a list that ends early from a swipe that did not scroll.
struct TodayScrollProbe: ViewModifier {
    @State private var geometry = ""
    @StateObject private var recorder = TodayScrollRecorder()

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            if ProcessInfo.processInfo.arguments.contains("--probe-scroll") {
                content
                    .onScrollGeometryChange(for: String.self) { scroll in
                        String(format: "offset %.1f, content %.1f, container %.1f, insets %.1f/%.1f",
                               scroll.contentOffset.y, scroll.contentSize.height, scroll.containerSize.height,
                               scroll.contentInsets.top, scroll.contentInsets.bottom)
                    } action: { _, value in
                        geometry = value
                        recorder.update()
                    }
                    .overlay(alignment: .topLeading) {
                        Color.clear
                            .frame(width: 1, height: 1)
                            .accessibilityElement()
                            .accessibilityLabel("Scroll geometry")
                            .accessibilityValue("SwiftUI \(geometry); \(recorder.uikit)")
                            .accessibilityIdentifier("plan.scrollGeometry")
                    }
            } else {
                content
            }
        } else {
            content
        }
    }
}
#endif

struct TodayWeekDay: Identifiable {
    let date: Date
    let planned: Int
    let isToday: Bool
    let isSelected: Bool
    var id: Date { date }
}

/// The week strip sits straight on the header: no panel, a rounded square on the selected day only,
/// brighter numbers on busy days and dimmer numbers on empty ones. No dots or lines.
/// Monday and Sunday line up with the cards' edges.
struct TodayWeekStrip: View {
    let days: [TodayWeekDay]
    var slim = false
    let select: (Date) -> Void

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let height = slim ? TodayMetrics.slimStripHeight : TodayMetrics.stripHeight
        HStack(spacing: 3.75) {
            ForEach(days) { day in
                Button { select(day.date) } label: { tile(day) }
                    .buttonStyle(TodayPressStyle(scale: 0.92))
                    .accessibilityLabel(spoken(day))
                    .accessibilityValue(day.planned == 1 ? "1 scheduled task" : "\(day.planned) scheduled tasks")
                    .accessibilityAddTraits(day.isSelected ? .isSelected : [])
                    .accessibilityIdentifier("plan.date.\(Calendar(identifier: .gregorian).component(.weekday, from: day.date))")
                    .accessibilityShowsLargeContentViewer {
                        Text(day.date, format: .dateTime.weekday(.abbreviated).day())
                    }
            }
        }
        .padding(.vertical, 5)
        .frame(height: height)
        .accessibilityElement(children: .contain)
    }
    private func spoken(_ day: TodayWeekDay) -> String {
        let date = day.date.formatted(date: .complete, time: .omitted)
        return day.isToday ? "Today, \(date)" : date
    }

    private func tile(_ day: TodayWeekDay) -> some View {
        let letterSize: CGFloat = slim ? 13 : 14.4
        let numberSize: CGFloat = slim ? 14.4 : 15.6
        let color: Color
        let weight: Font.Weight
        if day.isSelected {
            color = .white
            weight = .semibold
        } else if day.isToday {
            color = Theme.nextBlue
            weight = .semibold
        } else if day.planned >= 6 {
            color = .white
            weight = .semibold
        } else if day.planned == 0 {
            // 0.64 keeps the empty day at 4.5:1 on the bleed.
            color = .white.opacity(0.64)
            weight = .medium
        } else {
            color = .white.opacity(0.74)
            weight = .medium
        }
        let letterColor: Color = day.isSelected ? .white : (day.isToday ? Theme.nextBlue : .white.opacity(0.74))
        return VStack(spacing: slim ? 1.5 : 2.5) {
            Text(day.date, format: .dateTime.weekday(.narrow))
                .font(.system(size: letterSize, weight: day.isSelected || day.isToday ? .semibold : .medium))
                .foregroundStyle(letterColor)
            Text(day.date, format: .dateTime.day())
                .font(.system(size: numberSize, weight: weight))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if day.isSelected {
                RoundedRectangle(cornerRadius: slim ? 11 : 12.5, style: .continuous)
                    .fill(.white.opacity(contrast == .increased ? 0.28 : 0.13))
            }
        }
        .contentShape(Rectangle())
        .dynamicTypeSize(...DynamicTypeSize.large)
    }
}

/// Words of the greeting: quiet words, strong counts with a glyph, and the red overdue count.
enum GreetingPiece {
    case quiet(String)
    case strong(String, symbol: String? = nil)
    case overdue(String)
    case lineBreak
}

enum TodayText {
    static func greeting(_ pieces: [GreetingPiece], wraps: Bool) -> Text {
        pieces.reduce(Text(verbatim: "")) { text, piece in
            switch piece {
            case .quiet(let words):
                return text + Text(verbatim: words).foregroundStyle(Theme.todayDim)
            case .strong(let words, let symbol):
                let glyph = symbol.map { Text(Image(systemName: $0)).foregroundStyle(.white) + Text(verbatim: "\u{2009}") }
                return text + (glyph ?? Text(verbatim: "")) + Text(verbatim: words).foregroundStyle(.white)
            case .overdue(let words):
                return text + Text(verbatim: words).foregroundStyle(Theme.overdueRed)
            case .lineBreak:
                return text + Text(verbatim: wraps ? " " : "\n")
            }
        }
    }

    static func plain(_ pieces: [GreetingPiece]) -> String {
        pieces.map { piece in
            switch piece {
            case .quiet(let words), .strong(let words, _), .overdue(let words): return words
            case .lineBreak: return " "
            }
        }
        .joined()
        .replacingOccurrences(of: "  ", with: " ")
    }

    /// "in 18 min", "in 1 hr 33 min", "in 2 hr".
    static func startsIn(_ minutes: Int) -> String {
        let minutes = max(1, minutes)
        if minutes < 60 { return "in \(minutes) min" }
        let hours = minutes / 60, rest = minutes % 60
        return rest == 0 ? "in \(hours) hr" : "in \(hours) hr \(rest) min"
    }

    static func spokenStartsIn(_ minutes: Int) -> String {
        let minutes = max(1, minutes)
        let format = DateComponentsFormatter()
        format.unitsStyle = .full
        format.allowedUnits = minutes < 60 ? [.minute] : [.hour, .minute]
        return "in " + (format.string(from: TimeInterval(minutes * 60)) ?? "\(minutes) minutes")
    }

    static func spelled(_ number: Int) -> String {
        guard (0...10).contains(number) else { return "\(number)" }
        let format = NumberFormatter()
        format.numberStyle = .spellOut
        return format.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}
