import XCTest
@testable import Jin

final class MainWindowReopenActionTests: XCTestCase {
    func testOpensMainWindowWhenNoWindowIsLeft() {
        XCTAssertEqual(
            MainWindowReopenAction.resolve(hasVisibleWindows: false, hasMiniaturizedWindow: false),
            .openMainWindow
        )
    }

    func testLeavesVisibleAndMiniaturizedWindowsToAppKit() {
        XCTAssertEqual(
            MainWindowReopenAction.resolve(hasVisibleWindows: true, hasMiniaturizedWindow: false),
            .systemDefault
        )
        XCTAssertEqual(
            MainWindowReopenAction.resolve(hasVisibleWindows: false, hasMiniaturizedWindow: true),
            .systemDefault
        )
    }
}
