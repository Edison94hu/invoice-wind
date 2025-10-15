import SwiftUI

struct GalleryDetailView: View {
    let snapshots: [InvoiceSnapshot]
    @Binding var isPresented: Bool
    let initialIndex: Int

    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore

    @State private var currentIndex: Int
    @State private var modeSelections: [UUID: Mode] = [:]
    @State private var showInfoSheet = false
    @State private var showShareSheet = false
    @State private var shareItems: [Any] = []

    init(snapshots: [InvoiceSnapshot], initialIndex: Int, isPresented: Binding<Bool>) {
        self.snapshots = snapshots
        self._isPresented = isPresented
        self.initialIndex = initialIndex
        _currentIndex = State(initialValue: initialIndex)
    }

enum Mode: String, CaseIterable, Identifiable {
        case processed
        case original

        var id: String { rawValue }

        var title: String {
            switch self {
            case .processed: return "展平后"
            case .original: return "原始图"
            }
        }
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            TabView(selection: $currentIndex) {
                ForEach(Array(snapshots.enumerated()), id: \.element.id) { index, snapshot in
                    GalleryDetailPageView(
                        snapshot: snapshot,
                        mode: modeBinding(for: snapshot)
                    )
                    .environmentObject(snapshotStore)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            topOverlay
            bottomOverlay
        }
        .sheet(isPresented: $showShareSheet, onDismiss: { shareItems = [] }) {
            ShareSheet(activityItems: shareItems)
        }
        .sheet(isPresented: $showInfoSheet) {
            NavigationStack {
                ScrollView {
                    infoView
                        .padding(.horizontal, InvoiceSpacing.md)
                        .padding(.top, InvoiceSpacing.lg)
                }
                .background(InvoiceColors.background)
                .navigationTitle("信息")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") { showInfoSheet = false }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }

    private var currentSnapshot: InvoiceSnapshot? {
        snapshots.indices.contains(currentIndex) ? snapshots[currentIndex] : nil
    }

    private func modeBinding(for snapshot: InvoiceSnapshot) -> Binding<Mode> {
        Binding {
            modeSelections[snapshot.id] ?? defaultMode(for: snapshot)
        } set: { newValue in
            modeSelections[snapshot.id] = newValue
        }
    }

    private func defaultMode(for snapshot: InvoiceSnapshot) -> Mode {
        if hasProcessed(snapshot) {
            return .processed
        }
        return .original
    }

    private func hasProcessed(_ snapshot: InvoiceSnapshot) -> Bool {
        snapshot.processedState == .success && snapshotStore.imageData(for: snapshot, kind: .processed) != nil
    }

    private func hasOriginal(_ snapshot: InvoiceSnapshot) -> Bool {
        snapshotStore.imageData(for: snapshot, kind: .original) != nil
    }

    private var topOverlay: some View {
        VStack {
            LinearGradient(colors: [Color.black.opacity(0.6), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 150)
                .overlay(topBar.padding(.horizontal, InvoiceSpacing.md).padding(.top, InvoiceSpacing.lg), alignment: .top)
            Spacer()
        }
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(spacing: InvoiceSpacing.md) {
            Button {
                isPresented = false
            } label: {
                controlIcon("xmark")
            }

            Spacer()

            if let snapshot = currentSnapshot, hasAnyImage(snapshot) {
                Button {
                    presentShareSheet(for: snapshot)
                } label: {
                    controlIcon("square.and.arrow.up")
                }
            }

            if currentSnapshot != nil {
                Button {
                    showInfoSheet = true
                } label: {
                    controlIcon("info.circle")
                }
            }
        }
    }

    private func controlIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 18, weight: .semibold))
            .foregroundColor(.white)
            .padding(8)
            .background(Color.black.opacity(0.35), in: Circle())
    }

    private var bottomOverlay: some View {
        VStack {
            Spacer()
            LinearGradient(colors: [.clear, Color.black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
                .frame(height: 180)
                .overlay(bottomControlContent.padding(.horizontal, InvoiceSpacing.lg).padding(.bottom, InvoiceSpacing.lg), alignment: .bottom)
        }
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var bottomControlContent: some View {
        if let snapshot = currentSnapshot {
            if hasOriginal(snapshot) && hasProcessed(snapshot) {
                Picker("模式", selection: modeBinding(for: snapshot)) {
                    ForEach(Mode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.bottom, InvoiceSpacing.sm)
            }

            Text(processedStatusText(for: snapshot))
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.85))
        }
    }

    private func processedStatusText(for snapshot: InvoiceSnapshot) -> String {
        switch snapshot.processedState {
        case .success:
            return "展平图：已生成"
        case .failed:
            return "展平图：未生成"
        case .unknown:
            return hasProcessed(snapshot) ? "展平图：已生成" : "展平图：未知"
        }
    }

    private func hasAnyImage(_ snapshot: InvoiceSnapshot) -> Bool {
        hasProcessed(snapshot) || hasOriginal(snapshot)
    }

    private func presentShareSheet(for snapshot: InvoiceSnapshot) {
        var items: [Any] = []
        if let processed = snapshotStore.image(for: snapshot, kind: .processed) {
            items.append(processed)
        }
        if let original = snapshotStore.image(for: snapshot, kind: .original) {
            items.append(original)
        }
        guard !items.isEmpty else { return }
        shareItems = items
        showShareSheet = true
    }

    private var infoView: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
            if let snapshot = currentSnapshot ?? snapshots[safe: currentIndex] {
                Text("信息")
                    .invoiceSectionHeader()

                VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                    infoRow(title: "来源", value: snapshot.source == .camera ? "相机拍摄" : "文件导入")
                    infoRow(title: "创建时间", value: DateFormatter.galleryDetailFormatter.string(from: snapshot.createdAt))
                    infoRow(title: "展平图", value: processedStatusText(for: snapshot))
                }
                .padding(InvoiceSpacing.md)
                .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
            }
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(InvoiceColors.secondaryText)
            Spacer()
            Text(value)
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.primary)
        }
    }
}

private struct GalleryDetailPageView: View {
    let snapshot: InvoiceSnapshot
    @Binding var mode: GalleryDetailView.Mode
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore

    var body: some View {
        ZoomableScrollView(minScale: 1, maxScale: 5) {
            if let image = imageForMode() {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .background(Color.black)
            } else {
                Color.black
                    .overlay {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundColor(.orange)
                    }
            }
        }
        .ignoresSafeArea()
    }

    private func imageForMode() -> UIImage? {
        switch mode {
        case .processed:
            if let image = snapshotStore.image(for: snapshot, kind: .processed) {
                return image
            }
            fallthrough
        case .original:
            return snapshotStore.image(for: snapshot, kind: .original)
        }
    }
}

private extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

private extension DateFormatter {
    static let galleryDetailFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()
}
