import SwiftUI

/// 검색창 왼쪽 아이콘 자리에서 위로 펼쳐지는 세로 탭 선택기.
/// 길게 눌러 펼친 뒤 손을 떼는 순간에만 탭을 전환한다.
struct SearchTabSelector: View {
    @Binding var scope: AmiiboSearchScope
    let showSettings: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var press: Press?
    @Namespace private var coordinates

    private struct Press {
        private(set) var location: CGPoint?

        mutating func track(_ drag: DragGesture.Value) {
            // 처음 5pt의 손떨림은 무시하되, 이동을 시작한 뒤에는 출발점으로 돌아와도 계속 추적한다.
            let delta = drag.translation
            guard location != nil || hypot(delta.width, delta.height) >= 5 else { return }
            location = drag.location
        }
    }

    private enum Tab: Int, CaseIterable {
        case favourites, library, settings

        var item: MainTabItem {
            switch self {
            case .favourites: .favourites
            case .library: .games
            case .settings: .settings
            }
        }
    }

    nonisolated static let diameter: CGFloat = 48
    private let row = Self.diameter
    private let inset: CGFloat = 4
    private var lastPosition: CGFloat { row * CGFloat(Tab.allCases.count - 1) }
    private var height: CGFloat { lastPosition + row + 2 * inset }
    private var selected: Tab { scope == .favourites ? .favourites : .library }
    private var expanded: Bool { press != nil }

    // 펼쳐져도 원점이 움직이지 않도록 아래쪽 끝을 기준으로 위치를 계산한다.
    private func position(_ point: CGPoint) -> CGFloat? {
        let fromBottom = point.y - Self.diameter
        guard abs(point.x - Self.diameter / 2) < 54, (-height...24).contains(fromBottom) else { return nil }
        return min(lastPosition, max(0, fromBottom + height - inset - row / 2))
    }

    private var indicator: CGFloat {
        press?.location.flatMap(position) ?? CGFloat(selected.rawValue) * row
    }

    private func tab(at position: CGFloat) -> Tab? {
        Tab(rawValue: Int((position / row).rounded()))
    }

    private func select(_ tab: Tab) {
        switch tab {
        case .favourites: scope = .favourites
        case .library: scope = .library
        case .settings: showSettings()
        }
    }

    var body: some View {
        let highlighted = tab(at: indicator)
        ZStack {
            if expanded {
                VStack(spacing: 0) {
                    ForEach(Tab.allCases, id: \.self) { tab in
                        segment(tab, highlighted: tab == highlighted)
                    }
                }
                .background(alignment: .top) {
                    Capsule()
                        .fill(Color.primary.opacity(0.09))
                        .frame(height: row)
                        .glassEffect(.regular, in: .capsule)
                        .scaleEffect(press != nil && !reduceMotion ? 1.12 : 1)
                        .offset(y: indicator)
                }
                .padding(inset)
                .transition(.opacity)
            } else {
                Image(systemName: "\(selected.item.symbol).fill")
                    .contentTransition(reduceMotion ? .opacity : .symbolEffect(.replace))
                    .accessibilityLabel(Text(selected.item.title))
                    .accessibilityIdentifier("search.source")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityActions {
                        ForEach(Tab.allCases, id: \.self) { tab in
                            Button { select(tab) } label: { Text(tab.item.title) }
                        }
                    }
            }
        }
        .frame(width: expanded ? row + 2 * inset : Self.diameter, height: expanded ? height : Self.diameter)
        .glassEffect(.regular, in: .capsule)
        .contentShape(.rect)
        .gesture(holdAndSlide)
        .animation(reduceMotion ? .easeOut(duration: 0.12) : .smooth(duration: 0.24), value: expanded)
        .sensoryFeedback(.selection, trigger: highlighted) { _, _ in press != nil }
        .frame(width: Self.diameter, height: Self.diameter, alignment: .bottom)
        .coordinateSpace(name: coordinates)
    }

    private func segment(_ tab: Tab, highlighted: Bool) -> some View {
        Image(systemName: tab.item.symbol)
            .symbolVariant(highlighted ? .fill : .none)
            .font(.system(size: 21, weight: .medium))
            .frame(width: row, height: row)
            .foregroundStyle(highlighted ? Color.accentColor : .primary)
            .accessibilityLabel(Text(tab.item.title))
            .accessibilityAddTraits(tab == selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { select(tab) }
    }

    private var holdAndSlide: some Gesture {
        // 길게 누르기가 성립하는 즉시 추적한다. 설정까지 짧게 밀 때도 마지막 터치 좌표를 사용한다.
        LongPressGesture(minimumDuration: 0.3, maximumDistance: 18)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(coordinates)))
            .updating($press) { phase, state, _ in
                guard case .second(true, let drag) = phase else { return }
                var current = state ?? Press()
                if let drag { current.track(drag) }
                state = current
            }
            .onEnded { phase in
                guard case .second(true, let drag?) = phase else { return }
                var current = press ?? Press()
                current.track(drag)
                guard let point = current.location, let y = position(point),
                      let target = tab(at: y) else { return }
                select(target)
            }
    }
}
