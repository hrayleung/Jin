import AppKit
import SwiftUI

extension ContentPartView {
    @ViewBuilder
    func fileContentView(_ file: RenderedFileContent) -> some View {
        if showsModelPreview, let url = file.url, Model3DSceneLoader.canPreview(url) {
            VStack(alignment: .leading, spacing: JinSpacing.small) {
                Model3DPreviewView(url: url)
                fileRow(file)
            }
        } else {
            fileRow(file)
        }
    }

    @ViewBuilder
    private func fileRow(_ file: RenderedFileContent) -> some View {
        let isModel = Model3DFileSupport.isModelFile(mimeType: file.mimeType, filename: file.filename)
        let row = HStack {
            Image(systemName: isModel ? "cube" : "doc")
            Text(file.filename)
        }
        .padding(JinSpacing.small)
        .jinSurface(.neutral, cornerRadius: JinRadius.small)

        if let url = file.url {
            Button {
                NSWorkspace.shared.open(url)
            } label: {
                row
            }
            .buttonStyle(.plain)
            .help("Open \(file.filename)")
            .onDrag {
                NSItemProvider(contentsOf: url) ?? NSItemProvider(object: url as NSURL)
            }
            .contextMenu {
                fileContextMenu(file: file, url: url)
            }
        } else {
            row
                .contextMenu {
                    filenameOnlyContextMenu(file: file)
                }
        }
    }

    @ViewBuilder
    private func fileContextMenu(file: RenderedFileContent, url: URL) -> some View {
        Button {
            NSWorkspace.shared.open(url)
        } label: {
            Label("Open", systemImage: "arrow.up.right.square")
        }

        Button {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } label: {
            Label("Reveal in Finder", systemImage: "folder")
        }

        Divider()

        Button {
            PasteboardSupport.writeString(url.path)
        } label: {
            Label("Copy Path", systemImage: "doc.on.doc")
        }

        Button {
            PasteboardSupport.writeString(file.filename)
        } label: {
            Label("Copy Filename", systemImage: "doc.on.doc")
        }

        extractedTextCopyButton(file)
    }

    @ViewBuilder
    private func filenameOnlyContextMenu(file: RenderedFileContent) -> some View {
        Button {
            PasteboardSupport.writeString(file.filename)
        } label: {
            Label("Copy Filename", systemImage: "doc.on.doc")
        }

        extractedTextCopyButton(file)
    }

    @ViewBuilder
    private func extractedTextCopyButton(_ file: RenderedFileContent) -> some View {
        if file.hasExtractedText {
            Divider()

            Button {
                Task {
                    await copyExtractedText(for: file)
                }
            } label: {
                Label("Copy Extracted Text", systemImage: "doc.on.doc")
            }
        }
    }

    @MainActor
    private func copyExtractedText(for file: RenderedFileContent) async {
        let extracted: String?
        if let immediate = file.extractedText?.trimmingCharacters(in: .whitespacesAndNewlines),
           !immediate.isEmpty {
            extracted = immediate
        } else if let deferredSource = file.deferredSource {
            extracted = await payloadResolver.loadFileExtractedText(deferredSource)
        } else {
            extracted = nil
        }

        guard let extracted,
              !extracted.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        PasteboardSupport.writeString(extracted)
    }
}
