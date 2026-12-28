import Core
import SwiftUI

struct FlippersView: View {
    @EnvironmentObject var central: Central
    @EnvironmentObject var device: Device
    @Environment(\.dismiss) private var dismiss

    @State private var showAddFlipper = false

    // NOTE: Flipper reboots during the update, we have to wait for it
    var isUpdating: Bool {
        device.status == .updating
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(device.flippers) { flipper in
                    FlipperRow(
                        flipper: flipper,
                        status: status(of: flipper)
                    ) {
                        device.select(flipper)
                    } onForget: {
                        device.forget(flipper)
                    }
                }

                Button {
                    showAddFlipper = true
                } label: {
                    Text("Add Flipper")
                        .font(.system(size: 16, weight: .bold))
                        .roundedButtonStyle(height: 47, maxWidth: .infinity)
                }
                .padding(.top, 10)

                Text(
                    "Only one Flipper can be connected at a time. " +
                    "Each Flipper has its own archive."
                )
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.black40)
                .multilineTextAlignment(.center)
            }
            .disabled(isUpdating)
            .padding(14)
        }
        .background(Color.background)
        .navigationBarBackground(Color.a1)
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            LeadingToolbarItems {
                BackButton {
                    dismiss()
                }
            }
            PrincipalToolbarItems(alignment: .leading) {
                Title("My Flippers")
            }
        }
        .fullScreenCover(isPresented: $showAddFlipper) {
            NavigationStack {
                ConnectionView(isAddingFlipper: true)
                    .customBackground(Color.background)
            }
            .environmentObject(central)
            .environmentObject(device)
        }
    }

    // NOTE: nil if the flipper isn't selected
    func status(of flipper: Flipper) -> Device.Status? {
        flipper.id == device.flipper?.id ? device.status : nil
    }
}
