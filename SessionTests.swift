import AppKit

@main struct SessionTests {
  @MainActor static func main() async throws {
    let a = Assistant(bounds: CGRect(x: 0, y: 0, width: 800, height: 600))
    a.keyProvider = { "test" }
    a.hideUI = {}
    a.showUI = {}
    a.pauseNS = 0
    a.settleNS = 0
    a.screenAllowed = { true }
    a.accessibilityAllowed = { true }
    var pid: pid_t = 1
    a.frontPID = { pid }
    a.goal = "Find the footer"
    var frame = 0
    a.captureOverride = { Data("frame-\(frame)".utf8) }
    var posts = 0
    a.postOverride = { _ in
      posts += 1
      frame += 1
    }
    var action = "scroll"
    var calls = 0
    a.transport = { request in
      calls += 1
      precondition(request.url?.host == "integrate.api.nvidia.com")
      precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer test")
      let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
      precondition(body["model"] as? String == NIM.model)
      let raw = "{\"action\":\"\(action)\",\"reason\":\"test\",\"x\":22,\"y\":42,\"dy\":-240}"
      let data = try JSONSerialization.data(withJSONObject: [
        "choices": [["message": ["content": "```json\n" + raw + "\n```"]]]
      ])
      return (
        data,
        HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
      )
    }
    a.autoScroll = true
    a.limit = 2
    a.startRequest()
    await a.requestTask?.value
    precondition(posts == 2 && calls == 2 && !a.workLocked && !a.hidden)
    action = "click"
    a.startRequest()
    await a.requestTask?.value
    precondition(posts == 2 && a.proposal != nil)
    pid = 2
    a.startRequest(approved: true)
    await a.requestTask?.value
    precondition(posts == 2 && a.status.contains("Focus"))
    a.startRequest()
    await a.requestTask?.value
    a.postOverride = { _ in posts += 1 }
    a.startRequest(approved: true)
    await a.requestTask?.value
    precondition(posts == 3 && a.status.contains("No visible change"))
    action = "done"
    a.startRequest()
    await a.requestTask?.value
    precondition(a.status == "test" && !a.workLocked)
    for code in [403, 429, 500, 200] {
      a.transport = { request in
        (
          Data("{}".utf8),
          HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: nil, headerFields: nil)!
        )
      }
      a.startRequest()
      await a.requestTask?.value
      precondition(!a.workLocked && posts == 3)
      if code == 200 {
        precondition(a.status.contains("Invalid model response"))
      } else {
        precondition(a.status == NIM.failure(code))
      }
    }
    a.localOnly = true
    a.keyProvider = { fatalError("Local mode requested a key") }
    a.transport = { _ in fatalError("Local mode used the network") }
    a.goal = "Scroll down"
    a.startRequest()
    await a.requestTask?.value
    precondition(a.proposal?.dy == -420 && posts == 3)
    a.startRequest(approved: true)
    await a.requestTask?.value
    precondition(posts == 4 && !a.workLocked)
    a.goal = "Press Tab"
    a.startRequest()
    await a.requestTask?.value
    precondition(a.proposal?.key == "tab")
    let sample = NIM.sample()
    let target = await Local.command(
      "Click Continue", image: sample, size: CGSize(width: 640, height: 400))
    precondition(
      (380...540).contains(target?.x ?? -1) && (260...320).contains(target?.y ?? -1),
      "OCR missed sample button")
    print("Local tests passed: no key, no transport, OCR coordinates, press and scroll")
    print(
      "Session tests passed: NIM payload, step limit, manual review, focus, unchanged frame and completion"
    )
  }
}
