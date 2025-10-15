import SwiftUI

struct PasswordChangeView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var currentPassword: String = ""
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""
    @State private var isUpdating = false
    @State private var alertContext: AlertContext?

    @FocusState private var focusedField: Field?

    private enum Field {
        case current
        case new
        case confirm
    }

    private var session: UserSession? {
        appState.session
    }

    private var canSubmit: Bool {
        newPassword.count >= 6
            && !currentPassword.isEmpty
            && newPassword == confirmPassword
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                header
                if let session {
                    accountSummary(for: session)
                    formCard
                    actionButton
                } else {
                    infoCard
                }
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.top, InvoiceSpacing.xl)
            .padding(.bottom, InvoiceSpacing.xl)
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .navigationTitle("修改密码")
        .navigationBarTitleDisplayMode(.inline)
        .alert(item: $alertContext) { context in
            Alert(
                title: Text(context.title),
                message: Text(context.message),
                dismissButton: .default(Text("好的"), action: {
                    if context.isSuccess {
                        dismiss()
                    }
                })
            )
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text("更新登录密码")
                .font(.system(size: 24, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("建议定期更新密码，并避免与其他服务使用相同的组合。")
                .font(.system(size: 16))
                .foregroundColor(InvoiceColors.secondaryText)
        }
    }

    private func accountSummary(for session: UserSession) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
            Text(session.profile.username)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            HStack(spacing: InvoiceSpacing.sm) {
                Label(session.profile.planName, systemImage: "sparkles")
                    .font(.system(size: 14, weight: .medium))
                Label(session.profile.email, systemImage: "envelope")
                    .font(.system(size: 14))
            }
            .foregroundColor(InvoiceColors.secondaryText)
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private var formCard: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.lg) {
            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("当前密码")
                    .invoiceSectionHeader()
                SecureField("输入当前密码", text: $currentPassword)
                    .focused($focusedField, equals: .current)
                    .minimalTextField(isFocused: focusedField == .current)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("新密码")
                    .invoiceSectionHeader()
                SecureField("至少 6 位字符", text: $newPassword)
                    .focused($focusedField, equals: .new)
                    .minimalTextField(isFocused: focusedField == .new)
            }

            VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                Text("确认新密码")
                    .invoiceSectionHeader()
                SecureField("再次输入新密码", text: $confirmPassword)
                    .focused($focusedField, equals: .confirm)
                    .minimalTextField(isFocused: focusedField == .confirm)
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private var actionButton: some View {
        Button {
            updatePassword()
        } label: {
            if isUpdating {
                ProgressView()
            } else {
                Text("保存新密码")
            }
        }
        .buttonStyle(PrimaryFilledButtonStyle())
        .disabled(!canSubmit || isUpdating)
        .opacity(canSubmit ? 1 : 0.6)
    }

    private var infoCard: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            Label("需要登录后才能修改密码", systemImage: "lock")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("请先使用账号密码登录，或通过绑定手机号、邮箱联系管理员重置。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
            Button("返回登录") {
                dismiss()
            }
            .buttonStyle(SecondaryGhostButtonStyle())
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private func updatePassword() {
        guard canSubmit, !isUpdating else { return }
        guard session != nil else {
            alertContext = AlertContext(
                title: "未登录",
                message: "请先登录后再尝试修改密码。",
                isSuccess: false
            )
            return
        }
        isUpdating = true
        appState.changePassword(currentPassword: currentPassword, newPassword: newPassword) { result in
            switch result {
            case .success:
                alertContext = AlertContext(
                    title: "修改成功",
                    message: "密码已更新，下次登录请使用新密码。",
                    isSuccess: true
                )
            case .failure:
                alertContext = AlertContext(
                    title: "修改失败",
                    message: appState.lastError ?? "请稍后再试。",
                    isSuccess: false
                )
            }
            isUpdating = false
        }
    }
}

private struct AlertContext: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let isSuccess: Bool
}
