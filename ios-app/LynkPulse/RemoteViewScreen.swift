import SwiftUI
import UIKit

struct RemoteViewScreen: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var remote: RemoteViewClient

    @AppStorage("car_line_art_color") private var lineArtColorRaw: String = CarLineArtColor.classicOrange.rawValue
    @Environment(\.colorScheme) private var scheme

    @State private var isFullscreen = false
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero
    @State private var pedestrianAlertExpanded = false
    @GestureState private var isPressingCabinTalk = false

    private var effectiveCameras: [RemoteCameraInfo] {
        remote.cameras.isEmpty ? RemoteCameraInfo.lynk900FallbackCameras : remote.cameras
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AuroraMetrics.pageSpacing) {
                if let vehicle = store.boundVehicle {
                    videoPreviewCard
                    controlsCard(vehicle: vehicle)
                    camera360SelectorCard
                    pedestrianAlertCard
                    gesturesTipCard
                } else {
                    AuroraEmptyState(
                        icon: AuroraSymbol.videoOff.outline,
                        title: "尚未绑定车辆",
                        message: "请先在「首页」扫描车机端绑定二维码，完成车辆绑定后即可使用远程查看与喊话。"
                    )
                    .auroraCard(cornerRadius: AuroraMetrics.radiusXL)
                }
            }
            .auroraPageContainer(topPadding: 10, bottomPadding: 28)
        }
        .background(AuroraBackdrop())
        .auroraAccent(AuroraFeature.remote.color)
        .fullScreenCover(isPresented: $isFullscreen) {
            RemoteFullscreenOverlay(store: store, remote: remote, isPresented: $isFullscreen)
        }
        .onDisappear {
            if remote.cabinIntercomState == .talking {
                remote.stopCabinTalking()
            }
            // Do not tear down the stream while presenting the fullscreen viewer cover
            if !isFullscreen && remote.phase != .idle {
                remote.stop(reason: "USER_EXIT")
            }
        }
        .onChange(of: isFullscreen) { _ in
            if remote.cabinIntercomState == .talking {
                remote.stopCabinTalking()
            }
        }
        .onChange(of: isPressingCabinTalk) { pressed in
            if pressed {
                AuroraHaptics.firm()
                remote.startCabinTalking()
            } else if remote.cabinIntercomState == .talking {
                AuroraHaptics.soft()
                remote.stopCabinTalking()
            }
        }
    }

    // MARK: - Live Video Preview Card (HomeKit Camera Viewport)

    private var videoPreviewCard: some View {
        let shape = RoundedRectangle(cornerRadius: AuroraMetrics.radiusXL, style: .continuous)

        return ZStack {
            shape
                .fill(Color(red: 0.08, green: 0.09, blue: 0.11))
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .overlay(
                    shape.stroke(AuroraColor.cardStroke, lineWidth: 0.5)
                )
                .shadow(color: Color.black.opacity(0.10), radius: 12, x: 0, y: 5)

            #if canImport(WebRTC)
            if let track = remote.remoteVideoTrack, !isFullscreen {
                let unmirror: CGFloat = RemoteCameraInfo.requiresHorizontalUnmirror(cameraId: remote.activeCameraId) ? -1 : 1
                WebRTCVideoViewRepresentable(videoTrack: track)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .scaleEffect(x: unmirror * zoomScale, y: zoomScale)
                    .offset(panOffset)
                    .clipShape(shape)
                    .contentShape(Rectangle())
                    .gesture(zoomGesture.simultaneously(with: panGesture))
                    .onTapGesture(count: 2) {
                        withAnimation(AuroraMotion.snappy) {
                            resetZoom()
                        }
                    }
            } else {
                placeholderOverlay
            }
            #else
            placeholderOverlay
            #endif

            if remote.phase == .streaming {
                VStack {
                    HStack(spacing: 8) {
                        if let camName = remote.activeCameraDisplayName {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(AuroraPalette.emerald)
                                    .frame(width: 7, height: 7)
                                Text(camName)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                        }

                        if zoomScale > 1.05 {
                            Button {
                                withAnimation(AuroraMotion.snappy) {
                                    resetZoom()
                                }
                            } label: {
                                Text(String(format: "%.1fx · 复位", zoomScale))
                                    .font(.caption2.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer()

                        Button {
                            isFullscreen = true
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .environment(\.colorScheme, .dark)
                    Spacer()
                }
                .padding(12)
            }
        }
    }

    // MARK: - Controls & Audio/Snapshot Hero Card

    private func controlsCard(vehicle: BoundVehicle) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                AuroraGlyphTile(
                    .remote,
                    size: .s44,
                    tint: AuroraFeature.remote.color,
                    selected: remote.phase == .streaming
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.displayVehicleName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(remote.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 4) {
                    AuroraStatusPill(
                        text: remote.phase.title,
                        tint: phaseColor,
                        pulsing: remote.phase == .streaming
                    )
                    Text("ICE · \(remote.iceStateSummary)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                }
            }

            if remote.sessionRemainingSec > 0 || remote.dailyRemainingSec > 0 {
                HStack(spacing: 10) {
                    AuroraMetricChip(
                        icon: "timer",
                        label: "本次剩余",
                        value: formatSeconds(remote.sessionRemainingSec),
                        tint: AuroraFeature.remote.color
                    )
                    AuroraMetricChip(
                        icon: "clock",
                        label: "今日剩余",
                        value: formatSeconds(remote.dailyRemainingSec),
                        tint: AuroraFeature.install.color
                    )
                }
            }

            if let snapMsg = remote.snapshotFeedback {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(AuroraColor.success)
                    Text(snapMsg)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(AuroraColor.successTint, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            }

            AuroraSegmented(
                selection: $remote.selectedQuality,
                options: [(0, "流畅"), (1, "高清"), (2, "超清")]
            )
            .disabled(remote.phase != .idle && !isErrorPhase)

            if remote.phase == .idle || isErrorPhase {
                Button {
                    AuroraHaptics.firm()
                    store.startRemoteView()
                } label: {
                    Label("开始远程查看", aurora: .remote)
                }
                .buttonStyle(AuroraButtonStyle(kind: .primary))
            } else {
                Button(role: .destructive) {
                    AuroraHaptics.warning()
                    resetZoom()
                    remote.stop(reason: "USER_EXIT")
                } label: {
                    Label("结束远程查看", systemImage: "stop.fill")
                }
                .buttonStyle(AuroraButtonStyle(kind: .dangerSoft))
            }

            if remote.phase == .streaming {
                HStack(spacing: 10) {
                    Button {
                        AuroraHaptics.firm()
                        if remote.isTalking {
                            remote.stopTalkback()
                        } else {
                            remote.startTalkback()
                        }
                    } label: {
                        Label(
                            remote.isTalking ? "结束喊话（\(remote.talkSecondsRemaining)s）" : "远程喊话",
                            systemImage: remote.isTalking ? "mic.fill" : "mic"
                        )
                    }
                    .buttonStyle(AuroraButtonStyle(kind: remote.isTalking ? .primary : .secondary, size: .compact))

                    Button {
                        remote.toggleRemoteAudio()
                    } label: {
                        Label(
                            remote.remoteAudioEnabled ? "车内音" : "已静音",
                            systemImage: remote.remoteAudioEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill"
                        )
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                }

                HStack(spacing: 10) {
                    Button {
                        AuroraHaptics.tap()
                        remote.captureSnapshotToPhotos { msg, isErr in
                            store.appendLog(msg, isError: isErr)
                        }
                    } label: {
                        Label(
                            remote.isCapturingSnapshot ? "正在抓拍…" : "抓拍存相册",
                            systemImage: "camera.fill"
                        )
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                    .disabled(remote.isCapturingSnapshot)

                    Button {
                        AuroraHaptics.tap()
                        isFullscreen = true
                    } label: {
                        Label("全屏沉浸", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
                }

                if let talkStatus = remote.talkStatus {
                    Text(talkStatus)
                        .font(.caption)
                        .foregroundStyle(remote.isTalking ? AuroraFeature.remote.color : Color.secondary)
                }

                AuroraRowDivider()
                cabinIntercomControlBlock
            }
        }
        .padding(18)
        .auroraHeroCard()
    }

    private var cabinIntercomStatusTint: Color {
        switch remote.cabinIntercomState {
        case .talking:
            return AuroraColor.brand
        case .listening, .idle:
            return AuroraColor.success
        case .waiting:
            return AuroraColor.warning
        case .ended:
            return AuroraColor.warning
        case .unavailable:
            return Color.secondary
        }
    }

    private var cabinIntercomButtonTitle: String {
        switch remote.cabinIntercomState {
        case .unavailable:
            return "车内对讲不可用"
        case .idle:
            return "就绪 · 按住说话"
        case .waiting:
            return "等待车机确认…"
        case .listening:
            return "按住向车内说话"
        case .talking:
            return "正在向车内说话（\(remote.cabinTalkSecondsRemaining)s）"
        case .ended:
            return remote.isCabinChannelOpen ? "重新连接车内对讲" : "车内对讲已结束"
        }
    }

    private var cabinIntercomControlBlock: some View {
        let isTalking = (remote.cabinIntercomState == .talking)
        let canHoldToTalk = (remote.cabinIntercomState == .listening || isTalking)
        let isEndedRetryable: Bool = {
            if case .ended = remote.cabinIntercomState {
                return remote.isCabinChannelOpen
            }
            return false
        }()
        let activeForeground: Color = isTalking
            ? (scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white)
            : (remote.cabinReady ? Color.primary : Color.secondary)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("驻车车内对讲", systemImage: isTalking ? "waveform.circle.fill" : "waveform.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Spacer(minLength: 6)
                AuroraStatusPill(
                    text: remote.cabinIntercomStatus,
                    tint: cabinIntercomStatusTint,
                    showDot: remote.cabinReady,
                    pulsing: isTalking
                )
            }

            if isEndedRetryable {
                Button {
                    AuroraHaptics.tap()
                    remote.retryCabinIntercom()
                } label: {
                    Label(cabinIntercomButtonTitle, systemImage: "arrow.clockwise")
                }
                .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact))
            } else {
                HStack(spacing: 8) {
                    Image(systemName: isTalking ? "mic.fill" : "mic.badge.plus")
                        .font(.subheadline.weight(.semibold))
                    Text(cabinIntercomButtonTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundStyle(activeForeground)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    isTalking
                        ? AnyShapeStyle(AuroraColor.brand)
                        : AnyShapeStyle(AuroraSurface.warmTint(scheme)),
                    in: Capsule(style: .continuous)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(
                            isTalking
                                ? AuroraColor.goldStroke
                                : (remote.cabinReady ? AuroraColor.goldStroke.opacity(0.45) : AuroraColor.cardStroke),
                            lineWidth: isTalking ? 1.2 : AuroraStroke.hairline
                        )
                )
                .opacity(remote.cabinReady ? 1.0 : 0.48)
                .scaleEffect(isPressingCabinTalk && isTalking ? 0.98 : 1.0)
                .animation(AuroraMotion.press, value: isPressingCabinTalk)
                .contentShape(Capsule(style: .continuous))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .updating($isPressingCabinTalk) { _, state, _ in
                            if canHoldToTalk {
                                state = true
                            }
                        },
                    including: canHoldToTalk ? .all : .subviews
                )
                .accessibilityLabel("驻车车内对讲，\(cabinIntercomButtonTitle)")
            }

            if let permNote = remote.cabinPermissionNote {
                Text(permNote)
                    .font(.caption)
                    .foregroundStyle(AuroraColor.danger)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("仅驻车可用：按住说话、松开听车内回应（单次最长 60 秒自动停止），不影响车外喊话。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - 360° Around-Car Camera Selector Card

    private var camera360SelectorCard: some View {
        let cams = effectiveCameras
        let frontCam = cams.first(where: { $0.role == .front })
        let rearCam = cams.first(where: { $0.role == .rear })
        let leftCam = cams.first(where: { $0.role == .left })
        let rightCam = cams.first(where: { $0.role == .right })
        let cabinAndExtras = cams.filter { ![RemoteCameraRole.front, .rear, .left, .right].contains($0.role) }
        let activeRole = remote.activeCameraRole

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                AuroraSectionHeader(
                    title: "360° 镜头视角",
                    subtitle: remote.isActive
                        ? (remote.cameras.isEmpty ? "标准镜头快捷切换" : "已同步 \(remote.cameras.count) 路车机镜头")
                        : (remote.preferredCameraRole.map { "已预设：\($0.defaultTitle)" } ?? "点击方位预设开播视角")
                )

                Spacer(minLength: 8)

                if remote.isActive {
                    Button {
                        AuroraHaptics.tap()
                        remote.requestCameraList()
                    } label: {
                        HStack(spacing: 4) {
                            if remote.isRefreshingCameras {
                                ProgressView()
                                    .controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text("刷新")
                        }
                    }
                    .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                }
            }

            HStack {
                Spacer(minLength: 0)
                VStack(spacing: 12) {
                    cameraDirectionButton(role: .front, camera: frontCam, icon: activeRole == .front ? "arrow.up.circle.fill" : "arrow.up.circle")
                        .frame(maxWidth: 190)

                    HStack(spacing: 14) {
                        cameraDirectionButton(role: .left, camera: leftCam, icon: activeRole == .left ? "arrow.left.circle.fill" : "arrow.left.circle")
                            .frame(maxWidth: 190)

                        Lynk900MiniCameraStage(
                            activeRole: activeRole,
                            isStreaming: remote.phase == .streaming,
                            colorChoice: CarLineArtColor.load(raw: lineArtColorRaw)
                        )

                        cameraDirectionButton(role: .right, camera: rightCam, icon: activeRole == .right ? "arrow.right.circle.fill" : "arrow.right.circle")
                            .frame(maxWidth: 190)
                    }

                    cameraDirectionButton(role: .rear, camera: rearCam, icon: activeRole == .rear ? "arrow.down.circle.fill" : "arrow.down.circle")
                        .frame(maxWidth: 190)
                }
                .frame(maxWidth: 470)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)

            if !cabinAndExtras.isEmpty {
                AuroraRowDivider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("车内与其他镜头")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(cabinAndExtras) { cam in
                                let isSelected = isCameraSelected(role: cam.role, camera: cam)
                                Button {
                                    handleSelectCamera(role: cam.role, camera: cam)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: cam.role == .cabin1 || cam.role == .cabin2 ? "person.2.fill" : "video.fill")
                                            .font(.caption2)
                                        Text(cam.name)
                                            .font(.caption.weight(.semibold))
                                        if !cam.isAvailable && !remote.cameras.isEmpty {
                                            Text("离线")
                                                .font(.caption2)
                                        }
                                    }
                                    .foregroundStyle(isSelected ? (scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white) : Color.primary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(
                                        (isSelected ? AuroraFeature.remote.color : AuroraSurface.warmTint(scheme)),
                                        in: Capsule()
                                    )
                                }
                                .buttonStyle(AuroraPressStyle(scale: 0.96))
                                .disabled(remote.isActive && !remote.cameras.isEmpty && !cam.isAvailable)
                                .opacity((!remote.cameras.isEmpty && !cam.isAvailable) ? 0.45 : 1.0)
                            }
                        }
                    }
                }
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private func isCameraSelected(role: RemoteCameraRole, camera: RemoteCameraInfo?) -> Bool {
        if let activeId = remote.activeCameraId {
            if let cam = camera, cam.id == activeId { return true }
            return remote.activeCameraRole == role
        }
        return remote.preferredCameraRole == role
    }

    private func handleSelectCamera(role: RemoteCameraRole, camera: RemoteCameraInfo?) {
        AuroraHaptics.tap()
        if remote.isActive {
            resetZoom()
            if let cam = camera {
                remote.switchCamera(cam)
            } else if let fallbackId = role.fallbackCameraId {
                remote.switchCameraById(fallbackId, displayName: role.defaultTitle)
            }
        } else {
            remote.preferredCameraRole = role
        }
    }

    private func cameraDirectionButton(role: RemoteCameraRole, camera: RemoteCameraInfo?, icon: String) -> some View {
        let isSelected = isCameraSelected(role: role, camera: camera)
        let title = camera?.name ?? role.defaultTitle
        let unavailable = !remote.cameras.isEmpty && (camera == nil || camera?.isAvailable == false)

        return Button {
            handleSelectCamera(role: role, camera: camera)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.subheadline)
                Text(title)
                    .font(.caption.weight(.bold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? (scheme == .dark ? AuroraPalette.onGoldDarkText : Color.white) : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 10)
            .padding(.vertical, 11)
            .background(
                (isSelected ? AuroraFeature.remote.color : AuroraSurface.warmTint(scheme)),
                in: RoundedRectangle(cornerRadius: AuroraMetrics.radiusSM, style: .continuous)
            )
        }
        .buttonStyle(AuroraPressStyle(scale: 0.96))
        .disabled(remote.isActive && unavailable)
        .opacity(unavailable ? 0.42 : 1.0)
    }

    // MARK: - Collapsible Pedestrian Dwell Alert Card

    private var pedestrianAlertCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            DisclosureGroup(isExpanded: $pedestrianAlertExpanded) {
                VStack(alignment: .leading, spacing: 14) {
                    AuroraRowDivider()
                        .padding(.top, 8)

                    HStack {
                        if store.isLoadingPedestrianAlert {
                            ProgressView()
                                .controlSize(.small)
                            Text("正在同步云端配置…")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else if let state = store.pedestrianAlert {
                            AuroraStatusPill(
                                text: state.allowed ? (state.enabled ? "哨兵预警已开启" : "预警已关闭") : "暂未开放",
                                tint: state.allowed ? (state.enabled ? AuroraColor.success : Color.secondary) : AuroraColor.warning
                            )
                        } else {
                            Text("点击右侧按钮从云端同步行人停留预警设置")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            store.refreshPedestrianAlert()
                        } label: {
                            Label("刷新", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                        .disabled(store.isLoadingPedestrianAlert)
                    }

                    if let msg = store.pedestrianAlertMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(store.pedestrianAlertIsError ? AuroraColor.danger : Color.secondary)
                    }

                    if let state = store.pedestrianAlert, state.allowed {
                        if let incident = state.incidentId {
                            HStack(spacing: 10) {
                                Label("检测到未确认停留事件（#\(incident.prefix(8))）", systemImage: "figure.stand.line.dotted.figure.stand")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(AuroraColor.warning)
                                Spacer()
                                Button("确认已知") {
                                    store.ackPedestrianIncident()
                                }
                                .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact, fullWidth: false))
                                .disabled(store.isLoadingPedestrianAlert)
                            }
                            .padding(12)
                            .background(AuroraColor.warningTint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Toggle(
                            "开启行人停留预警",
                            isOn: Binding(
                                get: { store.pedestrianAlert?.enabled ?? false },
                                set: { store.pedestrianAlert?.enabled = $0 }
                            )
                        )
                        .font(.subheadline)

                        Toggle(
                            "仅在锁车停放时触发",
                            isOn: Binding(
                                get: { store.pedestrianAlert?.lockedOnly ?? true },
                                set: { store.pedestrianAlert?.lockedOnly = $0 }
                            )
                        )
                        .font(.subheadline)

                        Toggle(
                            "仅识别制服/特殊目标（高精准）",
                            isOn: Binding(
                                get: { store.pedestrianAlert?.policeOnly ?? true },
                                set: { store.pedestrianAlert?.policeOnly = $0 }
                            )
                        )
                        .font(.subheadline)

                        ForEach(state.numericFields.indices, id: \.self) { idx in
                            let field = state.numericFields[idx]
                            Stepper(
                                value: Binding(
                                    get: { store.pedestrianAlert?.numericFields[idx].value ?? field.value },
                                    set: { store.pedestrianAlert?.numericFields[idx].value = $0 }
                                ),
                                in: 0...86400,
                                step: field.stepSize
                            ) {
                                HStack {
                                    Text(field.label)
                                        .font(.caption)
                                    Spacer()
                                    Text("\(field.value)")
                                        .font(.caption.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(AuroraFeature.remote.color)
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            Button {
                                AuroraHaptics.tap()
                                store.savePedestrianAlert()
                            } label: {
                                Label("保存预警设置", systemImage: "checkmark.circle.fill")
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .primary, size: .compact))
                            .disabled(store.isLoadingPedestrianAlert)

                            Button("暂停 30 分") {
                                store.pausePedestrianAlert(minutes: 30)
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                            .disabled(store.isLoadingPedestrianAlert)

                            Button("恢复") {
                                store.pausePedestrianAlert(minutes: 0)
                            }
                            .buttonStyle(AuroraButtonStyle(kind: .secondary, size: .compact, fullWidth: false))
                            .disabled(store.isLoadingPedestrianAlert)
                        }
                    }
                }
                .padding(.top, 4)
            } label: {
                HStack(spacing: 12) {
                    AuroraGlyphTile(
                        .alertThreshold,
                        size: .s38,
                        tint: AuroraFeature.remote.color
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text("行人停留预警")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("与远程监控联动的驻车哨兵提醒配置")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onChange(of: pedestrianAlertExpanded) { expanded in
                if expanded && store.pedestrianAlert == nil && !store.isLoadingPedestrianAlert {
                    store.refreshPedestrianAlert()
                }
            }
        }
        .padding(16)
        .auroraCard(cornerRadius: AuroraMetrics.radiusLG)
    }

    private var gesturesTipCard: some View {
        Text("画面支持双指缩放（最高 4 倍）、拖动查看细节、双击复位，以及横屏全屏查看与高清抓拍存相册。退出页面、切到后台或锁屏会自动结束查看，避免消耗每日时长。")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    // MARK: - Gestures & Helpers

    private var zoomGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let next = min(4.0, max(1.0, lastZoomScale * value))
                zoomScale = next
                if next <= 1.01 {
                    panOffset = .zero
                    lastPanOffset = .zero
                }
            }
            .onEnded { _ in
                lastZoomScale = zoomScale
            }
    }

    private var panGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard zoomScale > 1.05 else { return }
                let maxShift = 180.0 * (zoomScale - 1.0)
                let nx = min(maxShift, max(-maxShift, lastPanOffset.width + value.translation.width))
                let ny = min(maxShift, max(-maxShift, lastPanOffset.height + value.translation.height))
                panOffset = CGSize(width: nx, height: ny)
            }
            .onEnded { _ in
                lastPanOffset = panOffset
            }
    }

    private func resetZoom() {
        zoomScale = 1.0
        lastZoomScale = 1.0
        panOffset = .zero
        lastPanOffset = .zero
    }

    private var placeholderOverlay: some View {
        VStack(spacing: 10) {
            if remote.phase == .connecting || remote.phase == .waitingCar || remote.phase == .negotiating {
                ProgressView()
                    .tint(AuroraColor.brand)
            } else {
                Image(systemName: "video.badge.waveform")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            Text(remote.phase == .idle ? "点击下方「开始远程查看」建立加密实时画面" : remote.statusDetail)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.82))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
    }

    private var isErrorPhase: Bool {
        if case .error = remote.phase { return true }
        return false
    }

    private var phaseColor: Color {
        switch remote.phase {
        case .idle: return Color.secondary
        case .connecting, .waitingCar, .negotiating: return AuroraColor.warning
        case .streaming: return AuroraColor.success
        case .error: return AuroraColor.danger
        }
    }

    private func formatSeconds(_ total: Int) -> String {
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

// MARK: - Lynk & Co 900 Mini Camera Direction Stage (v2.2 Warm Radar Dial + Top-Down CAD LineArt)

private struct Lynk900MiniCameraStage: View {
    let activeRole: RemoteCameraRole?
    let isStreaming: Bool
    let colorChoice: CarLineArtColor

    @Environment(\.colorScheme) private var scheme

    private var coneAngle: Double? {
        switch activeRole {
        case .front: return 0
        case .right: return 90
        case .rear: return 180
        case .left: return 270
        default: return nil
        }
    }

    private var beamTint: Color {
        isStreaming ? AuroraColor.success : AuroraColor.brand
    }

    var body: some View {
        let stroke = colorChoice.strokeColor(for: scheme)
        ZStack {
            // 暖沙同心雷达圆盘 + 精密刻度环
            Circle()
                .fill(AuroraSurface.warmTint(scheme))
                .frame(width: 126, height: 126)
                .overlay(
                    Circle().stroke(AuroraColor.goldStroke.opacity(0.45), lineWidth: AuroraStroke.hairline)
                )

            Circle()
                .stroke(AuroraColor.goldStroke.opacity(0.26), lineWidth: AuroraStroke.hairline)
                .frame(width: 96, height: 96)

            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR = min(size.width, size.height) / 2 - 2
                for i in 0..<36 {
                    let angle = Double(i) * (2.0 * .pi / 36.0)
                    let isMajor = (i % 9 == 0)
                    let innerR = outerR - (isMajor ? 6.0 : 3.2)
                    var tick = Path()
                    tick.move(to: CGPoint(x: center.x + CGFloat(cos(angle)) * innerR, y: center.y + CGFloat(sin(angle)) * innerR))
                    tick.addLine(to: CGPoint(x: center.x + CGFloat(cos(angle)) * outerR, y: center.y + CGFloat(sin(angle)) * outerR))
                    ctx.stroke(
                        tick,
                        with: .color(AuroraColor.brand.opacity(isMajor ? 0.45 : 0.20)),
                        lineWidth: isMajor ? 1.1 : 0.7
                    )
                }
            }
            .frame(width: 126, height: 126)

            if let angle = coneAngle {
                CameraFOVCone()
                    .fill(
                        LinearGradient(
                            colors: [
                                beamTint.opacity(isStreaming ? 0.46 : 0.34),
                                Color.clear
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 72, height: 48)
                    .offset(y: -52)
                    .rotationEffect(.degrees(angle))
                    .animation(.spring(response: 0.35, dampingFraction: 0.78), value: angle)
            } else if activeRole == .cabin1 || activeRole == .cabin2 {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [beamTint.opacity(0.42), Color.clear],
                            center: .center,
                            startRadius: 2,
                            endRadius: 34
                        )
                    )
                    .frame(width: 70, height: 70)
            }

            // 俯视工业钢笔线稿 v2（含激光雷达 + 引擎盖车标，自动跟随 5 色原厂车漆）
            Image("Lynk900TopDownLineArt")
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .foregroundStyle(stroke)
                .frame(width: 64, height: 128)
        }
        .frame(width: 132, height: 148)
    }
}

private struct CameraFOVCone: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.minY - 8)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Fullscreen Immersive WebRTC Viewer

private struct RemoteFullscreenOverlay: View {
    @ObservedObject var store: AppSessionStore
    @ObservedObject var remote: RemoteViewClient
    @Binding var isPresented: Bool

    @State private var showControls = true
    @State private var zoomScale: CGFloat = 1.0
    @State private var lastZoomScale: CGFloat = 1.0
    @State private var panOffset: CGSize = .zero
    @State private var lastPanOffset: CGSize = .zero
    @GestureState private var isPressingFullscreenCabin = false

    private var fullscreenCameras: [RemoteCameraInfo] {
        remote.cameras.isEmpty ? RemoteCameraInfo.lynk900FallbackCameras : remote.cameras
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            #if canImport(WebRTC)
            if let track = remote.remoteVideoTrack {
                let unmirror: CGFloat = RemoteCameraInfo.requiresHorizontalUnmirror(cameraId: remote.activeCameraId) ? -1 : 1
                WebRTCVideoViewRepresentable(videoTrack: track)
                    .scaleEffect(x: unmirror * zoomScale, y: zoomScale)
                    .offset(panOffset)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                let next = min(4.0, max(1.0, lastZoomScale * value))
                                zoomScale = next
                                if next <= 1.01 {
                                    panOffset = .zero
                                    lastPanOffset = .zero
                                }
                            }
                            .onEnded { _ in lastZoomScale = zoomScale }
                            .simultaneously(with: DragGesture()
                                .onChanged { value in
                                    guard zoomScale > 1.05 else { return }
                                    let limit = 260.0 * (zoomScale - 1.0)
                                    panOffset = CGSize(
                                        width: min(limit, max(-limit, lastPanOffset.width + value.translation.width)),
                                        height: min(limit, max(-limit, lastPanOffset.height + value.translation.height))
                                    )
                                }
                                .onEnded { _ in lastPanOffset = panOffset }
                            )
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(AuroraMotion.snappy) {
                            zoomScale = 1.0
                            lastZoomScale = 1.0
                            panOffset = .zero
                            lastPanOffset = .zero
                        }
                    }
                    .onTapGesture {
                        withAnimation(AuroraMotion.gentle) {
                            showControls.toggle()
                        }
                    }
            }
            #endif

            if showControls {
                VStack {
                    HStack(spacing: 12) {
                        Button {
                            isPresented = false
                        } label: {
                            Label("完成", systemImage: "xmark")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())
                        }

                        if let camName = remote.activeCameraDisplayName {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(AuroraPalette.emerald)
                                    .frame(width: 7, height: 7)
                                Text(camName)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: Capsule())
                        }

                        Spacer()

                        if zoomScale > 1.05 {
                            Button {
                                withAnimation {
                                    zoomScale = 1.0
                                    lastZoomScale = 1.0
                                    panOffset = .zero
                                    lastPanOffset = .zero
                                }
                            } label: {
                                Text(String(format: "%.1fx 复位", zoomScale))
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                        }

                        if remote.sessionRemainingSec > 0 {
                            Text(String(format: "%02d:%02d", remote.sessionRemainingSec / 60, remote.sessionRemainingSec % 60))
                                .font(.caption.monospacedDigit().weight(.semibold))
                                .foregroundStyle(AuroraPalette.amber)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                    }
                    .padding()

                    Spacer()

                    if let snapMsg = remote.snapshotFeedback {
                        Text(snapMsg)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.bottom, 6)
                    } else if remote.cabinReady {
                        Text("车内对讲：\(remote.cabinIntercomStatus)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.bottom, 6)
                    }

                    VStack(spacing: 12) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(fullscreenCameras) { cam in
                                    let isActive = remote.activeCameraId == cam.id || (remote.activeCameraId != nil && remote.activeCameraRole == cam.role)
                                    Button {
                                        AuroraHaptics.tap()
                                        zoomScale = 1.0
                                        lastZoomScale = 1.0
                                        panOffset = .zero
                                        lastPanOffset = .zero
                                        remote.switchCamera(cam)
                                    } label: {
                                        Text(cam.name)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 8)
                                            .background {
                                                if isActive {
                                                    Capsule().fill(AuroraFeature.remote.color)
                                                } else {
                                                    Capsule().fill(.ultraThinMaterial)
                                                }
                                            }
                                    }
                                    .disabled(!remote.cameras.isEmpty && !cam.isAvailable)
                                    .opacity((!remote.cameras.isEmpty && !cam.isAvailable) ? 0.45 : 1.0)
                                }
                            }
                            .padding(.horizontal)
                        }

                        HStack(spacing: 14) {
                            Button {
                                remote.captureSnapshotToPhotos { msg, isErr in
                                    store.appendLog(msg, isError: isErr)
                                }
                            } label: {
                                Label(remote.isCapturingSnapshot ? "抓拍中…" : "抓拍", systemImage: "camera.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                            .disabled(remote.isCapturingSnapshot)

                            Button {
                                if remote.isTalking {
                                    remote.stopTalkback()
                                } else {
                                    remote.startTalkback()
                                }
                            } label: {
                                Label(remote.isTalking ? "结束喊话" : "喊话", systemImage: remote.isTalking ? "mic.fill" : "mic")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(remote.isTalking ? AuroraFeature.remote.color : AuroraFeature.apps.color, in: Capsule())
                            }

                            let cabinTalking = (remote.cabinIntercomState == .talking)
                            let cabinHoldable = (remote.cabinIntercomState == .listening || cabinTalking)
                            let cabinEndedRetryable: Bool = {
                                if case .ended = remote.cabinIntercomState {
                                    return remote.isCabinChannelOpen
                                }
                                return false
                            }()
                            let cabinLabel: String = {
                                switch remote.cabinIntercomState {
                                case .talking: return "对讲中 \(remote.cabinTalkSecondsRemaining)s"
                                case .listening: return "按住对讲"
                                case .waiting: return "确认中…"
                                case .idle: return "就绪"
                                case .ended: return cabinEndedRetryable ? "重连对讲" : "已结束"
                                case .unavailable: return "对讲不可用"
                                }
                            }()
                            if cabinEndedRetryable {
                                Button {
                                    AuroraHaptics.tap()
                                    remote.retryCabinIntercom()
                                } label: {
                                    Label(cabinLabel, systemImage: "arrow.clockwise")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 10)
                                        .background(.ultraThinMaterial, in: Capsule())
                                }
                            } else {
                                Label(
                                    cabinLabel,
                                    systemImage: cabinTalking ? "waveform.circle.fill" : "waveform.circle"
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(cabinTalking ? AuroraPalette.onGoldDarkText : Color.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(
                                    cabinTalking
                                        ? AnyShapeStyle(AuroraColor.brand)
                                        : AnyShapeStyle(.ultraThinMaterial),
                                    in: Capsule()
                                )
                                .opacity(cabinHoldable ? 1.0 : 0.45)
                                .contentShape(Capsule())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .updating($isPressingFullscreenCabin) { _, state, _ in
                                            if cabinHoldable {
                                                state = true
                                            }
                                        },
                                    including: cabinHoldable ? .all : .subviews
                                )
                            }

                            Button {
                                remote.toggleRemoteAudio()
                            } label: {
                                Image(systemName: remote.remoteAudioEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(11)
                                    .background(.ultraThinMaterial, in: Circle())
                            }
                        }
                    }
                    .padding(.bottom, 22)
                }
                .environment(\.colorScheme, .dark)
                .transition(.opacity)
            }
        }
        .auroraAccent(AuroraFeature.remote.color)
        .statusBarHidden(true)
        .onChange(of: remote.phase) { newPhase in
            if newPhase != .streaming {
                if remote.cabinIntercomState == .talking {
                    remote.stopCabinTalking()
                }
                isPresented = false
            }
        }
        .onChange(of: showControls) { visible in
            if !visible && remote.cabinIntercomState == .talking {
                remote.stopCabinTalking()
            }
        }
        .onChange(of: isPressingFullscreenCabin) { pressed in
            if pressed {
                AuroraHaptics.firm()
                remote.startCabinTalking()
            } else if remote.cabinIntercomState == .talking {
                AuroraHaptics.soft()
                remote.stopCabinTalking()
            }
        }
        .onDisappear {
            if remote.cabinIntercomState == .talking {
                remote.stopCabinTalking()
            }
        }
    }
}
