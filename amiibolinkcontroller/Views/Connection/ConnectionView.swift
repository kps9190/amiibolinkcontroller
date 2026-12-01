import SwiftUI

struct ConnectionView: View {
    let service: AmiLoopService
    let enterApp: () -> Void
    @State private var choosingDevice = false

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 24)
                    Image(.amiloop)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 293, maxHeight: 293)
                        .accessibilityHidden(true)

                    if service.state == .ready {
                        Text("기기와 연결되었습니다")
                            .font(.title3.bold())
                        VStack(spacing: 0) {
                            LabeledContent("기기 모델", value: service.profile?.rawValue ?? "—")
                                .padding(.vertical, 12)
                            Divider()
                            LabeledContent("펌웨어 버전", value: service.firmware ?? "—")
                                .padding(.vertical, 12)
                            Divider()
                            LabeledContent("마지막 모드", value: service.modeTitle ?? "—")
                                .padding(.vertical, 12)
                            Divider()
                            LabeledContent("마지막 전송", value: service.lastWrittenName ?? "—")
                                .padding(.vertical, 12)
                        }
                        .frame(maxWidth: 340)
                        Spacer(minLength: 20)
                        Button("계속", action: enterApp)
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                    } else {
                        Text("연결된 기기가 없습니다")
                            .font(.title3.bold())
                        Button("연결") { choosingDevice = true }
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                        Spacer(minLength: 20)
                        Button("연결하지 않고 앱으로", action: enterApp)
                            .buttonStyle(.glass)
                    }
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .frame(minHeight: max(0, geometry.size.height - 40))
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            }
            .defaultScrollAnchor(.center, for: .alignment)
        }
        .sheet(isPresented: $choosingDevice) {
            AmiLoopDevicePicker(service: service)
        }
    }
}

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
            Text(service.connectionIssue?.message ?? "")
        }
        .task(id: retryRequested) {
            guard retryRequested else { return }
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            retryRequested = false
            service.scan()
        }
        .onDisappear {
            if service.state == .connecting || service.state == .scanning { service.disconnect() }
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

#Preview {
    ConnectionView(service: AmiLoopService(), enterApp: {})
}
