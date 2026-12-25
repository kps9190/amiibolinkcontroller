import SwiftUI

/// 넓은 화면에서 키보드 위에 놓이는 검색창. 접힘 선 양쪽을 모두 사용한다.
/// 입력 포커스와 검색 화면의 열림 상태는 별개다. 키보드를 내려도 검색어와 결과가 남아야 한다.
/// 닫기나 탭 이동은 상위 화면이 처리한다.
struct WideSearchBar: View {
    private static let diameter = SearchTabSelector.diameter
    private static let spacing: CGFloat = 14
    nonisolated static let verticalPadding: CGFloat = 8
    nonisolated static let height = SearchTabSelector.diameter + 2 * verticalPadding

    @Binding var query: String
    @Binding var scope: AmiiboSearchScope
    let isPresented: Bool
    let showSettings: () -> Void
    let close: () -> Void
    @FocusState private var focused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let step = Self.diameter + Self.spacing
            let width = max(Self.diameter, geometry.size.width - 2 * step)
            let expanded = isPresented || reduceMotion

            ZStack(alignment: .trailing) {
                Color.clear
                // 오른쪽 돋보기에서 시작해 왼쪽으로 펼친다. 입력란 자체는 최종 폭을
                // 유지하므로 애니메이션 중에도 글자와 커서가 찌그러지지 않는다.
                searchField
                    .frame(width: width)
                    .frame(width: expanded ? width : Self.diameter, alignment: .leading)
                    .clipped()
                    .glassEffect(.regular, in: .capsule)
                    .offset(x: expanded ? -step : 0)

                if isPresented {
                    SearchTabSelector(scope: $scope, showSettings: showSettings)
                        .offset(x: Self.diameter - geometry.size.width)
                        .transition(reduceMotion ? .opacity : .offset(x: width + Self.spacing))

                    Button(action: close) {
                        Image(systemName: "xmark")
                            .frame(width: Self.diameter, height: Self.diameter)
                    }
                    .accessibilityLabel("닫기")
                    .glassEffect(.regular.interactive(), in: .circle)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.65))
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.vertical, Self.verticalPadding)
        .frame(height: Self.height)
        .opacity(isPresented ? 1 : 0)
        .onChange(of: isPresented, initial: true) { _, presented in
            focused = presented
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(scope.prompt, text: $query)
                .textFieldStyle(.plain)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($focused)
                .accessibilityAddTraits(.isSearchField)
                .accessibilityIdentifier("search.query")
            if !query.isEmpty {
                Button {
                    query = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("검색어 지우기")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, query.isEmpty ? 16 : 4)
        .frame(maxWidth: .infinity, minHeight: Self.diameter)
        .contentShape(.capsule)
        .onTapGesture { focused = true }
    }
}
