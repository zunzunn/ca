import AVFoundation
import Speech

@MainActor final class FridayVoice: ObservableObject {
  @Published var active = false
  private var engine: AVAudioEngine?
  private var recognition: SFSpeechRecognitionTask?
  private var recognizer: SFSpeechRecognizer?
  private var generation = UUID()

  private var silence: Task<Void, Never>?
  private var timeout: Task<Void, Never>?
  func stop() {
    silence?.cancel()
    timeout?.cancel()
    generation = UUID()
    engine?.stop()
    engine?.inputNode.removeTap(onBus: 0)
    recognition?.cancel()
    recognition = nil
    recognizer = nil
    engine = nil
    active = false
  }
  func toggle(_ assistant: FlightDeck, submit: (() -> Void)? = nil) {
    if active {
      stop()
      assistant.status = "Dictation stopped. Review your goal."
      return
    }
    guard !assistant.workLocked else { return }
    active = true
    let token = generation
    let prefix = assistant.goal.isEmpty ? "" : assistant.goal + " "
    assistant.status = "Starting microphone…"
    Task { [self] in
      guard generation == token else { return }
      var allowed = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
      if !allowed && AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
        assistant.status = "Allow microphone access to speak."
        allowed = await AVCaptureDevice.requestAccess(for: .audio)
      }
      guard generation == token else { return }
      guard allowed else {
        assistant.status = "Allow microphone access in System Settings."
        stop()
        return
      }
      var auth = SFSpeechRecognizer.authorizationStatus()
      if auth == .notDetermined {
        assistant.status = "Allow on-device speech recognition."
        auth = await withCheckedContinuation { continuation in
          SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
        }
      }
      guard generation == token else { return }
      guard auth == .authorized, let speech = SFSpeechRecognizer(), speech.isAvailable,
        speech.supportsOnDeviceRecognition
      else {
        assistant.status =
          "On-device dictation unavailable. Check Speech Recognition access and your language."
        stop()
        return
      }
      recognizer = speech
      let mic = AVAudioEngine()
      let input = mic.inputNode
      let format = input.outputFormat(forBus: 0)
      guard format.sampleRate > 0 && format.channelCount > 0 else {
        assistant.status = "No microphone available."
        stop()
        return
      }
      let request = SFSpeechAudioBufferRecognitionRequest()
      request.requiresOnDeviceRecognition = true
      request.shouldReportPartialResults = true
      engine = mic
      input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
        request.append(buffer)
      }
      recognition = speech.recognitionTask(with: request) { [weak self] result, error in
        let text = result?.bestTranscription.formattedString
        let finished = result?.isFinal == true || error != nil
        Task { @MainActor in
          guard let self, self.generation == token else { return }
          if let text { assistant.goal = prefix + text }
          if let submit, error == nil, !assistant.goal.isEmpty {
            self.silence?.cancel()
            if finished {
              self.stop()
              submit()
              return
            }
            self.silence = Task { @MainActor in
              try? await Task.sleep(nanoseconds: 1_150_000_000)
              guard !Task.isCancelled, self.generation == token else { return }
              self.stop()
              submit()
            }
          }
          if finished {
            self.stop()
            assistant.status = "Dictation ended. Review your goal."
          }
        }
      }
      do {
        try mic.start()
        assistant.status =
          submit == nil ? "Listening on this Mac. Tap Stop dictation when finished." : "Listening…"
        self.timeout = Task { @MainActor in
          try? await Task.sleep(nanoseconds: 45_000_000_000)
          guard !Task.isCancelled, self.generation == token else { return }
          self.stop()
          assistant.status = "Listening timed out. Try again."
        }
      } catch {
        stop()
        assistant.status = "Could not start the microphone."
      }
    }
  }
}
