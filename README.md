# Invoice Wind Demo

Demo implementation of the iOS invoice recognition flow described in `iOS 发票识别 App 开发文档.pdf`. The code provides a SwiftUI prototype that covers the end-to-end experience from authentication to history management, using mock services in place of real back-end integrations.

## Features

- Apple ID and phone-number sign-in stubs with basic validation and simulated latency.
- Home screen with dedicated actions for camera capture and photo picker import.
- OCR recognition pipeline that produces editable invoice fields (powered by a mock recognizer).
- Result editor allowing manual correction before persisting to a local history store.
- History list和详情页支持全文搜索与日期筛选，并提供 CSV 与 “图片 + JSON” 导出。
- Notion 风格的黑白灰 UI ：通过 `DesignSystem.swift` 提供统一的间距、字体、按钮样式与输入控件，整套界面遵循 16pt 边距、留白充足的极简规范。

## Project Layout

```
InvoiceWindDemo/
├─ Sources/InvoiceWindDemoApp
│  ├─ Application/…        # Global state container
│  ├─ Models/…             # Invoice and session models
│  ├─ Services/…           # Mock auth, OCR, and persistence services
│  ├─ Utilities/…          # Export helpers
│  └─ Views/…              # SwiftUI screens and components
└─ README.md               # This guide
```

## Getting Started

1. Open Xcode 15+ and create a new *App* target (iOS, SwiftUI lifecycle).
2. Replace the generated `App` and `ContentView` files with the sources under `InvoiceWindDemo/Sources/InvoiceWindDemoApp`.
3. Add the remaining directories (`Application`, `Models`, `Services`, `Utilities`, `Views`) to the project, preserving the structure.
4. Build and run on the iOS Simulator (iOS 17 recommended) or a device. The app runs fully offline because all networking is mocked.

## Mock Back-end Behaviour

- **AuthService** returns random demo data. Phone verification accepts only the latest issued code.
- **InvoiceRecognitionService** synthesises believable invoice payloads; failures occur occasionally to exercise retry flows.
- **HistoryStore** writes JSON and image assets to the app’s Documents directory.

Swap these implementations with production services by conforming to the same protocols (`AuthService`, `InvoiceRecognitionService`) and injecting them through `AppState`.

## Design & Export Notes

- UI 元素全部采用统一的 design tokens：`InvoiceSpacing` 以 8pt 为基准网格、`PrimaryFilledButtonStyle`/`SecondaryGhostButtonStyle` 控制按钮节奏、`minimalTextField` 为字段提供极简下划线样式，并在获取焦点时高亮。
- 登录、首页、识别结果以及历史页面都复用了这些组件，实现一致的黑白灰配色、17pt 正文字号、44pt 触控尺寸以及 80pt 顶部留白等约束。历史列表的筛选面板同样沿用这些样式。

- CSV export produces a UTF-8 comma-separated file ready for spreadsheets.
- “图片 + JSON” 导出会创建一个临时目录，内含 `invoice.json` 与图片（若存在），并通过分享面板一次性发送多个文件。

## Known Gaps

- Actual Sign in with Apple, SMS gateways, and OCR back ends are not connected.
- Error handling and field validation are intentionally lightweight for prototyping.
- The UI targets portrait orientation and has not been tuned for iPad.

Refer to the original PDF for deeper product context and future roadmap ideas.
