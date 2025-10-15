import Foundation

enum AuthProvider: String, Codable {
    case apple
    case phone
    case email
}

struct UserProfile: Codable, Hashable {
    var username: String
    var email: String
    var avatarSeed: String
    var planName: String
    var ocrQuota: Int
    var ocrUsed: Int

    var remainingQuota: Int {
        max(ocrQuota - ocrUsed, 0)
    }

    var usageProgress: Double {
        guard ocrQuota > 0 else { return 0 }
        return min(Double(ocrUsed) / Double(ocrQuota), 1)
    }

    var initials: String {
        let source = username.isEmpty ? email : username
        let components = source
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        let initials = components
            .compactMap { $0.first }
            .prefix(2)
        if initials.isEmpty, let first = source.first {
            return String(first).uppercased()
        }
        return initials.map { String($0).uppercased() }.joined()
    }
}

/// Representation of an authenticated user and their profile.
struct UserSession: Codable, Hashable {
    let id: String
    var displayName: String
    var provider: AuthProvider
    var profile: UserProfile
}
