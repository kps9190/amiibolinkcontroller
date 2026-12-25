import SwiftUI

/// 행의 표시 크기와 화면 배율로 필요한 픽셀 수를 구한다. 같은 행에서 사진만 바뀌어도
/// 새 미리보기를 만들도록 원본 데이터도 작업 식별자에 포함한다.
struct CatalogThumbnail: View {
    let data: Data?
    var isCover = false
    @ScaledMetric(relativeTo: .body) private var width = 48
    @Environment(\.displayScale) private var displayScale
    @State private var preview: CGImage?

    private struct Request: Equatable {
        let data: Data
        let pixels: Int
    }

    var body: some View {
        if let data {
            let imageWidth = isCover ? width * 1.4 : width
            let request = Request(data: data, pixels: Int((imageWidth * displayScale).rounded(.up)))
            // 사진을 불러오는 동안에도 행 너비를 유지하고, 이전 요청의 결과는 화면에 반영하지 않는다.
            Color.clear
                .frame(width: imageWidth, height: width)
                .overlay {
                    if let preview {
                        Image(decorative: preview, scale: displayScale)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 8))
                .clipShape(.rect(cornerRadius: 8))
                .accessibilityHidden(true)
                .task(id: request) {
                    preview = nil
                    let image = try? await LibraryPhoto.preview(from: request.data, maxPixelSize: request.pixels)
                    guard !Task.isCancelled else { return }
                    preview = image
                }
        }
    }
}
