import Foundation

protocol AuthService {
    func signInWithApple() async throws -> UserSession
    func sendVerificationCode(to phoneNumber: String) async throws -> String
    func verifyPhoneNumber(_ phoneNumber: String, code: String) async throws -> UserSession
    func loginWithCredentials(identifier: String, password: String) async throws -> UserSession
    func registerAccount(username: String, email: String, password: String) async throws -> UserSession
    func changePassword(for userId: String, currentPassword: String, newPassword: String) async throws
}

enum AuthServiceError: LocalizedError {
    case invalidPhoneNumber
    case invalidCode
    case rateLimited
    case invalidCredentials
    case accountAlreadyExists
    case weakPassword
    case userNotFound
    case incorrectPassword
    case passwordNotSet

    var errorDescription: String? {
        switch self {
        case .invalidPhoneNumber:
            return "请输入有效的手机号。"
        case .invalidCode:
            return "验证码不正确，请重试。"
        case .rateLimited:
            return "请求过于频繁，请稍后再试。"
        case .invalidCredentials:
            return "账号或密码错误。"
        case .accountAlreadyExists:
            return "该邮箱或用户名已存在。"
        case .weakPassword:
            return "密码至少需要 6 位字符。"
        case .userNotFound:
            return "未找到对应用户。"
        case .incorrectPassword:
            return "当前密码不正确。"
        case .passwordNotSet:
            return "该账号未设置密码，无法修改。"
        }
    }
}

/// Demo implementation that emulates authentication without external services.
final class DemoAuthService: AuthService {
    private struct Account {
        var id: String
        var username: String
        var email: String
        var password: String?
        var provider: AuthProvider
        var avatarSeed: String
        var planName: String
        var ocrQuota: Int
        var ocrUsed: Int
    }

    private var accounts: [String: Account] = [:]
    private var accountsByEmail: [String: String] = [:]
    private var accountsByUsername: [String: String] = [:]

    private var issuedCodes: [String: String] = [:]
    private var lastCodeTimestamps: [String: Date] = [:]
    private let cooldown: TimeInterval = 30

    init() {
        seedDemoAccount()
    }

    func signInWithApple() async throws -> UserSession {
        try await Task.sleep(nanoseconds: 500_000_000)
        let identifier = UUID().uuidString
        let username = "Apple 用户 \(Int.random(in: 10...99))"
        let email = "\(identifier.prefix(8))@apple-id.demo"
        let (plan, quota) = randomPlan()
        let used = Int.random(in: 40...120)

        var account = Account(
            id: identifier,
            username: username,
            email: email,
            password: nil,
            provider: .apple,
            avatarSeed: identifier,
            planName: plan,
            ocrQuota: quota,
            ocrUsed: min(used, quota)
        )
        store(account)
        return session(from: account)
    }

    func sendVerificationCode(to phoneNumber: String) async throws -> String {
        guard phoneNumber.isValidPhoneNumber else {
            throw AuthServiceError.invalidPhoneNumber
        }
        if let last = lastCodeTimestamps[phoneNumber], Date().timeIntervalSince(last) < cooldown {
            throw AuthServiceError.rateLimited
        }
        let code = String(format: "%06d", Int.random(in: 0...999_999))
        issuedCodes[phoneNumber] = code
        lastCodeTimestamps[phoneNumber] = Date()

        try await Task.sleep(nanoseconds: 300_000_000)
        return code
    }

    func verifyPhoneNumber(_ phoneNumber: String, code: String) async throws -> UserSession {
        guard let expected = issuedCodes[phoneNumber], expected == code else {
            throw AuthServiceError.invalidCode
        }
        issuedCodes.removeValue(forKey: phoneNumber)
        try await Task.sleep(nanoseconds: 300_000_000)

        let email = "\(phoneNumber)@demo-phone.local"
        let existingId = accounts[phoneNumber]?.id
        var account = existingId.flatMap { accounts[$0] } ?? Account(
            id: phoneNumber,
            username: maskedPhone(phoneNumber),
            email: email,
            password: nil,
            provider: .phone,
            avatarSeed: phoneNumber,
            planName: randomPlan().name,
            ocrQuota: 300,
            ocrUsed: Int.random(in: 10...60)
        )
        account.username = maskedPhone(phoneNumber)
        account.email = email
        account.provider = .phone
        store(account)
        return session(from: account)
    }

    func loginWithCredentials(identifier: String, password: String) async throws -> UserSession {
        let trimmed = identifier.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let accountId = accountIdentifierMap(for: trimmed),
              var account = accounts[accountId],
              let storedPassword = account.password,
              storedPassword == password else {
            throw AuthServiceError.invalidCredentials
        }

        try await Task.sleep(nanoseconds: 400_000_000)
        account.provider = .email
        accounts[account.id] = account
        return session(from: account)
    }

    func registerAccount(username: String, email: String, password: String) async throws -> UserSession {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard normalizedEmail.contains("@"), normalizedEmail.contains(".") else {
            throw AuthServiceError.invalidCredentials
        }
        guard password.count >= 6 else {
            throw AuthServiceError.weakPassword
        }
        guard accountsByEmail[normalizedEmail] == nil, accountsByUsername[normalizedUsername] == nil else {
            throw AuthServiceError.accountAlreadyExists
        }

        let id = UUID().uuidString
        let (plan, quota) = randomPlan()
        let account = Account(
            id: id,
            username: username,
            email: normalizedEmail,
            password: password,
            provider: .email,
            avatarSeed: id,
            planName: plan,
            ocrQuota: quota,
            ocrUsed: Int.random(in: 0...min(40, quota))
        )

        try await Task.sleep(nanoseconds: 500_000_000)
        store(account)
        return session(from: account)
    }

    func changePassword(for userId: String, currentPassword: String, newPassword: String) async throws {
        guard var account = accounts[userId] else {
            throw AuthServiceError.userNotFound
        }
        guard let storedPassword = account.password else {
            throw AuthServiceError.passwordNotSet
        }
        guard storedPassword == currentPassword else {
            throw AuthServiceError.incorrectPassword
        }
        guard newPassword.count >= 6 else {
            throw AuthServiceError.weakPassword
        }

        try await Task.sleep(nanoseconds: 300_000_000)
        account.password = newPassword
        store(account)
    }
}

private extension DemoAuthService {
    private func store(_ account: Account) {
        if let existing = accounts[account.id] {
            accountsByEmail.removeValue(forKey: existing.email.lowercased())
            accountsByUsername.removeValue(forKey: existing.username.lowercased())
        }
        accounts[account.id] = account
        accountsByEmail[account.email.lowercased()] = account.id
        accountsByUsername[account.username.lowercased()] = account.id
    }

    private func session(from account: Account) -> UserSession {
        let profile = UserProfile(
            username: account.username,
            email: account.email,
            avatarSeed: account.avatarSeed,
            planName: account.planName,
            ocrQuota: account.ocrQuota,
            ocrUsed: account.ocrUsed
        )
        return UserSession(
            id: account.id,
            displayName: account.username.isEmpty ? account.email : account.username,
            provider: account.provider,
            profile: profile
        )
    }

    private func accountIdentifierMap(for identifier: String) -> String? {
        if let id = accountsByEmail[identifier] {
            return id
        }
        if let id = accountsByUsername[identifier] {
            return id
        }
        return nil
    }

    private func randomPlan() -> (name: String, quota: Int) {
        let plans = [
            ("体验版", 150),
            ("专业版", 500),
            ("旗舰版", 1000)
        ]
        return plans.randomElement() ?? ("体验版", 150)
    }

    private func seedDemoAccount() {
        let account = Account(
            id: "demo-user-001",
            username: "notionlover",
            email: "demo@invoicewind.app",
            password: "password123",
            provider: .email,
            avatarSeed: "demo-user-001",
            planName: "专业版",
            ocrQuota: 500,
            ocrUsed: 120
        )
        store(account)
    }

    private func maskedPhone(_ phoneNumber: String) -> String {
        guard phoneNumber.count == 11 else { return phoneNumber }
        let start = phoneNumber.prefix(3)
        let end = phoneNumber.suffix(2)
        return "\(start)****\(end)"
    }
}

private extension String {
    var isValidPhoneNumber: Bool {
        let pattern = #"^1\d{10}$"#
        return range(of: pattern, options: .regularExpression) != nil
    }
}
