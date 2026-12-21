import Foundation
import Vision

enum Local {
  static func command(_ goal: String, image: Data, size: CGSize) async -> Proposal? {
    let input = goal.trimmingCharacters(in: .whitespacesAndNewlines)
    let words = input.split(separator: " ", maxSplits: 1)
    guard words.count == 2 else { return nil }
    let verb = words[0].lowercased()
    let value = String(words[1])
    let normalized = normalize(value)
    let reason = "Local command. Check the target before approving."
    switch verb {
    case "press":
      let key = normalized.replacingOccurrences(of: " ", with: "")
      guard keys.contains(key)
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

extension Local {
  struct Plan {
    let commands: [String]
    init?(_ goal: String) {
      // A "then" inside dictated text belongs to that text. Use a newline to end a Type command.
      var result = [String]()
      for line in goal.split(whereSeparator: { $0.isNewline }) {
        var rest = String(line).trimmingCharacters(in: .whitespaces)
        while !rest.isEmpty {
          let lower = rest.lowercased()
          if !lower.hasPrefix("type "), !lower.hasPrefix("find "), !lower.hasPrefix("click "),
            let split = rest.range(of: " then ", options: .caseInsensitive)
          {
            result.append(
              String(rest[..<split.lowerBound]).trimmingCharacters(
                in: CharacterSet(charactersIn: ", ")))
            rest = String(rest[split.upperBound...]).trimmingCharacters(in: .whitespaces)
            guard !rest.isEmpty else { return nil }
          } else {
            result.append(rest)
            break
          }
        }
      }
      guard (1...12).contains(result.count),
        result.allSatisfy({ line in
          let parts = line.split(separator: " ", maxSplits: 1)
          guard parts.count == 2 else { return false }
          let value = String(parts[1])
          switch parts[0].lowercased() {
          case "find", "click": return value.count <= 150
          case "type":
            return value.utf16.count <= 500
              && value.rangeOfCharacter(from: .controlCharacters) == nil
          case "scroll": return ["up", "down"].contains(normalize(value))
          case "press":
            return keys.contains(normalize(value).replacingOccurrences(of: " ", with: ""))
          default: return false
          }
        })
      else { return nil }
      guard !result.dropLast().contains(where: { $0.lowercased().hasPrefix("find ") }) else {
        return nil
      }
      commands = result
    }
  }

  static let keys = [
    "tab", "escape", "space", "enter", "return", "backspace", "delete", "left", "right", "up",
    "down", "home", "end", "pageup", "pagedown",
  ]
  static func normalize(_ value: String) -> String {
    value.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
  }

  static func isNavigation(_ p: Proposal) -> Bool {
    p.action == "scroll"
      || (p.action == "key" && ["tab", "pageup", "pagedown", "home", "end"].contains(p.key ?? ""))
  }

  enum Search {
    case match(CGRect)
    case missing
    case failed
  }

  static func search(_ label: String, image: Data, size: CGSize) async -> Search {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .fast
    request.usesLanguageCorrection = false
    do { try VNImageRequestHandler(data: image).perform([request]) } catch { return .failed }
    for observation in request.results ?? [] {
      guard let candidate = observation.topCandidates(1).first,
        let range = candidate.string.range(
          of: label, options: [.caseInsensitive, .diacriticInsensitive]),
        let box = try? candidate.boundingBox(for: range)
      else { continue }
      let rect = box.boundingBox
      return .match(
        CGRect(
          x: rect.minX * size.width, y: (1 - rect.maxY) * size.height,
          width: rect.width * size.width, height: rect.height * size.height))
    }
    return .missing
  }
}
