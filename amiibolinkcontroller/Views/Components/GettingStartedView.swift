import SwiftUI

struct GettingStartedView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("기기 연결") {
                    Text("연결을 눌러 검색된 기기를 선택하세요. 연결 없이도 목록을 둘러볼 수 있습니다.")
                }
                Section("데이터 쓰기") {
                    Text("목록에서 폴더를 열고 원하는 데이터의 쓰기를 누르세요.")
                }
                Section("데이터 추가") {
                    Text("폴더 안에서 +를 누르고 이름을 입력한 뒤 BIN 파일을 선택하세요.")
                }
                Section("즐겨찾기 추가") {
                    Text("데이터 행을 왼쪽에서 오른쪽으로 밀고 별을 누르세요.")
                }
            }
            .navigationTitle("사용 방법")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("닫기") { dismiss() }
                }
            }
        }
    }
}
