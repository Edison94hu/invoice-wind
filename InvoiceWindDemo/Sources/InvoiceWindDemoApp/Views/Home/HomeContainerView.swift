import SwiftUI

struct HomeContainerView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore
    @State private var showHistory = false
    @State private var showErrorAlert = false

    var body: some View {
        NavigationStack {
            mainContent
        }
        .onChange(of: appState.recognitionState) { _, newValue in
            if case .failed(let message) = newValue {
                appState.lastError = message
                showErrorAlert = true
            } else {
                showErrorAlert = false
            }
        }
        .onChange(of: showErrorAlert) { _, newValue in
            if !newValue {
                appState.resetRecognitionState()
            }
        }
    }

    private var draftBinding: Binding<InvoiceDraft?> {
        Binding(
            get: { appState.currentDraft },
            set: { appState.setCurrentDraft($0) }
        )
    }

    @ViewBuilder
    private var mainContent: some View {
        HomeView()
            .navigationTitle("发票识别")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(InvoiceColors.background, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .tint(InvoiceColors.primary)
            .toolbar { toolbarContent }
            .sheet(isPresented: $showHistory, content: historySheet)
            .sheet(item: draftBinding, content: recognitionSheet)
            .alert("识别失败", isPresented: $showErrorAlert, actions: {
                Button("好的") { }
            }, message: {
                Text(appState.lastError ?? "请重试。")
            })
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button {
                appState.logout()
            } label: {
                Text("退出登录")
                    .font(.system(size: 15))
                    .foregroundColor(InvoiceColors.primary)
            }
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            HStack(spacing: InvoiceSpacing.sm) {
                Button {
                    showHistory = true
                } label: {
                    Image(systemName: "clock.arrow.circlepath")
                        .foregroundColor(InvoiceColors.primary)
                }
                .accessibilityLabel("查看历史记录")
            }
        }
    }

    @ViewBuilder
    private func historySheet() -> some View {
        NavigationStack {
            HistoryListView()
                .navigationTitle("历史记录")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") { showHistory = false }
                    }
                }
        }
        .environmentObject(historyStore)
    }

    @ViewBuilder
    private func recognitionSheet(draft: InvoiceDraft) -> some View {
        NavigationStack {
            RecognitionResultView(draft: draft)
        }
        .environmentObject(appState)
        .environmentObject(historyStore)
        .environmentObject(snapshotStore)
        .presentationDetents([.large])
    }
}
