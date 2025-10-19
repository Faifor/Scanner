
import AVFoundation

protocol ScannerViewControllerDelegate: AnyObject {
    func scanner(didOutput code: String, type: AVMetadataObject.ObjectType)
    func scannerDidFail(_ error: Error)
    func scannerPermissionDenied()
}
