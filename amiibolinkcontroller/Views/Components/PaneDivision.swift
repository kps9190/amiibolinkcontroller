import SwiftUI

/// 두 패널 사이에서 비워 둘 구간. 축은 접힌 선이 아니라 패널이 나열되는 방향이다.
nonisolated struct PaneDivision: Equatable, Sendable {
    let axis: Axis
    let firstLength: CGFloat
    let spacing: CGFloat

    static func columns(width: CGFloat, spacing: CGFloat) -> Self? {
        guard width >= 600 else { return nil }
        return Self(axis: .horizontal, firstLength: (width - spacing) / 2, spacing: spacing)
    }

    static func fold(in size: CGSize, frame: CGRect) -> Self? {
        // 내비게이션 바, 탭 바, 키보드 때문에 뷰의 중심과 실제 접힘 위치는 다를 수 있다.
        // 시스템이 제공한 여백까지 포함한 좌표를 그대로 사용한다.
        let region = CGRect(origin: .zero, size: size).intersection(frame)
        guard !region.isEmpty else { return nil }
        let sideBySide = frame.width < frame.height
        let first = sideBySide ? region.minX : region.minY
        let second = sideBySide ? size.width - region.maxX : size.height - region.maxY
        guard first > 0, second > 0 else { return nil }
        return Self(axis: sideBySide ? .horizontal : .vertical,
                    firstLength: first, spacing: sideBySide ? region.width : region.height)
    }

    func firstSize(in size: CGSize) -> CGSize {
        axis == .horizontal
            ? CGSize(width: firstLength, height: size.height)
            : CGSize(width: size.width, height: firstLength)
    }
}

extension GeometryProxy {
    var activeFold: PaneDivision? {
        #if DEBUG
        // 시뮬레이터에서 실제 경첩 없이 두 방향의 분할과 검색 전환을 검증한다.
        if let value = ProcessInfo.processInfo.environment["UITEST_FOLD_Y"], let foldY = Double(value) {
            // 키보드와 안전 영역으로 뷰 크기가 바뀌어도 가상의 접힘 선은 화면에 고정한다.
            let hinge = CGRect(x: 0, y: foldY - frame(in: .global).minY, width: size.width, height: 10)
            return PaneDivision.fold(in: size, frame: hinge)
        }
        if ProcessInfo.processInfo.environment["UITEST_VERTICAL_FOLD"] == "1" {
            let hinge = CGRect(x: size.width / 2 - 5, y: 0, width: 10, height: size.height)
            return PaneDivision.fold(in: size, frame: hinge)
        }
        #endif
        if #available(iOS 27.1, *) {
            // 활성 영역만 조회한다. 펼치거나 창이 접힘 선에서 벗어나면 기존 배치로 돌아간다.
            for region in reservedRegions(kind: .division) {
                if let fold = PaneDivision.fold(in: size, frame: region.frame) { return fold }
            }
        }
        return nil
    }
}

/// 가로와 세로가 바뀌어도 내부 NavigationStack과 편집 시트의 상태를 유지한다.
struct TwoPaneView<First: View, Second: View>: View {
    let division: PaneDivision
    @ViewBuilder var first: () -> First
    @ViewBuilder var second: () -> Second

    var body: some View {
        let horizontal = division.axis == .horizontal
        let layout = horizontal
            ? AnyLayout(HStackLayout(spacing: division.spacing))
            : AnyLayout(VStackLayout(spacing: division.spacing))
        layout {
            first()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(width: horizontal ? division.firstLength : nil,
                       height: horizontal ? nil : division.firstLength)
            second()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
