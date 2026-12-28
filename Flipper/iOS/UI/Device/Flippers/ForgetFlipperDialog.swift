import Core
import SwiftUI

extension View {
    func forgetFlipperDialog(
        isPresented: Binding<Bool>,
        flipper: Flipper?,
        onForget: @escaping @MainActor () -> Void
    ) -> some View {
        confirmationDialog(
            "Forget Flipper?",
            isPresented: isPresented,
            titleVisibility: .visible,
            presenting: flipper
        ) { _ in
            Button("Forget Flipper", role: .destructive) {
                onForget()
            }
        } message: { flipper in
            Text(
                "App will no longer be paired with " +
                "Flipper \(flipper.name). Its archive will be kept " +
                "and restored if you pair it again."
            )
        }
    }
}
