import NotchCommandCenterCore
import SwiftUI

/// A group of entries in the sidebar. Closed it is one row; clicking it shows
/// its items, each of which copies on a click. The current group's shortcut
/// copies them one after another.
struct ClipboardGroupRow: View {
    let entry: ClipboardEntry
    let clipboard: ClipboardFeature
    let state: ClipboardSidebarState
    /// The group shortcut as shown, or nil when it is turned off.
    let shortcut: String?

    @State private var isHovered = false
    @State private var copiedLayout: CopiedLayout?
    @FocusState private var isNameFocused: Bool

    private enum CopiedLayout {
        case row
        case column
    }

    private var isExpanded: Bool { state.expandedGroups.contains(entry.id) }
    private var isRenaming: Bool { state.renamingID == entry.id }
    private var isCurrent: Bool { clipboard.history.currentGroup?.id == entry.id }
    private var isFlashing: Bool { state.flashedGroupID == entry.id }
    private var items: [ClipboardContent] { entry.content.groupItems }
    private let tint = ClipboardKindFilter.group.tint

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            header
            if isExpanded {
                VStack(spacing: 0) {
                    itemList
                    actions
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(NotchTheme.fill)
        .background(tint.opacity(isFlashing ? 0.22 : 0))
        .clipShape(shape)
        .overlay(shape.strokeBorder(tint.opacity(isFlashing ? 0.9 : isCurrent ? 0.35 : 0), lineWidth: 1))
        .animation(NotchMotion.animation(.dataUpdate), value: isFlashing)
        .animation(NotchMotion.animation(.hoverReveal), value: isCurrent)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            ClipboardKindTile(entry: entry, size: 28)
                .symbolEffect(.bounce, value: items.count)

            title
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 6) {
                if isHovered, !isRenaming {
                    HStack(spacing: 0) {
                        button("pencil", .clipboardRenameGroup) { state.startRenaming(entry) }
                        button("trash", .delete) {
                            withAnimation(NotchMotion.animation(.listRemove)) { clipboard.delete(entry.id) }
                        }
                    }
                    .transition(.opacity)
                }
                if isCurrent {
                    currentBadge
                } else {
                    useButton
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(NotchTheme.textTertiary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
            .fixedSize()
        }
        .padding(.horizontal, 6)
        .padding(.trailing, 2)
        .frame(minHeight: 44)
        .background(isHovered ? NotchTheme.fill : .clear)
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isRenaming else { return }
            withAnimation(NotchMotion.animation(.listInsert)) {
                state.expandedGroups.formSymmetricDifference([entry.id])
            }
        }
        .onHover { isHovered = $0 }
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
    }

    /// Closed, it tells what is inside. Open, the items below do.
    private var title: some View {
        VStack(alignment: .leading, spacing: 1) {
            if isRenaming {
                nameField
            } else if let name = entry.groupName {
                Text(name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(NotchTheme.textPrimary)
                    .lineLimit(1)
            } else if isExpanded {
                Text(L10n.text(.clipboardUnnamedGroup))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(NotchTheme.textSecondary)
                    .lineLimit(1)
            }
            if isExpanded {
                Text(L10n.text(.clipboardItemCount, items.count))
                    .font(.notchCaptionDigits)
                    .foregroundStyle(NotchTheme.textTertiary)
            } else {
                let isNamed = isRenaming || entry.groupName != nil
                Text(ClipboardEntryText.display(for: entry))
                    .font(isNamed ? .notchCaption : ClipboardEntryText.font(for: entry))
                    .foregroundStyle(isNamed ? NotchTheme.textSecondary : NotchTheme.textPrimary)
                    .lineLimit(isNamed ? 1 : 2)
            }
        }
    }

    private var nameField: some View {
        TextField(
            L10n.text(.clipboardGroupNamePlaceholder),
            text: Binding(get: { state.nameDraft }, set: { state.nameDraft = $0 })
        )
        .textFieldStyle(.plain)
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(NotchTheme.textPrimary)
        .focused($isNameFocused)
        .onAppear { isNameFocused = true }
        .onSubmit { state.finishRenaming(in: clipboard) }
        .onExitCommand { state.cancelRenaming() }
        .onChange(of: isNameFocused) {
            if !isNameFocused, isRenaming { state.finishRenaming(in: clipboard) }
        }
    }

    private var currentBadge: some View {
        Text(shortcut ?? L10n.text(.clipboardCurrentGroup))
            .font(.system(size: 11, weight: .semibold).monospacedDigit())
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(tint.opacity(0.16), in: Capsule(style: .continuous))
            .transition(.scale(scale: 0.8).combined(with: .opacity))
            .accessibilityLabel(Text(L10n.text(.clipboardCurrentGroup)))
    }

    private var useButton: some View {
        Button {
            withAnimation(NotchMotion.animation(.surfacePreview)) { clipboard.useGroup(entry.id) }
        } label: {
            Text(L10n.text(.clipboardUseGroup))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(NotchTheme.textPrimary)
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(NotchTheme.fillHover, in: Capsule(style: .continuous))
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(NotchPressStyle())
        .help(L10n.text(.clipboardUseGroupDetail))
        .transition(.scale(scale: 0.8).combined(with: .opacity))
    }

    // MARK: Items

    private var itemList: some View {
        let nextPosition = isCurrent ? clipboard.nextItemPosition(in: entry.id) : nil
        return VStack(spacing: 0) {
            ForEach(entry.content.identifiedGroupItems) { item in
                ClipboardGroupItemRow(
                    item: item.content,
                    position: item.position,
                    count: items.count,
                    isNext: item.position == nextPosition,
                    group: entry.id,
                    clipboard: clipboard
                )
                .opacity(state.dragged == .item(item.id, group: entry.id) ? 0.35 : 1)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) {
                    state.setFrame($0, ofItem: item.id, in: entry.id)
                }
                .onDisappear { state.setFrame(nil, ofItem: item.id, in: entry.id) }
            }
        }
        .padding(.horizontal, 6)
        .animation(NotchMotion.animation(.listInsert), value: nextPosition)
    }

    // MARK: The whole group

    private var actions: some View {
        HStack(spacing: 6) {
            if entry.content.tableText(separator: "\t") != nil {
                Text(L10n.text(.clipboardCopyGroup))
                    .font(.notchCaption)
                    .foregroundStyle(NotchTheme.textTertiary)
                copyButton(.clipboardCopyAsRow, "arrow.right", .clipboardCopyAsRowDetail, .row)
                copyButton(.clipboardCopyAsColumn, "arrow.down", .clipboardCopyAsColumnDetail, .column)
            }
            Spacer(minLength: 0)
            Button(L10n.text(.clipboardUngroup)) {
                withAnimation(NotchMotion.animation(.listRemove)) { clipboard.ungroup(entry.id) }
            }
            .buttonStyle(NotchTextButtonStyle())
        }
        .padding(.leading, 12)
        .padding(.trailing, 12)
        .frame(height: 38)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(NotchTheme.hairline)
                .frame(height: 1)
                .padding(.horizontal, 12)
        }
        .padding(.top, 4)
    }

    private func copyButton(
        _ title: ProductTextKey,
        _ symbol: String,
        _ detail: ProductTextKey,
        _ layout: CopiedLayout
    ) -> some View {
        let isCopied = copiedLayout == layout
        return Button {
            guard clipboard.copyGroup(entry, asColumn: layout == .column) else { return }
            copiedLayout = layout
            Task {
                try? await Task.sleep(for: .seconds(1.1))
                if copiedLayout == layout { copiedLayout = nil }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isCopied ? "checkmark" : symbol)
                    .font(.system(size: 9, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                Text(L10n.text(isCopied ? .clipboardCopied : title))
                    .font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(isCopied ? FeatureID.clipboard.tint : NotchTheme.textPrimary)
            .padding(.horizontal, 8)
            .frame(height: 22)
            .background(NotchTheme.fillHover, in: Capsule(style: .continuous))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(NotchPressStyle())
        .help(L10n.text(detail))
        .animation(NotchMotion.animation(.hoverReveal), value: isCopied)
    }

    private func button(_ symbol: String, _ label: ProductTextKey, perform: @escaping () -> Void) -> some View {
        NotchIconButton(
            symbol: symbol,
            accessibilityLabel: L10n.text(label),
            help: L10n.text(label),
            size: 24,
            symbolSize: 11,
            cornerRadius: 6,
            action: perform
        )
    }
}

struct IdentifiedGroupItem: Identifiable {
    let id: String
    let position: Int
    let content: ClipboardContent
}

extension ClipboardContent {
    /// A group's items by what they hold, so one moved slides to its new
    /// place. The same value can be there twice.
    var identifiedGroupItems: [IdentifiedGroupItem] {
        var seen: [String: Int] = [:]
        return groupItems.enumerated().map { position, content in
            let text = content.displayText
            seen[text, default: 0] += 1
            return IdentifiedGroupItem(id: "\(text)#\(seen[text] ?? 0)", position: position, content: content)
        }
    }
}

private struct ClipboardGroupItemRow: View {
    let item: ClipboardContent
    let position: Int
    let count: Int
    /// The one the group shortcut copies next.
    let isNext: Bool
    let group: ClipboardEntry.ID
    let clipboard: ClipboardFeature

    @State private var isHovered = false
    @State private var didCopy: Bool?

    var body: some View {
        HStack(spacing: 10) {
            Text(verbatim: "\(position + 1)")
                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                .foregroundStyle(isNext ? Color.black : NotchTheme.textTertiary)
                .frame(width: 18, height: 18)
                .background(isNext ? ClipboardKindFilter.group.tint : NotchTheme.fill, in: Circle())
                .frame(width: 28)

            Text(ClipboardEntryText.display(for: item))
                .font(ClipboardEntryText.font(for: item))
                .foregroundStyle(NotchTheme.textPrimary)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipboardPreview(item, id: "\(group)-\(position)", isHovered: isHovered, lineLimit: 2)

            if let didCopy {
                Text(L10n.text(didCopy ? .clipboardCopied : .clipboardFilesMissing))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(didCopy ? FeatureID.clipboard.tint : NotchTheme.warning)
                    .fixedSize()
                    .transition(.opacity)
            } else if isHovered {
                HStack(spacing: 0) {
                    button("chevron.up", .clipboardMoveUp) { clipboard.moveGroupItem(in: group, from: position, to: position - 1) }
                        .disabled(position == 0)
                    button("chevron.down", .clipboardMoveDown) { clipboard.moveGroupItem(in: group, from: position, to: position + 1) }
                        .disabled(position == count - 1)
                    button("minus.circle", .clipboardRemoveFromGroup) { clipboard.removeGroupItem(at: position, from: group) }
                }
                .transition(.opacity)
            }
        }
        .padding(.trailing, 4)
        .frame(minHeight: 32)
        .background(
            isHovered ? NotchTheme.fillHover : .clear,
            in: RoundedRectangle(cornerRadius: NotchTheme.rowRadius, style: .continuous)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            didCopy = clipboard.copyGroupItem(at: position, of: group)
            Task {
                try? await Task.sleep(for: .seconds(1.1))
                didCopy = nil
            }
        }
        .onHover { isHovered = $0 }
        .animation(NotchMotion.animation(.hoverReveal), value: isHovered)
        .animation(NotchMotion.animation(.hoverReveal), value: didCopy)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func button(_ symbol: String, _ label: ProductTextKey, perform: @escaping () -> Void) -> some View {
        NotchIconButton(
            symbol: symbol,
            accessibilityLabel: L10n.text(label),
            help: L10n.text(label),
            size: 24,
            symbolSize: 11,
            cornerRadius: 6
        ) {
            withAnimation(NotchMotion.animation(.listInsert), perform)
        }
    }
}

/// Says what letting go over a row will do. A group first opens, then is
/// covered with a plus on top; a row that would become a group says so.
struct ClipboardDropHint: View {
    let isGroup: Bool
    let isTarget: Bool
    /// Whether the group has opened, and so can be covered.
    let isOpen: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let tint = isGroup ? ClipboardKindFilter.group.tint : FeatureID.clipboard.tint
        let isCovered = isGroup && isTarget && isOpen
        ZStack {
            if isCovered {
                shape
                    .fill(Color.black.opacity(0.66))
                    .transition(.opacity)
                GeometryReader { proxy in
                    plus(tint, size: min(36, proxy.size.height - 10))
                        // Kept in sight when the group runs off the list.
                        .position(x: proxy.size.width / 2, y: min(proxy.size.height / 2, 120))
                }
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if isTarget {
                shape
                    .fill(tint.opacity(isCovered ? 0.06 : 0.12))
                    .overlay(shape.strokeBorder(tint, lineWidth: 1.5))
                    .transition(.opacity)
                if !isGroup {
                    combineLabel(tint)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .padding(.trailing, 8)
                        .transition(.scale(scale: 0.6, anchor: .trailing).combined(with: .opacity))
                }
            }
        }
        .animation(NotchMotion.animation(.surfacePreview), value: isTarget)
        .animation(NotchMotion.animation(.surfacePreview)?.delay(isCovered ? 0.1 : 0), value: isCovered)
        .allowsHitTesting(false)
    }

    private func plus(_ tint: Color, size: CGFloat) -> some View {
        Image(systemName: "plus")
            .font(.system(size: size * 0.47, weight: .bold))
            .foregroundStyle(.black)
            .frame(width: size, height: size)
            .background(tint, in: Circle())
            .shadow(color: .black.opacity(0.5), radius: 8, y: 3)
            .accessibilityLabel(Text(L10n.text(.clipboardAddToGroup)))
    }

    private func combineLabel(_ tint: Color) -> some View {
        Label(L10n.text(.clipboardCombine), systemImage: "plus")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 9)
            .frame(height: 24)
            .background(tint, in: Capsule(style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
    }
}

/// The groups that are not in view, so a row can be added to one without
/// scrolling up to it. Only there during a drag.
struct ClipboardDropTray: View {
    let state: ClipboardSidebarState
    let clipboard: ClipboardFeature

    var body: some View {
        let groups = state.trayGroupIDs.compactMap { id in clipboard.history.entries.first { $0.id == id } }
        if !groups.isEmpty {
            VStack(spacing: 4) {
                ForEach(groups) { group in
                    HStack(spacing: 8) {
                        Image(systemName: "square.stack")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(ClipboardKindFilter.group.tint)
                        Text(group.groupName ?? ClipboardEntryText.display(for: group))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(NotchTheme.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 44)
                    .background(NotchTheme.fill, in: RoundedRectangle(cornerRadius: NotchTheme.rowRadius, style: .continuous))
                    .overlay {
                        // Out of view, there is nothing to open.
                        ClipboardDropHint(isGroup: true, isTarget: state.dropTargetID == group.id, isOpen: true)
                    }
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { state.trayFrames[group.id] = $0 }
                }
            }
            .padding(8)
            .background(Color.black)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(NotchTheme.hairline)
                    .frame(height: 1)
            }
        }
    }
}

/// The text of the dragged row or item, following the pointer.
struct ClipboardDragGhost: View {
    let state: ClipboardSidebarState
    let clipboard: ClipboardFeature

    var body: some View {
        ZStack(alignment: .topLeading) {
            ghost
        }
        .animation(NotchMotion.animation(.hoverReveal), value: state.dragged)
    }

    private var draggedEntry: ClipboardEntry? {
        guard let dragged = state.dragged else { return nil }
        let row = clipboard.history.entries.first { $0.id == dragged.rowID }
        guard case .item(let itemID, _) = dragged else { return row }
        return row?.content.identifiedGroupItems.first { $0.id == itemID }.map { ClipboardEntry(content: $0.content) }
    }

    @ViewBuilder
    private var ghost: some View {
        if let entry = draggedEntry {
            HStack(spacing: 8) {
                ClipboardKindTile(entry: entry, size: 20)
                Text(ClipboardEntryText.display(for: entry))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(NotchTheme.textPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .frame(maxWidth: 200, alignment: .leading)
            .fixedSize(horizontal: true, vertical: false)
            .background(Color(white: 0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: .black.opacity(0.5), radius: 8, y: 3)
            // Draws in over something it can be dropped on.
            .scaleEffect(state.dropTargetID == nil ? 1 : 0.88, anchor: .topLeading)
            .animation(NotchMotion.animation(.surfacePreview), value: state.dropTargetID)
            // Beside the pointer, so it does not cover the row underneath.
            .offset(
                x: state.dragLocation.x - state.listFrame.minX + 10,
                y: state.dragLocation.y - state.listFrame.minY + 8
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
        }
    }
}
