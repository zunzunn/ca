import Speech
import AVFoundation

@MainActor final class Voice: ObservableObject {
    @Published var active = false
    private var engine: AVAudioEngine?
    private var recognition: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?
    private var generation = UUID()

    func stop() {
        generation = UUID()
        engine?.stop()
        engine?.inputNode.removeTap(onBus:0)
        recognition?.cancel()
        recognition = nil
        recognizer = nil
        engine = nil
        active = false
    }
    func toggle(_ assistant: Assistant) {
        if active { stop(); assistant.status = "Dictation stopped. Review your goal."; return }
        guard !assistant.workLocked else { return }
        active = true
        let token = generation
        let prefix = assistant.goal.isEmpty ? "" : assistant.goal + " "
        assistant.status = "Checking microphone and speech permissions…"
        Task { [self] in
            let allowed = await AVCaptureDevice.requestAccess(for:.audio)
            guard generation == token else { return }
            guard allowed else { assistant.status = "Allow microphone access in System Settings."; stop(); return }
            let auth = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning:$0) }
            }
            guard generation == token else { return }
            guard auth == .authorized, let speech = SFSpeechRecognizer(), speech.isAvailable, speech.supportsOnDeviceRecognition else {
                assistant.status = "On-device dictation unavailable. Check Speech Recognition access and your language."; stop(); return
            }
            recognizer = speech
            let mic = AVAudioEngine()
            let input = mic.inputNode
            let format = input.outputFormat(forBus:0)
            guard format.sampleRate > 0 && format.channelCount > 0 else { assistant.status = "No microphone available."; stop(); return }
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            engine = mic
            input.installTap(onBus:0,bufferSize:1024,format:format) { buffer,_ in request.append(buffer) }
            recognition = speech.recognitionTask(with:request) { [weak self] result,error in
                let text = result?.bestTranscription.formattedString
                let finished = result?.isFinal == true || error != nil
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    if let text { assistant.goal = prefix + text }
                    if finished { self.stop(); assistant.status = "Dictation ended. Review your goal." }
                }
            }
            do { try mic.start(); assistant.status = "Listening on this Mac. Tap Stop dictation when finished." }
            catch { stop(); assistant.status = "Could not start the microphone." }
        }
    }
}
