import SwiftUI

/// 검색창 왼쪽 아이콘 자리에서 위로 펼쳐지는 세로 탭 선택기.
/// 짧게 탭해 펼친 뒤 선택하거나, 한 번의 터치로 밀어서 선택할 수 있다.
struct SearchTabSelector: View {
    @Binding var scope: AmiiboSearchScope
    @Binding var isOpen: Bool
    let showSettings: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var touch: DragGesture.Value?
    @Namespace private var coordinates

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

    static let diameter: CGFloat = 48
    private let row: CGFloat = 56
    private let inset: CGFloat = 4
    private var lastPosition: CGFloat { row * CGFloat(Tab.allCases.count - 1) }
    private var height: CGFloat { lastPosition + row + 2 * inset }
    private var selected: Tab { scope == .favourites ? .favourites : .library }
    private var expanded: Bool { isOpen || touch != nil }

    // 펼쳐져도 원점이 움직이지 않도록 아래쪽 끝을 기준으로 위치를 계산한다.
    private func position(_ value: DragGesture.Value) -> CGFloat? {
        guard isOpen || abs(value.translation.height) > 8 else { return nil }
        let point = value.location
        let fromBottom = point.y - Self.diameter
        guard abs(point.x - Self.diameter / 2) < 54, (-height...24).contains(fromBottom) else { return nil }
        return min(lastPosition, max(0, fromBottom + height - inset - row / 2))
    }

    private var indicator: CGFloat {
        touch.flatMap(position) ?? CGFloat(selected.rawValue) * row
    }

    private func select(_ tab: Tab) {
        isOpen = false
        switch tab {
        case .favourites: scope = .favourites
        case .library: scope = .library
        case .settings: showSettings()
        }
    }

    var body: some View {
        let highlighted = Tab(rawValue: Int((indicator / row).rounded()))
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
                        .scaleEffect(touch != nil && !reduceMotion ? 1.12 : 1)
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
                    .accessibilityAction { isOpen = true }
            }
        }
        .frame(width: expanded ? 66 : Self.diameter, height: expanded ? height : Self.diameter)
        .glassEffect(.regular, in: .capsule)
        .contentShape(.rect)
        .gesture(drag)
        .accessibilityAction(.escape) { isOpen = false }
        .animation(reduceMotion ? .easeOut(duration: 0.12) : .smooth(duration: 0.24), value: expanded)
        .sensoryFeedback(.selection, trigger: highlighted) { _, _ in touch != nil }
        .frame(width: Self.diameter, height: Self.diameter, alignment: .bottom)
        .coordinateSpace(name: coordinates)
    }

    private func segment(_ tab: Tab, highlighted: Bool) -> some View {
        VStack(spacing: 2) {
            Image(systemName: tab.item.symbol)
                .symbolVariant(highlighted ? .fill : .none)
                .font(.system(size: 20, weight: .medium))
            Text(tab.item.title)
                .font(.caption2.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, minHeight: row, maxHeight: row)
        .foregroundStyle(highlighted ? Color.accentColor : .primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(tab.item.title))
        .accessibilityAddTraits(tab == selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { select(tab) }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(coordinates))
            .updating($touch) { value, state, _ in state = value }
            .onEnded { value in
                if let y = position(value), let tab = Tab(rawValue: Int((y / row).rounded())) {
                    select(tab)
                } else {
                    isOpen = !isOpen && abs(value.translation.height) <= 8 && abs(value.translation.width) <= 8
                }
            }
    }
}
