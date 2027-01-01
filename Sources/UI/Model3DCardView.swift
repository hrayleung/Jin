import SwiftUI

/// A 3D model in the chat: the model on its stage, and below it the file with the other formats it came in.
///
/// A file that can't be shown leaves out the stage. What can be done with it stays.
struct Model3DCardView: View {
    /// The one to show first, then the same model in other formats or with other poses.
    let files: [RenderedFileContent]
    /// Smaller, for a model the user attached.
    var isCompact = false

    var body: some View {
        // The timeline reuses its rows, and one model's state must not show up in the next.
        Model3DCard(files: files, isCompact: isCompact).id(files.map(\.url))
    }

    /// How a file is listed for saving. The format says enough, unless there are several files of it.
    static func saveTitle(for file: RenderedFileContent, among files: [RenderedFileContent]) -> String {
        isOnlyOneOfItsFormat(file, among: files) ? Model3DFileSupport.formatDescription(forExtension: fileExtension(of: file)) : file.filename
    }

    /// Models that differ in more than their format, such as a character in several poses.
    static func separateModels(in files: [RenderedFileContent]) -> [Int] {
        files.indices.filter { Model3DSceneLoader.canPreview(files[$0].url) && !isOnlyOneOfItsFormat(files[$0], among: files) }
    }

    private static func isOnlyOneOfItsFormat(_ file: RenderedFileContent, among files: [RenderedFileContent]) -> Bool {
        files.count { fileExtension(of: $0) == fileExtension(of: file) } == 1
    }

    private static func fileExtension(of file: RenderedFileContent) -> String {
        (file.filename as NSString).pathExtension.lowercased()
    }
}

private struct Model3DCard: View {
    let files: [RenderedFileContent]
    let isCompact: Bool

    @State private var shownIndex = 0
    @State private var preview: Model3DPreviewScene?
    @State private var isUnreadable = false
    @State private var isTurned = false
    @State private var resets = 0
    @State private var fileSize: Int64?

    private var file: RenderedFileContent? { files.indices.contains(shownIndex) ? files[shownIndex] : files.first }
    private var shownURL: URL? { file?.url.flatMap { Model3DSceneLoader.canPreview($0) && !isUnreadable ? $0 : nil } }
    private var width: CGFloat { isCompact ? GeneratedMediaMetrics.compactWidth : GeneratedMediaMetrics.maxWidth }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: JinRadius.medium, style: .continuous)
        VStack(spacing: 0) {
            if let shownURL {
                Model3DStageView(file: MediaFile(url: shownURL, title: file?.filename ?? "Model"), preview: preview, resets: resets) {
                    isTurned = true
                }
                Divider().opacity(0.6)
            }
            footer
        }
        .frame(idealWidth: width, maxWidth: width)
        .background(JinSemanticColor.surface)
        .clipShape(shape)
        .overlay(shape.strokeBorder(JinSemanticColor.borderSubtle, lineWidth: JinStrokeWidth.regular))
        .task(id: file?.url) { await load() }
    }

    private var footer: some View {
        HStack(spacing: JinSpacing.small) {
            HStack(spacing: JinSpacing.small) {
                Image(systemName: "cube")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(file?.filename ?? "")
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if !details.isEmpty {
                        Text(details)
                            .font(.caption)
                            .foregroundStyle(JinSemanticColor.textTertiary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onDrag { file?.url.map(MediaFileActions.dragProvider) ?? NSItemProvider() }

            if isTurned, shownURL != nil {
                Button {
                    resets += 1
                    isTurned = false
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: JinControlMetrics.iconButtonGlyphSize, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(JinIconButtonStyle(showBackground: false))
                .help("Reset view")
                .accessibilityLabel("Reset view")
            }
            // Whoever attached a model has it already.
            if !isCompact { saveButton }
            menu
        }
        .padding(.leading, JinSpacing.medium)
        .padding(.trailing, JinSpacing.small)
        .padding(.vertical, JinSpacing.small)
    }

    @ViewBuilder
    private var saveButton: some View {
        let files = files.filter { $0.url != nil }
        Group {
            if files.count > 1 {
                Menu {
                    ForEach(Array(files.enumerated()), id: \.offset) { _, file in
                        Button(Model3DCardView.saveTitle(for: file, among: files)) { save(file) }
                    }
                } label: {
                    Label("Save As", systemImage: "square.and.arrow.down")
                }
                .menuStyle(.button)
                .help("Save a copy in the format you need")
            } else if let file = files.first {
                Button { save(file) } label: { Label("Save As…", systemImage: "square.and.arrow.down") }
                    .help("Save a copy")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .fixedSize()
    }

    private func save(_ file: RenderedFileContent) {
        file.url.map { MediaFileActions.save(MediaFile(url: $0, title: file.filename)) }
    }

    @ViewBuilder
    private var menu: some View {
        if let file, let url = file.url {
            let models = Model3DCardView.separateModels(in: files)
            MediaCardMenu {
                if models.count > 1 {
                    Picker("Show", selection: $shownIndex) {
                        ForEach(models, id: \.self) { Text(files[$0].filename).tag($0) }
                    }
                    .pickerStyle(.inline)
                    Divider()
                }
                MediaFileMenuItems(file: MediaFile(url: url, title: file.filename), showsSave: isCompact)
            }
        }
    }

    private var details: String {
        [
            fileSize.map(DataSettingsFormatting.formattedSize),
            preview.flatMap { $0.triangleCount > 0 ? "\($0.triangleCount.formatted(.number.notation(.compactName))) triangles" : nil },
        ].compactMap { $0 }.joined(separator: " · ")
    }

    private func load() async {
        (preview, fileSize, isUnreadable, isTurned) = (nil, nil, false, false)
        guard let url = file?.url, url.isFileURL else { return }
        fileSize = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init)
        guard Model3DSceneLoader.canPreview(url) else { return }
        preview = Model3DPreviewCache.preview(of: url)
        guard preview == nil else { return }
        let read = await Model3DPreviewCache.read(url)
        guard !Task.isCancelled else { return }
        preview = read
        isUnreadable = read == nil
    }
}
