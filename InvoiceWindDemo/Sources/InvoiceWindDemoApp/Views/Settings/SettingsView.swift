import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var historyStore: HistoryStore
    @EnvironmentObject private var snapshotStore: InvoiceSnapshotStore

    @State private var showPasswordSheet = false

    private var session: UserSession? {
        appState.session
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: InvoiceSpacing.xl) {
                    if let session {
                        profileCard(for: session)
                        usageCard(for: session.profile)
                        statisticsCard
                        managementSection(for: session)
                        aboutSection
                    } else {
                        placeholderCard
                    }
                }
                .padding(.horizontal, InvoiceSpacing.md)
                .padding(.vertical, InvoiceSpacing.xl)
            }
            .background(InvoiceColors.background.ignoresSafeArea())
            .navigationTitle("设置")
        }
        .sheet(isPresented: $showPasswordSheet) {
            NavigationStack {
                PasswordChangeView()
            }
            .environmentObject(appState)
        }
    }

    private func profileCard(for session: UserSession) -> some View {
        HStack(alignment: .center, spacing: InvoiceSpacing.md) {
            avatarView(initials: session.profile.initials, seed: session.profile.avatarSeed)
                .frame(width: 64, height: 64)

            VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                Text(session.profile.username)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(InvoiceColors.primary)
                Text(session.profile.email)
                    .font(.system(size: 15))
                    .foregroundColor(InvoiceColors.secondaryText)
                Label(session.profile.planName, systemImage: "sparkles")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(InvoiceColors.secondaryText)
            }

            Spacer()
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private func usageCard(for profile: UserProfile) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            HStack {
                Text("OCR 调用次数")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(InvoiceColors.primary)
                Spacer()
                Text("\(profile.ocrUsed)/\(profile.ocrQuota)")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(InvoiceColors.secondaryText)
            }

            ProgressView(value: profile.usageProgress)
                .progressViewStyle(.linear)

            HStack {
                usageStat(title: "已使用", value: "\(profile.ocrUsed)")
                Spacer()
                usageStat(title: "剩余额度", value: "\(profile.remainingQuota)")
                Spacer()
                usageStat(title: "订阅计划", value: profile.planName)
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private var statisticsCard: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            Text("数据概览")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)

            HStack(spacing: InvoiceSpacing.md) {
                statBlock(title: "历史记录", value: "\(historyStore.records.count)")
                statBlock(title: "图库快照", value: "\(snapshotStore.snapshots.count)")
                statBlock(title: "当前草稿", value: appState.currentDraft == nil ? "0" : "1")
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private func managementSection(for session: UserSession) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            Text("账号管理")
                .invoiceSectionHeader()

            VStack(spacing: InvoiceSpacing.sm) {
                SettingRow(
                    icon: "key.horizontal",
                    title: "修改密码",
                    subtitle: "定期更新密码确保账号安全"
                ) {
                    showPasswordSheet = true
                }

                SettingRow(
                    icon: "arrow.triangle.2.circlepath",
                    title: "刷新调用次数",
                    subtitle: "同步服务端最新剩余额度"
                ) {
                    simulateUsageRefresh()
                }

                SettingRow(
                    icon: "questionmark.circle",
                    title: "帮助与反馈",
                    subtitle: "联系管理员或查看 FAQ"
                ) { }
                .disabled(true)
                .opacity(0.6)
            }

            Button(role: .destructive) {
                appState.logout()
            } label: {
                Text("退出登录")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color.red.opacity(0.12))
                    .foregroundColor(Color.red)
                    .cornerRadius(InvoiceRadius.medium)
            }
            .buttonStyle(.plain)
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.sm) {
            Text("关于")
                .invoiceSectionHeader()
            VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                Text("Invoice Wind Demo")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(InvoiceColors.primary)
                Text("版本 \(Bundle.main.shortVersionString ?? "1.0") (Build \(Bundle.main.buildNumber ?? "1"))")
                    .font(.system(size: 13))
                    .foregroundColor(InvoiceColors.secondaryText)
                Text("设计语言延续 Notion 的黑白灰极简风格，所有组件均基于统一 Design System。")
                    .font(.system(size: 13))
                    .foregroundColor(InvoiceColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private var placeholderCard: some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.md) {
            Text("尚未登录")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text("请返回登录页，完成账号认证后即可查看设置和订阅信息。")
                .font(.system(size: 15))
                .foregroundColor(InvoiceColors.secondaryText)
        }
        .padding(InvoiceSpacing.lg)
        .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                .stroke(InvoiceColors.border, lineWidth: 1)
        )
    }

    private func usageStat(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(InvoiceColors.secondaryText)
            Text(value)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
        }
    }

    private func statBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
            Text(value)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(InvoiceColors.primary)
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(InvoiceColors.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(InvoiceColors.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
    }

    private func avatarView(initials: String, seed: String) -> some View {
        let color = avatarColor(for: seed)
        return Text(initials)
            .font(.system(size: 22, weight: .semibold))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                LinearGradient(
                    colors: [color.opacity(0.75), color],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func avatarColor(for seed: String) -> Color {
        var hash = UInt64(0)
        seed.unicodeScalars.forEach { scalar in
            hash = hash &* 1099511628211 &+ UInt64(scalar.value)
        }
        let hue = Double(hash % 360) / 360.0
        return Color(hue: hue, saturation: 0.45, brightness: 0.85)
    }

    private func simulateUsageRefresh() {
        guard let session = appState.session else { return }
        let used = max(0, session.profile.ocrUsed - Int.random(in: 5...30))
        appState.updateSessionProfile { profile in
            profile.ocrUsed = min(profile.ocrQuota, used)
        }
    }
}

private struct SettingRow: View {
    let icon: String
    let title: String
    var subtitle: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: InvoiceSpacing.md) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(InvoiceColors.primary)
                    .frame(width: 44, height: 44)
                    .background(InvoiceColors.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: InvoiceSpacing.xs) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(InvoiceColors.primary)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.system(size: 13))
                            .foregroundColor(InvoiceColors.secondaryText)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(InvoiceColors.secondaryText)
            }
            .padding(.vertical, InvoiceSpacing.sm)
            .padding(.horizontal, InvoiceSpacing.md)
            .background(InvoiceColors.surface, in: RoundedRectangle(cornerRadius: InvoiceRadius.medium))
            .overlay(
                RoundedRectangle(cornerRadius: InvoiceRadius.medium)
                    .stroke(InvoiceColors.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private extension Bundle {
    var shortVersionString: String? {
        infoDictionary?["CFBundleShortVersionString"] as? String
    }

    var buildNumber: String? {
        infoDictionary?["CFBundleVersion"] as? String
    }
}
