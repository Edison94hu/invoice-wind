import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    enum RecognitionState: Equatable {
        case idle
        case processing(message: String)
        case failed(message: String)
    }

    @Published private(set) var session: UserSession?
    @Published private(set) var recognitionState: RecognitionState = .idle
    @Published private(set) var currentDraft: InvoiceDraft?
    @Published var lastError: String?

    let authService: AuthService
    let recognitionService: InvoiceRecognitionService
    let historyStore: HistoryStore
    let snapshotStore: InvoiceSnapshotStore

    init(
        authService: AuthService = DemoAuthService(),
        recognitionService: InvoiceRecognitionService = DemoInvoiceRecognitionService(),
        historyStore: HistoryStore? = nil,
        snapshotStore: InvoiceSnapshotStore? = nil
    ) {
        self.authService = authService
        self.recognitionService = recognitionService
        self.historyStore = historyStore ?? HistoryStore()
        self.snapshotStore = snapshotStore ?? InvoiceSnapshotStore()
    }

    var isLoggedIn: Bool {
        session != nil
    }

    func signInWithApple() {
        Task {
            do {
                session = try await authService.signInWithApple()
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func sendVerificationCode(to phoneNumber: String, completion: @escaping (Result<String, Error>) -> Void) {
        Task {
            do {
                let code = try await authService.sendVerificationCode(to: phoneNumber)
                completion(.success(code))
            } catch {
                completion(.failure(error))
            }
        }
    }

    func verifyPhoneNumber(_ phoneNumber: String, code: String, completion: @escaping (Result<Void, Error>) -> Void) {
        Task {
            do {
                session = try await authService.verifyPhoneNumber(phoneNumber, code: code)
                lastError = nil
                completion(.success(()))
            } catch {
                lastError = error.localizedDescription
                completion(.failure(error))
            }
        }
    }

    func logout() {
        session = nil
        currentDraft = nil
        recognitionState = .idle
    }

    func loginWithCredentials(
        identifier: String,
        password: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        Task {
            do {
                let newSession = try await authService.loginWithCredentials(identifier: identifier, password: password)
                session = newSession
                lastError = nil
                completion(.success(()))
            } catch {
                lastError = error.localizedDescription
                completion(.failure(error))
            }
        }
    }

    func registerAccount(
        username: String,
        email: String,
        password: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        Task {
            do {
                let newSession = try await authService.registerAccount(username: username, email: email, password: password)
                session = newSession
                lastError = nil
                completion(.success(()))
            } catch {
                lastError = error.localizedDescription
                completion(.failure(error))
            }
        }
    }

    func changePassword(
        currentPassword: String,
        newPassword: String,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        guard let session else {
            completion(.failure(AuthServiceError.userNotFound))
            return
        }
        Task {
            do {
                try await authService.changePassword(
                    for: session.id,
                    currentPassword: currentPassword,
                    newPassword: newPassword
                )
                lastError = nil
                completion(.success(()))
            } catch {
                lastError = error.localizedDescription
                completion(.failure(error))
            }
        }
    }

    func updateSessionProfile(_ transform: (inout UserProfile) -> Void) {
        guard var session else { return }
        transform(&session.profile)
        self.session = session
    }

    func resetRecognitionState() {
        recognitionState = .idle
        lastError = nil
    }

    func setCurrentDraft(_ draft: InvoiceDraft?) {
        currentDraft = draft
    }

    func startRecognition(
        from imageData: Data,
        originalImageData: Data? = nil,
        processedState: InvoiceSnapshot.ProcessedState? = nil,
        source: InvoiceDraft.Source
    ) {
        recognitionState = .processing(message: "正在识别发票...")
        currentDraft = nil
        lastError = nil

        Task {
            do {
                let fields = try await recognitionService.recognizeInvoice(from: imageData)
                let draft = InvoiceDraft(
                    fields: fields,
                    source: source,
                    imageData: imageData,
                    originalImageData: originalImageData,
                    processedState: processedState
                )
                currentDraft = draft
                recognitionState = .idle
            } catch {
                recognitionState = .failed(message: error.localizedDescription)
            }
        }
    }

    func saveCurrentDraft(updatedFields: InvoiceFields, notes: String?) -> Result<InvoiceRecord, Error> {
        guard let session else {
            return .failure(NSError(domain: "Auth", code: 401, userInfo: [NSLocalizedDescriptionKey: "用户未登录"]))
        }
        guard var draft = currentDraft else {
            return .failure(NSError(domain: "Draft", code: 0, userInfo: [NSLocalizedDescriptionKey: "暂无可保存的识别结果"]))
        }

        var fields = updatedFields
        if let notes, !notes.isEmpty {
            fields.notes = notes
        }
        draft.fields = fields

        do {
            let record = try historyStore.addRecord(from: draft, for: session)
            do {
                try snapshotStore.addSnapshot(from: draft, record: record)
            } catch {
                print("SnapshotStore add error: \(error)")
            }
            currentDraft = nil
            return .success(record)
        } catch {
            return .failure(error)
        }
    }
}
