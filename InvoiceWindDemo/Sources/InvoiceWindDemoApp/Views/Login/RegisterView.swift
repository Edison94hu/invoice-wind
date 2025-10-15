import SwiftUI

struct RegisterView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var username: String = ""
    @State private var email: String
    @State private var password: String = ""
    @State private var confirmPassword: String = ""
    @State private var agreedToTerms = true
    @State private var isRegistering = false
    @State private var showErrorAlert = false

    @FocusState private var focusedField: Field?

    private enum Field {
        case username
        case email
        case password
        case confirmPassword
    }

    init(initialEmail: String = "") {
        _email = State(initialValue: initialEmail)
    }

    private var isFormValid: Bool {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedEmail.isEmpty
            && trimmedEmail.contains("@")
            && trimmedEmail.contains(".")
            && !trimmedUsername.isEmpty
            && password.count >= 6
            && password == confirmPassword
            && agreedToTerms
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                header
                formCard
                agreementToggle
                actionArea
                footer
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.top, InvoiceSpacing.xl)
            .padding(.bottom, InvoiceSpacing.xl)
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .navigationTitle("注册账号")
        .navigationBarTitleDisplayMode(.inline)
        .alert("注册失败", isPresented: $showErrorAlert) {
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
            Text("创建你的发票识别账号")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("注册后可同步 OCR 调用次数、订阅信息与历史记录。")
                .font(.system(size: 16))
                .foregroundColor(InvoiceColors.secondaryText)
        }
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.lg) {
            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("用户名")
                    .invoiceSectionHeader()
                TextField("用于展示的昵称", text: $username)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.default)
                    .focused($focusedField, equals: .username)
                    .minimalTextField(isFocused: focusedField == .username)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("邮箱")
                    .invoiceSectionHeader()
                TextField("用于登录和接收通知", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .focused($focusedField, equals: .email)
                    .minimalTextField(isFocused: focusedField == .email)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("密码")
                    .invoiceSectionHeader()
                SecureField("至少 6 位字符", text: $password)
                    .focused($focusedField, equals: .password)
                    .minimalTextField(isFocused: focusedField == .password)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("确认密码")
                    .invoiceSectionHeader()
                SecureField("再次输入密码", text: $confirmPassword)
                    .focused($focusedField, equals: .confirmPassword)
                    .minimalTextField(isFocused: focusedField == .confirmPassword)
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private var agreementToggle: some View {
        Toggle(isOn: $agreedToTerms) {
            HStack(alignment: .top, spacing: InvoiceSpacing.xs) {
                Text("我已阅读并同意")
                    .font(.system(size: 14))
                    .foregroundColor(InvoiceColors.secondaryText)
                Button("《服务协议》") { }
                    .font(.system(size: 14, weight: .medium))
                    .buttonStyle(.plain)
                Text("与")
                    .font(.system(size: 14))
                    .foregroundColor(InvoiceColors.secondaryText)
                Button("《隐私政策》") { }
                    .font(.system(size: 14, weight: .medium))
                    .buttonStyle(.plain)
            }
        }
        .tint(InvoiceColors.primary)
    }

    private var actionArea: some View {
        Button {
            register()
        } label: {
            if isRegistering {
                ProgressView()
            } else {
                Text("注册并登录")
            }
        }
        .buttonStyle(PrimaryFilledButtonStyle())
        .disabled(!isFormValid || isRegistering)
        .opacity(isFormValid ? 1 : 0.6)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text("小贴士")
                .invoiceSectionHeader()
            Text("演示账号的订阅计划和 OCR 配额会随机生成，方便在设置页查看效果。")
                .font(.system(size: 14))
                .foregroundColor(InvoiceColors.secondaryText)
        }
    }

    private func register() {
        guard isFormValid, !isRegistering else { return }
        isRegistering = true
        appState.registerAccount(username: username, email: email, password: password) { result in
            switch result {
            case .success:
                dismiss()
            case .failure:
                showErrorAlert = true
            }
            isRegistering = false
        }
    }
}
