import Foundation
import XCTest
@testable import Jin

final class SpreadsheetTextExtractorTests: XCTestCase {
    func testExtractTextFromXLSXBuildsTabbedSheetPreview() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let xlsxURL = try makeSampleXLSX(at: tempDir)
        let extracted = SpreadsheetTextExtractor.extractText(
            fromXLSX: xlsxURL,
            maxCharacters: AttachmentConstants.maxSpreadsheetExtractedCharacters
        )

        let text = try XCTUnwrap(extracted)
        XCTAssertTrue(text.contains("Sheet: Projects"))
        XCTAssertTrue(text.contains("\u{9879}\u{76EE}\t\u{5B66}\u{6821}"))
        XCTAssertTrue(text.contains("Tokyo Exchange\t\u{4E1C}\u{4EAC}\u{5927}\u{5B66}"))
        XCTAssertTrue(text.contains("Kyoto Program\t\u{4EAC}\u{90FD}\u{5927}\u{5B66}"))
    }

    func testExtractTextFromXLSXFallsBackToWorksheetListWhenWorkbookMetadataMissing() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let xlsxURL = try makeWorksheetOnlyXLSX(at: tempDir)
        let extracted = SpreadsheetTextExtractor.extractText(
            fromXLSX: xlsxURL,
            maxCharacters: AttachmentConstants.maxSpreadsheetExtractedCharacters
        )

        let text = try XCTUnwrap(extracted)
        XCTAssertTrue(text.contains("Sheet: Sheet 1"))
        XCTAssertTrue(text.contains("Name\tScore"))
        XCTAssertTrue(text.contains("Ava\t42"))
    }
}

private func makeSampleXLSX(at tempDir: URL) throws -> URL {
    let root = tempDir.appendingPathComponent("xlsx-src", isDirectory: true)
    try FileManager.default.createDirectory(at: root.appendingPathComponent("xl/worksheets", isDirectory: true), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: root.appendingPathComponent("xl/_rels", isDirectory: true), withIntermediateDirectories: true)

    try """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
      <sheets>
        <sheet name="Projects" sheetId="1" r:id="rId1"/>
      </sheets>
    </workbook>
    """.write(
        to: root.appendingPathComponent("xl/workbook.xml"),
        atomically: true,
        encoding: .utf8
    )

    try """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
      <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
    </Relationships>
    """.write(
        to: root.appendingPathComponent("xl/_rels/workbook.xml.rels"),
        atomically: true,
        encoding: .utf8
    )

    try """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="4" uniqueCount="4">
      <si><t>\u{9879}\u{76EE}</t></si>
      <si><t>\u{5B66}\u{6821}</t></si>
      <si><t>Tokyo Exchange</t></si>
      <si><t>Kyoto Program</t></si>
    </sst>
    """.write(
        to: root.appendingPathComponent("xl/sharedStrings.xml"),
        atomically: true,
        encoding: .utf8
    )

    try """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
      <sheetData>
        <row r="1">
          <c r="A1" t="s"><v>0</v></c>
          <c r="B1" t="s"><v>1</v></c>
        </row>
        <row r="2">
          <c r="A2" t="s"><v>2</v></c>
          <c r="B2" t="inlineStr"><is><t>\u{4E1C}\u{4EAC}\u{5927}\u{5B66}</t></is></c>
        </row>
        <row r="3">
          <c r="A3" t="s"><v>3</v></c>
          <c r="B3" t="inlineStr"><is><t>\u{4EAC}\u{90FD}\u{5927}\u{5B66}</t></is></c>
        </row>
      </sheetData>
    </worksheet>
    """.write(
        to: root.appendingPathComponent("xl/worksheets/sheet1.xml"),
        atomically: true,
        encoding: .utf8
    )

    let xlsxURL = tempDir.appendingPathComponent("sample.xlsx")

    try zipDirectory(root, to: xlsxURL)

    return xlsxURL
}

private func makeWorksheetOnlyXLSX(at tempDir: URL) throws -> URL {
    let root = tempDir.appendingPathComponent("xlsx-src-fallback", isDirectory: true)
    try FileManager.default.createDirectory(at: root.appendingPathComponent("xl/worksheets", isDirectory: true), withIntermediateDirectories: true)

    try """
    <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
    <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
      <sheetData>
        <row r="1">
          <c r="A1" t="inlineStr"><is><t>Name</t></is></c>
          <c r="B1" t="inlineStr"><is><t>Score</t></is></c>
        </row>
        <row r="2">
          <c r="A2" t="inlineStr"><is><t>Ava</t></is></c>
          <c r="B2"><v>42</v></c>
        </row>
      </sheetData>
    </worksheet>
    """.write(
        to: root.appendingPathComponent("xl/worksheets/sheet1.xml"),
        atomically: true,
        encoding: .utf8
    )

    let xlsxURL = tempDir.appendingPathComponent("fallback.xlsx")
    try zipDirectory(root, to: xlsxURL)
    return xlsxURL
}

private func zipDirectory(_ root: URL, to xlsxURL: URL) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
    process.currentDirectoryURL = root
    process.arguments = ["-qr", xlsxURL.path, "."]

    try process.run()
    process.waitUntilExit()

    if process.terminationStatus != 0 {
        throw NSError(domain: "SpreadsheetTextExtractorTests", code: Int(process.terminationStatus))
    }
}
