import AppKit
import SwiftUI

/// What a Dock-icon click (or any other reopen event) should do.
enum MainWindowReopenAction: Equatable {
    /// AppKit's default: nothing to do, or deminiaturize a Dock window.
    case systemDefault
    case openMainWindow

    static func resolve(hasVisibleWindows: Bool, hasMiniaturizedWindow: Bool) -> MainWindowReopenAction {
        hasVisibleWindows || hasMiniaturizedWindow ? .systemDefault : .openMainWindow
    }
}

/// Reopens the main window once every window has been closed.
///
/// Release builds carry an SDK 14 build version, and for those SwiftUI on
/// macOS 26 no longer creates a `WindowGroup` window on reopen: the app stays
/// running with no window and the Dock icon does nothing until it is quit.
@MainActor
final class MainWindowReopener {
    static let shared = MainWindowReopener()
    static let mainWindowID = "main"

    private var openMainWindow: (() -> Void)?

    func register(_ openMainWindow: @escaping () -> Void) {
        self.openMainWindow = openMainWindow
    }

    /// Returns the value for `applicationShouldHandleReopen`.
    func handleReopen(_ application: NSApplication, hasVisibleWindows: Bool) -> Bool {
        let action = MainWindowReopenAction.resolve(
            hasVisibleWindows: hasVisibleWindows,
            hasMiniaturizedWindow: application.windows.contains { $0.isMiniaturized }
        )
        guard action == .openMainWindow, let openMainWindow else { return true }
        openMainWindow()
        return false
    }
}

/// Hands the scene's `openWindow` action to `MainWindowReopener`; the action
/// stays valid after the window that captured it closes.
struct MainWindowReopenRegistration: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Color.clear
            .onAppear {
                MainWindowReopener.shared.register { [openWindow] in
                    openWindow(id: MainWindowReopener.mainWindowID)
                }
            }
    }
}
