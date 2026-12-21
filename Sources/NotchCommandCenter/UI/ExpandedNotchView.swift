import NotchCommandCenterCore
import SwiftUI

struct ExpandedNotchView: View {
    let model: AppModel
    let geometry: NotchGeometry
    let artworkNamespace: Namespace.ID?
    let surfaceDragHandleHandler: (NotchSurfaceDragHandlePhase) -> Void
    @Namespace private var selectorNamespace

    var body: some View {
        VStack(spacing: 0) {
            topBand

            if model.settings.enabledModules.isEmpty {
                emptyModulesView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                selectorRow
                    .frame(height: 36)
                    .padding(.top, 0)
                    .padding(.bottom, 6)
                    .zIndex(2)

                ZStack(alignment: .top) {
                    activeModuleView
                        .id(model.selectedModule)
                        .frame(maxWidth: .infinity, minHeight: contentStageHeight, maxHeight: contentStageHeight)
                        .environment(\.notchStage, NotchStage(
                            width: CGFloat(model.settings.dimensions.expandedWidth),
                            height: contentStageHeight
                        ))
                        .transition(moduleSwitchTransition)
                        .animation(NotchMotion.animation(.moduleSwitch), value: model.selectedModule)
                        .allowsHitTesting(true)
                }
                .frame(maxWidth: .infinity, minHeight: contentStageHeight, maxHeight: contentStageHeight, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ambientBackdrop)
        .clipped()
    }

    /// The strip level with the hardware notch. It stays pure black; on a
    /// notched display the space beside the notch carries the surface
    /// controls and any activity that is running off-screen.
    private var topBand: some View {
        HStack(spacing: 0) {
            if geometry.hasNotch {
                NotchBackgroundActivityChips(model: model)
                Spacer(minLength: CGFloat(geometry.notchWidth))
                surfaceControls
            }
        }
        .padding(.leading, NotchTheme.contentInset)
        .padding(.trailing, 12)
        .frame(height: topBandHeight)
        .frame(maxWidth: .infinity)
    }

    /// Without a notch there is no band to hold the controls, so they sit at
    /// the end of the tab row.
    private var selectorRow: some View {
        ZStack {
            ModuleSelectorView(model: model, namespace: selectorNamespace)

            if !geometry.hasNotch {
                HStack {
                    NotchBackgroundActivityChips(model: model)
                    Spacer(minLength: 0)
                    surfaceControls
                }
                .padding(.leading, NotchTheme.contentInset)
                .padding(.trailing, 12)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var surfaceControls: some View {
        NotchSurfaceControls(
            model: model,
            showsDragHandle: !geometry.hasNotch,
            dragHandleHandler: surfaceDragHandleHandler
        )
    }

    /// New content enters from the side the selection moved toward and the
    /// old content leaves through the opposite side.
    private var moduleSwitchTransition: AnyTransition {
        let entering: Edge = model.moduleSwitchIsForward ? .trailing : .leading
        let leaving: Edge = model.moduleSwitchIsForward ? .leading : .trailing
        return .asymmetric(
            insertion: NotchMotion.moduleTransition(edge: entering),
            removal: NotchMotion.moduleTransition(edge: leaving)
        )
    }

    @ViewBuilder
    private var ambientBackdrop: some View {
        if model.selectedModule == .media,
           model.settings.isEnabled(.media),
           model.media.track.playbackState != .unavailable {
            MediaAmbientBackdrop(model: model)
                .transition(.opacity)
                .animation(NotchMotion.animation(.ambientFade), value: model.selectedModule)
        }
    }

    @ViewBuilder
    private var activeModuleView: some View {
        switch model.selectedModule {
        case .media:
            MediaModuleView(model: model, artworkNamespace: artworkNamespace)
        case .stats:
            StatsModuleView(model: model)
        case .today:
            TodayModuleView(model: model)
        case .timer:
            TimerModuleView(model: model)
        case .clipboard:
            // Never a tab: the clipboard history lives in its sidebar.
            EmptyView()
        case .fileShelf:
            FileShelfModuleView(model: model)
        case .colorPicker:
            ColorPickerModuleView(model: model)
        }
    }

    private var emptyModulesView: some View {
        NotchEmptyState(
            symbol: "slider.horizontal.3",
            title: L10n.text(.emptyNoModulesTitle),
            message: L10n.text(.emptyNoModulesMessage)
        )
    }

    private var topBandHeight: CGFloat {
        geometry.hasNotch ? CGFloat(geometry.notchHeight) : 6
    }

    private var contentStageHeight: CGFloat {
        CGFloat(
            NotchSurfaceLayout.expandedContentStageHeight(
                dimensions: model.settings.dimensions,
                geometry: geometry
            )
        )
    }
}
