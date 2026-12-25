import SwiftUI

extension Binding where Value == Bool {
    /// 알림의 표시 여부와 내용을 한 상태로 관리한다.
    /// 값을 넣으면 알림이 열리고, 시스템이 알림을 닫으면 해당 값도 함께 비운다.
    /// true만 전달받아서는 어떤 내용을 표시할지 알 수 없으므로 새 값을 만들지 않는다.
    init<Item>(presenting item: Binding<Item?>) {
        self.init(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } }
        )
    }
}
