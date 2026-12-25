import SwiftUI

/// 공통 폴더 행이다. 삭제를 허용하는 화면만 onDelete를 전달하고 실제 삭제 여부는 호출자가 결정한다.
struct AmiiboGameRow: View {
    let game: AmiiboGame
    var selection: Binding<AmiiboGame.ID?>? = nil
    var onDelete: (() -> Void)? = nil
    @Environment(AmiiboLibrary.self) private var library

    var body: some View {
        GameFolderLink(id: game.id, selection: selection) {
            HStack(spacing: 12) {
                CatalogThumbnail(data: library.image(for: game), isCover: true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(game.summary == nil ? game.title : game.displayName)
                        .font(.body.weight(.medium))
                    if let detail = game.summary ?? (game.subtitle.isEmpty ? nil : game.subtitle) {
                        Text(detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            .padding(.vertical, 6)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Image(systemName: "trash")
                        .accessibilityLabel("삭제")
                }
            }
        }
    }
}
