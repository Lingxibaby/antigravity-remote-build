import AVFoundation
import SwiftUI
import UIKit

struct QRScannerView: View {
    @Environment(\.dismiss) private var dismiss
    let onPaired: (PairingPayload) -> Void

    @State private var manualLink: String = ""
    @State private var errorMessage: String? = nil
    @State private var isTorchOn: Bool = false
    @State private var showManualPaste: Bool = false
    @State private var cameraAuthorized: Bool = false
    @State private var cameraUnavailable: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                if cameraUnavailable {
                    simulatorFallbackView
                } else if cameraAuthorized {
                    QRCameraPreview(isTorchOn: $isTorchOn) { scanned in
                        handleScannedString(scanned)
                    }
                    .ignoresSafeArea()

                    scannerOverlay
                } else {
                    permissionPromptView
                }
            }
            .navigationTitle("扫码一键配对")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("粘贴链接") {
                        showManualPaste = true
                    }
                }
            }
            .task {
                await checkCameraAvailability()
            }
            .alert("无法识别配对二维码", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("确定", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .sheet(isPresented: $showManualPaste) {
                pastePairingSheet
                    .presentationDetents([.medium])
            }
        }
    }

    private var scannerOverlay: some View {
        VStack(spacing: 22) {
            Spacer()

            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.95), lineWidth: 3)
                    .frame(width: 248, height: 248)
                    .shadow(color: AGTheme.primaryBlue.opacity(0.45), radius: 14)

                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 46, weight: .ultraLight))
                    .foregroundStyle(Color.white.opacity(0.45))
            }

            Text("对准 Linux 终端或浏览器 /pair 页面中的二维码")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(.ultraThinMaterial, in: Capsule())

            HStack(spacing: 16) {
                Button {
                    isTorchOn.toggle()
                } label: {
                    Label(isTorchOn ? "关闭手电筒" : "手电筒", systemImage: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                }

                Button {
                    if let pasted = UIPasteboard.general.string {
                        handleScannedString(pasted)
                    } else {
                        showManualPaste = true
                    }
                } label: {
                    Label("从剪贴板配对", systemImage: "doc.on.clipboard")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                }
            }

            Spacer()
                .frame(height: 36)
        }
    }

    private var simulatorFallbackView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.viewfinder")
                .font(.system(size: 46))
                .foregroundStyle(AGTheme.primaryBlue)
            Text("当前设备未检测到可用摄像头")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(AGTheme.primaryText)
            Text("如果你正在 Xcode 模拟器中运行，可直接粘贴 Linux 终端输出的 antigravity://pair?... 配对链接完成一键连接。")
                .font(.system(size: 13.5))
                .foregroundStyle(AGTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Button {
                showManualPaste = true
            } label: {
                Text("粘贴配对链接")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(AGTheme.primaryBlue, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AGTheme.canvasBackground)
    }

    private var permissionPromptView: some View {
        VStack(spacing: 14) {
            Image(systemName: "camera.fill")
                .font(.system(size: 42))
                .foregroundStyle(AGTheme.primaryBlue)
            Text("需要相机权限以扫描二维码")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(AGTheme.primaryText)
            Text("请在系统设置中允许 Antigravity 访问相机，或点击右上角直接粘贴配对链接。")
                .font(.system(size: 13.5))
                .foregroundStyle(AGTheme.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Button("打开系统设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AGTheme.canvasBackground)
    }

    private var pastePairingSheet: some View {
        NavigationStack {
            Form {
                Section("粘贴配对链接或 JSON") {
                    TextField("antigravity://pair?v=1&url=...&token=...", text: $manualLink, axis: .vertical)
                        .lineLimit(3...6)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Section {
                    Button("解析并配对") {
                        showManualPaste = false
                        handleScannedString(manualLink)
                    }
                    .disabled(manualLink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("粘贴配对链接")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { showManualPaste = false }
                }
            }
        }
    }

    private func checkCameraAvailability() async {
        guard AVCaptureDevice.default(for: .video) != nil else {
            cameraUnavailable = true
            return
        }
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            cameraAuthorized = true
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            cameraAuthorized = granted
        default:
            cameraAuthorized = false
        }
    }

    private func handleScannedString(_ raw: String) {
        if let payload = PairingPayload.parse(raw) {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            onPaired(payload)
            dismiss()
        } else {
            errorMessage = "未找到有效的服务器地址与 Token，请确认扫描的是 Antigravity Remote Bridge 生成的二维码。"
        }
    }
}

// MARK: - AVFoundation Camera Preview Bridge

private struct QRCameraPreview: UIViewControllerRepresentable {
    @Binding var isTorchOn: Bool
    let onCodeScanned: (String) -> Void

    func makeUIViewController(context: Context) -> QRCameraViewController {
        let vc = QRCameraViewController()
        vc.onCodeScanned = onCodeScanned
        return vc
    }

    func updateUIViewController(_ uiViewController: QRCameraViewController, context: Context) {
        uiViewController.setTorch(isTorchOn)
    }
}

private final class QRCameraViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeScanned: ((String) -> Void)?
    private let captureSession = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasDeliveredCode = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureSession()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if captureSession.isRunning {
            captureSession.stopRunning()
        }
    }

    func setTorch(_ on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
    }

    private func configureSession() {
        guard let videoDevice = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: videoDevice),
              captureSession.canAddInput(input) else {
            return
        }
        captureSession.addInput(input)

        let metadataOutput = AVCaptureMetadataOutput()
        guard captureSession.canAddOutput(metadataOutput) else { return }
        captureSession.addOutput(metadataOutput)
        metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        metadataOutput.metadataObjectTypes = [.qr]

        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        self.previewLayer = layer

        let session = captureSession
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }

    nonisolated func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = readable.stringValue else {
            return
        }
        Task { @MainActor [weak self] in
            guard let self, !self.hasDeliveredCode else { return }
            self.hasDeliveredCode = true
            let session = self.captureSession
            DispatchQueue.global(qos: .userInitiated).async {
                session.stopRunning()
            }
            self.onCodeScanned?(value)
        }
    }
}
