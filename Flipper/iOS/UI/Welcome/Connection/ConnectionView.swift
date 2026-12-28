import Core
import SwiftUI

struct ConnectionView: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var device: Device
    @EnvironmentObject var central: Central
    @Environment(\.dismiss) private var dismiss

    // shown from the list of paired flippers instead of the welcome screen
    var isAddingFlipper = false

    @State private var showHelpSheet = false
    @State private var isCanceledOrInvalidPin = false
    @State private var lastUUID: UUID?

    var flippers: [Flipper] {
        central.flippers.filter { flipper in
            !device.flippers.contains { $0.id == flipper.id }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            switch central.state {
            case .poweredOn:
                HStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Text("Searching")
                        ProgressView()
                    }
                    .opacity(central.isScanTimeout ? 0 : 1)

                    Spacer()

                    Button {
                        showHelpSheet = true
                    } label: {
                        HStack(spacing: 7) {
                            Text("Help")
                            Image(systemName: "questionmark.circle.fill")
                                .resizable()
                                .frame(width: 22, height: 22)
                        }
                    }
                    .foregroundColor(.black40)
                }
                .font(.system(size: 16, weight: .medium))
                .padding(.bottom, 32)
                .padding(.top, 74)

                if flippers.isEmpty {
                    if central.isScanTimeout {
                        ScanTimeoutView {
                            central.startScan()
                        }
                    } else {
                        ConnectPlaceholderView()
                            .padding(.bottom, 77)
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 14) {
                            ForEach(flippers) { flipper in
                                ConnectionRow(
                                    flipper: flipper,
                                    isConnecting: central.isConnecting
                                ) {
                                    connect(to: flipper.id)
                                }
                            }
                        }
                    }
                }
            case .unauthorized:
                BluetoothAccessView()
            default:
                BluetoothOffView()
            }

            Spacer()
            if !isAddingFlipper {
                Button("Skip connection") {
                    router.hideWelcomeScreen()
                }
                .padding(.bottom, onMac ? 140 : 8)
                .disabled(central.isConnecting)
            }
        }
        .padding(.horizontal, 16)
        .background(Color.background)
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            LeadingToolbarItems {
                BackButton {
                    dismiss()
                }
            }
            ToolbarItem(placement: .principal) {
                Text("Connect your Flipper")
                    .font(.system(size: 22, weight: .bold))
            }
        }
        .sheet(isPresented: $showHelpSheet) {
            HelpView()
                .customBackground(Color.background)
        }
        .alert(
            "Connection Failed",
            isPresented: $central.isConnectTimeout
        ) {
            Button("Cancel") {}
            Button("Retry") {
                central.stopScan()
                central.startScan()
            }
        } message: {
            Text("Unable to connect to Flipper. " +
                 "Try to connect again or use Help")
        }
        .alert(
            "Unable to Connect to Flipper",
            isPresented: $isCanceledOrInvalidPin
        ) {
            Button("Cancel") {}
            Button("Retry") {
                if let uuid = lastUUID {
                    connect(to: uuid)
                }
            }
        } message: {
            Text("Connection was canceled or the pairing " +
                 "code was entered incorrectly")
        }
        .onAppear {
            device.startPairing()
            if central.state == .poweredOn {
                central.startScan()
            } else {
                central.kick()
            }
        }
        .onDisappear {
            central.stopScan()
            device.endPairing()
        }
        .onChange(of: central.state) { state in
            if state == .poweredOn {
                central.startScan()
            }
        }
        .onChange(of: device.status) { status in
            if status == .pairingFailed {
                isCanceledOrInvalidPin = true
            }
        }
        .onChange(of: device.flippers) { flippers in
            let isAdded = flippers.contains { $0.id == lastUUID }
            if isAddingFlipper, isAdded {
                dismiss()
            }
        }
    }

    func connect(to id: UUID) {
        lastUUID = id
        device.pair(with: id)
        central.connect(to: id)
    }
}
