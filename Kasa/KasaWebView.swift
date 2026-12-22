import SwiftUI
import WebKit
import UIKit
import UniformTypeIdentifiers

struct KasaWebView: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "kasaBridge")

        let config = WKWebViewConfiguration()
        config.userContentController = controller
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.navigationDelegate = context.coordinator

        context.coordinator.webView = webView

        if let htmlURL = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, UIDocumentPickerDelegate {
        weak var webView: WKWebView?

        private var dataFileURL: URL {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            return docs.appendingPathComponent("veriler.json")
        }

        private var backupFileURL: URL {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            return docs.appendingPathComponent("veriler.json.bak")
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            pushStoredData()
        }

        private func pushStoredData() {
            var jsonArg = "null"
            if FileManager.default.fileExists(atPath: dataFileURL.path),
               let data = try? Data(contentsOf: dataFileURL),
               let str = String(data: data, encoding: .utf8),
               let encoded = try? JSONSerialization.data(withJSONObject: [str]),
               let arrStr = String(data: encoded, encoding: .utf8) {
                jsonArg = String(arrStr.dropFirst().dropLast())
            }
            webView?.evaluateJavaScript("window.__kasaOnLoad && window.__kasaOnLoad(\(jsonArg));", completionHandler: nil)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "kasaBridge",
                  let body = message.body as? [String: Any],
                  let action = body["action"] as? String else { return }

            switch action {
            case "load":
                pushStoredData()

            case "save":
                if let payload = body["payload"] as? String,
                   let data = payload.data(using: .utf8) {
                    if FileManager.default.fileExists(atPath: dataFileURL.path) {
                        try? FileManager.default.removeItem(at: backupFileURL)
                        try? FileManager.default.copyItem(at: dataFileURL, to: backupFileURL)
                    }
                    try? data.write(to: dataFileURL, options: .atomic)
                }

            case "haptic":
                let style = (body["style"] as? String) ?? "light"
                let generator = UIImpactFeedbackGenerator(style: style == "medium" ? .medium : .light)
                generator.impactOccurred()

            case "exportBackup":
                if let payload = body["payload"] as? String {
                    let filename = (body["filename"] as? String) ?? "kasa-yedek.json"
                    shareText(payload, filename: filename)
                }

            case "exportCSV":
                if let payload = body["payload"] as? String {
                    let filename = (body["filename"] as? String) ?? "kasa-gelen-paralar.csv"
                    shareText("\u{FEFF}" + payload, filename: filename)
                }

            case "importBackup":
                presentImportPicker()

            default:
                break
            }
        }

        private func topViewController() -> UIViewController? {
            guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                  let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
                return nil
            }
            var top = root
            while let presented = top.presentedViewController {
                top = presented
            }
            return top
        }

        private func shareText(_ text: String, filename: String) {
            let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            do {
                try text.write(to: tmpURL, atomically: true, encoding: .utf8)
                DispatchQueue.main.async {
                    guard let vc = self.topViewController() else { return }
                    let activity = UIActivityViewController(activityItems: [tmpURL], applicationActivities: nil)
                    if let pop = activity.popoverPresentationController {
                        pop.sourceView = vc.view
                        pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
                    }
                    vc.present(activity, animated: true)
                }
            } catch {
                notifyToast("Dosya oluşturulamadı")
            }
        }

        private func presentImportPicker() {
            DispatchQueue.main.async {
                guard let vc = self.topViewController() else { return }
                let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.json], asCopy: true)
                picker.delegate = self
                picker.allowsMultipleSelection = false
                vc.present(picker, animated: true)
            }
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first,
                  let data = try? Data(contentsOf: url),
                  let str = String(data: data, encoding: .utf8),
                  let encoded = try? JSONSerialization.data(withJSONObject: [str]),
                  let arrStr = String(data: encoded, encoding: .utf8) else {
                notifyToast("Yedek dosyası okunamadı")
                return
            }
            let escaped = String(arrStr.dropFirst().dropLast())
            webView?.evaluateJavaScript("window.__kasaOnImport && window.__kasaOnImport(\(escaped));", completionHandler: nil)
        }

        private func notifyToast(_ msg: String) {
            guard let encoded = try? JSONSerialization.data(withJSONObject: [msg]),
                  let arrStr = String(data: encoded, encoding: .utf8) else { return }
            let escaped = String(arrStr.dropFirst().dropLast())
            webView?.evaluateJavaScript("window.__kasaToast && window.__kasaToast(\(escaped));", completionHandler: nil)
        }
    }
}
