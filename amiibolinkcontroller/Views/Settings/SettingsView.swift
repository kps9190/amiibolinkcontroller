import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// 기기 제어와 보관함 관리를 한 화면에서 제공한다. 기기 초기화와 로컬 보관함 내보내기는 서로 독립적이다.
struct SettingsView: View {
    private static let repositoryURL = URL(string: "https://github.com/kps9190/amiibolinkcontroller")

    @Environment(AmiLoopService.self) private var amiLoop
    @Environment(AmiiboLibrary.self) private var library
    @AppStorage(StartupScreen.preferenceKey) private var startupScreen = StartupScreen.defaultValue
    @State private var sheet: SettingsSheet?
    @State private var exporting = false
    @State private var exportDocument: LibraryExportDocument?
    @State private var alert: SettingsAlert?
    @State private var resetResult: Result<Void, Error>?

    private enum SettingsSheet: Hashable, Identifiable {
        case connect, updateCatalog, guide

        var id: Self { self }
    }

    private enum SettingsAlert {
        case resetDevice, resetCatalog
        case notice(title: LocalizedStringKey, message: String)
        case failure(String)

        var title: LocalizedStringKey {
            switch self {
            case .resetDevice: "기기를 초기화할까요?"
            case .resetCatalog: "앱 카탈로그를 초기화할까요?"
            case .notice(let title, _): title
            case .failure: "오류"
            }
        }

        var message: Text {
            switch self {
            case .resetDevice:
                Text("기기의 현재 데이터를 빈 태그로 교체한 뒤 설정을 초기화합니다.")
            case .resetCatalog:
                Text("가져오거나 직접 추가한 모든 폴더, 데이터, BIN 파일, 사진과 즐겨찾기가 삭제됩니다. 연결된 기기와 앱 설정은 유지됩니다. 되돌릴 수 없으니 필요하면 먼저 데이터를 내보내세요.")
            case .notice(_, let message), .failure(let message):
                Text(message)
            }
        }
    }

    private var connected: Bool { amiLoop.state == .ready }

    var body: some View {
        NavigationStack {
            settingsLayout.navigationTitle("설정")
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .connect: AmiLoopDevicePicker(service: amiLoop)
            case .updateCatalog: CatalogUpdateView()
            case .guide: GettingStartedView()
            }
        }
        .fileExporter(isPresented: $exporting, document: exportDocument,
                      contentType: .zip, defaultFilename: "TagCabin Export", onCompletion: finishExport)
        .alert(alert?.title ?? "", isPresented: Binding(presenting: $alert), presenting: alert) { presentation in
            alertActions(for: presentation)
        } message: { presentation in
            presentation.message
        }
    }

    private var settingsLayout: some View {
        GeometryReader { geometry in
            if let division = geometry.activeFold ?? PaneDivision.columns(width: geometry.size.width, spacing: 28) {
                TwoPaneView(division: division) {
                    deviceColumn
                } second: {
                    List { featureSections }
                        .scrollContentBackground(.hidden)
                }
                .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            } else {
                List {
                    Section {
                        devicePanel()
                        if connected { disconnectButton }
                    }
                    featureSections
                }
            }
        }
    }

    private var deviceColumn: some View {
        VStack(spacing: 0) {
            if connected {
                // 연결 정보가 큰 글자 크기에서 길어져도 해제 버튼은 패널 하단에 남긴다.
                ScrollView {
                    devicePanel(centered: true).padding(20)
                }
                // 내용이 패널보다 짧을 때만 중앙에 맞추고, 길면 처음부터 스크롤한다.
                .defaultScrollAnchor(.center, for: .alignment)
                .scrollBounceBehavior(.basedOnSize)
                .clipped()

                disconnectButton
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
            } else {
                // 접힘 위치와 관계없이 연결 버튼은 기기 패널 중앙에 고정한다.
                devicePanel()
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            }
        }
    }

    private func devicePanel(centered: Bool = false) -> some View {
        SettingsDevicePanel(
            service: amiLoop,
            hasCatalog: library.catalogVersion != nil,
            centered: centered
        ) {
            sheet = .connect
        }
    }

    private var disconnectButton: some View {
        Button(action: amiLoop.disconnect) {
            Text("연결 해제")
                .underline()
                .foregroundStyle(Color.accentColor)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var featureSections: some View {
        startupSection
        libraryActionsSection
        deviceActionsSection

        if connected, let progress = amiLoop.progress {
            ProgressView("태그 전송 중", value: progress)
        }

        Section {
            Button("사용 방법") { sheet = .guide }
            NavigationLink("법적 정보") { LegalInformationView() }
            if let repositoryURL = Self.repositoryURL {
                Link(destination: repositoryURL) {
                    Label {
                        Text(verbatim: "GitHub")
                    } icon: {
                        Image(systemName: "arrow.up.right.square")
                    }
                }
            }
        }
    }

    private var startupSection: some View {
        Section {
            Picker("시작 화면", selection: $startupScreen) {
                Text("목록").tag(StartupScreen.games)
                Text("즐겨찾기").tag(StartupScreen.favourites)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("startupScreenPicker")
        }
    }

    // 보관함 초기화는 Bluetooth 연결과 무관하므로 기기 조작과 섹션을 구분한다.
    private var libraryActionsSection: some View {
        Section {
            Button("데이터 업데이트") {
                resetResult = nil
                sheet = .updateCatalog
            }
            Button("데이터 내보내기", action: exportLibrary)
            Button("카탈로그 초기화", role: .destructive) {
                resetResult = nil
                alert = .resetCatalog
            }
            .disabled(amiLoop.busy)
        } footer: {
            // 확인창이 닫히는 동안 두 번째 알림을 띄우지 않고 같은 영역에 결과를 표시한다.
            if let resetResult {
                switch resetResult {
                case .success:
                    if library.games.isEmpty, library.catalogVersion == nil {
                        Label("카탈로그를 초기화했습니다.", systemImage: "checkmark.circle")
                    }
                case .failure(let error):
                    Label(error.localizedDescription, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
            }
        }
        .onDisappear { resetResult = nil }
    }

    private var deviceActionsSection: some View {
        Section {
            // 펌웨어 업데이트가 준비되면 이 버튼을 다시 표시한다.
            /*
            Button("펌웨어 업데이트") {
                alert = .notice(title: "펌웨어 업데이트", message: connected
                    ? String(localized: "펌웨어 업데이트는 아직 지원하지 않습니다.")
                    : String(localized: "펌웨어를 업데이트하려면 먼저 기기를 연결해 주세요."))
            }
            */
            if connected { modeMenu }
            Button("기기 초기화", role: .destructive, action: requestReset)
                .disabled(amiLoop.busy)
        }
    }

    private func requestReset() {
        if connected {
            alert = .resetDevice
        } else {
            alert = .notice(title: "기기 초기화", message: String(localized: "기기를 먼저 연결해 주세요."))
        }
    }

    private var modeMenu: some View {
        Menu {
            ForEach(AmiLoopMode.allCases) { mode in
                let title = amiLoop.profile?.modeTitle(mode) ?? mode.title
                Button {
                    perform { try await amiLoop.setMode(mode) }
                } label: {
                    if amiLoop.mode == mode {
                        Label(title, systemImage: "checkmark")
                    } else {
                        Text(title)
                    }
                }
            }
        } label: {
            LabeledContent("현재 모드", value: amiLoop.modeTitle ?? "—")
        }
        .disabled(amiLoop.busy)
    }

    @ViewBuilder
    private func alertActions(for presentation: SettingsAlert) -> some View {
        switch presentation {
        case .resetDevice:
            Button("취소", role: .cancel) {}
            Button("기기 초기화", role: .destructive) {
                perform { try await amiLoop.reset() }
            }
        case .resetCatalog:
            Button("취소", role: .cancel) {}
            Button("모두 삭제", role: .destructive) {
                resetResult = Result { try library.resetCatalog() }
            }
        case .notice, .failure:
            Button("확인", role: .cancel) {}
        }
    }

    /// 저장 위치를 고르기 전에 보관함을 고정한다. nil은 내보낼 항목이 없는 경우이고,
    /// 기존 저장 파일을 읽지 못한 경우에는 예외를 표시해 빈 백업을 만들지 않는다.
    private func exportLibrary() {
        do {
            guard let snapshot = try library.makeExport() else {
                alert = .notice(title: "데이터 내보내기", message: String(localized: "내보낼 데이터가 없습니다."))
                return
            }
            exportDocument = LibraryExportDocument(snapshot: snapshot)
            exporting = true
        } catch {
            alert = .failure(error.localizedDescription)
        }
    }

    private func finishExport(_ result: Result<URL, Error>) {
        exportDocument = nil
        if case .failure(let error) = result {
            alert = .failure(error.localizedDescription)
        }
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        Task {
            do { try await action() }
            catch { alert = .failure(error.localizedDescription) }
        }
    }
}

#Preview {
    SettingsView()
        .environment(AmiLoopService())
        .environment(AmiiboLibrary())
}
