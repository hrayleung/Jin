import XCTest

/// `docs/appcast.xml` is what Sparkle clients download. An unsigned or mis-pointed entry bricks updates,
/// so every item must be signed and point at its own release asset.
final class AppcastIntegrityTests: XCTestCase {
    private struct Item {
        var shortVersion = ""
        var build = ""
        var enclosure: [String: String] = [:]
    }

    private final class Parser: NSObject, XMLParserDelegate {
        var items: [Item] = []
        private var current: Item?
        private var text = ""

        func parser(
            _ parser: XMLParser,
            didStartElement elementName: String,
            namespaceURI: String?,
            qualifiedName: String?,
            attributes: [String: String] = [:]
        ) {
            text = ""
            if elementName == "item" { current = Item() }
            if elementName == "enclosure" { current?.enclosure = attributes }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?) {
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            switch elementName {
            case "sparkle:shortVersionString": current?.shortVersion = value
            case "sparkle:version": current?.build = value
            case "item":
                if let current { items.append(current) }
                current = nil
            default: break
            }
        }
    }

    func testEveryAppcastItemIsSignedAndPointsAtItsReleaseAsset() throws {
        let data = Data(try RepositoryFiles.read("docs/appcast.xml").utf8)
        let delegate = Parser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        XCTAssertTrue(parser.parse(), "docs/appcast.xml is not well-formed XML")
        XCTAssertFalse(delegate.items.isEmpty)

        var previous: (version: [Int], build: Int)?
        for item in delegate.items {
            let version = item.shortVersion
            // Releases before 1.0 used MAJOR.MINOR; compare everything padded to three components.
            let components = version.split(separator: ".").compactMap { Int($0) }
            XCTAssertTrue((2...3).contains(components.count), "\(version): shortVersionString must be numeric MAJOR.MINOR[.PATCH]")
            let parts = components + Array(repeating: 0, count: max(0, 3 - components.count))
            XCTAssertFalse((item.enclosure["sparkle:edSignature"] ?? "").isEmpty, "\(version): missing sparkle:edSignature")
            XCTAssertGreaterThan(Int(item.enclosure["length"] ?? "") ?? 0, 0, "\(version): enclosure length must be > 0")
            let build = Int(item.build) ?? -1
            XCTAssertGreaterThan(build, 0, "\(version): sparkle:version must be a positive build number")
            // A reissue needs its own URL while cached feeds still reference the previous ZIP.
            let asset = "https://github.com/hrayleung/Jin/releases/download/v\(version)/Jin-\(version)"
            let url = item.enclosure["url"]
            XCTAssertTrue(
                url == "\(asset).zip" || url == "\(asset)-build-\(build).zip",
                "\(version): enclosure must match the release version and any explicit build number"
            )
            if let previous {
                XCTAssertTrue(parts.lexicographicallyPrecedes(previous.version), "\(version): items must be newest first, unique")
                XCTAssertGreaterThan(previous.build, build, "\(version): build numbers must strictly decrease")
            }
            previous = (parts, build)
        }
    }
}
