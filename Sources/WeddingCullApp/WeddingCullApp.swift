import SwiftUI
import AppKit
#if canImport(WeddingCullCore)
import WeddingCullCore
#endif

private final class WeddingCullAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
            }
        }
        return true
    }
}

private struct WeddingCullRootView: View {
    @ObservedObject var appState: AppState
    @State private var hasHandledCommandLine = false

    var body: some View {
        Group {
            switch appState.navigationState {
            case .start:
                StartView(appState: appState)
            case .analyzing:
                AnalysisView(appState: appState)
            case .review:
                MainReviewView(appState: appState)
            }
        }
        .frame(minWidth: 900, minHeight: 600)
        .onAppear {
            handleCommandLineArguments()
        }
    }

    private func handleCommandLineArguments() {
        guard !hasHandledCommandLine else { return }
        hasHandledCommandLine = true

        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment

        if args.contains("--ui-testing") || env["UI_TESTING"] == "YES" {
            // Check for direct session reopening
            var sessionPath: String? = env["UI_TEST_SESSION_FILE"]
            if let idx = args.firstIndex(of: "--reopen-session"), idx + 1 < args.count {
                sessionPath = args[idx + 1]
            }
            if let sPath = sessionPath, FileManager.default.fileExists(atPath: sPath) {
                let url = URL(fileURLWithPath: sPath)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    try? appState.loadSession(from: url)
                }
                return
            }

            var folderPath: String? = env["UI_TEST_SOURCE_FOLDER"]
            if let idx = args.firstIndex(of: "--source-folder"), idx + 1 < args.count {
                folderPath = args[idx + 1]
            }

            var targetCount = 120
            if let envTC = env["UI_TEST_TARGET_COUNT"], let tc = Int(envTC) {
                targetCount = tc
            }
            if let idx = args.firstIndex(of: "--target-count"), idx + 1 < args.count, let tc = Int(args[idx + 1]) {
                targetCount = tc
            }

            if let path = folderPath, FileManager.default.fileExists(atPath: path) {
                let url = URL(fileURLWithPath: path)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    appState.startAnalysis(folderURL: url, targetCount: targetCount)
                }
            }
        }
    }
}

private struct WeddingCullCommands: Commands {
    @ObservedObject var appState: AppState

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Importa matrimonio...") {
                appState.navigationState = .start
            }
            .keyboardShortcut("o", modifiers: .command)
        }
        CommandMenu("Selezione") {
            Button("Seleziona") {
                if let id = appState.selectedPhotoID {
                    appState.markPhoto(id: id, state: .userSelected)
                }
            }
            .keyboardShortcut("1", modifiers: [])

            Button("Alternativa") {
                if let id = appState.selectedPhotoID {
                    appState.markPhoto(id: id, state: .alternative)
                }
            }
            .keyboardShortcut("2", modifiers: [])

            Button("Scarta") {
                if let id = appState.selectedPhotoID {
                    appState.markPhoto(id: id, state: .userRejected)
                }
            }
            .keyboardShortcut("3", modifiers: [])
        }
    }
}

@available(macOS 15.0, *)
private struct WeddingCullMacOS15App: App {
    @NSApplicationDelegateAdaptor(WeddingCullAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            WeddingCullRootView(appState: appState)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultLaunchBehavior(.presented)
        .restorationBehavior(.disabled)
        .commands {
            WeddingCullCommands(appState: appState)
        }
    }
}

private struct WeddingCullLegacyApp: App {
    @NSApplicationDelegateAdaptor(WeddingCullAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            WeddingCullRootView(appState: appState)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            WeddingCullCommands(appState: appState)
        }
    }
}

@main
public struct WeddingCullApp {
    public static func main() {
        if #available(macOS 15.0, *) {
            WeddingCullMacOS15App.main()
        } else {
            WeddingCullLegacyApp.main()
        }
    }
}
