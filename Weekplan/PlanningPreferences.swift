import Foundation
import SwiftData
import SwiftUI

enum PlanningPreferenceKind: String, CaseIterable, Identifiable {
    case timing, lighterWeekends, weeklyReset

    var id: Self { self }

    var title: String {
        switch self {
        case .timing: return "Preferred time of day"
        case .lighterWeekends: return "Keep weekends lighter"
        case .weeklyReset: return "Weekly reset day"
        }
    }

    var symbol: String {
        switch self {
        case .timing: return "clock"
        case .lighterWeekends: return "calendar"
        case .weeklyReset: return "arrow.clockwise"
        }
    }
}

enum PlanningWeekday: Int, CaseIterable, Identifiable {
    case monday = 2, tuesday, wednesday, thursday, friday, saturday, sunday = 1

    var id: Self { self }

    var title: String {
        Calendar.current.weekdaySymbols[rawValue - 1]
    }
}

struct PlanningPreferenceDraft: Equatable {
    var kind: PlanningPreferenceKind = .timing
    var time: RoutineDaypart = .afternoon
    var weekday: PlanningWeekday = .sunday
    var activity = ""
    var tagKey: UUID?

    var normalized: Self {
        switch kind {
        case .timing:
            return Self(kind: kind, time: time, activity: activity.split(whereSeparator: \.isWhitespace)
                .joined(separator: " "), tagKey: tagKey)
        case .lighterWeekends:
            return Self(kind: kind, tagKey: tagKey)
        case .weeklyReset:
            return Self(kind: kind, weekday: weekday)
        }
    }

    fileprivate func coversSameScope(as other: Self) -> Bool {
        kind == other.kind && tagKey == other.tagKey && tagKeyForActivity == other.tagKeyForActivity
    }

    private var tagKeyForActivity: String {
        activity.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    }
}

/// Each row is a preference the person explicitly saved.
@Model
final class PlanningPreference {
    var key: UUID
    var kindValue: String
    var timeValue: String?
    var weekdayValue: Int?
    var activity: String?
    var scopeTagKey: UUID?
    var source: String
    var revisedAt: Date
    var revision: UUID

    fileprivate init(_ draft: PlanningPreferenceDraft, now: Date) {
        key = UUID()
        kindValue = draft.kind.rawValue
        timeValue = draft.kind == .timing ? draft.time.rawValue : nil
        weekdayValue = draft.kind == .weeklyReset ? draft.weekday.rawValue : nil
        activity = draft.activity.isEmpty ? nil : draft.activity
        scopeTagKey = draft.tagKey
        source = "settings"
        revisedAt = now
        revision = UUID()
    }

    var draft: PlanningPreferenceDraft? {
        guard let kind = PlanningPreferenceKind(rawValue: kindValue) else { return nil }
        switch kind {
        case .timing:
            guard let timeValue, let time = RoutineDaypart(rawValue: timeValue) else { return nil }
            return PlanningPreferenceDraft(kind: kind, time: time, activity: activity ?? "", tagKey: scopeTagKey)
        case .lighterWeekends:
            return PlanningPreferenceDraft(kind: kind, tagKey: scopeTagKey)
        case .weeklyReset:
            guard let weekdayValue, let weekday = PlanningWeekday(rawValue: weekdayValue) else { return nil }
            return PlanningPreferenceDraft(kind: kind, weekday: weekday)
        }
    }

    fileprivate func update(_ draft: PlanningPreferenceDraft, now: Date) {
        kindValue = draft.kind.rawValue
        timeValue = draft.kind == .timing ? draft.time.rawValue : nil
        weekdayValue = draft.kind == .weeklyReset ? draft.weekday.rawValue : nil
        activity = draft.activity.isEmpty ? nil : draft.activity
        scopeTagKey = draft.tagKey
        source = "settings"
        revisedAt = now
        revision = UUID()
    }
}

@MainActor
struct PlanningPreferenceStore {
    let context: ModelContext

    @discardableResult
    func save(_ value: PlanningPreferenceDraft, editing key: UUID? = nil, now: Date = .now) throws -> PlanningPreference {
        let draft = value.normalized
        guard draft.activity.count <= 60 else {
            throw OrganizationError.note("Use 60 characters or fewer for the activity.")
        }
        let store = TagStore(context: context)
        if let tagKey = draft.tagKey, try store.index().tag(tagKey) == nil {
            throw OrganizationError.note("That tag was removed. Choose another tag or select All tags.")
        }

        let preferences = try context.fetch(FetchDescriptor<PlanningPreference>())
        let existing = key.flatMap { id in preferences.first { $0.key == id } }
        if key != nil && existing == nil {
            throw OrganizationError.note("This preference was removed. Add it again from Planning preferences.")
        }
        if preferences.contains(where: { preference in
            preference.key != key && preference.draft?.normalized.coversSameScope(as: draft) == true
        }) {
            throw OrganizationError.note("A preference already applies to this scope. Edit that preference from the list.")
        }
        if let existing, existing.draft == draft { return existing }

        return try store.transaction {
            if let existing {
                existing.update(draft, now: now)
                return existing
            }
            let preference = PlanningPreference(draft, now: now)
            context.insert(preference)
            return preference
        }
    }

    func remove(_ key: UUID) throws {
        let descriptor = FetchDescriptor<PlanningPreference>(predicate: #Predicate { $0.key == key })
        guard let preference = try context.fetch(descriptor).first else { return }
        try TagStore(context: context).transaction { context.delete(preference) }
    }
}

struct PlanningPreferencesScreen: View {
    @Query(sort: \PlanningPreference.revisedAt, order: .reverse) private var preferences: [PlanningPreference]
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]

    var body: some View {
        Form {
            Section {
                ForEach(preferences, id: \.key) { preference in
                    NavigationLink {
                        PlanningPreferenceEditor(preference: preference)
                    } label: {
                        preferenceRow(preference)
                    }
                }
                NavigationLink {
                    PlanningPreferenceEditor()
                } label: {
                    Label("Add preference", systemImage: "plus.circle")
                        .foregroundStyle(.white)
                }
            } footer: {
                Text("Save choices you want Weekplan to remember for future planning suggestions.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("Planning preferences")
        .navigationBarTitleDisplayMode(.inline)
        .tint(.white)
    }

    private func preferenceRow(_ preference: PlanningPreference) -> some View {
        let draft = preference.draft
        let details = scopeLabels(for: preference)
        return Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title(for: draft))
                    .foregroundStyle(.white)
                if !details.isEmpty {
                    Text(details)
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                }
            }
        } icon: {
            Image(systemName: draft?.kind.symbol ?? "slider.horizontal.3")
                .foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private func title(for draft: PlanningPreferenceDraft?) -> String {
        guard let draft else { return "Preference needs review" }
        switch draft.kind {
        case .timing: return "Prefer \(draft.time.rawValue.lowercased())"
        case .lighterWeekends: return draft.kind.title
        case .weeklyReset: return "Weekly reset · \(draft.weekday.title)"
        }
    }

    private func scopeLabels(for preference: PlanningPreference) -> String {
        let name = preference.scopeTagKey.map { key in
            tags.first { $0.key == key }?.name ?? "Unavailable tag"
        }
        return [preference.activity, name].compactMap { $0 }.joined(separator: " · ")
    }
}

private struct PlanningPreferenceEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \WeekTag.name) private var tags: [WeekTag]
    @State private var draft: PlanningPreferenceDraft
    @State private var issue: String?
    @State private var confirmingRemoval = false

    private let preferenceKey: UUID?

    init(preference: PlanningPreference? = nil) {
        preferenceKey = preference?.key
        _draft = State(initialValue: preference?.draft ?? PlanningPreferenceDraft())
    }

    var body: some View {
        Form {
            Section {
                Picker("Preference", selection: $draft.kind) {
                    ForEach(PlanningPreferenceKind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                switch draft.kind {
                case .timing:
                    Picker("Time of day", selection: $draft.time) {
                        ForEach(RoutineDaypart.allCases) { time in
                            Text(time.rawValue).tag(time)
                        }
                    }
                    TextField("Activity (optional)", text: $draft.activity, prompt: Text("e.g. Errands"))
                    tagPicker
                case .lighterWeekends:
                    tagPicker
                case .weeklyReset:
                    Picker("Day", selection: $draft.weekday) {
                        ForEach(PlanningWeekday.allCases) { weekday in
                            Text(weekday.title).tag(weekday)
                        }
                    }
                }
            }
            if let issue {
                Section {
                    Text(issue)
                        .font(.footnote)
                        .foregroundStyle(.white)
                }
            }
            if preferenceKey != nil {
                Section {
                    Button(role: .destructive) {
                        confirmingRemoval = true
                    } label: {
                        Label {
                            Text("Remove preference").foregroundStyle(.white)
                        } icon: {
                            Image(systemName: "trash").foregroundStyle(Theme.red)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(preferenceKey == nil ? "New preference" : "Edit preference")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
            }
        }
        .confirmationDialog("Remove this preference?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
            Button("Remove preference", role: .destructive, action: remove)
        }
        .tint(.white)
    }

    private var tagPicker: some View {
        Picker("Tag", selection: $draft.tagKey) {
            Text("All tags").tag(UUID?.none)
            if let selected = draft.tagKey, !tags.contains(where: { $0.key == selected }) {
                Text("Unavailable tag").tag(Optional(selected))
            }
            ForEach(tags, id: \.key) { tag in
                Text(tag.name).tag(Optional(tag.key))
            }
        }
    }

    private func save() {
        do {
            try PlanningPreferenceStore(context: context).save(draft, editing: preferenceKey)
            dismiss()
        } catch {
            issue = error.localizedDescription
        }
    }

    private func remove() {
        guard let preferenceKey else { return }
        do {
            try PlanningPreferenceStore(context: context).remove(preferenceKey)
            dismiss()
        } catch {
            issue = error.localizedDescription
        }
    }
}
