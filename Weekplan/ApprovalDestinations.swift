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

    var body: some View {
        Image(systemName: symbol)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(Theme.dayBlue, in: Circle())
            .position(x: arrived ? to.midX : from.midX, y: arrived ? to.midY : from.midY)
            .onAppear { withAnimation(TodayMotion.handoff(false)) { arrived = true } }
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
        Button(action: toggle) {
            HStack(spacing: 12) {
                Image(systemName: "tray")
                    .font(.body.weight(.medium))
                    .foregroundStyle(count == 0 ? Theme.muted : .white)
                    .frame(width: 34, height: 34)
                    .background(count == 0 ? Theme.raised : Theme.dayBlue, in: Circle())
                    .approvalMark(.added)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Added · \(count)").font(.subheadline.weight(.semibold))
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
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(Theme.todayCard, in: RoundedRectangle(cornerRadius: 19))
            .overlay {
                RoundedRectangle(cornerRadius: 19)
                    .strokeBorder(contrast == .increased ? .white : Theme.line, lineWidth: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
        .accessibilityLabel("Added · \(count)")
        .accessibilityValue(detail)
        .accessibilityHint(expanded ? "Hide saved items" : "Show saved items and Undo actions")
        .accessibilityIdentifier("review.added")
    }
}
