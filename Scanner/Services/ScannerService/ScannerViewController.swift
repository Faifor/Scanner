
import AVFoundation
import UIKit

final class ScannerViewController: UIViewController {
    weak var delegate: ScannerViewControllerDelegate?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private let metadataOutput = AVCaptureMetadataOutput()

    private let scanFrame = UIView()

    private let sessionQueue = DispatchQueue(label: "ScannerSessionQueue")

    private var configured = false
    private var typesAssignedAfterStart = false

    private var scanLock = false

    private var configuration: ScannerConfiguration = .default

    private var metadataTypesRetryCount = 0

    private enum Constants {
        static let scanLockDuration: TimeInterval = 1.0
        static let metadataTypesMaxRetries = 5
        static let metadataTypesRetryDelay: TimeInterval = 0.2
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupOverlay()
        setupCamera()
        addAppLifecycleObservers()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.setTorch(enabled: false)
        }
    }

    func setDesiredTypes(_ types: [AVMetadataObject.ObjectType]) {
        configuration.desiredTypes = types
        typesAssignedAfterStart = false
        assignMetadataTypesIfNeeded()
    }

    func resumeScanning(after delay: TimeInterval = 1.0) {
        scanLock = true
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.scanLock = false
        }
    }

    func setTorch(enabled: Bool) {
        guard let device = AVCaptureDevice.default(for: .video),
              device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            if enabled {
                let level = AVCaptureDevice.maxAvailableTorchLevel
                try device.setTorchModeOn(level: level)
            } else {
                device.torchMode = .off
            }
            device.unlockForConfiguration()
        } catch {
            delegate?.scannerDidFail(error)
        }
    }

    private func addAppLifecycleObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(appWillResignActive),
                                               name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func appWillResignActive() {
        setTorch(enabled: false)
        stopScanning()
    }

    @objc private func appDidBecomeActive() {
        guard isViewLoaded, view.window != nil else { return }
        startScanning()
    }

    private func setupCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSessionIfNeeded()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    granted ? self?.configureSessionIfNeeded() : self?.delegate?.scannerPermissionDenied()
                }
            }
        default:
            delegate?.scannerPermissionDenied()
        }
    }

    private func configureSessionIfNeeded() {
        guard !configured else { return }

        sessionQueue.async { [weak self] in
            guard let self else { return }

            self.session.beginConfiguration()
            self.session.sessionPreset = .high

            guard let device = AVCaptureDevice.default(for: .video) else {
                DispatchQueue.main.async { [weak self] in
                    self?.delegate?.scannerDidFail(ScannerError.noCamera)
                }
                self.session.commitConfiguration()
                return
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                guard self.session.canAddInput(input) else {
                    DispatchQueue.main.async { [weak self] in
                        self?.delegate?.scannerDidFail(ScannerError.noCamera)
                    }
                    self.session.commitConfiguration()
                    return
                }
                self.session.addInput(input)
            } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.delegate?.scannerDidFail(error)
                }
                self.session.commitConfiguration()
                return
            }

            if self.session.canAddOutput(self.metadataOutput) {
                self.session.addOutput(self.metadataOutput)
                self.metadataOutput.setMetadataObjectsDelegate(self, queue: .main)

                let supported = self.metadataOutput.availableMetadataObjectTypes
                if !supported.isEmpty {
                    let desired = self.configuration.desiredTypes
                    self.metadataOutput.metadataObjectTypes = desired.filter { supported.contains($0) }
                    self.typesAssignedAfterStart = true
                }
            } else {
                DispatchQueue.main.async { [weak self] in
                    self?.delegate?.scannerDidFail(ScannerError.cannotAddMetadataOutput)
                }
                self.session.commitConfiguration()
                return
            }

            self.session.commitConfiguration()
            self.configured = true

            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                if self.previewLayer == nil {
                    let layer = AVCaptureVideoPreviewLayer(session: self.session)
                    layer.videoGravity = .resizeAspectFill
                    layer.frame = self.view.layer.bounds
                    self.view.layer.insertSublayer(layer, at: 0)
                    self.previewLayer = layer
                    self.syncVideoOrientation()
                }
            }

            if !self.session.isRunning {
                self.session.startRunning()
            }
            self.assignMetadataTypesIfNeeded()
        }
    }

    private func assignMetadataTypesIfNeeded() {
        guard configured, !typesAssignedAfterStart else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }

            let supported = self.metadataOutput.availableMetadataObjectTypes

            guard !supported.isEmpty else {
                if self.metadataTypesRetryCount < Constants.metadataTypesMaxRetries {
                    self.metadataTypesRetryCount += 1
                    DispatchQueue.main.asyncAfter(deadline: .now() + Constants.metadataTypesRetryDelay) { [weak self] in
                        self?.assignMetadataTypesIfNeeded()
                    }
                }
                return
            }

            let desired = self.configuration.desiredTypes
            self.metadataOutput.metadataObjectTypes = desired.filter { supported.contains($0) }
            self.typesAssignedAfterStart = true
            self.metadataTypesRetryCount = 0

            self.updateRectOfInterest()
        }
    }

    private func setupOverlay() {
        scanFrame.layer.borderWidth = 2
        scanFrame.layer.borderColor = UIColor.systemGreen.cgColor
        scanFrame.layer.cornerRadius = 12
        scanFrame.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scanFrame)

        NSLayoutConstraint.activate([
            scanFrame.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            scanFrame.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            scanFrame.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.7),
            scanFrame.heightAnchor.constraint(equalTo: scanFrame.widthAnchor, multiplier: 1.0)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        syncVideoOrientation()
        if typesAssignedAfterStart {
            updateRectOfInterest()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setTorch(enabled: false)
        configureSessionIfNeeded()
        startScanning()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        setTorch(enabled: false)
        stopScanning()
    }

    func startScanning() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.configured, !self.session.isRunning {
                self.session.startRunning()
                self.assignMetadataTypesIfNeeded()
            } else if self.configured {
                self.assignMetadataTypesIfNeeded()
            }
        }
    }

    func stopScanning() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func syncVideoOrientation() {
        guard let connection = previewLayer?.connection, connection.isVideoOrientationSupported else { return }

        if let orientation = view.window?.windowScene?.interfaceOrientation {
            switch orientation {
            case .portrait: connection.videoOrientation = .portrait
            case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
            case .landscapeLeft: connection.videoOrientation = .landscapeLeft
            case .landscapeRight: connection.videoOrientation = .landscapeRight
            default: break
            }
        } else {
            switch UIDevice.current.orientation {
            case .portrait: connection.videoOrientation = .portrait
            case .portraitUpsideDown: connection.videoOrientation = .portraitUpsideDown
            case .landscapeLeft: connection.videoOrientation = .landscapeLeft
            case .landscapeRight: connection.videoOrientation = .landscapeRight
            default: break
            }
        }
    }

    private func updateRectOfInterest() {
        guard typesAssignedAfterStart,
              let previewLayer = previewLayer else { return }
        let rect = scanFrame.frame
        let metadataRect = previewLayer.metadataOutputRectConverted(fromLayerRect: rect)
        metadataOutput.rectOfInterest = metadataRect
    }
}

extension ScannerViewController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput,
                        didOutput metadataObjects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !scanLock,
              let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = obj.stringValue else { return }

        scanLock = true
        delegate?.scanner(didOutput: value, type: obj.type)

        DispatchQueue.main.asyncAfter(deadline: .now() + Constants.scanLockDuration) { [weak self] in
            self?.scanLock = false
        }
    }
}
