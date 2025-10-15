import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showPhoneSheet = false
    @State private var showErrorAlert = false

    var body: some View {
        NavigationStack {
            ZStack {
                InvoiceColors.background
                    .ignoresSafeArea()

                VStack(spacing: InvoiceSpacing.xl) {
                    Spacer(minLength: 80)

                    header
                        .frame(maxWidth: .infinity)

                    loginButtons
                        .frame(maxWidth: .infinity)

                    Spacer()

                    footer
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, InvoiceSpacing.lg)
                .padding(.bottom, InvoiceSpacing.xl)
            }
            .navigationTitle("欢迎使用")
        }
        .sheet(isPresented: $showPhoneSheet) {
            NavigationStack {
                PhoneLoginView()
            }
            .environmentObject(appState)
        }
        .alert("登录失败", isPresented: $showErrorAlert, actions: {
            Button("好的", role: .cancel) { }
        }, message: {
            Text(appState.lastError ?? "请稍后再试。")
        })
        .onChange(of: appState.lastError) { _, newValue in
            showErrorAlert = newValue != nil
        }
    }

    private var header: some View {
        VStack(alignment: .center, spacing: InvoiceSpacing.sm) {
            Image(systemName: "doc.text.viewfinder")
                .font(.system(size: 64))
                .foregroundColor(InvoiceColors.primary)
                .padding(.bottom, InvoiceSpacing.sm)
            Text("发票识别助手")
                .font(.system(size: 28, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("快速拍照或上传发票，自动识别并保存关键信息。")
                .font(.system(size: 17))
                .foregroundColor(InvoiceColors.secondaryText)
                .multilineTextAlignment(.center)
        }
    }

    private var loginButtons: some View {
        VStack(spacing: InvoiceSpacing.md) {
            Button {
                appState.signInWithApple()
            } label: {
                Label("使用 Apple 登录", systemImage: "applelogo")
            }
            .buttonStyle(PrimaryFilledButtonStyle())

            Button {
                showPhoneSheet = true
            } label: {
                Label("手机号登录", systemImage: "iphone")
            }
            .buttonStyle(SecondaryGhostButtonStyle())

            NavigationLink {
                CredentialLoginView()
            } label: {
                Label("账号密码登录", systemImage: "person.text.rectangle")
            }
            .buttonStyle(SecondaryGhostButtonStyle())
        }
    }

    private var footer: some View {
        VStack(spacing: InvoiceSpacing.xs) {
            Text("登录即可同步历史记录，并享受完整识别体验。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
                .multilineTextAlignment(.center)

            HStack(spacing: InvoiceSpacing.xs) {
                Text("还没有账号？")
                    .font(.system(size: 15))
                    .foregroundColor(InvoiceColors.secondaryText)
                NavigationLink {
                    RegisterView()
                } label: {
                    Text("立即注册")
                        .font(.system(size: 15, weight: .semibold))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, InvoiceSpacing.sm)
    }
}
