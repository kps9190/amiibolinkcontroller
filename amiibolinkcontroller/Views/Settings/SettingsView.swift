import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AmiLoopService.self) private var amiLoop
    @Environment(AmiiboLibrary.self) private var library
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(StartupScreen.preferenceKey) private var startupScreen = StartupScreen.defaultValue
    @State private var sheet: SettingsSheet?
    @State private var exporting = false
    @State private var exportDocument: LibraryExportDocument?
    @State private var alert: SettingsAlert?

    private enum SettingsSheet: Hashable, Identifiable {
        case connect, updateCatalog, guide

        var id: Self { self }
    }

    private enum SettingsAlert {
        case reset
        case notice(title: LocalizedStringKey, message: String)
        case failure(String)

        var title: LocalizedStringKey {
            switch self {
            case .reset: "기기를 초기화할까요?"
            case .notice(let title, _): title
            case .failure: "오류"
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
                      contentType: .folder, defaultFilename: "Device Data", onCompletion: finishExport)
        .alert(alert?.title ?? "", isPresented: Binding(
            get: { alert != nil },
            set: { if !$0 { alert = nil } }
        ), presenting: alert) { presentation in
            alertActions(for: presentation)
        } message: { presentation in
            alertMessage(for: presentation)
        }
    }

    @ViewBuilder
    private var settingsLayout: some View {
        if horizontalSizeClass == .regular {
            wideSettings
        } else {
            List {
                Section {
                    devicePanel
                    if connected { disconnectButton }
                }
                featureSections
            }
        }
    }

    private var wideSettings: some View {
        GeometryReader { geometry in
            let columnSpacing: CGFloat = 28
            HStack(spacing: columnSpacing) {
                VStack(spacing: 0) {
                    ScrollView {
                        devicePanel.padding(20)
                    }
                    if connected {
                        disconnectButton
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                    }
                }
                .frame(width: max(0, (geometry.size.width - columnSpacing) / 2))

                List { featureSections }
                    .scrollContentBackground(.hidden)
            }
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private var devicePanel: some View {
        SettingsDevicePanel(service: amiLoop, hasCatalog: library.catalogVersion != nil) {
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
        deviceActionsSection

        if connected, let progress = amiLoop.progress {
            ProgressView("태그 전송 중", value: progress)
        }

        Section {
            Button("사용 방법") { sheet = .guide }
            NavigationLink("법적 정보") { LegalInformationView() }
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

    private var deviceActionsSection: some View {
        Section {
            // Keep the button hidden until firmware updates are available.
            /*
            Button("펌웨어 업데이트") {
                alert = .notice(title: "펌웨어 업데이트", message: connected
                    ? String(localized: "펌웨어 업데이트는 아직 지원하지 않습니다.")
                    : String(localized: "펌웨어를 업데이트하려면 먼저 기기를 연결해 주세요."))
            }
            */
            Button("데이터 업데이트") {
                sheet = .updateCatalog
            }
            if connected { modeMenu }
            Button("데이터 내보내기", action: exportLibrary)
            Button("기기 초기화", role: .destructive, action: requestReset)
                .disabled(amiLoop.busy)
        }
    }

    private func requestReset() {
        if connected {
            alert = .reset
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
        case .reset:
            Button("취소", role: .cancel) {}
            Button("기기 초기화", role: .destructive) {
                perform { try await amiLoop.reset() }
            }
        case .notice, .failure:
            Button("확인", role: .cancel) {}
        }
    }

    @ViewBuilder
    private func alertMessage(for presentation: SettingsAlert) -> some View {
        switch presentation {
        case .reset:
            Text("기기의 현재 데이터를 빈 태그로 교체한 뒤 설정을 초기화합니다.")
        case .notice(_, let message), .failure(let message):
            Text(message)
        }
    }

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
