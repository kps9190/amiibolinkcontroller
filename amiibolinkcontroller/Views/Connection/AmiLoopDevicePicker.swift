import SwiftUI

/// 시작 화면, 설정, 행의 쓰기 버튼이 공유하는 선택기다. ready에서 시트를 닫고,
/// 연결 후 어떤 작업을 이어갈지는 선택기를 연 화면이 결정한다.
struct AmiLoopDevicePicker: View {
    let service: AmiLoopService
    @Environment(\.dismiss) private var dismiss
    @State private var showingFailure = false
    @State private var retryRequested = false

    var body: some View {
        NavigationStack {
            List {
                switch service.state {
                case .scanning:
                    if service.devices.isEmpty { progressRow("기기 검색 중") }
                    ForEach(service.devices, id: \.self) { id in
                        Button {
                            service.connect(id)
                        } label: {
                            LabeledContent("기기", value: String(id.uuidString.suffix(8)))
                        }
                    }
                case .connecting:
                    progressRow("기기 연결 중")
                case .retrying:
                    progressRow("기기 다시 연결 중")
                case .disconnecting:
                    progressRow("연결 해제 중")
                case .idle:
                    if retryRequested { progressRow("기기 검색 중") }
                case .ready:
                    EmptyView()
                }
            }
            .navigationTitle("기기 연결")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
            }
        }
        .onAppear {
            if service.state == .idle { service.scan() }
        }
        .onChange(of: service.state) { _, state in
            switch state {
            case .ready:
                dismiss()
            case .idle where service.connectionIssue == nil:
                service.scan()
            default:
                break
            }
        }
        .onChange(of: service.connectionIssue?.id) { _, id in
            if id != nil { showingFailure = true }
        }
        .alert("기기 연결 실패", isPresented: $showingFailure) {
            Button("다시 검색") { retryRequested = true }
            Button("취소", role: .cancel) { dismiss() }
        } message: {
            if let issue = service.connectionIssue {
                if issue.recommendsDeviceReset {
                    Text("\(issue.message)\n\n기기 중앙 버튼을 5초 이상 눌러 재설정한 뒤 다시 연결해 보세요.")
                } else {
                    Text(issue.message)
                }
            }
        }
        .task(id: retryRequested) {
            guard retryRequested else { return }
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            retryRequested = false
            service.scan()
        }
        .onDisappear {
            if service.state == .connecting || service.state == .scanning || service.state == .retrying {
                service.disconnect()
            }
        }
    }

    private func progressRow(_ title: LocalizedStringKey) -> some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
            Text(title)
        }
    }
}
