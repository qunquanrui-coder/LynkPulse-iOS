import AVFoundation
import Combine
import Foundation
#if canImport(WebRTC)
import WebRTC
#endif

/// Parked Cabin Intercom client over the head-unit-created WebRTC DataChannel (`lb.cabin.pcm16.v1`).
/// Uses `CabinIntercomStateMachine` for deterministic text handshake/heartbeat/60s-limit control,
/// and serialized `AVAudioEngine` pipelines for 16kHz mono PCM16 uplink/downlink audio.
@MainActor
final class CabinIntercomClient: NSObject, ObservableObject {
    @Published private(set) var state: CabinIntercomState = .unavailable
    @Published private(set) var statusText: String = CabinIntercomState.unavailable.statusText
    @Published private(set) var talkSecondsRemaining: Int = Int(CabinIntercomSpec.maxTalkDurationSeconds)

    var onStateChanged: ((CabinIntercomState, String, Int) -> Void)?
    var onLog: ((String, Bool) -> Void)?

    private var machine = CabinIntercomStateMachine()
    private var loopTask: Task<Void, Never>?
    private let audioBridge = CabinIntercomAudioEngine()

    #if canImport(WebRTC)
    private var channel: RTCDataChannel?
    #endif

    var isReady: Bool { state.isReady }
    var isTalking: Bool { state == .talking }
    var canStartTalking: Bool { state.canStartTalking }

    var isChannelOpen: Bool {
        #if canImport(WebRTC)
        return channel?.readyState == .open
        #else
        return false
        #endif
    }

    override init() {
        super.init()
        audioBridge.onAudioInterrupted = { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.state == .talking else { return }
                self.stopTalking()
                self.onLog?("系统音频中断，已自动停止车内对讲说话。", false)
            }
        }
    }

    #if canImport(WebRTC)
    func attach(channel newChannel: RTCDataChannel) {
        detach(sendEndReason: nil)
        self.channel = newChannel
        newChannel.delegate = self
        onLog?("已接收车内对讲通道（\(newChannel.label)，state=\(newChannel.readyState.rawValue)）。", false)

        if newChannel.readyState == .open {
            handleChannelOpened()
        } else {
            syncPublishedState()
        }
    }
    #endif

    func retryHandshakeIfOpen() {
        guard isChannelOpen else { return }
        let actions = machine.restartHandshake(now: Date())
        applyStateAndExecute(actions)
        ensureLoopRunning()
        onLog?("重新发起驻车车内对讲握手。", false)
    }

    func startTalking() {
        guard state == .listening, isChannelOpen else { return }
        let actions = machine.setTalking(true, now: Date())
        applyStateAndExecute(actions)
        ensureLoopRunning()
    }

    func stopTalking() {
        guard state == .talking else { return }
        let actions = machine.setTalking(false, now: Date())
        applyStateAndExecute(actions)
    }

    func endLocally(reason: String = CabinIntercomSpec.timeoutReason) {
        let actions = machine.localEnd(reason: reason)
        applyStateAndExecute(actions)
    }

    func detach(sendEndReason: String? = nil) {
        if let reason = sendEndReason {
            let endActions = machine.localEnd(reason: reason)
            applyStateAndExecute(endActions)
        }
        loopTask?.cancel()
        loopTask = nil
        let closeActions = machine.onChannelClosed()
        audioBridge.setListeningAllowed(false)
        execute(closeActions)
        #if canImport(WebRTC)
        channel?.delegate = nil
        channel?.close()
        channel = nil
        #endif
        audioBridge.shutdown()
        syncPublishedState()
    }

    // MARK: - Internal State Transitions

    private func handleChannelOpened() {
        // Guard against duplicate open firing between attach(channel:) and dataChannelDidChangeState(.open).
        guard machine.state == .unavailable || machine.state == .idle else { return }
        let actions = machine.onChannelOpen(now: Date())
        applyStateAndExecute(actions)
        ensureLoopRunning()
        onLog?("车内对讲通道已打开，已发送 start 等待车机确认。", false)
    }

    private func handleChannelClosed() {
        loopTask?.cancel()
        loopTask = nil
        let actions = machine.onChannelClosed()
        audioBridge.setListeningAllowed(false)
        execute(actions)
        audioBridge.shutdown()
        syncPublishedState()
        onLog?("车内对讲通道已关闭。", false)
    }

    private func handleIncomingText(_ raw: String) {
        let previousState = machine.state
        let actions = machine.onReceiveText(raw, now: Date())
        applyStateAndExecute(actions)

        if previousState != machine.state {
            switch machine.state {
            case .listening:
                ensureLoopRunning()
                onLog?("车机已确认驻车车内对讲（ok），进入听话状态。", false)
            case .ended(let reason):
                onLog?("车机结束车内对讲：\(reason)", false)
            default:
                break
            }
        }
    }

    private func applyStateAndExecute(_ actions: [CabinIntercomStateMachine.Action]) {
        // Update listening gate immediately BEFORE executing stop/start actions to eliminate downlink races.
        audioBridge.setListeningAllowed(machine.state == .listening)
        execute(actions)
        syncPublishedState()
    }

    private func ensureLoopRunning() {
        guard loopTask == nil else { return }
        loopTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                let now = Date()
                let actions = self.machine.tick(now: now)
                if !actions.isEmpty {
                    self.audioBridge.setListeningAllowed(self.machine.state == .listening)
                    self.execute(actions)
                }
                self.drainUplinkAudioFramesIfReady()
                self.syncPublishedState()

                let interval = self.machine.recommendedLoopIntervalSeconds
                let ns = UInt64(max(0.015, interval) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ns)
            }
        }
    }

    private func execute(_ actions: [CabinIntercomStateMachine.Action]) {
        for action in actions {
            switch action {
            case .sendText(let msg):
                sendText(msg)
            case .startAudioCapture:
                do {
                    try audioBridge.startCapture()
                } catch {
                    onLog?("车内对讲麦克风采集启动失败：\(error.localizedDescription)", true)
                    let revert = machine.setTalking(false, now: Date())
                    audioBridge.setListeningAllowed(machine.state == .listening)
                    for sub in revert {
                        if case .sendText(let m) = sub { sendText(m) }
                    }
                    audioBridge.stopCapture()
                }
            case .stopAudioCapture:
                audioBridge.stopCapture()
            case .stopAudioPlayback:
                audioBridge.stopPlayback()
            }
        }
    }

    private func syncPublishedState() {
        let newState = machine.state
        let newStatus = newState.statusText
        let newRemaining = machine.talkRemainingSeconds(now: Date())
        audioBridge.setListeningAllowed(newState == .listening)

        let changed = (state != newState) || (statusText != newStatus) || (talkSecondsRemaining != newRemaining)
        if state != newState { state = newState }
        if statusText != newStatus { statusText = newStatus }
        if talkSecondsRemaining != newRemaining { talkSecondsRemaining = newRemaining }
        if changed {
            onStateChanged?(newState, newStatus, newRemaining)
        }
    }

    private func sendText(_ message: CabinIntercomTextMessage) {
        #if canImport(WebRTC)
        guard let ch = channel, ch.readyState == .open else { return }
        let buffer = RTCDataBuffer(data: message.encodedUTF8Data, isBinary: false)
        _ = ch.sendData(buffer)
        #endif
    }

    private func drainUplinkAudioFramesIfReady() {
        #if canImport(WebRTC)
        guard let ch = channel else { return }
        // Drain up to 2 queued 20ms frames per 18ms tick (still strictly gated by bufferedAmount < 2560)
        // so MainActor timer jitter never accumulates uplink latency.
        for _ in 0..<2 {
            let isOpen = (ch.readyState == .open)
            guard CabinIntercomAudioCodec.canSendUplinkFrame(
                bufferedAmount: ch.bufferedAmount,
                isChannelOpen: isOpen,
                state: machine.state
            ) else {
                if machine.state == .talking && ch.bufferedAmount >= CabinIntercomSpec.maxBufferedAmount {
                    _ = audioBridge.dequeueUplinkFrame()
                }
                return
            }
            guard let frame = audioBridge.dequeueUplinkFrame() else { return }
            _ = ch.sendData(RTCDataBuffer(data: frame, isBinary: true))
        }
        #endif
    }
}

#if canImport(WebRTC)
extension CabinIntercomClient: RTCDataChannelDelegate {
    nonisolated func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {
        let readyState = dataChannel.readyState
        Task { @MainActor [weak self] in
            guard let self, self.channel === dataChannel else { return }
            switch readyState {
            case .open:
                self.handleChannelOpened()
            case .closing, .closed:
                self.handleChannelClosed()
            case .connecting:
                break
            @unknown default:
                break
            }
        }
    }

    nonisolated func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
        if !buffer.isBinary {
            guard buffer.data.count <= CabinIntercomSpec.maxTextBytes,
                  let text = String(data: buffer.data, encoding: .utf8)
            else { return }
            Task { @MainActor [weak self] in
                guard let self, self.channel === dataChannel else { return }
                self.handleIncomingText(text)
            }
            return
        }

        // Binary PCM16 downlink frame: stamp arrival immediately and route straight to audio queue.
        let receivedAt = Date()
        let rawData = buffer.data
        guard rawData.count > 0,
              rawData.count <= CabinIntercomSpec.maxFrameBytes,
              rawData.count % 2 == 0
        else { return }
        audioBridge.enqueueDownlinkPCM16(rawData, receivedAt: receivedAt)
    }
}
#endif

// MARK: - Thread-Safe 16kHz Mono PCM16 Audio Capture & Playback Engine

private final class CabinIntercomAudioEngine: @unchecked Sendable {
    private let audioQueue = DispatchQueue(label: "app.lynkpulse.cabin.audio", qos: .userInteractive)
    private let stateLock = NSLock()

    var onAudioInterrupted: (@Sendable () -> Void)?

    private var _isListeningAllowed = false
    private var _isCapturing = false
    private var uplinkFrames: [Data] = []
    private var uplinkAccumulator = Data()
    private let maxQueuedUplinkFrames = 10

    // Capture pipeline (mutated exclusively on audioQueue)
    private var captureEngine: AVAudioEngine?

    // Playback pipeline (mutated exclusively on audioQueue)
    private var playbackEngine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var inFlightPlaybackBuffers = 0
    private let maxInFlightPlaybackBuffers = 10

    private var interruptionObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?

    private let playbackFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: CabinIntercomSpec.sampleRate,
        channels: AVAudioChannelCount(CabinIntercomSpec.channels),
        interleaved: false
    )!
    private let uplinkTargetFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: CabinIntercomSpec.sampleRate,
        channels: AVAudioChannelCount(CabinIntercomSpec.channels),
        interleaved: true
    )!

    init() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] notification in
            guard let self,
                  let info = notification.userInfo,
                  let typeVal = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeVal)
            else { return }
            if type == .began {
                self.stopCapture()
                self.stopPlayback()
                self.onAudioInterrupted?()
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.audioQueue.async {
                if let pb = self.playbackEngine, !pb.isRunning {
                    self.tearDownPlaybackLocked()
                }
            }
        }
    }

    deinit {
        if let obs = interruptionObserver { NotificationCenter.default.removeObserver(obs) }
        if let obs = routeChangeObserver { NotificationCenter.default.removeObserver(obs) }
        setCapturingFlag(false)
        setListeningAllowed(false)
        captureEngine?.inputNode.removeTap(onBus: 0)
        captureEngine?.stop()
        playerNode?.stop()
        playbackEngine?.stop()
    }

    func setListeningAllowed(_ allowed: Bool) {
        stateLock.lock()
        _isListeningAllowed = allowed
        stateLock.unlock()
    }

    private var isListeningAllowed: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isListeningAllowed
    }

    private func setCapturingFlag(_ capturing: Bool) {
        stateLock.lock()
        _isCapturing = capturing
        stateLock.unlock()
    }

    private var isCapturingFlag: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isCapturing
    }

    func startCapture() throws {
        // Serialize playback teardown, session config, and capture startup on audioQueue
        // so dual AVAudioEngines never contend on iOS hardware.
        try audioQueue.sync {
            self.tearDownPlaybackLocked()
            self.stopCaptureLocked()
            try self.configureVoiceAudioSessionLocked()

            let engine = AVAudioEngine()
            let inputNode = engine.inputNode
            let inputFormat = inputNode.outputFormat(forBus: 0)
            guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
                throw NSError(
                    domain: "CabinIntercomAudio",
                    code: -10,
                    userInfo: [NSLocalizedDescriptionKey: "麦克风输入格式无效（无可用音频通道）。"]
                )
            }
            guard let localConverter = AVAudioConverter(from: inputFormat, to: self.uplinkTargetFormat) else {
                throw NSError(
                    domain: "CabinIntercomAudio",
                    code: -11,
                    userInfo: [NSLocalizedDescriptionKey: "无法初始化 16kHz PCM16 音频转换器。"]
                )
            }

            self.stateLock.lock()
            self.uplinkFrames.removeAll(keepingCapacity: true)
            self.uplinkAccumulator.removeAll(keepingCapacity: true)
            self._isCapturing = true
            self.stateLock.unlock()

            self.captureEngine = engine

            // Capture localConverter as an immutable closure constant so CoreAudio's tap thread
            // never races with stopCaptureLocked().
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self, localConverter] buffer, _ in
                self?.processCapturedBuffer(buffer, converter: localConverter)
            }

            engine.prepare()
            do {
                try engine.start()
            } catch {
                self.stopCaptureLocked()
                throw error
            }
        }
    }

    func stopCapture() {
        setCapturingFlag(false)
        audioQueue.async {
            self.stopCaptureLocked()
        }
    }

    func dequeueUplinkFrame() -> Data? {
        stateLock.lock()
        defer { stateLock.unlock() }
        guard !uplinkFrames.isEmpty else { return nil }
        return uplinkFrames.removeFirst()
    }

    func enqueueDownlinkPCM16(_ data: Data, receivedAt: Date) {
        audioQueue.async {
            let currentState: CabinIntercomState = self.isListeningAllowed ? .listening : .unavailable
            guard CabinIntercomAudioCodec.isValidDownlinkFrame(
                byteCount: data.count,
                receivedAt: receivedAt,
                now: Date(),
                state: currentState
            ) else {
                return
            }
            self.playDownlinkPCM16Locked(data)
        }
    }

    func stopPlayback() {
        setListeningAllowed(false)
        audioQueue.async {
            self.tearDownPlaybackLocked()
        }
    }

    func shutdown() {
        setCapturingFlag(false)
        setListeningAllowed(false)
        audioQueue.async {
            self.stopCaptureLocked()
            self.tearDownPlaybackLocked()
        }
    }

    // MARK: - Private Audio Queue Helpers

    private func configureVoiceAudioSessionLocked() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .voiceChat,
            options: [.defaultToSpeaker, .allowBluetooth]
        )
        try session.setPreferredSampleRate(CabinIntercomSpec.sampleRate)
        try session.setPreferredIOBufferDuration(0.02)
        try session.setActive(true)
    }

    private func stopCaptureLocked() {
        setCapturingFlag(false)
        if let engine = captureEngine {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
        }
        captureEngine = nil
        stateLock.lock()
        uplinkFrames.removeAll()
        uplinkAccumulator.removeAll()
        stateLock.unlock()
    }

    private func tearDownPlaybackLocked() {
        playerNode?.stop()
        playbackEngine?.stop()
        playerNode = nil
        playbackEngine = nil
        inFlightPlaybackBuffers = 0
    }

    private func processCapturedBuffer(_ inputBuffer: AVAudioPCMBuffer, converter: AVAudioConverter) {
        guard isCapturingFlag else { return }
        let srcRate = max(1.0, inputBuffer.format.sampleRate)
        let ratio = CabinIntercomSpec.sampleRate / srcRate
        let capacity = max(320, AVAudioFrameCount(ceil(Double(inputBuffer.frameLength) * ratio)) + 32)
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: uplinkTargetFormat, frameCapacity: capacity) else { return }

        var providedInput = false
        var convertError: NSError?
        let status = converter.convert(to: outBuffer, error: &convertError) { _, outStatus in
            if providedInput {
                outStatus.pointee = .noDataNow
                return nil
            }
            providedInput = true
            outStatus.pointee = .haveData
            return inputBuffer
        }

        guard convertError == nil,
              (status == .haveData || status == .inputRanDry),
              outBuffer.frameLength > 0,
              let channelData = outBuffer.int16ChannelData
        else { return }

        let byteCount = Int(outBuffer.frameLength) * MemoryLayout<Int16>.size
        let chunk = Data(bytes: channelData[0], count: byteCount)

        stateLock.lock()
        guard _isCapturing else {
            stateLock.unlock()
            return
        }
        uplinkAccumulator.append(chunk)
        let extracted = CabinIntercomAudioCodec.extractUplinkFrames(from: &uplinkAccumulator)
        for frame in extracted {
            if uplinkFrames.count >= maxQueuedUplinkFrames {
                uplinkFrames.removeFirst()
            }
            uplinkFrames.append(frame)
        }
        stateLock.unlock()
    }

    private func ensurePlaybackEngineLocked() -> AVAudioPlayerNode? {
        if let engine = playbackEngine, let node = playerNode, engine.isRunning {
            return node
        }
        tearDownPlaybackLocked()
        try? configureVoiceAudioSessionLocked()
        let engine = AVAudioEngine()
        let node = AVAudioPlayerNode()
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: playbackFormat)
        engine.prepare()
        do {
            try engine.start()
            playbackEngine = engine
            playerNode = node
            return node
        } catch {
            return nil
        }
    }

    private func playDownlinkPCM16Locked(_ data: Data) {
        // Cap queued playback buffers (~200ms) so SCTP bursts never build permanent lag.
        if inFlightPlaybackBuffers >= maxInFlightPlaybackBuffers {
            return
        }
        guard let node = ensurePlaybackEngineLocked() else { return }
        let floats = CabinIntercomAudioCodec.pcm16LittleEndianToFloat32(data)
        guard !floats.isEmpty,
              let pcmBuffer = AVAudioPCMBuffer(
                  pcmFormat: playbackFormat,
                  frameCapacity: AVAudioFrameCount(floats.count)
              ),
              let dst = pcmBuffer.floatChannelData?[0]
        else { return }

        pcmBuffer.frameLength = AVAudioFrameCount(floats.count)
        floats.withUnsafeBufferPointer { src in
            guard let base = src.baseAddress else { return }
            dst.update(from: base, count: floats.count)
        }
        inFlightPlaybackBuffers += 1
        node.scheduleBuffer(pcmBuffer) { [weak self] in
            self?.audioQueue.async {
                guard let self else { return }
                self.inFlightPlaybackBuffers = max(0, self.inFlightPlaybackBuffers - 1)
            }
        }
        if !node.isPlaying {
            node.play()
        }
    }
}
