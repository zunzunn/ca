import AppKit
import Foundation

@main struct FlowTests {
  @MainActor static func main() async {
    let assistant = Assistant(bounds: CGRect(x: 0, y: 0, width: 1280, height: 800))
    assistant.goal = "Test a disposable target"
    assistant.keyProvider = { "fake-test-key" }
    assistant.screenAllowed = { true }
    assistant.accessibilityAllowed = { true }
    assistant.hideUI = {}
    assistant.showUI = {}
    assistant.pauseNS = 0
    let image = Data("fake-screen".utf8)
    assistant.captureOverride = { image }
    var posted: [String] = []
    assistant.postOverride = { posted.append($0.action) }
    let proposal = Proposal(
      action: "click", reason: "test", x: 10, y: 20, text: nil, key: nil, dy: nil)
    let content = String(data: try! JSONEncoder().encode(proposal), encoding: .utf8)!
    let responseBody = try! JSONSerialization.data(withJSONObject: [
      "choices": [["message": ["content": content]]]
    ])
    var requests = 0
    assistant.transport = { request in
      requests += 1
      precondition(request.httpMethod == "POST")
      precondition(request.httpBody != nil)
      return (
        responseBody,
        HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
      )
    }
    await assistant.ask()
    precondition(
      requests == 1 && assistant.proposal?.action == "click" && posted.isEmpty && !assistant.busy)
    await assistant.run()
    precondition(posted == ["click"] && assistant.proposal == nil && assistant.history == ["click"])
    assistant.proposal = proposal
    assistant.lastImage = image
    assistant.captureOverride = { Data("changed".utf8) }
    await assistant.run()
    precondition(
      posted == ["click"] && assistant.proposal == nil
        && assistant.status.contains("Screen changed"))
    assistant.proposal = proposal
    assistant.captureOverride = { nil }
    await assistant.run()
    precondition(posted == ["click"] && assistant.proposal == nil)
    assistant.proposal = proposal
    assistant.accessibilityAllowed = { false }
    await assistant.run()
    precondition(
      posted == ["click"] && assistant.proposal != nil && assistant.status.contains("Accessibility")
    )
    assistant.proposal = nil
    assistant.accessibilityAllowed = { true }
    assistant.captureOverride = { image }
    var entered = false
    assistant.transport = { request in
      entered = true
      try await Task.sleep(nanoseconds: 10_000_000_000)
      return (
        responseBody,
        HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
      )
    }
    assistant.startRequest()
    let pending = assistant.requestTask!
    while !entered { await Task.yield() }
    assistant.cancelRequest()
    await pending.value
    precondition(
      assistant.proposal == nil && !assistant.busy && assistant.status == "Request cancelled."
        && posted == ["click"])
    var captures = 0
    assistant.pauseNS = 10_000_000_000
    assistant.captureOverride = {
      captures += 1
      return image
    }
    assistant.startRequest()
    let beforeCapture = assistant.requestTask!
    while !assistant.busy { await Task.yield() }
    assistant.cancelRequest()
    await beforeCapture.value
    precondition(captures == 0 && !assistant.busy && assistant.status == "Request cancelled.")
    let queue = Assistant()
    queue.goal = "First"
    queue.queueGoal()
    let first = queue.work[0].id
    queue.goal = "Second"
    queue.queueGoal()
    let second = queue.work[1].id
    queue.recordAttempt("click")
    queue.activateWork(first)
    precondition(queue.goal == "First" && queue.work[0].state == .active && queue.history.isEmpty)
    queue.lastImage = image
    queue.goal = "First revised"
    precondition(queue.work[0].goal == "First revised" && queue.lastImage == nil)
    queue.activateWork(second)
    precondition(
      queue.goal == "Second" && queue.work[0].state == .queued && queue.work[1].state == .active)
    queue.proposal = proposal
    queue.activateWork(first)
    queue.finishWork(second)
    queue.removeWork(first)
    precondition(queue.work.count == 2 && queue.work[1].state == .active)
    queue.proposal = nil
    queue.finishWork(second)
    precondition(queue.work[1].state == .done && queue.goal.isEmpty)
    queue.removeWork(second)
    precondition(queue.work.count == 1)
    queue.activateWork(first)
    queue.pauseWork(first)
    precondition(queue.work[0].state == .queued && queue.goal.isEmpty)
    queue.activateWork(first)
    precondition(queue.goal == "First revised" && queue.work[0].state == .active)
    print(
      "Fake flow tests passed: review, posting, stale/capture failure, permission and in-flight cancellation"
    )
  }
}
