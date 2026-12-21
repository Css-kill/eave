import NotchCommandCenterCore
import SwiftUI
import UniformTypeIdentifiers

struct NotchRootView: View {
    let model: AppModel
    @ObservedObject var geometryModel: NotchGeometryModel
    var surfaceDragHandleHandler: (NotchSurfaceDragHandlePhase) -> Void
    @Namespace private var artworkNamespace
    @State private var isFileDropTargeted = false
    @State private var hoverLocation: CGPoint?
    @State private var surfaceSize: CGSize = .zero
    @State private var parallaxPose = NotchParallaxPose.neutral
    @State private var presentedBaseSurfaceSize: CGSize?

    var body: some View {
        let isExpanded = model.isExpanded
        let isPreview = model.surfaceState == .hoverPreview
        let transientEvent = model.surfaceState == .transientEvent ? model.activeTransientEvent : nil
        let gesturePose = NotchGestureProgressPolicy.pose(
            surfaceState: model.surfaceState,
            progress: model.surfaceGestureProgress,
            reduceMotion: NotchMotion.reduceMotion
        )
        let shadowOpacity = surfaceShadowOpacity(isExpanded: isExpanded, gesturePose: gesturePose)
        let shadowRadius = surfaceShadowRadius(isExpanded: isExpanded, gesturePose: gesturePose)
        let outlineShape = outlineShape(isExpanded: isExpanded, isPreview: isPreview)
        let targetBaseSurfaceSize = baseSurfaceFrameSize(transientEvent: transientEvent)
        let baseSurfaceSize = presentedBaseSurfaceSize ?? targetBaseSurfaceSize
        let visibleSurfaceSize = visibleSurfaceFrameSize(
            baseSize: baseSurfaceSize,
            gesturePose: gesturePose
        )

        GeometryReader { proxy in
            Group {
                if let transientEvent {
                    TransientEventView(
                        event: transientEvent,
                        geometry: geometryModel.geometry,
                        wingWidth: CGFloat(NotchSurfaceLayout.transientEventWingWidth(
                            dimensions: model.settings.dimensions,
                            kind: transientEvent.kind
                        )),
                        accent: model.media.accentColor
                    )
                        .id(eventID(for: transientEvent))
                        // The Group hands each branch its own copy of the
                        // shell (background, clip, shadow), so a transition
                        // here would move or fade the whole shell. Every
                        // event swaps like open and close do: content changes
                        // at once and the one shell's frame and clip animate
                        // between the sizes.
                        .transition(.identity)
                } else if isExpanded {
                    ExpandedNotchView(
                        model: model,
                        geometry: geometryModel.geometry,
                        artworkNamespace: artworkNamespace,
                        surfaceDragHandleHandler: surfaceDragHandleHandler
                    )
                        .transition(
                            .asymmetric(
                                insertion: expandedInsertionTransition,
                                removal: .identity
                            )
                        )
                } else {
                    ClosedNotchView(
                        model: model,
                        geometry: geometryModel.geometry,
                        isPreview: isPreview,
                        artworkNamespace: artworkNamespace
                    )
                        .transition(.identity)
                }
            }
            // Content is laid out at the surface's final size from the first
            // frame of a morph, and the animated frame and clip shape below
            // reveal it. Otherwise every flexible element (progress bars,
            // lists, the blurred backdrop) is re-laid-out on each frame while
            // the surface grows.
            .animation(nil) { content in
                content.frame(
                    minWidth: targetBaseSurfaceSize.width,
                    maxWidth: .infinity,
                    minHeight: targetBaseSurfaceSize.height,
                    maxHeight: .infinity,
                    alignment: .top
                )
            }
            .offset(
                x: CGFloat(parallaxPose.contentOffsetX),
                y: CGFloat(parallaxPose.contentOffsetY + gesturePose.contentOffsetY)
            )
            .rotation3DEffect(
                .degrees(parallaxPose.rotationXDegrees),
                axis: (x: 1, y: 0, z: 0)
            )
            .rotation3DEffect(
                .degrees(parallaxPose.rotationYDegrees),
                axis: (x: 0, y: 1, z: 0)
            )
            .scaleEffect(parallaxPose.scale, anchor: .top)
            .blur(radius: CGFloat(gesturePose.contentBlurRadius))
            .opacity(gesturePose.contentOpacity)
            .frame(width: visibleSurfaceSize.width, height: visibleSurfaceSize.height, alignment: .top)
            .background(surfaceSizeReader)
            // Always pure black: the surface has to read as part of the notch.
            .background(outlineShape.fill(Color.black))
            .overlay(surfaceStroke(isExpanded: isExpanded, isPreview: isPreview, isPinned: model.isPinned))
            .clipShape(outlineShape)
            .contentShape(outlineShape)
            .shadow(
                color: .black.opacity(shadowOpacity),
                radius: shadowRadius,
                x: isExpanded ? CGFloat(parallaxPose.shadowOffsetX) : 0,
                y: isExpanded ? 6 + CGFloat(parallaxPose.shadowOffsetY) : 0
            )
            .animation(surfaceStateAnimation, value: model.surfaceState)
            .animation(NotchMotion.animation(.surfaceGesture), value: model.surfaceGestureProgress)
            .animation(NotchMotion.animation(.hudIn), value: eventID(for: transientEvent))
            .animation(NotchMotion.animation(.surfacePreview), value: model.closedActivity.kind)
            .onDrop(
                of: [.fileURL],
                isTargeted: Binding(
                    get: { isFileDropTargeted },
                    set: { isTargeted in
                        isFileDropTargeted = isTargeted
                        if isTargeted {
                            model.prepareForFileDrop()
                        }
                    }
                )
            ) { providers in
                handleFileDrop(providers)
            }
            .onHover { inside in
                if inside {
                    model.mouseEnteredSurface()
                } else {
                    model.mouseExitedSurface()
                }
            }
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoverLocation = location
                    refreshParallax(location: location)
                case .ended:
                    hoverLocation = nil
                    refreshParallax(location: nil)
                }
            }
            .position(
                x: proxy.size.width / 2,
                y: visibleSurfaceSize.height / 2
            )
        }
        .onAppear {
            presentedBaseSurfaceSize = targetBaseSurfaceSize
        }
        .onChange(of: targetBaseSurfaceSize) { _, newSize in
            animateBaseSurfaceSize(to: newSize)
        }
        .onChange(of: model.surfaceState) { _, _ in
            refreshParallax(location: hoverLocation)
        }
    }

    private var surfaceSizeReader: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear {
                    updateSurfaceSize(proxy.size)
                }
                .onChange(of: proxy.size) { _, newSize in
                    updateSurfaceSize(newSize)
                }
        }
    }

    private func updateSurfaceSize(_ newSize: CGSize) {
        guard surfaceSize != newSize else { return }
        surfaceSize = newSize
        refreshParallax(location: hoverLocation)
    }

    private func baseSurfaceFrameSize(transientEvent: TransientEvent?) -> CGSize {
        let baseSize = NotchSurfaceLayout.size(
            for: model.surfaceState,
            dimensions: model.settings.dimensions,
            geometry: geometryModel.geometry,
            closedActivity: model.closedActivity,
            selectedModule: model.selectedModule,
            transientEventKind: transientEvent?.kind
        )

        return CGSize(
            width: CGFloat(baseSize.width).rounded(),
            height: CGFloat(baseSize.height).rounded()
        )
    }

    private func visibleSurfaceFrameSize(
        baseSize: CGSize,
        gesturePose: NotchGestureProgressPose
    ) -> CGSize {
        CGSize(
            width: (baseSize.width + CGFloat(gesturePose.windowWidthExpansion * 2)).rounded(),
            height: (baseSize.height + CGFloat(gesturePose.windowHeightExpansion)).rounded()
        )
    }

    private func animateBaseSurfaceSize(to newSize: CGSize) {
        guard presentedBaseSurfaceSize != newSize else { return }
        withAnimation(surfaceStateAnimation) {
            presentedBaseSurfaceSize = newSize
        }
    }

    private func refreshParallax(location: CGPoint?) {
        let nextPose = NotchParallaxPolicy.pose(
            surfaceState: model.surfaceState,
            pointer: location.map { NotchParallaxPointer(x: Double($0.x), y: Double($0.y)) },
            size: NotchParallaxSurfaceSize(width: Double(surfaceSize.width), height: Double(surfaceSize.height)),
            reduceMotion: NotchMotion.reduceMotion
        )
        // Pointer events arrive at display rate; skip the ones that do not
        // move the pose (always the case while closed).
        guard nextPose != parallaxPose else { return }
        let token: NotchMotionToken = location == nil ? .parallaxSettle : .parallaxTrack
        withAnimation(NotchMotion.animation(token)) {
            parallaxPose = nextPose
        }
    }

    private func handleFileDrop(_ providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty, model.prepareForFileDrop() else { return false }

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
                    model.fileShelf.add(url)
                }
            }
        }
        return true
    }

    private func outlineShape(isExpanded: Bool, isPreview: Bool) -> NotchOutlineShape {
        // A surface pushed down from the screen edge has nothing to flare into.
        let touchesScreenTop = model.settings.dimensions.topOffset <= 0
        if isExpanded {
            return NotchOutlineShape(
                earRadius: touchesScreenTop ? 8 : 0,
                bottomCornerRadius: NotchTheme.shellRadius
            )
        }

        let height = geometryModel.geometry.hasNotch
            ? CGFloat(geometryModel.geometry.notchHeight)
            : CGFloat(model.settings.dimensions.closedHeight)
        return NotchOutlineShape(
            earRadius: touchesScreenTop ? 6 : 0,
            bottomCornerRadius: isPreview ? Self.previewCornerRadius : max(10, height * 0.40)
        )
    }

    private static let previewCornerRadius: CGFloat = 22

    /// A hairline that fades in towards the bottom edge, so the surface keeps
    /// an edge over dark windows without outlining the part that meets the
    /// screen.
    @ViewBuilder
    private func surfaceStroke(isExpanded: Bool, isPreview: Bool, isPinned: Bool) -> some View {
        if isExpanded || isPreview {
            NotchOutlineShape(
                earRadius: 0,
                bottomCornerRadius: isExpanded ? NotchTheme.shellRadius : Self.previewCornerRadius
            )
            .strokeBorder(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.35),
                        .init(color: .white.opacity(isPinned ? 0.16 : 0.09), location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1
            )
            .allowsHitTesting(false)
        }
    }

    private func surfaceShadowOpacity(isExpanded: Bool, gesturePose: NotchGestureProgressPose) -> Double {
        if isExpanded {
            return 0
        }

        return max(0, gesturePose.normalizedProgress) * 0.22
    }

    private func surfaceShadowRadius(isExpanded: Bool, gesturePose: NotchGestureProgressPose) -> CGFloat {
        if isExpanded {
            return max(12, 18 + CGFloat(gesturePose.shadowRadiusExpansion))
        }

        return max(0, 8 + CGFloat(gesturePose.shadowRadiusExpansion))
    }

    private func eventID(for event: TransientEvent?) -> String {
        guard let event else { return "none" }
        return "\(event.kind.family)"
    }

    private var surfaceStateAnimation: Animation? {
        let timing = NotchMotionPolicy.surfaceTiming(to: model.surfaceState)
        return NotchMotion.animation(timing.token)
    }

    private var expandedInsertionTransition: AnyTransition {
        let choreography = NotchMotionPolicy.surfaceOpenChoreography()
        return choreography.expandedViewAttachesImmediately
            ? .identity
            : NotchMotion.transition(.surfaceOpen, edge: .top)
    }
}
