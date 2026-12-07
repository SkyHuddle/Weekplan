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
    static let blue = Color(red: 0, green: 180 / 255, blue: 237 / 255)
    static let time = Color(red: 115 / 255, green: 230 / 255, blue: 1)
    static let ink = Color(red: 4 / 255, green: 16 / 255, blue: 24 / 255)
    static let red = Color(red: 1, green: 59 / 255, blue: 48 / 255)
    static let muted = Color.white.opacity(0.64)
    static let quiet = Color.white.opacity(0.48)
    static let line = Color.white.opacity(0.10)
}

struct Pebble: View {
    var width: CGFloat = 22

    var body: some View {
        Capsule()
            .fill(Color(red: 10 / 255, green: 126 / 255, blue: 184 / 255))
            .overlay { Capsule().strokeBorder(.white, lineWidth: width > 30 ? 2 : 1.5) }
            .overlay {
                HStack(spacing: width * 0.13) {
                    ForEach(0..<2) { _ in
                        Capsule().fill(.white).frame(width: width * 0.065, height: width * 0.15)
                    }
                }
            }
            .frame(width: width, height: width * 0.81)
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
                Color(red: 28 / 255, green: 31 / 255, blue: 38 / 255),
                in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
    }
}

struct Line: View {
    var body: some View { Rectangle().fill(Theme.line).frame(height: 0.5).accessibilityHidden(true) }
}
