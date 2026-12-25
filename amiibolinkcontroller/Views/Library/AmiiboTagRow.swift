import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct AmiiboTagRow: View {
    let tag: AmiiboTag
    var showsGame = false
    var favouritesOnly = false
    @Environment(AmiiboLibrary.self) private var library
    @Environment(AmiLoopService.self) private var amiLoop
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var choosingFile = false
    @State private var choosingDevice = false
    @State private var editing = false
    @State private var writeAfterImport = false
    @State private var writing = false
    @State private var alert: RowAlert?

    private enum RowAlert {
        case deletion
        case written
        case failure(String)

        var title: LocalizedStringKey {
            switch self {
            case .deletion: "데이터를 삭제할까요?"
            case .written: "쓰기 완료"
            case .failure: "오류"
            }
        }
    }

    var body: some View {
        rowContent
            .libraryRowSeparator()
            .swipeActions(edge: .leading, allowsFullSwipe: false) { favouriteAction }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) { editActions }
            .contextMenu {
                Button("태그 파일 선택", systemImage: "doc.badge.plus") { importFile(andWrite: false) }
            }
            .sheet(isPresented: $choosingDevice, onDismiss: {
                if amiLoop.state == .ready { beginWrite() }
            }) {
                AmiLoopDevicePicker(service: amiLoop)
            }
            .sheet(isPresented: $editing) {
                AmiiboEditorView(target: .existing(tag))
            }
            .fileImporter(isPresented: $choosingFile, allowedContentTypes: [.data], onCompletion: attachFile)
            .alert(alert?.title ?? "", isPresented: Binding(presenting: $alert), presenting: alert) { presentation in
                switch presentation {
                case .deletion:
                    Button("취소", role: .cancel) {}
                    Button("삭제", role: .destructive) { library.deleteTag(tag) }
                case .written, .failure:
                    Button("확인", role: .cancel) {}
                }
            } message: { presentation in
                switch presentation {
                case .deletion:
                    Text("\(tag.title) 항목을 이 폴더에서 삭제합니다. 다른 폴더에서 같은 데이터를 사용 중이면 태그 파일은 보존합니다.")
                case .written:
                    Text(tag.title)
                case .failure(let message):
                    Text(message)
                }
            }
    }

    private var rowContent: some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))

        return layout {
            CatalogThumbnail(data: library.image(for: tag))
            VStack(alignment: .leading, spacing: 4) {
                Text(tag.title).font(.body.weight(.medium))
                if !tag.subtitle.isEmpty {
                    Text(tag.subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                if showsGame, let game = library.game(for: tag) {
                    Text(game.displayName).font(.caption).foregroundStyle(.secondary)
                }
                if showsGame, !favouritesOnly, library.file(for: tag) == nil {
                    Text("태그 파일 미등록").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if writing {
                ProgressView().accessibilityLabel("태그 전송 중")
            } else {
                Button("Write", action: beginWrite)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .disabled(amiLoop.busy)
                    .accessibilityLabel("기기에 \(tag.title) 쓰기")
            }
        }
        .padding(.vertical, 6)
    }

    private var favouriteAction: some View {
        let isFavourite = library.isFavourite(tag)
        return Button {
            library.toggleFavourite(tag)
        } label: {
            Image(systemName: isFavourite ? "star.fill" : "star")
                .accessibilityLabel(isFavourite ? Text("즐겨찾기 해제") : Text("즐겨찾기 추가"))
        }
        .tint(.orange)
    }

    /// 같은 휴지통이라도 즐겨찾기에서는 별만 해제한다. 목록에서는 확인을 거쳐 해당 폴더의 행을 삭제한다.
    @ViewBuilder
    private var editActions: some View {
        Button(role: favouritesOnly ? .destructive : nil) {
            if favouritesOnly {
                library.removeFavourite(tag)
            } else {
                alert = .deletion
            }
        } label: {
            Image(systemName: "trash")
                .accessibilityLabel(favouritesOnly ? Text("즐겨찾기에서 삭제") : Text("삭제"))
        }
        .tint(.red)
        .disabled(writing)
        Button {
            editing = true
        } label: {
            Image(systemName: "pencil")
                .accessibilityLabel("수정")
        }
        .tint(.blue)
        .disabled(writing)
    }

    /// 기기가 없으면 선택기를 먼저 연다. 시트가 닫힐 때 ready인 경우에만 다시 진입하여
    /// 그 시점의 최신 BIN을 조회한다. 연결을 취소한 경우 쓰기를 예약해 두지 않는다.
    private func beginWrite() {
        guard amiLoop.state == .ready else {
            choosingDevice = true
            return
        }
        if let file = library.file(for: tag) {
            send(file)
        } else {
            importFile(andWrite: true)
        }
    }

    /// 이미 등록된 행에 파일을 연결하는 경로다. 길게 눌러 파일만 바꾸는 경우와
    /// 쓰기 도중 누락된 파일을 보충한 뒤 전송까지 이어가는 경우를 구분한다.
    private func importFile(andWrite: Bool) {
        writeAfterImport = andWrite
        choosingFile = true
    }

    private func attachFile(_ result: Result<URL, Error>) {
        do {
            let data = try AmiiboTagFile.read(from: result.get())
            guard !data.isEmpty else {
                alert = .failure(String(localized: "선택한 태그 파일이 비어 있습니다."))
                return
            }
            if library.attach(data, to: tag), writeAfterImport { send(data) }
        } catch {
            alert = .failure(error.localizedDescription)
        }
    }

    private func send(_ data: Data) {
        writing = true
        Task {
            defer { writing = false }
            do {
                try await amiLoop.upload(data, name: tag.title)
                alert = .written
            } catch {
                alert = .failure(error.localizedDescription)
            }
        }
    }
}

