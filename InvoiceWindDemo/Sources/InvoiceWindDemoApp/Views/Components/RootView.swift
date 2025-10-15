import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Group {
            if appState.isLoggedIn {
                MainTabView()
            } else {
                LoginView()
            }
        }
        .animation(.easeInOut, value: appState.isLoggedIn)
    }
}

private struct MainTabView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView {
            HomeContainerView()
                .tabItem {
                    Label("识别", systemImage: "camera.viewfinder")
                }

            GalleryView()
                .tabItem {
                    Label("图库", systemImage: "photo.on.rectangle")
                }

            OverviewTabView()
                .tabItem {
                    Label("总览", systemImage: "tablecells")
                }

            SettingsView()
                .tabItem {
                    Label("设置", systemImage: "gearshape")
                }
        }
    }
}

private struct OverviewTabView: View {
    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            InvoiceTableView()
                .navigationTitle("发票总览")
        }
        .environmentObject(historyStore)
        .environmentObject(snapshotStore)
        .environmentObject(appState)
    }
}
