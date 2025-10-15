import SwiftUI

struct PhoneLoginView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var phoneNumber: String = ""
    @State private var verificationCode: String = ""
    @State private var sentCode: String?
    @State private var isSending = false
    @State private var isVerifying = false
    @State private var countdown = 0
    @State private var showErrorAlert = false

    @FocusState private var focusedField: Field?

    private enum Field {
        case phone
        case code
    }

    private var canSendCode: Bool {
        !isSending && countdown == 0 && phoneNumber.count == 11
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                    Text("手机号登录")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(InvoiceColors.primary)
                    Text("输入手机号接收验证码，完成登录。")
                        .font(.system(size: 16))
                        .foregroundColor(InvoiceColors.secondaryText)
                }

                VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                    Text("手机号")
                        .invoiceSectionHeader()
                    TextField("请输入手机号", text: $phoneNumber)
                        .keyboardType(.numberPad)
                        .focused($focusedField, equals: .phone)
                        .onChange(of: phoneNumber) { _, newValue in
                            phoneNumber = String(newValue.prefix(11))
                        }
                        .minimalTextField(isFocused: focusedField == .phone)

                    if let sentCode {
                        Label("演示验证码：\(sentCode)", systemImage: "key.fill")
                            .font(.system(size: 13))
                            .foregroundColor(InvoiceColors.secondaryText)
                    }
                }

                VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
                    Text("验证码")
                        .invoiceSectionHeader()
                    HStack(spacing: InvoiceSpacing.md) {
                        TextField("6位验证码", text: $verificationCode)
                            .keyboardType(.numberPad)
                            .focused($focusedField, equals: .code)
                            .onChange(of: verificationCode) { _, newValue in
                                verificationCode = String(newValue.prefix(6))
                            }
                            .minimalTextField(isFocused: focusedField == .code)

                        Button(countdown > 0 ? "\(countdown)s" : "获取验证码") {
                            sendCode()
                        }
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.vertical, 10)
                        .padding(.horizontal, 14)
                        .background(InvoiceColors.surface)
                        .foregroundColor(InvoiceColors.primary)
                        .cornerRadius(InvoiceRadius.small)
                        .disabled(!canSendCode)
                        .opacity(canSendCode ? 1 : 0.4)
                    }
                }

                Button {
                    verify()
                } label: {
                    if isVerifying {
                        ProgressView()
                    } else {
                        Text("登录")
                    }
                }
                .buttonStyle(PrimaryFilledButtonStyle())
                .disabled(verificationCode.count != 6 || phoneNumber.count != 11 || isVerifying)
                .opacity(verificationCode.count == 6 && phoneNumber.count == 11 ? 1 : 0.6)

                Spacer(minLength: InvoiceSpacing.xl)
            }
            .padding(.horizontal, InvoiceSpacing.md)
            .padding(.top, InvoiceSpacing.xl)
            .padding(.bottom, InvoiceSpacing.xl)
        }
        .background(InvoiceColors.background.ignoresSafeArea())
        .navigationTitle("手机号登录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("取消") { dismiss() }
            }
        }
        .alert("登录失败", isPresented: $showErrorAlert) {
            Button("好的", role: .cancel) { }
        } message: {
            Text(appState.lastError ?? "请稍后再试。")
        }
        .onChange(of: appState.lastError) { _, newValue in
            showErrorAlert = newValue != nil
        }
        .onChange(of: countdown) { _, newValue in
            guard newValue > 0 else { return }
            Task {
                try await Task.sleep(nanoseconds: 1_000_000_000)
                if countdown > 0 {
                    countdown -= 1
                }
            }
        }
    }

    private func sendCode() {
        guard canSendCode else { return }
        isSending = true
        appState.sendVerificationCode(to: phoneNumber) { result in
            DispatchQueue.main.async {
                isSending = false
                switch result {
                case .success(let code):
                    sentCode = code
                    countdown = 60
                    focusedField = .code
                case .failure(let error):
                    appState.lastError = error.localizedDescription
                    showErrorAlert = true
                }
            }
        }
    }

    private func verify() {
        guard !isVerifying else { return }
        isVerifying = true
        appState.verifyPhoneNumber(phoneNumber, code: verificationCode) { result in
            DispatchQueue.main.async {
                isVerifying = false
                switch result {
                case .success:
                    dismiss()
                case .failure(let error):
                    appState.lastError = error.localizedDescription
                    showErrorAlert = true
                    focusedField = .code
                }
            }
        }
    }
}
