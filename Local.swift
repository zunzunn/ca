import Foundation
import Vision

enum Local {
  static func command(_ goal: String, image: Data, size: CGSize) async -> Proposal? {
    let input = goal.trimmingCharacters(in: .whitespacesAndNewlines)
    let words = input.split(separator: " ", maxSplits: 1)
    guard words.count == 2 else { return nil }
    let verb = words[0].lowercased()
    let value = String(words[1])
    let normalized = value.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
    let reason = "Local command. Check the target before approving."
    switch verb {
    case "press":
      let key = normalized.replacingOccurrences(of: " ", with: "")
      guard
        [
          "tab", "escape", "space", "enter", "return", "backspace", "delete", "left", "right", "up",
          "down", "home", "end", "pageup", "pagedown",
        ].contains(key)
      else { return nil }
      return Proposal(action: "key", reason: reason, key: key == "return" ? "enter" : key)
    case "type":
      guard value.utf16.count <= 500,
        value.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
      else { return nil }
      return Proposal(action: "type", reason: reason, text: value)
    case "scroll":
      guard ["up", "down"].contains(normalized) else { return nil }
      return Proposal(
        action: "scroll", reason: reason, x: size.width / 2, y: size.height / 2,
        dy: normalized == "up" ? 420 : -420)
    case "click":
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .fast
      request.usesLanguageCorrection = false
      do { try VNImageRequestHandler(data: image).perform([request]) } catch { return nil }
      // Vision returns normalized bottom-left coordinates. Never guess between duplicate labels.
      let matches = (request.results ?? []).compactMap { observation -> CGRect? in
        guard let line = observation.topCandidates(1).first, line.confidence >= 0.5,
          line.string.localizedCaseInsensitiveCompare(value) == .orderedSame
        else { return nil }
        return observation.boundingBox
      }
      guard matches.count == 1, let rect = matches.first else { return nil }
      return Proposal(
        action: "click", reason: "Matched one visible label on this Mac.",
        x: rect.midX * size.width, y: (1 - rect.midY) * size.height)
    default: return nil
    }
  }
}
