//
//  SettingsView.swift
//  amiibolinkcontroller
//
//  Created by ming on 12/1/26.
//

import Foundation
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AmiLoopService.self) private var amiLoop
    @Environment(AmiiboLibrary.self) private var library
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(StartupScreen.preferenceKey) private var startupScreen = StartupScreen.defaultValue
    @State private var choosingDevice = false
    @State private var importingCatalog = false
    @State private var exporting = false
    @State private var exportDocument: LibraryExportDocument?
    @State private var alert: SettingsAlert?

    private enum SettingsAlert {
        case reset
        case notice(String)

        var title: LocalizedStringKey {
            switch self {
            case .reset: "기기를 초기화할까요?"
            case .notice: "안내"
            }
        }
    }

    private var connected: Bool { amiLoop.state == .ready }

    var body: some View {
        NavigationStack {
            Group {
                if horizontalSizeClass == .regular {
                    GeometryReader { geometry in
                        let columnSpacing: CGFloat = 28

                        HStack(spacing: columnSpacing) {
                            VStack(spacing: 0) {
                                ScrollView {
                                    devicePanel
                                        .padding(20)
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
            .navigationTitle("설정")
        }
        .sheet(isPresented: $choosingDevice) { AmiLoopDevicePicker(service: amiLoop) }
        .sheet(isPresented: $importingCatalog) { CatalogUpdateView() }
        .fileExporter(isPresented: $exporting, document: exportDocument,
                      contentType: .folder, defaultFilename: "Device Data") { result in
            exportDocument = nil
            if case .failure(let error) = result { alert = .notice(error.localizedDescription) }
        }
        .alert(alert?.title ?? "", isPresented: Binding(
            get: { alert != nil },
            set: { if !$0 { alert = nil } }
        ), presenting: alert) { presentation in
            switch presentation {
            case .reset:
                Button("취소", role: .cancel) {}
                Button("기기 초기화", role: .destructive) { perform { try await amiLoop.reset() } }
            case .notice:
                Button("확인", role: .cancel) {}
            }
        } message: { presentation in
            switch presentation {
            case .reset:
                if amiLoop.profile == .amiLoop {
                    Text("기기의 현재 데이터를 빈 태그로 교체한 뒤 설정을 초기화합니다.")
                } else if amiLoop.profile == .amiiboLink {
                    Text("이 작업은 기기를 공장 출하 상태로 초기화합니다.")
                }
            case .notice(let message):
                Text(message)
            }
        }
    }

    @ViewBuilder
    private var devicePanel: some View {
        if connected {
            HStack(spacing: 12) {
                Image(.amiloop)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 128)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("기기 모델: \(amiLoop.profile?.rawValue ?? "—")")
                    Text("펌웨어 버전: \(amiLoop.firmware ?? "—")")
                    Text("데이터 버전: \(library.catalogVersion.map(String.init) ?? "—")")
                    Text("현재 모드: \(modeValue)")
                    Text("현재 데이터: \(amiLoop.lastWrittenName ?? "—")")
                }
                .font(.subheadline)
            }
            .padding(.vertical, 12)
        } else {
            Button("기기 연결") { choosingDevice = true }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(amiLoop.state != .idle)
                .frame(maxWidth: .infinity, minHeight: 146)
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
        Section {
            Picker("시작 화면", selection: $startupScreen) {
                Text("게임").tag(StartupScreen.games)
                Text("즐겨찾기").tag(StartupScreen.favourites)
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("startupScreenPicker")
        }

        Section {
            Button("펌웨어 업데이트") {
                alert = .notice(connected
                    ? String(localized: "펌웨어 업데이트 방식이 아직 연결되지 않았습니다.")
                    : String(localized: "펌웨어를 업데이트하려면 먼저 기기를 연결해 주세요."))
            }
            Button("데이터 업데이트") {
                importingCatalog = true
            }
            if connected {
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
                    LabeledContent("현재 모드", value: modeValue)
                }
                .disabled(amiLoop.busy)
            }
            Button("데이터 내보내기", action: exportLibrary)
            Button("기기 초기화", role: .destructive) {
                if connected { alert = .reset }
                else { alert = .notice(String(localized: "기기를 먼저 연결해 주세요.")) }
            }
            .disabled(amiLoop.busy)
        }

        if connected, let progress = amiLoop.progress {
            ProgressView("태그 전송 중", value: progress)
        }
    }

    private var modeValue: String {
        amiLoop.modeTitle ?? "—"
    }

    private func exportLibrary() {
        do {
            guard let snapshot = try library.makeExport() else {
                alert = .notice(String(localized: "내보낼 데이터가 없습니다."))
                return
            }
            exportDocument = LibraryExportDocument(snapshot: snapshot)
            exporting = true
        } catch {
            alert = .notice(error.localizedDescription)
        }
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        Task {
            do { try await action() }
            catch { alert = .notice(error.localizedDescription) }
        }
    }
}

#Preview {
    SettingsView()
        .environment(AmiLoopService())
        .environment(AmiiboLibrary())
}
