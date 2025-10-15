import SwiftUI

struct CredentialLoginView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var identifier: String = ""
    @State private var password: String = ""
    @State private var isLoggingIn = false
    @State private var showErrorAlert = false

    @FocusState private var focusedField: Field?

    private enum Field {
        case identifier
        case password
    }

    private var isFormValid: Bool {
        !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && password.count >= 6
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                header
                formCard
                actionArea
                helpSection
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.top, InvoiceSpacing.xl)
            .padding(.bottom, InvoiceSpacing.xl)
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .navigationTitle("账号密码登录")
        .navigationBarTitleDisplayMode(.inline)
        .alert("登录失败", isPresented: $showErrorAlert) {
            Button("好的", role: .cancel) { }
        } message: {
            Text(appState.lastError ?? "请稍后再试。")
        }
        .onChange(of: appState.lastError) { _, newValue in
            showErrorAlert = newValue != nil
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text("使用账号和密码登录")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("推荐用于企业或订阅用户，可同步调用次数和历史记录。")
                .font(.system(size: 16))
                .foregroundColor(InvoiceColors.secondaryText)
        }
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.lg) {
            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("账号或邮箱")
                    .invoiceSectionHeader()
                TextField("请输入注册邮箱或用户名", text: $identifier)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .focused($focusedField, equals: .identifier)
                    .minimalTextField(isFocused: focusedField == .identifier)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("密码")
                    .invoiceSectionHeader()
                SecureField("请输入密码", text: $password)
                    .focused($focusedField, equals: .password)
                    .minimalTextField(isFocused: focusedField == .password)
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private var actionArea: some View {
        VStack(spacing: InvoiceSpacing.md) {
            Button {
                signIn()
            } label: {
                if isLoggingIn {
                    ProgressView()
                } else {
                    Text("登录")
                }
            }
            .buttonStyle(PrimaryFilledButtonStyle())
            .disabled(!isFormValid || isLoggingIn)
            .opacity(isFormValid ? 1 : 0.6)

            HStack {
                NavigationLink {
                    RegisterView(initialEmail: identifier)
                } label: {
                    Text("注册账号")
                        .font(.system(size: 15, weight: .medium))
                }
                .buttonStyle(.plain)
                Spacer()
                NavigationLink {
                    PasswordChangeView()
                } label: {
                    Text("忘记密码？")
                        .font(.system(size: 15, weight: .medium))
                }
                .buttonStyle(.plain)
            }
            .foregroundColor(InvoiceColors.primary)
        }
    }

    private var helpSection: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text("提示")
                .invoiceSectionHeader()
            Text("演示环境会在登录成功后自动生成示例账号信息。")
                .font(.system(size: 14))
                .foregroundColor(InvoiceColors.secondaryText)
        }
    }

    private func signIn() {
        guard isFormValid, !isLoggingIn else { return }
        isLoggingIn = true
        appState.loginWithCredentials(identifier: identifier, password: password) { result in
            switch result {
            case .success:
                dismiss()
            case .failure:
                showErrorAlert = true
            }
            isLoggingIn = false
        }
    }
}
