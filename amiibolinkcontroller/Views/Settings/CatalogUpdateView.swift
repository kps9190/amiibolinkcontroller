import SwiftUI
import UniformTypeIdentifiers

struct CatalogUpdateView: View {
    @Environment(AmiiboLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var serverAddress = ""
    @State private var choosingFile = false
    @State private var task: Task<Void, Never>?
    @State private var updateResult: UpdateResult?

    private enum UpdateResult {
        case success
        case restored
        case failure(String)

        var title: LocalizedStringKey {
            switch self {
            case .success: "데이터 업데이트"
            case .restored: "데이터 가져오기"
            case .failure: "오류"
            }
        }

        var message: String {
            switch self {
            case .success: String(localized: "데이터 목록을 업데이트했습니다.")
            case .restored: String(localized: "내보낸 데이터를 가져왔습니다.")
            case .failure(let message): message
            }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("서버 주소") {
                    TextField("https://", text: $serverAddress)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityLabel("서버 주소")
                    Button("서버에서 받기", systemImage: "arrow.down.circle") {
                        let address = serverAddress
                        apply { try await LibraryImport.download(from: address) }
                    }
                    .disabled(serverAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .disabled(task != nil)

                Section {
                    Button("ZIP 파일 선택", systemImage: "doc.zipper") { choosingFile = true }
                }
                .disabled(task != nil)

                if task != nil {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("데이터 업데이트 중")
                    }
                }
            }
            .navigationTitle("데이터 업데이트")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
            }
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.zip]) { result in
                apply { try await LibraryImport.readFile(result.get()) }
            }
            .alert(updateResult?.title ?? "", isPresented: Binding(presenting: $updateResult), presenting: updateResult) { _ in
                Button("확인", role: .cancel) {}
            } message: { result in
                Text(result.message)
            }
            .onDisappear { task?.cancel() }
        }
    }

    /// 파일과 HTTPS 경로가 같은 저장 지점에서 만난다. 중복 적용을 막고 화면이 닫히면 작업을 취소한다.
    /// 마지막 취소 검사는 저장을 시작하기 전이다. 이미 저장한 카탈로그를 되돌리는 기능은 없다.
    private func apply(_ load: @escaping () async throws -> LibraryImport) {
        guard task == nil else { return }
        let resetID = library.resetID
        task = Task {
            defer { task = nil }
            do {
                let package = try await load()
                try Task.checkCancellation()
                guard library.resetID == resetID else { return }
                try library.importPackage(package)
                switch package {
                case .catalog: updateResult = .success
                case .backup: updateResult = .restored
                }
            } catch {
                if !Task.isCancelled { updateResult = .failure(error.localizedDescription) }
            }
        }
    }
}
