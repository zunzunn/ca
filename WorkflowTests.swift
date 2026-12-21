import AppKit

@main struct WorkflowTests {
  @MainActor static func main() async {
    precondition(
      Local.Plan("Press Tab then Type Now then later")?.commands == [
        "Press Tab", "Type Now then later",
      ])
    precondition(Local.Plan("Scroll down\nUnknown command") == nil)
    precondition(Local.Plan("Find footer\nPress Tab") == nil)
    precondition(Local.Plan(String(repeating: "Scroll down\n", count: 13)) == nil)
    let a = Assistant(bounds: CGRect(x: 0, y: 0, width: 640, height: 400))
    a.hideUI = {}
    a.showUI = {}
    a.pauseNS = 0
    a.settleNS = 0
    a.screenAllowed = { true }
    a.accessibilityAllowed = { true }
    a.keyProvider = { fatalError("Used cloud credentials") }
    a.transport = { _ in fatalError("Used network") }
    var pid: pid_t = 1
    a.frontPID = { pid }
    var attempts = [String]()
    a.localOnly = true
    a.navigation = true
    a.captureOverride = { Data("frame-\(attempts.count)".utf8) }
    a.postOverride = { attempts.append($0.action) }
    func session(_ approve: Bool = false) async {
      a.startRequest(approved: approve)
      await a.requestTask?.value
    }
    a.goal = "Scroll down then Press Tab then Type Hello"
    await session()
    precondition(attempts.isEmpty && a.proposal?.action == "scroll")
    await session(true)
    precondition(attempts == ["scroll", "key"] && a.proposal?.text == "Hello")
    await session(true)
    precondition(attempts == ["scroll", "key", "type"] && !a.workLocked)
    a.goal = "Scroll up then Scroll up"
    await session()
    a.postOverride = { _ in pid += 1 }
    await session(true)
    precondition(a.status.contains("App changed") && a.steps == 1)
    a.postOverride = { _ in }
    await session()
    await session(true)
    precondition(a.status.contains("No visible change") && a.steps == 1)
    a.postOverride = { _ in a.cancelRequest() }
    await session()
    await session(true)
    precondition(a.status.contains("cancelled") && !a.workLocked)
    a.settleNS = 1_000_000
    a.postOverride = { _ in }
    a.navigation = false
    var frames = ["old", "old", "old", "transition", "ready", "ready"]
    a.captureOverride = { Data(frames.removeFirst().utf8) }
    await session()
    await session(true)
    precondition(
      frames.isEmpty && a.lastImage == Data("ready".utf8) && a.proposal?.action == "scroll")
    a.proposal = nil
    a.quickVoice = true
    a.navigation = true
    a.settleNS = 0
    a.expectedPID = pid
    a.captureOverride = { Data("quick-\(attempts.count)".utf8) }
    a.postOverride = { attempts.append($0.action) }
    a.goal = "Scroll down"
    await session()
    precondition(a.steps == 1 && attempts.last == "scroll")
    let before = attempts.count
    a.goal = "Type hello"
    await session()
    precondition(a.proposal?.text == "hello" && attempts.count == before)
    a.proposal = nil
    a.goal = "Press Enter"
    await session()
    precondition(a.proposal?.key == "enter" && attempts.count == before)
    a.proposal = nil
    a.expectedPID = pid + 1
    a.goal = "Scroll up"
    await session()
    precondition(attempts.count == before && a.status.contains("active app changed"))
    a.quickVoice = false
    a.expectedPID = nil
    let sample = NIM.sample()
    a.captureOverride = { sample }
    a.goal = "Find CONTINUE"
    await session()
    precondition(a.highlight?.contains(CGPoint(x: 455, y: 290)) == true && a.proposal == nil)
    a.goal = "Find missing"
    await session()
    precondition(a.highlight == nil && a.proposal?.action == "scroll")
    print(
      "Workflow tests passed: plan validation, navigation scope, manual typing, interruption, focus, stale frames and Find"
    )
  }
}
