import Foundation
import Speech
import FreefallClient

/// Apple revises the whole utterance on each callback. Only consume complete
/// navigation clauses. Never reinterpret a revised prefix as another command.
struct SpokenClauses {
    private var consumed = [String]()
    private var browser: String?
    private var pendingTab = false
    private(set) var revised = false

    mutating func take(_ text: String, settled: Bool = false, final: Bool = false) -> [String] {
        let words = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let keys = words.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        guard keys.starts(with: consumed) else {
            if final { revised = true }
            return []
        }
        var output = [String]()
        var i = consumed.count
        while i < words.count {
            if i > 0 {
                while i < words.count && ["and", "then"].contains(keys[i]) { i += 1 }
            }
            guard i < words.count else { break }
            let start = i
            if keys[i...].starts(with: ["can", "you"]) { i += 2 }
            if i < words.count && keys[i] == "please" { i += 1 }
            let rest = keys[i...]
            let verbs = ["open", "visit", "go", "search", "scroll", "find", "play", "show", "switch", "click"]
            let end = rest.indices.first { k in
                guard k > i, ["and", "then"].contains(keys[k]) else { return false }
                let next = keys[(k+1)...].drop(while: { $0 == "then" }).first
                return next.map(verbs.contains) == true
            } ?? words.count
            let phrase = keys[i..<end].joined(separator: " ")
            guard end < words.count || settled || final else { break }
            let browsers = ["safari", "chrome", "firefox", "google chrome"]
            let sites = ["youtube":"youtube.com", "google":"google.com", "github":"github.com", "gmail":"mail.google.com"]
            if ["stop", "cancel", "never mind"].contains(phrase) {
                output.append(phrase)
            } else if let b = browsers.first(where: { phrase == "open " + $0 || phrase == "open a new tab in " + $0 || phrase == "open new tab in " + $0 }) {
                browser = b
                pendingTab = phrase.contains("new tab")
                output.append("open " + b)
            } else if let site = sites.keys.first(where: { site in ["open ", "visit ", "go to "].contains(where: { prefix in phrase == prefix + site }) }) {
                if let browser {
                    output.append("open \(site) in \(browser)" + (pendingTab ? " in a new tab" : ""))
                } else if let host = sites[site] {
                    output.append("open https://" + host)
                }
                pendingTab = false
            } else if ["scroll down", "scroll up", "go back", "go forward", "new tab", "open a new tab"].contains(phrase) {
                output.append(phrase == "open a new tab" ? "new tab" : phrase)
            } else {
                if final {
                    if pendingTab { output.append("new tab"); pendingTab = false }
                    output.append(words[start...].joined(separator: " "))
                    consumed = keys
                }
                break
            }
            consumed = Array(keys.prefix(end))
            i = end
        }
        if final && pendingTab { output.append("new tab"); pendingTab = false }
        return output
    }
}

/// One recognition request per hold. All state except the audio request itself
/// is driven on the main queue. Key-up drains final recognition, Stop discards it.
final class HeldSpeech {
    private let speech: SFSpeechRecognizer
    let request = AppleOnDeviceSpeech.request()
    private var task: SFSpeechRecognitionTask?
    private var timer: DispatchWorkItem?
    private var clauses = SpokenClauses()
    private var transcript = ""
    private var released = false
    private var closed = false
    var commands: ([String]) -> Void = { _ in }
    var finished: (String?) -> Void = { _ in }

    init?(locale: Locale) {
        let auth = SFSpeechRecognizer.authorizationStatus()
        guard auth == .authorized || auth == .notDetermined,
              let speech = SFSpeechRecognizer(locale: locale), speech.isAvailable,
              speech.supportsOnDeviceRecognition else { return nil }
        self.speech = speech
        request.shouldReportPartialResults = true
        request.taskHint = .dictation
    }

    private var lastVoice = Date.distantPast
    func level(_ value: Double) {
        if value > 0.22 { lastVoice = Date() }
    }

    private func settle() {
        guard !released else { return }
        if Date().timeIntervalSince(lastVoice) < 0.4 {
            schedule(0.2) { $0.settle() }
        } else {
            commands(clauses.take(transcript, settled: true))
        }
    }

    func start() {
        SFSpeechRecognizer.requestAuthorization { [weak self] permission in
            DispatchQueue.main.async {
                guard let self, !self.closed else { return }
                guard permission == .authorized else {
                    self.finish("Allow Speech Recognition in System Settings for live commands.")
                    return
                }
                self.task = self.speech.recognitionTask(with: self.request) { [weak self] result, error in
                    let text = result?.bestTranscription.formattedString
                    let final = result?.isFinal == true
                    DispatchQueue.main.async {
                        guard let self, !self.closed else { return }
                        if let text { self.transcript = text }
                        if final { self.flush(); return }
                        if error != nil { self.finish("Speech recognition interrupted. Try holding the shortcut again."); return }
                        if !self.released {
                            self.commands(self.clauses.take(self.transcript))
                            self.schedule(0.65) { $0.settle() }
                        }
                    }
                }
            }
        }
    }

    private func schedule(_ delay: Double, _ action: @escaping (HeldSpeech) -> Void) {
        timer?.cancel()
        let work = DispatchWorkItem { [weak self] in
            if let self, !self.closed { action(self) }
        }
        timer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    func release() {
        released = true
        request.endAudio()
        schedule(2) { $0.flush() }
    }

    private func flush() {
        commands(clauses.take(transcript, final: true))
        finish(clauses.revised ? "Speech changed after an action. Repeat the remaining instruction." : nil)
    }

    private func finish(_ problem: String?) {
        cancel()
        finished(problem)
    }

    func cancel() {
        closed = true
        timer?.cancel()
        task?.cancel()
        task = nil
    }
}
