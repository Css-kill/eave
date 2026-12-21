import SwiftUI

struct PermissionStatusRow: View {
    let title: String
    let value: String
    let systemImage: String
    let actionTitle: String?
    let actionSystemImage: String
    let action: (() -> Void)?
    let secondaryActionTitle: String?
    let secondaryActionSystemImage: String
    let secondaryAction: (() -> Void)?

    init(
        title: String,
        value: String,
        systemImage: String,
        actionTitle: String? = nil,
        actionSystemImage: String = "arrow.up.forward.app",
        action: (() -> Void)? = nil,
        secondaryActionTitle: String? = nil,
        secondaryActionSystemImage: String = "arrow.up.forward.app",
        secondaryAction: (() -> Void)? = nil
    ) {
        self.title = title
        self.value = value
        self.systemImage = systemImage
        self.actionTitle = actionTitle
        self.actionSystemImage = actionSystemImage
        self.action = action
        self.secondaryActionTitle = secondaryActionTitle
        self.secondaryActionSystemImage = secondaryActionSystemImage
        self.secondaryAction = secondaryAction
    }

    var body: some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
            if let actionTitle, let action {
                actionButton(title: actionTitle, systemImage: actionSystemImage, action: action)
            }
            if let secondaryActionTitle, let secondaryAction {
                actionButton(
                    title: secondaryActionTitle,
                    systemImage: secondaryActionSystemImage,
                    action: secondaryAction
                )
            }
        }
    }

    private func actionButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
        }
        .buttonStyle(.borderless)
        .help(title)
        .accessibilityLabel(Text(title))
    }
}
