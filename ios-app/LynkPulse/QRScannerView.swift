import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

struct QRScannerSheet: View {
    let onScan: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var errorMessage: String?
    @State private var torchEnabled = false
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var photoScanError: String?
    @State private var isReadingPhoto = false

    private let accent = AuroraFeature.install.color

    var body: some View {
        NavigationStack {
            ZStack {
                if let errorMessage {
                    ScrollView {
                        VStack(spacing: 16) {
                            AuroraEmptyState(
                                icon: "camera.fill",
                                title: "无法使用相机",
                                message: errorMessage
                            )
                            .auroraCard(cornerRadius: AuroraMetrics.radiusXL)

                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Label("从相册选择二维码照片", systemImage: "photo.on.rectangle")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(accent)
                                    )
                            }
                            .buttonStyle(AuroraPressStyle())

                            if isReadingPhoto {
                                ProgressView("正在识别相册二维码…")
                                    .font(.footnote)
                            }
                            if let photoScanError {
                                Text(photoScanError)
                                    .font(.footnote)
                                    .foregroundStyle(AuroraColor.danger)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .padding(.horizontal, AuroraMetrics.pagePadding)
                        .padding(.top, 24)
                    }
                    .background(AuroraBackdrop())
                } else {
                    CameraQRScannerRepresentable(
                        torchEnabled: $torchEnabled,
                        onCodeDetected: { code in
                            onScan(code)
                            dismiss()
                        },
                        onFailure: { message in
                            errorMessage = message
                        }
                    )
                    .ignoresSafeArea(edges: .bottom)

                    ZStack {
                        QRViewfinderCorners()
                            .stroke(
                                AuroraColor.brandVivid,
                                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                            )

                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                            let t = context.date.timeIntervalSinceReferenceDate
                            let yOffset = CGFloat(sin(t * 2.2)) * 96
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.clear, AuroraColor.brandVivid.opacity(0.85), Color.clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: 204, height: 2)
                                .offset(y: yOffset)
                        }
                    }
                    .frame(width: 236, height: 236)
                    .offset(y: -36)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                    VStack(spacing: 12) {
                        Spacer()
                        if isReadingPhoto {
                            ProgressView("正在识别相册二维码…")
                                .font(.footnote)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        if let photoScanError {
                            Text(photoScanError)
                                .font(.caption)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(AuroraColor.danger.opacity(0.9), in: Capsule())
                        }
                        HStack(spacing: 12) {
                            Button {
                                torchEnabled.toggle()
                            } label: {
                                Label(torchEnabled ? "关灯" : "手电筒", systemImage: torchEnabled ? "flashlight.on.fill" : "flashlight.off.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(torchEnabled ? AuroraPalette.onGoldDarkText : Color.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 11)
                                    .background {
                                        if torchEnabled {
                                            Capsule().fill(AuroraPalette.primaryButtonDark)
                                        } else {
                                            Capsule().fill(.ultraThinMaterial)
                                        }
                                    }
                            }
                            .buttonStyle(AuroraPressStyle())

                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Label("相册选图", systemImage: "photo.on.rectangle")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 11)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                            .buttonStyle(AuroraPressStyle())
                        }
                        Text("将车机二维码放入取景框内，或点「相册选图」识别截图")
                            .font(.footnote)
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.horizontal, 20)
                            .padding(.bottom, 24)
                    }
                    .environment(\.colorScheme, .dark)
                }
            }
            .navigationTitle("扫描二维码")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        Label("相册", systemImage: "photo")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    AuroraCircleIconButton(
                        symbol: .close,
                        accessibilityLabel: "关闭",
                        diameter: 32,
                        iconSize: 12.5
                    ) {
                        dismiss()
                    }
                }
            }
            .task(id: selectedPhotoItem) {
                await decodePickedPhoto(selectedPhotoItem)
            }
        }
        .auroraAccent(accent)
    }

    @MainActor
    private func decodePickedPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        photoScanError = nil
        isReadingPhoto = true
        defer {
            isReadingPhoto = false
            selectedPhotoItem = nil
        }
        do {
            let data = try await item.loadTransferable(type: Data.self)
            let decoded = try await Task.detached(priority: .userInitiated) {
                try LocalInspection.qrText(in: data)
            }.value
            guard !Task.isCancelled else { return }
            onScan(decoded)
            dismiss()
        } catch {
            if !Task.isCancelled {
                photoScanError = error.localizedDescription
            }
        }
    }
}

private struct CameraQRScannerRepresentable: UIViewControllerRepresentable {
    @Binding var torchEnabled: Bool
    let onCodeDetected: (String) -> Void
    let onFailure: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerViewController {
        let controller = QRScannerViewController()
        controller.onCodeDetected = onCodeDetected
        controller.onFailure = onFailure
        return controller
    }

    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {
        uiViewController.setTorch(enabled: torchEnabled)
    }
}

private final class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeDetected: ((String) -> Void)?
    var onFailure: ((String) -> Void)?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "app.xuewan.qr.camera")
    private var captureDevice: AVCaptureDevice?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didEmitCode = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        checkPermissionAndConfigure()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        setTorch(enabled: false)
        sessionQueue.async { [weak self] in
            if self?.session.isRunning == true {
                self?.session.stopRunning()
            }
        }
    }

    func setTorch(enabled: Bool) {
        sessionQueue.async { [weak self] in
            guard let device = self?.captureDevice, device.hasTorch else { return }
            do {
                try device.lockForConfiguration()
                device.torchMode = enabled ? .on : .off
                device.unlockForConfiguration()
            } catch {
                // Ignore torch hardware errors on unsupported devices.
            }
        }
    }

    private func checkPermissionAndConfigure() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.configureSession()
                    } else {
                        self?.onFailure?("未获得相机权限，请在系统设置中允许访问相机，或直接点击下方“从相册选择二维码照片”。")
                    }
                }
            }
        case .denied, .restricted:
            onFailure?("相机权限已关闭，请在“设置 → 车机连接”中开启，或直接从相册选择二维码照片。")
        @unknown default:
            onFailure?("无法访问相机。")
        }
    }

    private func configureSession() {
        guard let device = AVCaptureDevice.default(for: .video) else {
            onFailure?("当前设备没有可用的后置摄像头，可直接从相册选择二维码照片。")
            return
        }
        self.captureDevice = device
        do {
            let input = try AVCaptureDeviceInput(device: device)
            guard session.canAddInput(input) else {
                onFailure?("无法初始化摄像头输入。")
                return
            }
            session.addInput(input)

            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else {
                onFailure?("无法初始化二维码识别输出。")
                return
            }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            if output.availableMetadataObjectTypes.contains(.qr) {
                output.metadataObjectTypes = [.qr]
            } else {
                onFailure?("当前摄像头不支持二维码识别。")
                return
            }

            let preview = AVCaptureVideoPreviewLayer(session: session)
            preview.videoGravity = .resizeAspectFill
            preview.frame = view.bounds
            view.layer.insertSublayer(preview, at: 0)
            self.previewLayer = preview

            sessionQueue.async { [weak self] in
                self?.session.startRunning()
            }
        } catch {
            onFailure?("启动相机失败：\(error.localizedDescription)")
        }
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !didEmitCode,
              let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = readable.stringValue,
              !value.isEmpty else {
            return
        }
        didEmitCode = true
        setTorch(enabled: false)
        sessionQueue.async { [weak self] in
            self?.session.stopRunning()
        }
        onCodeDetected?(value)
    }
}

private struct QRViewfinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let len: CGFloat = 36
        let r: CGFloat = 16
        var p = Path()
        // top-left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))
        // top-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))
        // bottom-right
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        // bottom-left
        p.move(to: CGPoint(x: rect.minX + len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        return p
    }
}
