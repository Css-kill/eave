import AppKit
import NotchCommandCenterCore
import SwiftUI

/// The full clipboard history in a tall panel at the screen edge: search,
/// filter by kind, pinned entries first, then today and earlier.
enum SidebarDragPhase {
    case changed
    case ended
}

struct ClipboardSidebarView: View {
    let model: AppModel
    let state: ClipboardSidebarState
    let close: () -> Void
    /// Dragging the header moves the sidebar; the controller reads the
    /// pointer itself because the window moves under the gesture.
    var drag: (SidebarDragPhase) -> Void = { _ in }

    @State private var query = ""
    @State private var filter: ClipboardKindFilter = .all
    @FocusState private var isSearchFocused: Bool

    private let tint = FeatureID.clipboard.tint

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 14)

            searchField
                .padding(.horizontal, 12)
                .padding(.top, 12)

            filterBar
                .padding(.top, 10)

            Rectangle()
                .fill(NotchTheme.hairline)
                .frame(height: 1)
                .padding(.top, 10)

            let page = page
            list(page)

            footer(page)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.black)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .environment(\.colorScheme, .dark)
        .onAppear {
            isSearchFocused = true
        }
        .onExitCommand(perform: close)
        .onChange(of: query) { state.pageIndex = 0 }
        .onChange(of: filter) { state.pageIndex = 0 }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: FeatureID.clipboard.symbolName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.text(.clipboardAllHistory))
                    .font(.notchTitle)
                    .foregroundStyle(NotchTheme.textPrimary)
                Text(L10n.text(.clipboardItemCount, model.clipboard.history.entries.count))
                    .font(.notchCaptionDigits)
                    .foregroundStyle(NotchTheme.textTertiary)
            }

            Spacer(minLength: 0)

            NotchIconButton(
                symbol: state.isKeptOpen ? "pin.fill" : "pin",
                accessibilityLabel: L10n.text(state.isKeptOpen ? .clipboardStopKeepingOpen : .clipboardKeepOpen),
                help: L10n.text(state.isKeptOpen ? .clipboardStopKeepingOpen : .clipboardKeepOpen),
                size: 26,
                symbolSize: 11,
                style: .filled,
                tint: state.isKeptOpen ? tint : NotchTheme.textSecondary
            ) {
                state.isKeptOpen.toggle()
            }

            NotchIconButton(
                symbol: "xmark",
                accessibilityLabel: L10n.text(.close),
                help: "Esc",
                size: 26,
                symbolSize: 11,
                style: .filled
            ) {
                close()
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .onChanged { _ in drag(.changed) }
                .onEnded { _ in drag(.ended) }
        )
        .onHover { inside in
            (inside ? NSCursor.openHand : NSCursor.arrow).set()
        }
        .help(L10n.text(.clipboardSidebarDragHint))
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(NotchTheme.textTertiary)

            TextField(L10n.text(.clipboardSearch), text: $query)
                .textFieldStyle(.plain)
                .font(.notchBody)
                .foregroundStyle(NotchTheme.textPrimary)
                .focused($isSearchFocused)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(NotchTheme.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(NotchTheme.fill, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSearchFocused ? tint.opacity(0.6) : .clear, lineWidth: 1)
        )
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ClipboardKindFilter.allCases) { kind in
                    filterChip(kind)
                }
            }
            .padding(.horizontal, 12)
        }
    }

    private func filterChip(_ kind: ClipboardKindFilter) -> some View {
        let isSelected = filter == kind
        let chipTint = kind == .all ? tint : kind.tint
        return Button {
            withAnimation(NotchMotion.animation(.hoverReveal)) {
                filter = kind
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: kind.symbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isSelected ? chipTint : kind.tint.opacity(kind == .all ? 0.64 : 0.9))
                if isSelected {
                    Text(kind.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(chipTint)
                        .fixedSize()
                }
            }
            .padding(.horizontal, isSelected ? 10 : 0)
            .frame(minWidth: 34)
            .frame(height: 26)
            .background(isSelected ? chipTint.opacity(0.20) : NotchTheme.fill, in: Capsule(style: .continuous))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(NotchPressStyle())
        .help(kind.title)
        .accessibilityLabel(Text(kind.title))
    }

    // MARK: List

    private var filteredEntries: [ClipboardEntry] {
        model.clipboard.history.entries(matching: query).filter { filter.matches($0) }
    }

    private var page: ClipboardHistoryPage {
        ClipboardHistoryPage(
            entries: filteredEntries,
            index: state.pageIndex,
            perPage: ClipboardSidebarState.perPage,
            foldsGroups: areGroupsFolded
        )
    }

    /// Searching, or asking for groups, shows them whether folded or not.
    private var canFoldGroups: Bool { filter == .all && query.isEmpty }
    private var areGroupsFolded: Bool { canFoldGroups && model.settings.clipboardGroupsFolded }

    private func toggleGroups() {
        state.finishRenaming(in: model.clipboard)
        withAnimation(NotchMotion.animation(.listInsert)) {
            state.pageIndex = 0
            model.updateSettings { $0.clipboardGroupsFolded.toggle() }
        }
    }

    @ViewBuilder
    private func list(_ page: ClipboardHistoryPage) -> some View {
        if page.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: model.clipboard.history.entries.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(tint)
                Text(model.clipboard.history.entries.isEmpty ? L10n.text(.emptyClipboardTitle) : L10n.text(.clipboardNoMatches))
                    .font(.notchBody)
                    .foregroundStyle(NotchTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { scroller in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2, pinnedViews: [.sectionHeaders]) {
                        ForEach(sections(for: page), id: \.title) { section in
                            Section {
                                ForEach(section.entries) { row($0) }
                            } header: {
                                sectionHeader(section)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
                .scrollIndicators(.never)
                // Each page starts at its top.
                .id(page.pageIndex)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { state.listFrame = $0 }
                // On the list rather than its rows, which can scroll away.
                .simultaneousGesture(dragGesture(scroller))
            }
            .overlay(alignment: .top) {
                ClipboardDropTray(state: state, clipboard: model.clipboard)
            }
            .overlay(alignment: .topLeading) {
                ClipboardDragGhost(state: state, clipboard: model.clipboard)
            }
        }
    }

    @ViewBuilder
    private func row(_ entry: ClipboardEntry) -> some View {
        let id = ClipboardSidebarState.RowID(entry: entry.id, isPinned: entry.isPinned)
        let isTarget = state.dropTargetID == entry.id && !state.trayGroupIDs.contains(entry.id)
        Group {
            if entry.isGroup {
                ClipboardGroupRow(
                    entry: entry,
                    clipboard: model.clipboard,
                    state: state,
                    shortcut: model.settings.clipboardGroupShortcut?.symbolDisplay
                )
            } else {
                ClipboardEntryRow(
                    entry: entry,
                    clipboard: model.clipboard,
                    height: 40,
                    tileSize: 28,
                    lineLimit: 2
                )
            }
        }
        .opacity(state.dragged == .entry(entry.id) ? 0.35 : 1)
        .overlay {
            ClipboardDropHint(
                isGroup: entry.isGroup,
                isTarget: isTarget,
                isOpen: state.expandedGroups.contains(entry.id)
            )
        }
        .scaleEffect(isTarget && !entry.isGroup && !NotchMotion.reduceMotion ? 1.015 : 1)
        .animation(NotchMotion.animation(.surfacePreview), value: isTarget)
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { state.setFrame($0, of: id) }
        .onDisappear { state.setFrame(nil, of: id) }
        .id(id)
    }

    private func drop(_ source: ClipboardSidebarState.DragSource, onto target: ClipboardEntry.ID) {
        switch source {
        case .entry(let id):
            model.clipboard.combine(id, onto: target)
        case .item(let itemID, let group):
            let items = model.clipboard.history.entries.first { $0.id == group }?.content.identifiedGroupItems
            guard let item = items?.first(where: { $0.id == itemID }) else { return }
            model.clipboard.moveGroupItem(at: item.position, from: group, onto: target)
        }
    }

    private func dragGesture(_ scroller: ScrollViewProxy) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { value in
                ClipboardPreviewController.shared.hide()
                state.dragMoved(
                    from: value.startLocation,
                    to: value.location,
                    groups: model.clipboard.history.groups.map(\.id)
                )
            }
            .onEnded { _ in
                guard let dropped = state.endDrag() else { return }
                let isNew = model.clipboard.history.entries.first { $0.id == dropped.target }?.isGroup == false
                withAnimation(NotchMotion.animation(.listInsert)) {
                    drop(dropped.source, onto: dropped.target)
                    if isNew { state.pageIndex = 0 }
                }
                state.flashGroup(dropped.target)
                guard isNew else { return }
                // A new group moves up to the pinned entries; follow it there.
                DispatchQueue.main.async {
                    withAnimation(NotchMotion.animation(.listInsert)) {
                        scroller.scrollTo(ClipboardSidebarState.RowID(entry: dropped.target, isPinned: true), anchor: .center)
                    }
                }
            }
    }

    private func sectionHeader(_ section: EntrySection) -> some View {
        HStack(spacing: 8) {
            if section.isGroups, canFoldGroups {
                Button(action: toggleGroups) {
                    groupsHeading(section)
                }
                .buttonStyle(NotchTextButtonStyle())
                .help(L10n.text(areGroupsFolded ? .clipboardUnfoldGroups : .clipboardFoldGroups))
                .accessibilityLabel(Text(L10n.text(areGroupsFolded ? .clipboardUnfoldGroups : .clipboardFoldGroups)))
            } else if section.isGroups {
                groupsHeading(section)
                    .foregroundStyle(NotchTheme.textTertiary)
            } else {
                Text(section.title)
                    .font(.notchCaption)
                    .foregroundStyle(NotchTheme.textTertiary)
                Spacer(minLength: 0)
            }
            if section.offersDirectPaste {
                Button(L10n.text(.clipboardAllowDirectPaste)) {
                    // The system's prompt would open underneath the sidebar.
                    close()
                    UserDefaults.standard.removeObject(forKey: ClipboardQuickPaster.copyOnlyKey)
                    // The sidebar does not activate Eave, so this is the app
                    // being worked in.
                    PermissionCenter.requestControl(ofBundleID: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
                }
                .buttonStyle(NotchTextButtonStyle())
                .help(L10n.text(.clipboardAllowDirectPasteDetail))
            }
        }
            .padding(.horizontal, 8)
            .padding(.top, 10)
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black)
    }

    /// The whole width folds and unfolds the groups, not just the chevron.
    private func groupsHeading(_ section: EntrySection) -> some View {
        // Folded, a group something was dropped on can only light up here.
        let isFlashing = areGroupsFolded && state.flashedGroupID != nil
        return HStack(spacing: 5) {
            Text(section.title)
                .font(.notchCaption)
            Text(verbatim: "\(section.count)")
                .font(.notchCaptionDigits)
                .foregroundStyle(isFlashing ? ClipboardKindFilter.group.tint : NotchTheme.textTertiary)
            if canFoldGroups {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .rotationEffect(.degrees(areGroupsFolded ? 0 : 90))
            }
            Spacer(minLength: 8)
            if let shortcut = model.settings.clipboardGroupShortcut {
                Text(L10n.text(state.canPasteDirectly ? .clipboardGroupPasteHint : .clipboardGroupCopyHint, shortcut.symbolDisplay))
                    .font(.notchCaptionDigits)
                    .foregroundStyle(NotchTheme.textTertiary)
            }
        }
        .contentShape(Rectangle())
        .animation(NotchMotion.animation(.dataUpdate), value: isFlashing)
    }

    private struct EntrySection {
        let title: String
        let entries: [ClipboardEntry]
        var isGroups = false
        /// How many there are in all, for groups.
        var count = 0
        var offersDirectPaste = false
    }

    private func sections(for page: ClipboardHistoryPage) -> [EntrySection] {
        let calendar = Calendar.current
        let recent = page.recentEntries
        let today = recent.filter { calendar.isDateInToday($0.createdAt) }
        let earlier = recent.filter { !calendar.isDateInToday($0.createdAt) }

        let pinned = page.pinnedEntries.filter { !$0.isGroup }
        let offersDirectPaste = !state.canPasteDirectly

        return [
            EntrySection(title: L10n.text(.clipboardPinned), entries: pinned, offersDirectPaste: offersDirectPaste),
            EntrySection(
                title: L10n.text(.clipboardFilterGroup),
                entries: page.pinnedEntries.filter(\.isGroup),
                isGroups: true,
                count: page.groupCount,
                offersDirectPaste: offersDirectPaste && pinned.isEmpty
            ),
            EntrySection(title: L10n.text(.clipboardToday), entries: today),
            EntrySection(title: L10n.text(.clipboardEarlier), entries: earlier)
        ].filter { section in
            // Folded, the groups keep their heading on the first page.
            !section.entries.isEmpty
                || section.isGroups && areGroupsFolded && section.count > 0 && page.pageIndex == 0
        }
    }

    // MARK: Footer

    private func footer(_ page: ClipboardHistoryPage) -> some View {
        HStack(spacing: 8) {
            Button {
                model.updateSettings { $0.clipboardMonitoringEnabled.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.settings.clipboardMonitoringEnabled ? NotchTheme.textPrimary : NotchTheme.warning)
                        .frame(width: 6, height: 6)
                        .overlay {
                            if model.settings.clipboardMonitoringEnabled {
                                Circle().fill(Color(red: 0.19, green: 0.82, blue: 0.35))
                            }
                        }
                    Text(model.settings.clipboardMonitoringEnabled ? L10n.text(.recordingOn) : L10n.text(.recordingOff))
                        .font(.notchCaption)
                        .foregroundStyle(NotchTheme.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(NotchPressStyle())

            Spacer(minLength: 0)

            if page.pageCount > 1 {
                pager(page)
                Spacer(minLength: 0)
            }

            Button(L10n.text(.clipboardClearUnpinned)) {
                withAnimation(NotchMotion.animation(.listRemove)) {
                    model.clipboard.clearUnpinned()
                }
            }
            .buttonStyle(NotchTextButtonStyle())
            .disabled(!model.clipboard.history.entries.contains { !$0.isPinned })
        }
        .padding(.horizontal, 16)
        .frame(height: 40)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(NotchTheme.hairline)
                .frame(height: 1)
        }
    }

    private func pager(_ page: ClipboardHistoryPage) -> some View {
        HStack(spacing: 2) {
            NotchIconButton(
                symbol: "chevron.left",
                accessibilityLabel: L10n.text(.clipboardNewerPage),
                size: 24,
                symbolSize: 11
            ) {
                state.pageIndex = page.pageIndex - 1
            }
            .disabled(!page.hasPrevious)
            .opacity(page.hasPrevious ? 1 : 0.3)

            Text(verbatim: "\(page.pageIndex + 1) / \(page.pageCount)")
                .font(.notchCaptionDigits)
                .foregroundStyle(NotchTheme.textSecondary)
                .frame(minWidth: 36)

            NotchIconButton(
                symbol: "chevron.right",
                accessibilityLabel: L10n.text(.clipboardOlderPage),
                size: 24,
                symbolSize: 11
            ) {
                state.pageIndex = page.pageIndex + 1
            }
            .disabled(!page.hasNext)
            .opacity(page.hasNext ? 1 : 0.3)
        }
    }
}
