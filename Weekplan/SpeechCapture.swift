import AVFoundation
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

    var isListening: Bool { active }

    func start(onUpdate: @escaping (String) -> Void, onFinish: @escaping () -> Void,
               onError: @escaping (String) -> Void) async {
        let id = UUID()
        sessionID = id
        let speechAccess = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard id == sessionID, !Task.isCancelled else { return }
        guard speechAccess else {
            onError("Speech recognition is unavailable. You can still type.")
            return
        }
        let microphoneAccess = await AVAudioApplication.requestRecordPermission()
        guard id == sessionID, !Task.isCancelled else { return }
        guard microphoneAccess else {
            onError("Microphone access is off. You can still type.")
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
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                request.append(buffer)
            }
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

    // Stop recording immediately while letting Speech finish the buffered words.
    func finish() -> Bool {
        guard active, let request else { return false }
        stopInput()
        request.endAudio()
        return true
    }

    private func stopInput() {
        engine.stop()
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
