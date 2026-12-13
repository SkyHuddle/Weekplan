import SwiftUI

/// Only the mark travels. Both the row and the destination keep their hit targets.
struct ApprovalTransfer: Identifiable {
    let id = UUID()
    let draftID: UUID
    let symbol: String
}

enum ApprovalEndpoint: Hashable {
    case added
    case draft(UUID)
}

private struct ApprovalMarks: PreferenceKey {
    static var defaultValue: [ApprovalEndpoint: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [ApprovalEndpoint: Anchor<CGRect>],
                       nextValue: () -> [ApprovalEndpoint: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, last in last })
    }
}

extension View {
    func approvalMark(_ mark: ApprovalEndpoint) -> some View {
        anchorPreference(key: ApprovalMarks.self, value: .bounds) { [mark: $0] }
    }

    func approvalOverlay(_ transfer: ApprovalTransfer?, cancel: @escaping () -> Void) -> some View {
        overlayPreferenceValue(ApprovalMarks.self) { marks in
            if let transfer {
                GeometryReader { proxy in
                    if let source = marks[.draft(transfer.draftID)], let target = marks[.added],
                       let viewport = proxy.bounds(of: .scrollView),
                       viewport.contains(proxy[source]), viewport.contains(proxy[target]) {
                        TravelingApprovalMark(symbol: transfer.symbol, from: proxy[source], to: proxy[target])
                            .onChange(of: proxy.frame(in: .global).origin) { _, _ in cancel() }
                            .onChange(of: proxy[source]) { _, _ in cancel() }
                            .onChange(of: proxy[target]) { _, _ in cancel() }
                    }
                }
                .id(transfer.id)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .task {
                    // Also expire an offscreen transfer so scrolling cannot replay it.
                    do { try await Task.sleep(for: .milliseconds(250)) }
                    catch { return }
                    cancel()
                }
            }
        }
    }
}

private struct TravelingApprovalMark: View {
    let symbol: String
    let from: CGRect
    let to: CGRect
    @State private var arrived = false
    @Environment(\.dayseraContrast) private var contrast

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(Theme.dayBlue, in: Circle())
            .overlay { Circle().strokeBorder(.white.opacity(contrast == .increased ? 1 : 0.25), lineWidth: 1) }
            .position(x: arrived ? to.midX : from.midX, y: arrived ? to.midY : from.midY)
            .onAppear { withAnimation(TodayMotion.handoff(false)) { arrived = true } }
    }
}

/// Shared column widths keep the row mark directly below the destination tray.
struct ReviewCard: View {
    static let inset: CGFloat = 12
    static let icon: CGFloat = 34
    static let gap: CGFloat = 10
    static let textInset = icon + gap
    @Environment(\.dayseraContrast) private var contrast

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 19, style: .continuous)
        shape.fill(Theme.todayCard)
            .overlay { shape.strokeBorder(contrast == .increased ? .white : Theme.line, lineWidth: 1) }
            .allowsHitTesting(false)
    }
}

struct ReviewKindMark: View {
    let symbol: String
    let saved: Bool
    @Environment(\.dayseraContrast) private var contrast

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(contrast == .increased ? .white : saved ? Theme.nextBlue : Theme.muted)
            .frame(width: ReviewCard.icon, height: ReviewCard.icon)
            .accessibilityHidden(true)
    }
}

struct AddedSummary: View {
    let count: Int
    let detail: String
    let expanded: Bool
    let toggle: () -> Void
    @Environment(\.dayseraReduceMotion) private var reduceMotion
    @Environment(\.dayseraContrast) private var contrast

    var body: some View {
        ZStack {
            if count == 0 {
                // Keep the empty destination readable without advertising a disabled action.
                summary
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("review.added")
            } else {
                Button(action: toggle) { summary }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Added · \(count)")
                    .accessibilityValue(detail)
                    .accessibilityHint(expanded ? "Hide saved items" : "Show saved items and Undo actions")
                    .accessibilityIdentifier("review.added")
            }
        }
        .animation(reduceMotion ? TodayMotion.handoff(true) : nil, value: count == 0)
    }

    private var summary: some View {
        HStack(spacing: ReviewCard.gap) {
            Image(systemName: "tray")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(count == 0 && contrast != .increased ? Theme.muted : .white)
                .frame(width: ReviewCard.icon, height: ReviewCard.icon)
                .accessibilityHidden(true)
                .background(count == 0 ? Theme.raised : Theme.dayBlue, in: Circle())
                .approvalMark(.added)
            VStack(alignment: .leading, spacing: 3) {
                Text("Added · \(count)").font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(contrast == .increased ? .white : Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .contentTransition(.opacity)
            .animation(reduceMotion ? TodayMotion.handoff(true) : nil, value: count)
            Spacer(minLength: 0)
            Image(systemName: expanded ? "chevron.up" : "chevron.down")
                .font(.caption.weight(.semibold))
                .opacity(count == 0 ? 0 : 1)
        }
        .padding(ReviewCard.inset)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .background(ReviewCard())
        .contentShape(Rectangle())
    }
}
