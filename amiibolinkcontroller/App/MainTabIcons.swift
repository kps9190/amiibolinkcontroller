import SwiftUI
import UIKit

/// SwiftUI 탭의 제목과 UIKit의 기본·선택 이미지를 같은 정의에서 가져온다.
struct MainTabItem {
    static let favourites = Self(title: "즐겨찾기", symbol: "star")
    static let games = Self(title: "목록", symbol: "gamecontroller")
    static let settings = Self(title: "설정", symbol: "gearshape")
    static let all = [favourites, games, settings]

    let title: LocalizedStringResource
    let symbol: String

    var label: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol)
        }
        .environment(\.symbolVariants, .none)
    }
}

/// 기본·선택 이미지를 네이티브 탭바에 미리 전달해야 탭 전환이 확정되기 전에도
/// 드래그 중인 Liquid Glass 렌즈 안에서 채움형 아이콘이 보인다.
struct MainTabIcons: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.refreshImages()
    }

    final class Controller: UIViewController {
        private var pendingRefresh = false

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            if parent != nil { refreshImages() }
        }

        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            refreshImages()
        }

        func refreshImages() {
            guard !pendingRefresh else { return }
            pendingRefresh = true
            // 부모 연결과 SwiftUI 갱신이 끝난 다음 UIKit에 이미지 쌍을 적용한다.
            Task { @MainActor [weak self] in
                guard let self else { return }
                pendingRefresh = false
                guard let controller = tabBarController else { return }

                applyImages(to: controller)
            }
        }

        private func applyImages(to controller: UITabBarController) {
            // 검색 탭에는 시스템 아이콘을 그대로 사용한다. 앱 탭만 현지화된 제목으로 찾는다.
            for item in MainTabItem.all {
                let title = String(localized: item.title)
                let outline = UIImage(systemName: item.symbol)
                let fill = UIImage(systemName: "\(item.symbol).fill")

                // 사이드바용 UITab과 탭바용 UITabBarItem은 별도의 이미지를 사용한다.
                // UITab의 선택 이미지는 iOS 26.1부터 설정할 수 있다.
                if #available(iOS 26.1, *), let tab = controller.tabs.first(where: { $0.title == title }) {
                    if tab.image != outline { tab.image = outline }
                    if tab.selectedImage != fill { tab.selectedImage = fill }
                }
                if let barItem = controller.tabBar.items?.first(where: { $0.title == title }) {
                    if barItem.image != outline { barItem.image = outline }
                    if barItem.selectedImage != fill { barItem.selectedImage = fill }
                }
            }
        }
    }
}
