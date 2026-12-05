import XCTest
@testable import Jin

final class ProviderIconResourcesTests: XCTestCase {
    /// Checks the bundled files directly: `localPNGImage(useDarkMode: true)` falls back to the light
    /// variant, so loading through it would hide a missing dark PNG.
    func testBundledProviderIconsIncludeAllCatalogEntries() {
        var missing: [String] = []

        for icon in LobeProviderIconCatalog.all {
            let name = URL(fileURLWithPath: icon.pngFilename).deletingPathExtension().lastPathComponent
            for appearance in ["light", "dark"]
            where JinResourceBundle.url(forResource: "\(appearance)_\(name)", withExtension: "png") == nil {
                missing.append("Sources/Resources/ProviderIcons/\(appearance)/\(appearance)_\(name).png")
            }
        }

        XCTAssertTrue(missing.isEmpty, "Missing bundled provider icons: \(missing.joined(separator: ", "))")
    }

    func testCatalogIconsLoadInBothAppearances() {
        for icon in LobeProviderIconCatalog.all {
            XCTAssertNotNil(icon.localPNGImage(useDarkMode: false), "\(icon.id): light icon does not load")
            XCTAssertNotNil(icon.localPNGImage(useDarkMode: true), "\(icon.id): dark icon does not load")
        }
    }
}
