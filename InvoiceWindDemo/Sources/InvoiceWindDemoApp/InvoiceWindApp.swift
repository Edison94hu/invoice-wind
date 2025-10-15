import SwiftUI

@main
struct InvoiceWindApp: App {
    @StateObject private var appState: AppState

    init() {
        let environment = ProcessInfo.processInfo.environment
        let defaultEndpoint = URL(string: "https://n8n.eds-data.com/webhook/invoice-ocr")!

        let endpoint = environment["N8N_OCR_ENDPOINT"].flatMap(URL.init(string:)) ?? defaultEndpoint
        let apiKey = environment["N8N_OCR_API_KEY"]
        let metadataSource = environment["N8N_OCR_SOURCE"] ?? "ios-app"
        let defaultFilename = environment["N8N_OCR_FILENAME"] ?? "invoice.jpg"

        let configuration = N8nInvoiceRecognitionService.Configuration(
            endpoint: endpoint,
            timeout: 60,
            apiKey: apiKey,
            defaultFilename: defaultFilename,
            metadataSource: metadataSource
        )

        let recognitionService: InvoiceRecognitionService = N8nInvoiceRecognitionService(configuration: configuration)

        _appState = StateObject(wrappedValue: AppState(recognitionService: recognitionService))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(appState.historyStore)
                .environmentObject(appState.snapshotStore)
        }
    }
}
