import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct AmiiboEditorView: View {
    enum Target {
        case new(AmiiboGame)
        case existing(AmiiboTag)

        var tag: AmiiboTag? {
            guard case let .existing(tag) = self else { return nil }
            return tag
        }
    }

    let target: Target
    @Environment(AmiiboLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var subtitle = ""
    @State private var folderID: AmiiboGame.ID
    @State private var attachment: AmiiboTagFile.Binary?
    @State private var choosingFile = false
    @State private var fileError: String?
    @State private var photo: Data?
    @State private var loadingPhoto = false

    init(target: Target) {
        self.target = target
        _title = State(initialValue: target.tag?.title ?? "")
        _subtitle = State(initialValue: target.tag?.subtitle ?? "")
        _folderID = State(initialValue: target.tag?.gameID ?? "")
    }

    private var isEditing: Bool { target.tag != nil }
    private var hasExistingFile: Bool {
        target.tag.flatMap { library.file(for: $0) } != nil
    }
    private var canSave: Bool {
        guard !trimmedTitle.isEmpty, !loadingPhoto else { return false }
        // 새 데이터는 BIN이 필수다. 편집은 기존 BIN을 유지하면서 이름이나 폴더만 바꿀 수 있다.
        guard let tag = target.tag else { return attachment != nil }
        return folderID != tag.gameID || title != tag.title || subtitle != tag.subtitle || attachment != nil || photo != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("데이터 정보") {
                    TextField("이름", text: $title)
                    TextField("설명 (선택)", text: $subtitle, axis: .vertical)
                    if isEditing {
                        Picker("Folder", selection: $folderID) {
                            ForEach(library.games) { folder in
                                Text(folder.displayName).tag(folder.id)
                            }
                        }
                        .pickerStyle(.navigationLink)
                    }
                }
                Section {
                    Button(attachment == nil && !hasExistingFile ? "BIN 파일 선택" : "BIN 파일 변경", systemImage: "doc") {
                        choosingFile = true
                    }
                    if let attachment {
                        LabeledContent("선택한 파일", value: attachment.name)
                    } else if hasExistingFile {
                        Text("태그 파일 연결됨").foregroundStyle(.secondary)
                    }
                    if let fileError {
                        Text(fileError).foregroundStyle(.red)
                    }
                } header: {
                    Text("태그 데이터")
                } footer: {
                    if !isEditing, attachment == nil {
                        Text("추가하려면 BIN 파일을 선택하세요.")
                    }
                }
                LibraryPhotoPicker(photo: $photo, isLoading: $loadingPhoto,
                                   existingPhoto: target.tag.flatMap { library.image(for: $0) })
            }
            .navigationTitle(isEditing ? Text("데이터 수정") : Text("데이터 추가"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { isEditing ? Text("저장") : Text("추가") }
                        .disabled(!canSave)
                }
            }
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.data], onCompletion: importBIN)
        }
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func importBIN(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            attachment = try AmiiboTagFile.readBinary(from: url)
            // 새 항목의 이름이 비었을 때만 파일 이름을 제안으로 채운다.
            if !isEditing, trimmedTitle.isEmpty { title = url.deletingPathExtension().lastPathComponent }
            fileError = nil
        } catch {
            fileError = error.localizedDescription
        }
    }

    /// 기존 행의 ID와 파일 공유 관계는 보관함이 유지한다. 교체하지 않은 BIN과 사진은 nil로 전달하며,
    /// 보관함이 저장에 실패하면 초안을 유지해 사용자가 다시 시도할 수 있게 한다.
    private func save() {
        guard canSave else { return }
        let saved: Bool
        switch target {
        case .new(let game):
            guard let attachment else { return }
            saved = library.addTag(to: game, title: trimmedTitle, subtitle: subtitle, data: attachment.data, photo: photo)
        case .existing(let tag):
            saved = library.editTag(tag, title: trimmedTitle, subtitle: subtitle, data: attachment?.data,
                                    destinationID: folderID, photo: photo)
        }
        if saved { dismiss() }
    }
}
