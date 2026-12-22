import Foundation

/// 40 ms chunks of mono PCM16. Keep a short lead-in and discard overlong
/// speech until the next pause, so a partial command never runs.
struct LocalCommands {
    private var frames = [Data]()
    private var quiet = 0
    private var voiced = 0
    private var overflow = false

    mutating func push(_ pcm: Data) -> Data? {
        let loud = pcm.withUnsafeBytes { bytes in
            let samples = bytes.bindMemory(to: Int16.self)
            return samples.reduce(0.0) { $0 + Double($1) * Double($1) } > Double(samples.count) * 300 * 300
        }
        if loud { voiced += 1; quiet = 0 } else { quiet += 1 }
        if !overflow { frames.append(pcm) }
        if voiced == 0 && frames.count > 6 { frames.removeFirst() }
        if frames.count > 500 { frames.removeAll(); overflow = true }
        guard quiet >= 18, voiced > 0 else { return nil }
        defer { self = LocalCommands() }
        return voiced >= 6 && !overflow ? Data(frames.joined()) : nil
    }

    static func command(_ text: String) -> String? {
        guard let prefix = text.range(of: #"^\s*free\s*fall[\s,.:!?-]+"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
        let rest = text[prefix.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        return rest.isEmpty ? nil : rest
    }
}
