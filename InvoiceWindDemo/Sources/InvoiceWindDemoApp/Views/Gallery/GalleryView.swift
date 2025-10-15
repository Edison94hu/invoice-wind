import SwiftUI

struct GalleryView: View {
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore
    @State private var selectedFilter: Filter = .all
    @State private var presentedSnapshots: [InvoiceSnapshot] = []
    @State private var selectedIndex: Int = 0
    @State private var isPresentingDetail = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 1), count: 3)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                filterPicker
                    .padding(.horizontal, InvoiceSpacing.lg)
                    .padding(.top, InvoiceSpacing.lg)

                if filteredSnapshots.isEmpty {
                    emptyState
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.top, InvoiceSpacing.md)
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 1) {
                            ForEach(Array(filteredSnapshots.enumerated()), id: \.element.id) { index, snapshot in
                                Button {
                                    presentedSnapshots = filteredSnapshots
                                    selectedIndex = index
                                    isPresentingDetail = true
                                } label: {
                                    GalleryCard(snapshot: snapshot)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .background(InvoiceColors.background)
                        .padding(.top, InvoiceSpacing.md)
                    }
                }
            }
            .navigationTitle("发票图库")
        }
        .fullScreenCover(isPresented: $isPresentingDetail) {
            GalleryDetailView(
                snapshots: presentedSnapshots,
                initialIndex: selectedIndex,
                isPresented: $isPresentingDetail
            )
            .environmentObject(snapshotStore)
        }
    }

    private var filteredSnapshots: [InvoiceSnapshot] {
        switch selectedFilter {
        case .all:
            return snapshotStore.snapshots
        case .camera:
            return snapshotStore.snapshots.filter { $0.source == .camera }
        case .upload:
            return snapshotStore.snapshots.filter { $0.source == .upload }
        }
    }

    private var filterPicker: some View {
        Picker("来源", selection: $selectedFilter) {
            ForEach(Filter.allCases, id: \.self) { filter in
                Text(filter.title)
                    .tag(filter)
            }
        }
        .pickerStyle(.segmented)
    }

    private var emptyState: some View {
        VStack(spacing: InvoiceSpacing.sm) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 48))
                .foregroundColor(InvoiceColors.secondaryText)
            Text("暂无发票图片")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("拍照或导入后会自动保存原图与展平图，方便对比。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(InvoiceSpacing.xl)
    }

    private enum Filter: CaseIterable {
        case all
        case camera
        case upload

        var title: String {
            switch self {
            case .all: return "全部"
            case .camera: return "相机拍摄"
            case .upload: return "文件导入"
            }
        }
    }
}

private struct GalleryCard: View {
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore
    let snapshot: InvoiceSnapshot

    var body: some View {
        Color(.secondarySystemBackground)
            .overlay {
                if let preview = snapshotStore.image(for: snapshot, kind: .processed) ?? snapshotStore.image(for: snapshot, kind: .original) {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "doc.viewfinder")
                        .font(.system(size: 22))
                        .foregroundColor(InvoiceColors.secondaryText)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .clipped()
    }
}
