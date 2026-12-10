import SwiftUI

struct FolderEditorView: View {
    @Environment(AmiiboLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var subtitle = ""
    @State private var photo: Data?
    @State private var loadingPhoto = false

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("이름", text: $title)
                TextField("추가 정보", text: $subtitle)
                LibraryPhotoPicker(photo: $photo, isLoading: $loadingPhoto)
            }
            .navigationTitle("폴더 생성")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("생성") {
                        if library.addGame(title: trimmedTitle, subtitle: subtitle, photo: photo) {
                            dismiss()
                        }
                    }
                    .disabled(trimmedTitle.isEmpty || loadingPhoto)
                }
            }
        }
    }
}
