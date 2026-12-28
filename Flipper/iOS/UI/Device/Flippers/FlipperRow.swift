import Core
import SwiftUI

struct FlipperRow: View {
    let flipper: Flipper
    let status: Device.Status?
    var onSelect: @MainActor () -> Void
    var onForget: @MainActor () -> Void

    @State private var showForgetAction = false

    var isSelected: Bool {
        status != nil
    }

    var body: some View {
        HStack(spacing: 0) {
            Button {
                onSelect()
            } label: {
                HStack(spacing: 14) {
                    FlipperDeviceImage()
                        .flipperColor(flipper.color)
                        .flipperState(isSelected ? .normal : .disabled)
                        .frame(width: 100)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(flipper.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)

                        Text(status?.description ?? "Tap to switch")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(status?.color ?? .black40)
                    }

                    Spacer(minLength: 0)

                    if isSelected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.a1)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            NavBarButton {
                showForgetAction = true
            } label: {
                Image("Forget")
                    .renderingMode(.template)
                    .foregroundColor(.sRed)
            }
            .accessibilityLabel("Forget Flipper \(flipper.name)")
            .forgetFlipperDialog(
                isPresented: $showForgetAction,
                flipper: flipper,
                onForget: onForget)
        }
        .padding(.leading, 14)
        .padding(.vertical, 12)
        .background(Color.groupedBackground)
        .cornerRadius(10)
        .shadow(color: .shadow, radius: 16, x: 0, y: 4)
    }
}
