import AppKit
import NotchCommandCenterCore
import SwiftUI
import UniformTypeIdentifiers

/// One clipboard entry: a kind tile, the text, and pin / copy / delete on
/// hover. Clicking the row copies it. Shared by the notch page and the
/// history sidebar.
struct ClipboardEntryRow: View {
    let entry: ClipboardEntry
    let clipboard: ClipboardFeature
    var height: CGFloat = CGFloat(ClipboardRowLayout.rowHeight)
    var tileSize: CGFloat = CGFloat(ClipboardRowLayout.leadingTileSize)
    var lineLimit = 1

    @State private var isHovered = false
    @State private var feedback: CopyFeedback?

    private enum CopyFeedback {
        case copied
        case filesMissing
    }

    var body: some View {
        HStack(spacing: 10) {
            ClipboardKindTile(entry: entry, size: tileSize)

            Text(ClipboardEntryText.display(for: entry))
                .font(ClipboardEntryText.font(for: entry))
                .foregroundStyle(NotchTheme.textPrimary)
                .lineLimit(lineLimit)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipboardPreview(entry.content, id: entry.id, isHovered: isHovered, lineLimit: lineLimit)

            trailingAccessory
        }
        .padding(.horizontal, 6)
        .frame(minHeight: height)
        .background(
            isHovered ? NotchTheme.fillHover : .clear,
            in: RoundedRectangle(cornerRadius: NotchTheme.rowRadius, style: .continuous)
        )
        .contentShape(RoundedRectangle(cornerRadius: NotchTheme.rowRadius, style: .continuous))
        .onTapGesture {
            copyAndFlash()
        }
        .onHover { isHovered = $0 }
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text("\(L10n.text(.copy)) \(ClipboardEntryText.display(for: entry))"))
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if let feedback {
            Label(
                L10n.text(feedback == .copied ? .clipboardCopied : .clipboardFilesMissing),
                systemImage: feedback == .copied ? "checkmark" : "exclamationmark.triangle"
            )
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(feedback == .copied ? FeatureID.clipboard.tint : NotchTheme.warning)
                .fixedSize()
                .transition(.opacity)
        } else if isHovered {
            HStack(spacing: 0) {
                action(entry.isPinned ? "pin.fill" : "pin", entry.isPinned ? .unpin : .pin, tint: entry.isPinned ? NotchTheme.warning : NotchTheme.textSecondary) {
                    withAnimation(NotchMotion.animation(.listInsert)) {
                        clipboard.togglePin(entry.id)
                    }
                }
                action("doc.on.doc", .copy) {
                    copyAndFlash()
                }
                action("trash", .delete) {
                    ClipboardPreviewController.shared.hide()
                    withAnimation(NotchMotion.animation(.listRemove)) {
                        clipboard.delete(entry.id)
                    }
                }
            }
            .transition(.opacity)
        } else {
            HStack(spacing: 5) {
                if let slot = entry.pinSlot {
                    Text(ShortcutMapping.pinnedPaste(slot: slot).symbolDisplay)
                        .font(.notchCaptionDigits)
                        .foregroundStyle(NotchTheme.textSecondary)
                } else {
                    if entry.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(NotchTheme.warning)
                    }
                    Text(ClipboardEntryText.meta(for: entry))
                        .font(.notchCaptionDigits)
                        .lineLimit(1)
                }
            }
            .foregroundStyle(NotchTheme.textTertiary)
            .fixedSize()
            .transition(.opacity)
        }
    }

    private func action(
        _ symbol: String,
        _ label: ProductTextKey,
        tint: Color = NotchTheme.textSecondary,
        perform: @escaping () -> Void
    ) -> some View {
        NotchIconButton(
            symbol: symbol,
            accessibilityLabel: L10n.text(label),
            size: 24,
            symbolSize: 11,
            tint: tint,
            cornerRadius: 6,
            action: perform
        )
    }

    private func copyAndFlash() {
        let didCopy = clipboard.copy(entry)
        withAnimation(NotchMotion.animation(.hoverReveal)) {
            feedback = didCopy ? .copied : .filesMissing
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            withAnimation(NotchMotion.animation(.hoverReveal)) {
                feedback = nil
            }
            guard didCopy else { return }
            // Only now, so the row does not leave while it says "copied".
            withAnimation(NotchMotion.animation(.listInsert)) {
                clipboard.moveToFront(entry.id)
            }
        }
    }
}

/// The coloured square at the start of a row: a symbol for the kind of
/// text, the swatch for a colour, a thumbnail for an image.
struct ClipboardKindTile: View {
    let entry: ClipboardEntry
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        let kind = ClipboardKindFilter(entry.content.presentationKind)

        Group {
            switch entry.content.presentationKind {
            case .color(let hex):
                shape
                    .fill(ClipboardEntryText.color(fromHex: hex))
                    .overlay(shape.strokeBorder(NotchTheme.hairline, lineWidth: 1))
            case .image:
                if let image = entry.imageContent {
                    AsyncDataImage(data: image.pngData, maxPixelSize: size * 3) { nsImage in
                        Image(nsImage: nsImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: size, height: size)
                            .clipShape(shape)
                    } placeholder: {
                        symbolTile(kind, shape: shape)
                    }
                } else {
                    symbolTile(kind, shape: shape)
                }
            case .file:
                Image(nsImage: ClipboardEntryText.fileIcon(for: entry.fileURLs))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            default:
                symbolTile(kind, shape: shape)
            }
        }
        .frame(width: size, height: size)
    }

    private func symbolTile(_ kind: ClipboardKindFilter, shape: RoundedRectangle) -> some View {
        Image(systemName: kind.symbolName)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(kind.tint)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(kind.tint.opacity(0.18), in: shape)
    }
}

/// The kinds of clipboard content the sidebar can filter by.
enum ClipboardKindFilter: CaseIterable, Identifiable, Hashable {
    case all
    case text
    case link
    case command
    case image
    case file
    case color
    case group

    var id: Self { self }

    init(_ kind: ClipboardPresentationKind) {
        switch kind {
        case .plainText: self = .text
        case .link: self = .link
        case .command: self = .command
        case .image: self = .image
        case .file: self = .file
        case .color: self = .color
        case .group: self = .group
        }
    }

    func matches(_ entry: ClipboardEntry) -> Bool {
        self == .all
            || ClipboardKindFilter(entry.content.presentationKind) == self
            || entry.content.groupItems.contains { ClipboardKindFilter($0.presentationKind) == self }
    }

    var title: String {
        switch self {
        case .all: return L10n.text(.clipboardFilterAll)
        case .text: return L10n.text(.clipboardFilterText)
        case .link: return L10n.text(.clipboardFilterLink)
        case .command: return L10n.text(.clipboardFilterCode)
        case .image: return L10n.text(.clipboardImage)
        case .file: return L10n.text(.clipboardFilterFile)
        case .color: return L10n.text(.clipboardFilterColor)
        case .group: return L10n.text(.clipboardFilterGroup)
        }
    }

    var symbolName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .text: return "text.alignleft"
        case .link: return "link"
        case .command: return "chevron.left.forwardslash.chevron.right"
        case .image: return "photo"
        case .file: return "doc"
        case .color: return "paintpalette"
        case .group: return "square.stack"
        }
    }

    var tint: Color {
        switch self {
        case .all: return NotchTheme.textPrimary
        case .text: return Color(red: 0.39, green: 0.82, blue: 1.00)
        case .link: return Color(red: 0.04, green: 0.52, blue: 1.00)
        case .command: return Color(red: 0.19, green: 0.82, blue: 0.35)
        case .image: return Color(red: 1.00, green: 0.62, blue: 0.04)
        case .file: return Color(red: 1.00, green: 0.39, blue: 0.51)
        case .color: return Color(red: 0.75, green: 0.35, blue: 0.95)
        case .group: return Color(red: 1.00, green: 0.84, blue: 0.04)
        }
    }
}

@MainActor
enum ClipboardEntryText {
    static func display(for entry: ClipboardEntry) -> String {
        display(for: entry.content)
    }

    static func display(for content: ClipboardContent) -> String {
        if content.imageContent != nil {
            return L10n.text(.clipboardImage)
        }
        if case .group(let items) = content {
            return items.map { display(for: $0) }.joined(separator: " · ")
        }
        if case .color(let hex) = content.presentationKind {
            return hex
        }
        return content.displayText
    }

    static func font(for entry: ClipboardEntry) -> Font {
        font(for: entry.content)
    }

    static func font(for content: ClipboardContent) -> Font {
        Font(nsFont(for: content) as CTFont)
    }

    static func nsFont(for content: ClipboardContent, enlargedBy extra: CGFloat = 0) -> NSFont {
        if case .command = content.presentationKind {
            return .monospacedSystemFont(ofSize: 12 + extra, weight: .regular)
        }
        return .systemFont(ofSize: 13 + extra)
    }

    /// Whether a row `width` wide cannot show all of the text.
    static func isCut(_ content: ClipboardContent, width: CGFloat, lineLimit: Int) -> Bool {
        let font = nsFont(for: content)
        // Enough to fill any row; measuring more would only take longer.
        let text = String(display(for: content).prefix(1000))
        let lineHeight = height(of: "A", font: font, width: width)
        return height(of: text, font: font, width: width) > lineHeight * CGFloat(lineLimit) + 1
    }

    static func height(of text: String, font: NSFont, width: CGFloat) -> CGFloat {
        (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        ).height.rounded(.up)
    }

    /// The icon for the files' type. Taken from the name alone, so showing the
    /// history never opens files in protected folders.
    static func fileIcon(for urls: [URL]) -> NSImage {
        guard let url = urls.first else { return NSWorkspace.shared.icon(for: .data) }
        let type = UTType(filenameExtension: url.pathExtension) ?? (url.hasDirectoryPath ? .folder : .data)
        return NSWorkspace.shared.icon(for: type)
    }

    static func meta(for entry: ClipboardEntry, now: Date = Date()) -> String {
        if let image = entry.imageContent {
            return "\(image.pixelWidth)×\(image.pixelHeight)"
        }
        guard now.timeIntervalSince(entry.createdAt) >= 60 else { return L10n.text(.justNow) }
        // Set on each use so a language switch in Settings applies here too.
        relativeFormatter.locale = Locale(identifier: ProductLanguage.current == .simplifiedChinese ? "zh_Hans_CN" : "en_US")
        return relativeFormatter.localizedString(for: entry.createdAt, relativeTo: now)
    }

    static func color(fromHex hex: String) -> Color {
        guard let color = PickedColor(hex: hex) else { return NotchTheme.fill }
        return Color(red: color.red, green: color.green, blue: color.blue)
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()
}
