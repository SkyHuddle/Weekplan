import SwiftData
import SwiftUI

@Model
final class Entry {
    var key: UUID
    var kindName: String
    var title: String
    var note: String
    var categoryName: String
    var plannedDay: Date?
    // The civil day the person explicitly chose this occurrence for.
    var priorityDay: Int?
    var minutes: Int?
    var deadline: Date?
    var completed: Bool
    var completedAt: Date?
    var archivedAt: Date?
    var repeatRule: String?
    var seriesKey: UUID?
    var nextOccurrenceKey: UUID?
    var created: Date
    var sourceIdea: UUID?
    var tagKeys: [UUID] = []
    var tagEdits: [String: String] = [:]

    func updateTags(_ names: [UUID], revision: String = UUID().uuidString) {
        for key in Set(tagKeys).symmetricDifference(names) {
            tagEdits[key.uuidString] = revision
        }
        tagKeys = names
    }

    var kind: EntryKind { EntryKind(rawValue: kindName) ?? .plan }
    var category: Category { Category(rawValue: categoryName) ?? .projects }

    func isDailyPriority(calendar: Calendar) -> Bool {
        guard kind == .plan, let priorityDay, let plannedDay else { return false }
        return RoutineDay(plannedDay, calendar: calendar).rawValue == priorityDay
    }

    init(_ title: String, kind: EntryKind = .plan, day: Date? = nil, minutes: Int? = nil,
         note: String = "", category: Category = .projects, sourceIdea: UUID? = nil) {
        self.key = UUID()
        self.kindName = kind.rawValue
        self.title = title
        self.plannedDay = day
        self.minutes = minutes
        self.note = note
        self.categoryName = category.rawValue
        self.sourceIdea = sourceIdea
        self.completed = false
        self.created = .now
    }
}

enum DailyPriorities {
    static let limit = 3

    static func others(on day: Date, for entry: Entry, among entries: [Entry], calendar: Calendar) -> [Entry] {
        let key = RoutineDay(day, calendar: calendar).rawValue
        return entries.filter {
            $0.key != entry.key && $0.priorityDay == key && $0.isDailyPriority(calendar: calendar)
        }
    }

    // The editor calls this before saving its other edits in the same transaction.
    static func assign(_ selected: Bool, to entry: Entry, on day: Date?, replacing otherKey: UUID?,
                       context: ModelContext, calendar: Calendar) throws {
        guard selected, let day, entry.kind == .plan else {
            entry.priorityDay = nil
            return
        }
        let dayKey: Int? = RoutineDay(day, calendar: calendar).rawValue
        let matching = try context.fetch(FetchDescriptor<Entry>(predicate: #Predicate<Entry> { $0.priorityDay == dayKey }))
        let otherPriorities = others(on: day, for: entry, among: matching, calendar: calendar)
        if otherPriorities.count >= limit {
            guard otherPriorities.count == limit, let replacement = otherPriorities.first(where: { $0.key == otherKey })
            else { throw SelectionError.dayIsFull }
            replacement.priorityDay = nil
        }
        entry.priorityDay = dayKey
    }

    // Undo can restore a prior selection only while its original day still has room.
    static func restore(_ savedDay: Int?, to entry: Entry, among entries: [Entry], calendar: Calendar) {
        guard let savedDay, let day = entry.plannedDay, RoutineDay(day, calendar: calendar).rawValue == savedDay,
              others(on: day, for: entry, among: entries, calendar: calendar).count < limit else {
            entry.priorityDay = nil
            return
        }
        entry.priorityDay = savedDay
    }

    enum SelectionError: Error { case dayIsFull }
}

@main
struct WeekplanApp: App {
    private let demo = ProcessInfo.processInfo.arguments.contains("--demo")

    var body: some Scene {
        WindowGroup {
            WeekplanScreen(demo: demo)
                .tint(.white)
                .preferredColorScheme(.dark)
                #if DEBUG
                // Screenshots of the Reduce Transparency fallback without changing simulator settings.
                .environment(\.weekplanSolidGlass, demo && ProcessInfo.processInfo.arguments.contains("--preview-solid-glass"))
                #endif
        }
        .modelContainer(for: [Entry.self, WeekTag.self, CaptureBatch.self, ReviewSession.self,
                              RoutineDefinition.self, RoutineRevision.self, RoutineOccurrenceRecord.self,
                              PlanningPreference.self, TypeMemory.self], inMemory: demo)
    }
}

enum Theme {
    static let background = Color("WeekplanBackground")
    static let surface = Color(white: 41.0 / 255)
    static let raised = Color(white: 53.0 / 255)
    static let dayBlue = Color(red: 8.0 / 255, green: 95.0 / 255, blue: 246.0 / 255)
    static let strongDayBlue = Color(red: 7.0 / 255, green: 71.0 / 255, blue: 179.0 / 255)
    static let ink = Color(white: 0.055)
    static let red = Color(red: 1, green: 59 / 255, blue: 48 / 255)
    static let muted = Color.white.opacity(0.64)
    static let quiet = Color.white.opacity(0.48)
    static let line = Color.white.opacity(0.10)
    static let rowTitle = Font.subheadline.weight(.semibold)
    static let rowMetadata = Font.footnote

    // Today: three surface levels. The page, a card on it, and a control inside a card.
    static let todayCanvas = Color.black
    static let todayCard = Color(red: 20 / 255, green: 20 / 255, blue: 22 / 255)
    static let todayControl = Color(red: 33 / 255, green: 33 / 255, blue: 36 / 255)
    static let todaySolidControl = Color(red: 28 / 255, green: 28 / 255, blue: 31 / 255)
    static let nextBlue = Color(red: 127 / 255, green: 178 / 255, blue: 1)
    static let overdueRed = Color(red: 1, green: 69 / 255, blue: 58 / 255)
    static let todayDim = Color.white.opacity(0.62)

    /// The typeface of the date line on Today, and nothing else. Archivo ExtraBold at width 112;
    /// the system bold face is used when the bundled font cannot be loaded.
    static func dateTitle(size: CGFloat) -> Font {
        DisplayFace.archivo(weight: 800, width: 112, size: size) ?? .system(size: size, weight: .bold)
    }
}

struct Pebble: View {
    enum Expression {
        case resting, listening, reading, ready

        var reflectionStrength: Float {
            switch self {
            case .resting: 0.62
            case .listening: 1
            case .reading: 0.40
            case .ready: 0.72
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var width: CGFloat = 22
    var expression: Expression = .resting
    var gaze: CGFloat = 0
    var openness: CGFloat = 1
    var tension: CGFloat = 0
    var lean: CGFloat = 0
    var surfacePhase: CGFloat = 0

    var body: some View {
        let hasSurfaceDetail = width >= 72
        let eyeHeight = width * 0.169
        let focus: CGFloat = expression == .reading ? 0.047 : 0
        let eyeScale: CGFloat = expression == .reading ? 0.52 : expression == .ready ? 0.78 : 1
        let eyeGlow: CGFloat = hasSurfaceDetail ? width * 0.032 : (width > 30 ? width * 0.048 : 0)
        let phase = expression == .listening && !reduceMotion ? surfacePhase : 0

        ZStack {
            PebbleGlassShell(width: width, tension: reduceMotion ? 0 : tension, lean: reduceMotion ? 0 : lean,
                             reflectionStrength: hasSurfaceDetail ? expression.reflectionStrength : 0,
                             reflectionPhase: phase, reflectionLift: expression == .reading ? -0.065 : 0)
                .offset(x: width * 0.011)

            HStack(spacing: width * 0.148) {
                ForEach(0..<2) { index in
                    Capsule()
                        .fill(
                            LinearGradient(colors: [.white, Color(red: 0.73, green: 0.97, blue: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: width * 0.073, height: eyeHeight)
                        .scaleEffect(x: 1, y: (reduceMotion ? 1 : openness) * eyeScale)
                        .rotationEffect(.degrees(expression == .ready ? (index == 0 ? -7 : 7) : 0))
                        .shadow(color: Color(red: 115 / 255, green: 230 / 255, blue: 1)
                            .opacity(hasSurfaceDetail ? 0.58 : 0.82), radius: eyeGlow)
                }
            }
            .offset(x: (reduceMotion ? 0 : gaze) + width * focus,
                    y: expression == .ready ? -width * 0.035 : -width * 0.005)
        }
        .frame(width: width, height: width * 0.854)
        .accessibilityHidden(true)
    }
}

private struct PebbleGlassShell: View, Animatable {
    let width: CGFloat
    var tension: CGFloat
    var lean: CGFloat
    let reflectionStrength: Float
    let reflectionPhase: CGFloat
    let reflectionLift: Float

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(tension, lean) }
        set {
            tension = newValue.first
            lean = newValue.second
        }
    }

    var body: some View {
        Image("PebbleShell")
            .resizable()
            .interpolation(.high)
            .frame(width: width * 1.356, height: width * 1.017)
            .colorEffect(
                ShaderLibrary.pebbleSurface(
                    .boundingRect,
                    .float(Float(width)),
                    .float(Float(reflectionPhase)),
                    .float(reflectionStrength),
                    .float(reflectionLift)
                ),
                isEnabled: reflectionStrength > 0
            )
            .padding(width * 0.18)
            .distortionEffect(
                ShaderLibrary.pebbleMorph(
                    .boundingRect,
                    .float(Float(width)),
                    .float(Float(tension)),
                    .float(Float(lean))
                ),
                maxSampleOffset: CGSize(width: width * 0.29, height: width * 0.16),
                isEnabled: tension != 0 || lean != 0
            )
    }
}

struct WeekplanGlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing, content: content)
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

extension View {
    func weekplanSuccessEdge(at date: Date?, radius: CGFloat) -> some View {
        overlay {
            if let date {
                WeekplanSuccessEdge(start: date, radius: radius)
                    .id(date)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    func weekplanGlass<S: Shape>(
        in shape: S,
        interactive: Bool = true,
        fallback: Color = Theme.raised,
        tint: Color? = nil
    ) -> some View {
        modifier(WeekplanGlassEffect(shape: shape, interactive: interactive, fallback: fallback, tint: tint))
    }
}

private struct WeekplanSuccessEdge: View {
    let start: Date
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private let duration = 0.64
    private var quiet: Bool { reduceMotion || reduceTransparency || contrast == .increased }

    var body: some View {
        // Absolute dates prevent a pulse from replaying when Review scrolls back into view.
        let frames = quiet ? 1 : 20
        let dates = (0...frames).map { start.addingTimeInterval(duration * Double($0) / Double(frames)) }
        TimelineView(.explicit(dates)) { frame in
            let progress = max(0, frame.date.timeIntervalSince(start) / duration)
            if progress < 0.999 {
                let edge = RoundedRectangle(cornerRadius: radius, style: .continuous)
                if quiet {
                    edge.strokeBorder(Color(white: 0.67), lineWidth: 1)
                } else {
                    let light = LinearGradient(colors: [Color(red: 0.26, green: 0.50, blue: 0.96),
                                                        Color(red: 0.57, green: 0.56, blue: 1),
                                                        Color(red: 0.19, green: 0.35, blue: 0.68)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    let bloom = sin(.pi * min(1, progress / 0.65))
                    let rim = min(1, progress / 0.28) * min(1, (1 - progress) / 0.58)
                    ZStack {
                        // The light first gathers at the lower edge, then resolves into a thin rim.
                        edge.fill(.linearGradient(colors: [.clear, .blue.opacity(0.23 * bloom)],
                                                  startPoint: UnitPoint(x: 0.5, y: 0.78), endPoint: .bottom))
                        edge.strokeBorder(light, lineWidth: 5).blur(radius: 2.5).opacity(0.34 * rim)
                        edge.strokeBorder(light, lineWidth: 1).opacity(0.86 * rim)
                    }
                    .clipShape(edge)
                }
            }
        }
    }
}

private struct WeekplanGlassEffect<S: Shape>: ViewModifier {
    let shape: S
    let interactive: Bool
    let fallback: Color
    let tint: Color?

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.weekplanSolidGlass) private var forcedSolid

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *), !reduceTransparency, !forcedSolid, contrast == .standard {
            let material = tint.map { Glass.regular.tint($0) } ?? Glass.regular
            content.glassEffect(material.interactive(interactive), in: shape)
        } else {
            solid(content)
        }
        #else
        solid(content)
        #endif
    }

    private func solid(_ content: Content) -> some View {
        content.background(fallback, in: shape)
            .overlay {
                shape.stroke(.white.opacity(contrast == .increased ? 0.36 : 0.13))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

struct CompletionMark: View {
    let completed: Bool

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let vividGreen = Color(red: 18 / 255, green: 215 / 255, blue: 121 / 255)
    private let contrastGreen = Color(red: 0, green: 112 / 255, blue: 65 / 255)

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let check = Path { path in
            path.move(to: CGPoint(x: 5.8, y: 12.4))
            path.addLine(to: CGPoint(x: 10.1, y: 16.5))
            path.addLine(to: CGPoint(x: 18.3, y: 7.5))
        }
        ZStack {
            if completed {
                shape.fill(contrast == .increased ? contrastGreen : vividGreen)
            } else {
                shape.strokeBorder(contrast == .increased ? Color.white : Theme.muted,
                                   lineWidth: contrast == .increased ? 2 : 1.5)
            }
            ZStack {
                check.stroke(contrastGreen, style: StrokeStyle(lineWidth: 4.0, lineCap: .round, lineJoin: .round))
                check.stroke(.white, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
            }
            .scaleEffect(completed ? 1 : 0.72)
            .animation(reduceMotion ? nil : .spring(duration: 0.24, bounce: 0.18), value: completed)
            .opacity(completed ? 1 : 0)
        }
        .frame(width: 24, height: 24)
        .transaction { $0.animation = nil }
        .accessibilityHidden(true)
    }
}

struct Line: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 0.5).accessibilityHidden(true) }
}
