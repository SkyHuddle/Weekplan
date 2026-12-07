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
        let eyeHeight = width * 0.169
        let focus: CGFloat = expression == .reading ? 0.047 : 0
        let eyeScale: CGFloat = expression == .reading ? 0.52 : expression == .ready ? 0.78 : 1

        ZStack {
            // The transparent border leaves room for the soft rim light during motion.
            Image("PebbleShell")
                .resizable()
                .interpolation(.high)
                .frame(width: width * 1.356, height: width * 1.017)
                .offset(x: width * 0.011)

            HStack(spacing: width * 0.148) {
                ForEach(0..<2) { index in
                    Capsule()
                        .fill(
                            LinearGradient(colors: [.white, Color(red: 0.73, green: 0.97, blue: 1)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: width * 0.073, height: eyeHeight)
                        .scaleEffect(x: 1, y: openness * eyeScale)
                        .rotationEffect(.degrees(expression == .ready ? (index == 0 ? -7 : 7) : 0))
                        .shadow(color: Theme.time.opacity(0.82), radius: detailed ? width * 0.048 : 0)
                }
            }
            .offset(x: gaze + width * focus, y: expression == .ready ? -width * 0.035 : -width * 0.005)
        }
        .frame(width: width, height: width * 0.854)
        .accessibilityHidden(true)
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
