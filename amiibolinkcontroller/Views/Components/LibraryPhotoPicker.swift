import PhotosUI
import SwiftUI

struct LibraryPhotoPicker: View {
    @Binding var photo: Data?
    @Binding var isLoading: Bool
    var existingPhoto: Data?
    @State private var selection: PhotosPickerItem?
    @State private var failed = false

    var body: some View {
        Section {
            // 저장 전에는 새로 고른 사진을 미리 보여 주고, 선택을 지우면 기존 사진으로 돌아간다.
            if let image = photo ?? existingPhoto {
                CatalogThumbnail(data: image)
            }
            PhotosPicker(selection: $selection, matching: .images) {
                Label("사진 선택", systemImage: "photo")
            }
            if isLoading {
                ProgressView()
            } else if photo != nil {
                Button("선택한 사진 제거", role: .destructive) {
                    selection = nil
                    photo = nil
                    failed = false
                }
            }
            if failed {
                Text("사진을 불러올 수 없습니다.").foregroundStyle(.red)
            }
        } header: {
            Text("사진 (선택)")
        }
        .task(id: selection) {
            guard let selection else {
                isLoading = false
                return
            }
            isLoading = true
            failed = false
            do {
                guard let data = try await selection.loadTransferable(type: Data.self) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                // 큰 사진의 변환은 화면 갱신과 분리한다. 빠르게 다시 선택해도 이전 결과가 덮어쓰지 않게 한다.
                let image = try await Task.detached { try LibraryPhoto.thumbnail(from: data) }.value
                try Task.checkCancellation()
                photo = image
                isLoading = false
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
                isLoading = false
                self.selection = nil
            }
        }
    }
}
