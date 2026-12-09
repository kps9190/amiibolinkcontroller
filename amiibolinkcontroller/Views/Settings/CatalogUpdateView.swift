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
        case failure(String)

        var title: LocalizedStringKey {
            switch self {
            case .success: "데이터 업데이트"
            case .failure: "오류"
            }
        }

        var message: String {
            switch self {
            case .success: String(localized: "데이터 목록을 업데이트했습니다.")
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
                        apply { try await CatalogPackage.download(from: address) }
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
                apply {
                    let url = try result.get()
                    return try await Task.detached { try CatalogPackage.readFile(url) }.value
                }
            }
            .alert(updateResult?.title ?? "", isPresented: Binding(
                get: { updateResult != nil },
                set: { if !$0 { updateResult = nil } }
            ), presenting: updateResult) { _ in
                Button("확인", role: .cancel) {}
            } message: { result in
                Text(result.message)
            }
            .onDisappear { task?.cancel() }
        }
    }

    private func apply(_ load: @escaping () async throws -> CatalogPackage) {
        guard task == nil else { return }
        task = Task {
            defer { task = nil }
            do {
                let package = try await load()
                try Task.checkCancellation()
                try library.importCatalog(package)
                updateResult = .success
            } catch {
                if !Task.isCancelled { updateResult = .failure(error.localizedDescription) }
            }
        }
    }
}
