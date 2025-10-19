
import SwiftUI
import AVFoundation

struct ScannerContainerView: UIViewControllerRepresentable {
    final class Coordinator: NSObject, ScannerViewControllerDelegate {
        var parent: ScannerContainerView
        init(_ parent: ScannerContainerView) { self.parent = parent }

        func scanner(didOutput code: String, type: AVMetadataObject.ObjectType) {
            parent.onCodeFound(code, type)
        }

        func scannerDidFail(_ error: Error) {
            parent.onError(error)
        }

        func scannerPermissionDenied() {
            parent.onPermissionDenied()
        }
    }

    let onCodeFound: (String, AVMetadataObject.ObjectType) -> Void
    let onError: (Error) -> Void
    let onPermissionDenied: () -> Void
    @Binding var torchOn: Bool

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.delegate = context.coordinator
        vc.setDesiredTypes(ScannerConfiguration.default.desiredTypes)
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {
        uiViewController.setTorch(enabled: torchOn)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }
}
