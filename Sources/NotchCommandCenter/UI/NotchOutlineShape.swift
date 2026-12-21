import SwiftUI

/// The notch surface outline: flat against the top of the screen, continuous
/// corners at the bottom, and two concave "ears" that flare outwards at the
/// top so the surface reads as growing out of the menu bar edge rather than
/// sitting under it.
///
/// The ears are drawn outside the shape's own rect, so the hosting window has
/// to be wider than the surface by `earRadius` on each side.
struct NotchOutlineShape: InsettableShape {
    var earRadius: CGFloat
    var bottomCornerRadius: CGFloat
    var insetAmount: CGFloat = 0

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(earRadius, bottomCornerRadius) }
        set {
            earRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        // Insetting pulls in the sides and the bottom; the top stays on the screen edge.
        let body = CGRect(
            x: rect.minX + insetAmount,
            y: rect.minY,
            width: rect.width - insetAmount * 2,
            height: rect.height - insetAmount
        )
        guard body.width > 0, body.height > 0 else { return Path() }

        let bottomRadius = min(max(0, bottomCornerRadius - insetAmount), min(body.width, body.height) / 2)
        var path = Path(
            roundedRect: body,
            cornerRadii: RectangleCornerRadii(
                topLeading: 0,
                bottomLeading: bottomRadius,
                bottomTrailing: bottomRadius,
                topTrailing: 0
            ),
            style: .continuous
        )

        let ear = min(max(0, earRadius), body.height)
        guard ear > 0, insetAmount == 0 else { return path }

        // Control-point distance that makes a cubic follow a quarter circle.
        let handle = ear * 0.5523

        var leftEar = Path()
        leftEar.move(to: CGPoint(x: body.minX - ear, y: body.minY))
        leftEar.addLine(to: CGPoint(x: body.minX, y: body.minY))
        leftEar.addLine(to: CGPoint(x: body.minX, y: body.minY + ear))
        leftEar.addCurve(
            to: CGPoint(x: body.minX - ear, y: body.minY),
            control1: CGPoint(x: body.minX, y: body.minY + ear - handle),
            control2: CGPoint(x: body.minX - ear + handle, y: body.minY)
        )
        leftEar.closeSubpath()

        var rightEar = Path()
        rightEar.move(to: CGPoint(x: body.maxX + ear, y: body.minY))
        rightEar.addLine(to: CGPoint(x: body.maxX, y: body.minY))
        rightEar.addLine(to: CGPoint(x: body.maxX, y: body.minY + ear))
        rightEar.addCurve(
            to: CGPoint(x: body.maxX + ear, y: body.minY),
            control1: CGPoint(x: body.maxX, y: body.minY + ear - handle),
            control2: CGPoint(x: body.maxX + ear - handle, y: body.minY)
        )
        rightEar.closeSubpath()

        path.addPath(leftEar)
        path.addPath(rightEar)
        return path
    }

    func inset(by amount: CGFloat) -> NotchOutlineShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}
