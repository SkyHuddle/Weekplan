import AVFoundation
import Accelerate
import Speech
import Observation

@MainActor
@Observable
final class SpeechCapture {
    private let engine = AVAudioEngine()
    private var task: SFSpeechRecognitionTask?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognizer: SFSpeechRecognizer?
    private var active = false
    private var tapped = false
    private var sessionActive = false
    private var sessionID = UUID()

    private(set) var level: CGFloat = 0
    private(set) var settingsRequired = false

    static var accessDenied: Bool {
        let speech = SFSpeechRecognizer.authorizationStatus()
        return AVAudioApplication.shared.recordPermission == .denied || speech == .denied || speech == .restricted
    }

    static var needsIntroduction: Bool {
        let record = AVAudioApplication.shared.recordPermission
        let speech = SFSpeechRecognizer.authorizationStatus()
        return record != .denied && speech != .denied && speech != .restricted &&
            (record == .undetermined || speech == .notDetermined)
    }

    var isListening: Bool { active && tapped }

    func start(onUpdate: @escaping (String) -> Void, onFinish: @escaping () -> Void,
               onError: @escaping (String) -> Void) async {
        stop()
        settingsRequired = false
        let id = sessionID
        let microphoneAccess = await AVAudioApplication.requestRecordPermission()
        guard id == sessionID, !Task.isCancelled else { return }
        guard microphoneAccess else {
            settingsRequired = true
            onError("Microphone access is off. Type here or enable it in Settings.")
            return
        }
        let speechAccess = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard id == sessionID, !Task.isCancelled else { return }
        guard speechAccess else {
            settingsRequired = true
            onError("Speech recognition is off. Type here or check access in Settings.")
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: .current),
              recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            onError("On-device speech is unavailable for this language. You can still type.")
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement)
            try audioSession.setActive(true)
            sessionActive = true
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                stop()
                onError("No microphone is available. You can still type.")
                return
            }
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            input.installTap(onBus: 0, bufferSize: 1024, format: format,
                             block: Self.audioTap(request) { [weak self] sample, seconds in
                guard let self, self.sessionID == id, self.isListening else { return }
                // Smooth the measured level with a short attack and slower release.
                let time = sample > self.level ? 0.04 : 0.2
                self.level += (sample - self.level) * CGFloat(1 - exp(-seconds / time))
            })
            tapped = true
            engine.prepare()
            try engine.start()
            active = true
            self.request = request
            self.recognizer = recognizer
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let transcript = result?.bestTranscription.formattedString
                let failed = error != nil
                let finished = result?.isFinal == true
                Task { @MainActor in
                    guard let self, self.sessionID == id, self.active else { return }
                    if let transcript { onUpdate(transcript) }
                    if failed || finished {
                        self.stop()
                        if failed { onError("Listening ended. You can review or keep typing.") }
                        else { onFinish() }
                    }
                }
            }
        } catch {
            stop()
            onError("Couldn’t start listening. You can still type.")
        }
    }

    // Keep the realtime audio callback independent of the main actor. Only a scalar crosses queues.
    private nonisolated static func audioTap(_ request: SFSpeechAudioBufferRecognitionRequest,
                                             update: @escaping @MainActor (CGFloat, Double) -> Void) -> AVAudioNodeTapBlock {
        { buffer, _ in
            request.append(buffer)
            guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var rms: Float = 0
            vDSP_rmsqv(samples, 1, &rms, vDSP_Length(buffer.frameLength))
            let sample = CGFloat(min(1, max(0, (20 * log10(max(rms, 0.00001)) + 55) / 45)))
            let seconds = Double(buffer.frameLength) / buffer.format.sampleRate
            Task { @MainActor in update(sample, seconds) }
        }
    }

    // Stop recording immediately while letting Speech finish the buffered words.
    func finish() -> Bool {
        guard active, let request else { return false }
        stopInput()
        request.endAudio()
        return true
    }

    private func stopInput() {
        level = 0
        if engine.isRunning { engine.stop() }
        if tapped {
            engine.inputNode.removeTap(onBus: 0)
            tapped = false
        }
    }

    func stop() {
        sessionID = UUID()
        active = false
        stopInput()
        task?.cancel()
        task = nil
        request = nil
        recognizer = nil
        if sessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            sessionActive = false
        }
    }
}
