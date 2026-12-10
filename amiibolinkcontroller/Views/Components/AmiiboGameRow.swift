import SwiftUI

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
