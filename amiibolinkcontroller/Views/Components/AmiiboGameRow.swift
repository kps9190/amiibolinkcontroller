import SwiftUI

struct AmiiboGameRow: View {
    let game: AmiiboGame
    var onDelete: (() -> Void)? = nil

    var body: some View {
        NavigationLink(value: game.id) {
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
