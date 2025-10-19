
import AVFoundation

struct ScannerConfiguration {
    var desiredTypes: [AVMetadataObject.ObjectType]

    static var `default`: ScannerConfiguration {
        var types: [AVMetadataObject.ObjectType] = [
            .qr,
            .ean8, .ean13, .upce,
            .code128, .code39, .code93,
            .pdf417, .dataMatrix, .aztec
        ]
        if #available(iOS 15.4, *) {
            types.append(.itf14)
        } else {
            types.append(.interleaved2of5)
        }
        return ScannerConfiguration(desiredTypes: types)
    }
}
