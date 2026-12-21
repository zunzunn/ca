import Foundation

@main struct SafetyTests {
  @MainActor static func main() async throws {
    let assistant = Assistant(bounds: CGRect(x: 0, y: 0, width: 1280, height: 800))
    let cases = [
      Proposal(action: "drag", reason: "", x: 10, y: 10, endX: -1, endY: 50),
      Proposal(action: "drag", reason: "", x: 10, y: 10),
      Proposal(action: "type", reason: "", text: "a\nb"),
      Proposal(action: "move", reason: "", x: Double.infinity, y: 0),
      Proposal(action: "unknown", reason: "", x: nil, y: nil, text: nil, key: nil, dy: nil),
      Proposal(action: "click", reason: "", x: -1, y: 0, text: nil, key: nil, dy: nil),
      Proposal(
        action: "click", reason: "", x: assistant.bounds.width, y: 0, text: nil, key: nil, dy: nil),
      Proposal(action: "click", reason: "", x: Double.nan, y: 0, text: nil, key: nil, dy: nil),
      Proposal(action: "type", reason: "", x: nil, y: nil, text: "", key: nil, dy: nil),
      Proposal(
        action: "type", reason: "", x: nil, y: nil, text: String(repeating: "x", count: 501),
        key: nil, dy: nil),
      Proposal(action: "key", reason: "", x: nil, y: nil, text: nil, key: "cmd", dy: nil),
      Proposal(action: "scroll", reason: "", x: 0, y: 0, text: nil, key: nil, dy: 0),
      Proposal(action: "scroll", reason: "", x: 0, y: 0, text: nil, key: nil, dy: 601),
      Proposal(action: "scroll", reason: "", x: nil, y: 0, text: nil, key: nil, dy: 10),
    ]
    for candidate in cases {
      assistant.proposal = candidate
      assistant.status = ""
      await assistant.run()
      precondition(assistant.status == "Invalid or unsupported proposal.")
      precondition(assistant.proposal == nil)
    }
    assistant.goal = ""
    await assistant.ask()
    precondition(assistant.status == "Enter a goal first.")
    assistant.goal = "Open Notes"
    assistant.keyProvider = { nil }
    await assistant.ask()
    precondition(assistant.status.contains("NVIDIA_API_KEY"))
    let malformed = Data("{\"action\":\"click\"}".utf8)
    precondition((try? JSONDecoder().decode(Proposal.self, from: malformed)) == nil)
    let json = Data(
      "{\"action\":\"scroll\",\"reason\":\"test\",\"x\":10,\"y\":20,\"dy\":-100}".utf8)
    let decoded = try JSONDecoder().decode(Proposal.self, from: json)
    precondition(decoded.action == "scroll" && decoded.dy == -100)
    let cancelled = Task { await assistant.ask() }
    cancelled.cancel()
    await cancelled.value
    precondition(assistant.status == "Request cancelled.")
    assistant.recordAttempt("type")
    for _ in 0..<10 { assistant.recordAttempt("click") }
    precondition(assistant.history == Array(repeating: "click", count: 10))
    assistant.recordAttempt("unsupported")
    precondition(assistant.history.count == 10)
    assistant.goal = "New goal"
    precondition(assistant.history.isEmpty)
    print("Safety guard tests passed: 14 invalid proposals, goal/key guards, JSON decoding")
  }
}
