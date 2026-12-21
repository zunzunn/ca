import AppKit

@main struct BrainCheck {
  @MainActor static func main() async {
    do {
      let sample = NIM.sample()
      try await Brain.shared.warm()
      let started = Date()
      let p = try await Brain.shared.propose(
        goal: "Click the Continue button.", history: [], image: sample,
        size: CGSize(width: 640, height: 400))
      print(p.action, p.x ?? -1, p.y ?? -1, Date().timeIntervalSince(started))
      guard p.action == "click", (380...540).contains(p.x ?? -1), (260...320).contains(p.y ?? -1)
      else { exit(1) }
    } catch {
      print(error)
      exit(1)
    }
  }
}
