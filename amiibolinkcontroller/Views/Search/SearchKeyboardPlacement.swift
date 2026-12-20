import Combine
import SwiftUI

/// 내부 세로 화면의 검색 결과와 검색창은 iOS가 알려 준 키보드 영역을 함께 피한다.
struct SearchKeyboardPlacement: ViewModifier {
    let enabled: Bool

    @State private var bounds = CGRect.zero
    @State private var keyboard = CGRect.null

    func body(content: Content) -> some View {
        content
            .padding(.bottom, enabled ? Self.bottomInset(in: bounds, keyboard: keyboard) : 0)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { bounds = $0 }
            // 검색 도중 기기를 펼치거나 돌려도 이미 표시된 키보드의 위치를 사용할 수 있게 한다.
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) {
                updateKeyboard($0)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) {
                updateKeyboard($0)
            }
    }

    private func updateKeyboard(_ notification: Notification) {
        let info = notification.userInfo
        let duration = info?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0
        let hidden = notification.name == UIResponder.keyboardWillHideNotification
        let frame = info?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
        withAnimation(enabled && duration > 0 ? .smooth(duration: duration) : nil) {
            keyboard = hidden ? .null : (frame ?? .null)
        }
    }

    nonisolated static func bottomInset(in bounds: CGRect, keyboard: CGRect) -> CGFloat {
        // 하단에 붙은 키보드만 피한다. 홈 인디케이터 여백은 이미 bounds에서 빠져 있다.
        guard keyboard.maxY >= bounds.maxY, keyboard.minX <= bounds.minX,
              keyboard.maxX >= bounds.maxX else { return 0 }
        return bounds.intersection(keyboard).height
    }
}
