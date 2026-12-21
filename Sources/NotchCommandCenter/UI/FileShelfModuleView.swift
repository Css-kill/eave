import AppKit
import NotchCommandCenterCore
import SwiftUI
import UniformTypeIdentifiers

struct FileShelfModuleView: View {
    let model: AppModel
    @State private var hoveredItemID: FileShelfItem.ID?
    @State private var isDropTargeted = false
    @Environment(\.notchStage) private var stage

    /// Cards take the height under the header.
    private var card: FileShelfModuleLayout.Card {
        FileShelfModuleLayout.card(contentHeight: Double(stage.contentHeight))
    }

    private var cardSize: CGSize {
        CGSize(width: card.width, height: card.height)
    }

    private var items: [FileShelfItem] {
        Array(model.fileShelf.shelf.items.prefix(FileShelfModuleLayout.maxVisibleItems))
    }

    var body: some View {
        Group {
            if items.isEmpty {
                HStack(spacing: 8) {
                    emptyDropZone
                    AirDropZone(isCompact: false, pendingURLs: { [] })
                        .frame(width: 168)
                }
            } else {
                VStack(spacing: CGFloat(FileShelfModuleLayout.headerSpacing)) {
                    header

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: CGFloat(FileShelfModuleLayout.cardSpacing)) {
                            ForEach(items) { item in
                                fileCard(item)
                                    .transition(NotchMotion.listInsertTransition())
                            }

                            dropTile
                            AirDropZone(isCompact: true, cardSize: cardSize, pendingURLs: { model.fileShelf.shelf.items.map(\.url) })
                        }
                    }
                    .frame(height: cardSize.height)
                }
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(.horizontal, NotchTheme.contentInset)
        .padding(.bottom, NotchTheme.contentBottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
        .animation(NotchMotion.animation(.hoverReveal), value: isDropTargeted)
    }

    private var header: some View {
        HStack {
            NotchSectionLabel(text: L10n.text(.shelfItemCount, model.fileShelf.shelf.items.count))

            Spacer(minLength: 0)

            Button(L10n.text(.shelfAirDropAll)) {
                AirDropSender.send(model.fileShelf.shelf.items.map(\.url))
            }
            .buttonStyle(NotchTextButtonStyle())
            .padding(.trailing, 12)

            Button(L10n.text(.shelfRemoveAll)) {
                withAnimation(NotchMotion.animation(.listRemove)) {
                    for item in model.fileShelf.shelf.items {
                        model.fileShelf.delete(item.id)
                    }
                }
            }
            .buttonStyle(NotchTextButtonStyle())
        }
        .frame(height: CGFloat(FileShelfModuleLayout.headerHeight))
    }

    // MARK: Cards

    private func fileCard(_ item: FileShelfItem) -> some View {
        let isHovered = hoveredItemID == item.id
        let shape = RoundedRectangle(cornerRadius: NotchTheme.cardRadius, style: .continuous)

        return Button {
            model.fileShelf.reveal(item)
        } label: {
            VStack(spacing: 0) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: CGFloat(card.iconSize), height: CGFloat(card.iconSize))
                    .padding(.bottom, card.height < 96 ? 6 : 10)

                Text(item.displayName)
                    .font(.notchControl)
                    .foregroundStyle(NotchTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(fileSizeLabel(for: item.url))
                    .font(.notchCaptionDigits)
                    .foregroundStyle(NotchTheme.textTertiary)
                    .lineLimit(1)
                    .padding(.top, 1)
            }
            .padding(.horizontal, 8)
            .frame(width: cardSize.width, height: cardSize.height)
            .background(isHovered ? NotchTheme.fillHover : NotchTheme.fill, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(NotchPressStyle())
        .accessibilityLabel(Text("\(L10n.text(.reveal)) \(item.displayName)"))
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider(object: item.url.path as NSString)
        }
        .overlay(alignment: .topTrailing) {
            if isHovered {
                NotchIconButton(
                    symbol: "xmark",
                    accessibilityLabel: L10n.text(.remove),
                    size: 20,
                    symbolSize: 8,
                    style: .filled,
                    tint: NotchTheme.textPrimary
                ) {
                    withAnimation(NotchMotion.animation(.listRemove)) {
                        model.fileShelf.delete(item.id)
                    }
                }
                .padding(4)
                .transition(.opacity)
            }
        }
        .onHover { hovered in
            if hovered {
                hoveredItemID = item.id
            } else if hoveredItemID == item.id {
                hoveredItemID = nil
            }
        }
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
    }

    private var dropTile: some View {
        Button {
            model.fileShelf.chooseFiles()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))

                Text(L10n.text(.shelfDropHere))
                    .font(.notchControl)
                    .lineLimit(1)
            }
            .foregroundStyle(isDropTargeted ? NotchTheme.textPrimary : NotchTheme.textSecondary)
            .frame(width: cardSize.width, height: cardSize.height)
            .background(dropBackground)
            .contentShape(RoundedRectangle(cornerRadius: NotchTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(NotchPressStyle())
        .accessibilityLabel(Text(L10n.text(.addFiles)))
    }

    /// With nothing on the shelf the whole content area is the drop target.
    private var emptyDropZone: some View {
        Button {
            model.fileShelf.chooseFiles()
        } label: {
            VStack(spacing: 6) {
                Image(systemName: "tray.and.arrow.down")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(isDropTargeted ? NotchTheme.textPrimary : NotchTheme.textTertiary)
                    .padding(.bottom, 2)

                Text(L10n.text(.emptyShelfTitle))
                    .font(.notchBody)
                    .foregroundStyle(NotchTheme.textPrimary)

                Text(L10n.text(.emptyShelfMessage))
                    .font(.notchCaption)
                    .foregroundStyle(NotchTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(dropBackground)
            .contentShape(RoundedRectangle(cornerRadius: NotchTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(NotchPressStyle())
        .accessibilityLabel(Text(L10n.text(.addFiles)))
    }

    private var dropBackground: some View {
        let shape = RoundedRectangle(cornerRadius: NotchTheme.cardRadius, style: .continuous)
        return shape
            .fill(isDropTargeted ? NotchTheme.fillHover : .clear)
            .overlay(
                shape.strokeBorder(
                    isDropTargeted ? NotchTheme.textSecondary : Color.white.opacity(0.22),
                    style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                )
            )
    }

    // MARK: Data

    private func fileSizeLabel(for url: URL) -> String {
        guard
            let values = try? url.resourceValues(forKeys: [.fileSizeKey]),
            let size = values.fileSize
        else {
            return " "
        }

        return Formatters.fileBytes(size)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }

        for provider in fileProviders {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else {
                    url = item as? URL
                }

                guard let url else { return }
                Task { @MainActor in
                    withAnimation(NotchMotion.animation(.listInsert)) {
                        model.fileShelf.add(url)
                    }
                }
            }
        }
        return true
    }
}

/// Sends files with AirDrop through the system sharing sheet.
@MainActor
enum AirDropSender {
    static var isAvailable: Bool {
        NSSharingService(named: .sendViaAirDrop) != nil
    }

    static func send(_ urls: [URL]) {
        guard !urls.isEmpty, let service = NSSharingService(named: .sendViaAirDrop) else { return }
        guard service.canPerform(withItems: urls) else { return }
        NSApp.activate(ignoringOtherApps: true)
        service.perform(withItems: urls)
    }

    static func chooseAndSend() {
        NSApp.activate(ignoringOtherApps: true)
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.begin { response in
            guard response == .OK else { return }
            let urls = panel.urls
            Task { @MainActor in
                send(urls)
            }
        }
    }
}

/// Drop files here to AirDrop them straight away; click to send what is on
/// the shelf, or to pick files when the shelf is empty.
private struct AirDropZone: View {
    let isCompact: Bool
    var cardSize: CGSize = .zero
    let pendingURLs: () -> [URL]
    @State private var isTargeted = false
    @State private var isHovered = false

    private let tint = FeatureID.fileShelf.tint

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: NotchTheme.cardRadius, style: .continuous)

        Button {
            let urls = pendingURLs()
            if urls.isEmpty {
                AirDropSender.chooseAndSend()
            } else {
                AirDropSender.send(urls)
            }
        } label: {
            VStack(spacing: isCompact ? 8 : 6) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: isCompact ? 18 : 22, weight: .medium))
                    .foregroundStyle(tint)
                    .symbolEffect(.variableColor.iterative, isActive: isTargeted)

                Text("AirDrop")
                    .font(isCompact ? .notchControl : .notchBody)
                    .foregroundStyle(NotchTheme.textPrimary)

                if !isCompact {
                    Text(L10n.text(.shelfAirDropHint))
                        .font(.notchCaption)
                        .foregroundStyle(NotchTheme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 12)
                }
            }
            .frame(
                width: isCompact ? cardSize.width : nil,
                height: isCompact ? cardSize.height : nil
            )
            .frame(maxWidth: isCompact ? nil : .infinity, maxHeight: isCompact ? nil : .infinity)
            .background(tint.opacity(isTargeted ? 0.32 : (isHovered ? 0.22 : 0.14)), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(isTargeted ? 0.9 : 0.35), lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(NotchPressStyle())
        .help(L10n.text(.shelfAirDropHint))
        .accessibilityLabel(Text("AirDrop"))
        .onHover { isHovered = $0 }
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            Self.loadURLs(from: providers) { urls in
                AirDropSender.send(urls)
            }
            return true
        }
        .animation(NotchMotion.animation(.hoverReveal), value: isTargeted)
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
    }

    private static func loadURLs(from providers: [NSItemProvider], completion: @escaping @MainActor ([URL]) -> Void) {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        let collector = URLCollector(expected: fileProviders.count, completion: completion)
        for provider in fileProviders {
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                let url: URL?
                if let data = item as? Data {
                    url = URL(dataRepresentation: data, relativeTo: nil)
                } else {
                    url = item as? URL
                }
                collector.add(url)
            }
        }
    }
}

/// Gathers URLs that arrive on background queues and hands them over once.
private final class URLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var remaining: Int
    private var urls: [URL] = []
    private let completion: @MainActor ([URL]) -> Void

    init(expected: Int, completion: @escaping @MainActor ([URL]) -> Void) {
        self.remaining = expected
        self.completion = completion
    }

    func add(_ url: URL?) {
        lock.lock()
        if let url { urls.append(url) }
        remaining -= 1
        let finished = remaining == 0
        let collected = urls
        lock.unlock()

        guard finished, !collected.isEmpty else { return }
        Task { @MainActor in
            completion(collected)
        }
    }
}
