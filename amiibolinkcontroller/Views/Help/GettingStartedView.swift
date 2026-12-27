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
                Section("검색 범위") {
                    Text("목록에서는 폴더와 데이터의 이름을 검색합니다. 즐겨찾기에서는 별표를 붙인 데이터의 이름만 검색합니다.")
                }
                Section("수정 및 삭제") {
                    Text("데이터를 오른쪽에서 왼쪽으로 밀어 수정하거나 삭제하세요. 즐겨찾기에서 휴지통을 누르면 별표만 사라집니다.")
                }
                Section("백업 및 복원") {
                    Text("설정에서 데이터 내보내기로 전체 보관함을 저장하세요. 복원하려면 데이터 업데이트에서 ZIP 파일 선택을 누르고 저장한 파일을 고르세요.")
                }
                Section("카탈로그 초기화") {
                    Text("설정에서 카탈로그 초기화를 선택하면 앱에 저장된 모든 데이터와 설치 버전이 지워집니다. 같은 ZIP을 다시 가져올 수 있습니다.")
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
