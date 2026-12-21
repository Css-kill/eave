import AppKit
import NotchCommandCenterCore
import SwiftUI

/// A large preview of a clipboard image, or of text too long for its row,
/// shown beside the surface while the pointer rests on the row. The window
/// ignores the mouse, so it never steals hover from the row underneath.
@MainActor
final class ClipboardPreviewController {
    static let shared = ClipboardPreviewController()

    private static let maxSide: CGFloat = 420
    private static let captionHeight: CGFloat = 26
    private static let padding: CGFloat = 8
    private static let gap: CGFloat = 10

    private var window: NSPanel?
    private var shownID: AnyHashable?

    func show(_ content: ClipboardContent, id: AnyHashable) {
        // Not over a row that is being dragged.
        guard shownID != id, NSEvent.pressedMouseButtons == 0 else { return }
        let mouse = NSEvent.mouseLocation
        guard
            let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main,
            let host = NSApp.windows.first(where: { $0.isVisible && $0.frame.contains(mouse) && $0 !== window })
        else { return }

        let size: CGSize
        let view: AnyView
        if let image = content.imageContent {
            let imageSize = Self.fittedSize(width: CGFloat(image.pixelWidth), height: CGFloat(image.pixelHeight), screen: screen)
            size = CGSize(
                width: max(imageSize.width, 160) + Self.padding * 2,
                height: imageSize.height + Self.padding * 2 + Self.captionHeight
            )
            view = AnyView(ClipboardImagePreviewView(image: image, imageSize: imageSize))
        } else {
            let preview = ClipboardTextPreviewView(content: content)
            let limit = (screen.visibleFrame.height * 0.7).rounded()
            size = CGSize(width: ClipboardTextPreviewView.width, height: min(preview.fullHeight, limit))
            view = AnyView(preview)
        }
        let frame = Self.frame(size: size, beside: host.frame, mouse: mouse, screen: screen.visibleFrame)

        let window = window ?? makeWindow()
        self.window = window
        window.contentView = NSHostingView(rootView: view)
        window.setFrame(frame, display: true)
        shownID = id

        window.alphaValue = 0
        window.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.14
            window.animator().alphaValue = 1
        }
    }

    func hide(_ id: AnyHashable? = nil) {
        guard let window, shownID != nil else { return }
        if let id, id != shownID { return }
        shownID = nil
        window.orderOut(nil)
    }

    private func makeWindow() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
        return panel
    }

    private static func fittedSize(width: CGFloat, height: CGFloat, screen: NSScreen) -> CGSize {
        guard width > 0, height > 0 else { return CGSize(width: maxSide, height: maxSide * 0.6) }
        let limit = min(maxSide, screen.visibleFrame.height * 0.6)
        let scale = min(1, limit / width, limit / height)
        return CGSize(width: (width * scale).rounded(), height: (height * scale).rounded())
    }

    /// Left of tall windows at the screen edge (the sidebar), below wide
    /// ones at the top (the notch); kept on screen either way.
    private static func frame(size: CGSize, beside host: NSRect, mouse: NSPoint, screen: NSRect) -> NSRect {
        var origin: CGPoint
        if host.height > host.width {
            origin = CGPoint(x: host.minX - gap - size.width, y: mouse.y - size.height / 2)
            if origin.x < screen.minX {
                origin.x = host.maxX + gap
            }
        } else {
            origin = CGPoint(x: mouse.x - size.width / 2, y: host.minY - gap - size.height)
        }
        origin.x = min(max(origin.x, screen.minX + 8), screen.maxX - size.width - 8)
        origin.y = min(max(origin.y, screen.minY + 8), screen.maxY - size.height - 8)
        return NSRect(origin: origin, size: size)
    }
}

private struct ClipboardImagePreviewView: View {
    let image: ClipboardImageContent
    let imageSize: CGSize

    var body: some View {
        VStack(spacing: 6) {
            AsyncDataImage(data: image.pngData, maxPixelSize: max(imageSize.width, imageSize.height) * 2) { nsImage in
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } placeholder: {
                ProgressView()
                    .controlSize(.small)
            }
            .frame(width: imageSize.width, height: imageSize.height)
            .background(
                // A checkerboard-free neutral so transparent images stay readable.
                Color.white.opacity(0.06),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            Text("\(image.pixelWidth) × \(image.pixelHeight)")
                .font(.notchCaptionDigits)
                .foregroundStyle(NotchTheme.textSecondary)
                .frame(height: 14)
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipboardPreviewBackground()
    }
}

/// The whole text in larger type, to read or type from. What does not fit on
/// screen is cut at the end; the caption tells how long it is.
struct ClipboardTextPreviewView: View {
    static let width: CGFloat = 420
    private static let padding: CGFloat = 14
    private static let captionHeight: CGFloat = 16
    private static let spacing: CGFloat = 8

    let content: ClipboardContent
    private let text: String
    private let characterCount: Int
    private let font: NSFont

    init(content: ClipboardContent) {
        self.content = content
        let full = ClipboardEntryText.display(for: content)
        characterCount = full.count
        // More than any screen shows.
        text = String(full.prefix(6000))
        font = ClipboardEntryText.nsFont(for: content, enlargedBy: 2)
    }

    var fullHeight: CGFloat {
        ClipboardEntryText.height(of: text, font: font, width: Self.width - Self.padding * 2)
            + Self.padding * 2 + Self.captionHeight + Self.spacing + 4
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            Text(text)
                .font(Font(font as CTFont))
                .foregroundStyle(NotchTheme.textPrimary)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            Text(L10n.text(.clipboardCharacterCount, characterCount))
                .font(.notchCaptionDigits)
                .foregroundStyle(NotchTheme.textSecondary)
                .frame(height: Self.captionHeight)
        }
        .padding(Self.padding)
        .clipboardPreviewBackground()
    }
}

private extension View {
    func clipboardPreviewBackground() -> some View {
        background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
        )
        .environment(\.colorScheme, .dark)
    }
}

extension View {
    /// Shows an image, or text cut off at `lineLimit`, in full once the
    /// pointer has rested on its row for a moment. Goes on the row's text,
    /// whose width decides what is cut off.
    func clipboardPreview(_ content: ClipboardContent, id: AnyHashable, isHovered: Bool, lineLimit: Int) -> some View {
        modifier(ClipboardPreviewOnHover(content: content, id: id, isHovered: isHovered, lineLimit: lineLimit))
    }
}

private struct ClipboardPreviewOnHover: ViewModifier {
    let content: ClipboardContent
    let id: AnyHashable
    let isHovered: Bool
    let lineLimit: Int
    @State private var width: CGFloat = 0
    @State private var pending: Task<Void, Never>?

    func body(content view: Content) -> some View {
        view
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
            .onChange(of: isHovered) { update() }
            .onDisappear { hide() }
    }

    private func update() {
        guard isHovered else { return hide() }
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            guard content.imageContent != nil
                    || ClipboardEntryText.isCut(content, width: width, lineLimit: lineLimit) else { return }
            ClipboardPreviewController.shared.show(content, id: id)
        }
    }

    private func hide() {
        pending?.cancel()
        pending = nil
        ClipboardPreviewController.shared.hide(id)
    }
}
