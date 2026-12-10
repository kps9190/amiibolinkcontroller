import SwiftUI
import UIKit

struct CatalogThumbnail: View {
    let data: Data?
    var isCover = false
    @ScaledMetric(relativeTo: .body) private var width = 48

    var body: some View {
        if let data, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: isCover ? width * 1.4 : width, height: width)
                .background(.quaternary.opacity(0.35), in: .rect(cornerRadius: 8))
                .clipShape(.rect(cornerRadius: 8))
                .accessibilityHidden(true)
        }
    }
}
