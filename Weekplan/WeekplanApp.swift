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
    var minutes: Int?
    var deadline: Date?
    var completed: Bool
    var created: Date
    var sourceIdea: UUID?

    var kind: EntryKind { EntryKind(rawValue: kindName) ?? .plan }
    var category: Category { Category(rawValue: categoryName) ?? .projects }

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

@main
struct WeekplanApp: App {
    private let demo = ProcessInfo.processInfo.arguments.contains("--demo")

    var body: some Scene {
        WindowGroup {
            WeekplanScreen(demo: demo)
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: Entry.self, inMemory: demo)
    }
}

enum Theme {
    static let background = Color(red: 16 / 255, green: 18 / 255, blue: 22 / 255)
    static let surface = Color(red: 25 / 255, green: 29 / 255, blue: 36 / 255)
    static let blue = Color(red: 0, green: 180 / 255, blue: 237 / 255)
    static let time = Color(red: 115 / 255, green: 230 / 255, blue: 1)
    static let ink = Color(red: 4 / 255, green: 16 / 255, blue: 24 / 255)
    static let red = Color(red: 1, green: 59 / 255, blue: 48 / 255)
    static let muted = Color.white.opacity(0.64)
    static let quiet = Color.white.opacity(0.48)
    static let line = Color.white.opacity(0.10)
}

struct Pebble: View {
    enum Expression { case resting, reading, ready }

    var width: CGFloat = 22
    var expression: Expression = .resting
    var gaze: CGFloat = 0
    var openness: CGFloat = 1

    var body: some View {
        let detailed = width > 30
        let outline = PebbleOutline()
        let eyeHeight = width * 0.18
        let focus: CGFloat = expression == .reading ? 0.048 : 0
        let eyeScale: CGFloat = expression == .reading ? 0.56 : expression == .ready ? 0.8 : 1

        ZStack {
            outline
                .fill(Color(red: 23 / 255, green: 100 / 255, blue: 172 / 255))
            outline
                .fill(Color(red: 27 / 255, green: 155 / 255, blue: 214 / 255))
                .padding(.bottom, detailed ? width * 0.045 : 0)
            outline
                .stroke(Color(red: 168 / 255, green: 232 / 255, blue: 1), lineWidth: detailed ? 1.5 : 1)

            if detailed {
                Capsule()
                    .fill(.white.opacity(0.65))
                    .frame(width: width * 0.15, height: 1.5)
                    .rotationEffect(.degrees(-24))
                    .offset(x: -width * 0.26, y: -width * 0.22)
            }

            HStack(spacing: width * 0.125) {
                ForEach(0..<2) { _ in
                    Capsule()
                        .fill(.white)
                        .frame(width: width * 0.061, height: eyeHeight)
                        .scaleEffect(x: 1, y: openness * eyeScale)
                }
            }
            .offset(x: gaze + width * focus, y: expression == .ready ? -width * 0.025 : 0)

            PebbleSmile()
                .stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: detailed ? 1.7 : 1.15, lineCap: .round))
                .frame(width: width * 0.12, height: width * 0.05)
                .opacity(expression == .ready ? 1 : 0)
                .offset(y: width * 0.13)
        }
        .frame(width: width, height: width * 0.79)
        .accessibilityHidden(true)
    }
}

private struct PebbleOutline: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        return Path { path in
            path.move(to: point(0.49, 0.02))
            path.addCurve(to: point(0.985, 0.47), control1: point(0.77, 0.005), control2: point(0.97, 0.175))
            path.addCurve(to: point(0.51, 0.98), control1: point(1, 0.78), control2: point(0.8, 0.97))
            path.addCurve(to: point(0.015, 0.54), control1: point(0.235, 1), control2: point(0.025, 0.81))
            path.addCurve(to: point(0.49, 0.02), control1: point(0, 0.25), control2: point(0.235, 0.05))
            path.closeSubpath()
        }
    }
}

private struct PebbleSmile: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addQuadCurve(
                to: CGPoint(x: rect.maxX, y: rect.minY),
                control: CGPoint(x: rect.midX, y: rect.maxY * 1.7)
            )
        }
    }
}

struct ActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .default, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
            .foregroundStyle(enabled ? Theme.ink : .white.opacity(0.35))
            .background(enabled ? Theme.blue.opacity(configuration.isPressed ? 0.8 : 1) :
                Theme.surface,
                in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
    }
}

struct Line: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 0.5).accessibilityHidden(true) }
}
