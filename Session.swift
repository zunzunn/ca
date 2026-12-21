import ScreenCaptureKit
import SwiftUI

@MainActor final class SessionControls {
  var panel: NSPanel?
  var monitor: Any?
  var shortcut: Any?
  func install(_ assistant: Assistant) {
    guard shortcut == nil else { return }
    shortcut = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak assistant] event in
      guard event.keyCode == 49,
        event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.option], !event.isARepeat
      else { return }
      Task { @MainActor in
        guard let assistant else { return }
        if assistant.requestTask != nil {
          assistant.cancelRequest()
        } else {
          NSApp.unhide(nil)
          NSApp.activate(ignoringOtherApps: true)
          NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil)
        }
      }
    }
  }
  func begin(_ assistant: Assistant) {
    let hud = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 260, height: 46),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    hud.isOpaque = false
    hud.backgroundColor = .clear
    hud.level = .floating
    hud.hidesOnDeactivate = false
    hud.canHide = false
    hud.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    hud.contentView = NSHostingView(rootView: StopBar(assistant: assistant))
    let screen = NSScreen.screens.first {
      ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
        == assistant.displayID
    }
    if let frame = (screen ?? NSScreen.screens.first)?.visibleFrame {
      hud.setFrameOrigin(NSPoint(x: frame.midX - 130, y: frame.maxY - 54))
    }
    hud.orderFrontRegardless()
    panel = hud
    // Ignore events tagged by our own dispatcher. Any other key or mouse press yields control.
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [
      .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel,
    ]) { [weak assistant] event in
      guard event.cgEvent?.getIntegerValueField(.eventSourceUserData) != 879321 else { return }
      Task { @MainActor in assistant?.cancelRequest() }
    }
  }
  func end() {
    if let monitor { NSEvent.removeMonitor(monitor) }
    monitor = nil
    panel?.orderOut(nil)
    panel = nil
  }
}

struct StopBar: View {
  @ObservedObject var assistant: Assistant
  var body: some View {
    HStack {
      Image(systemName: "viewfinder")
      Text(assistant.status).lineLimit(1).font(.caption)
      Spacer()
      Button("Stop") { assistant.cancelRequest() }.tint(.red).buttonStyle(.borderedProminent)
    }.padding(8).frame(width: 260, height: 46).background(.regularMaterial, in: Capsule())
  }
}

extension Assistant {
  func startRequest(approved: Bool = false) {
    guard !busy, requestTask == nil, approved == (proposal != nil) else { return }
    if !approved {
      steps = 0
      highlight = nil
      index = 0
      searches = 0
      if localOnly {
        guard let parsed = Local.Plan(goal) else {
          status =
            "Use up to 12 commands, one per line. Put Find last. Check spelling before starting."
          return
        }
        plan = parsed.commands
      }
    }
    requestTask = Task {
      let live = captureOverride == nil
      if live { controls.begin(self) }
      defer {
        if live { controls.end() }
        if hidden {
          showUI()
          hidden = false
        }
        if Task.isCancelled {
          proposal = nil
          status = "Request cancelled."
        }
        requestTask = nil
      }
      var execute = approved
      while !Task.isCancelled {
        if execute {
          let prior = lastImage
          let action = proposal?.action
          await run()
          guard didPost, !Task.isCancelled else { return }
          steps += 1
          if localOnly {
            if finding {
              searches += 1
            } else {
              index += 1
              guard index < plan.count else {
                status = "Finished " + String(plan.count) + " local command(s). Check the result."
                return
              }
            }
            status = "Checking the next screen…"
          } else if !followUp || steps >= limit {
            if steps >= limit { status = "Step limit reached. Inspect the result." }
            return
          }
          guard !Task.isCancelled else { return }
          await ask(previous: prior, previousAction: action)
        } else {
          await ask()
        }
        guard let next = proposal, !Task.isCancelled else { return }
        if next.action == "done" || next.action == "blocked" {
          status = next.reason
          proposal = nil
          return
        }
        if localOnly {
          // The first preview is always reviewed. Subsequent navigation is limited to this plan.
          guard approved, navigation, Local.isNavigation(next) else { return }
        } else if !followUp || !autoScroll || next.action != "scroll" || steps >= limit {
          return
        }
        execute = true
      }
    }
  }
  func conceal() async {
    if !hidden {
      hideUI()
      hidden = true
      if captureOverride != nil {
        try? await Task.sleep(nanoseconds: pauseNS)
      } else {
        // ScreenCaptureKit excludes our windows. Only wait until focus has actually moved.
        for _ in 0..<30 {
          guard !Task.isCancelled else { return }
          if let pid = frontPID(), pid != ProcessInfo.processInfo.processIdentifier { break }
          try? await Task.sleep(nanoseconds: 20_000_000)
        }
      }
    }
  }
  func revealIfStandalone() {
    if requestTask == nil && hidden {
      showUI()
      hidden = false
    }
  }
  func dispatch(_ event: CGEvent?) {
    event?.setIntegerValueField(.eventSourceUserData, value: 879321)
    event?.post(tap: .cghidEventTap)
  }
}

extension Assistant {
  func overlapsStop(_ x: Double?, _ y: Double?) -> Bool {
    guard let panel = controls.panel, let x, let y else { return false }
    // AppKit uses a bottom-left origin, Quartz a top-left origin on the primary display.
    return panel.frame.contains(
      NSPoint(x: bounds.minX + x, y: CGDisplayBounds(CGMainDisplayID()).height - bounds.minY - y))
  }

  func mouse(_ p: Proposal) async -> Bool {
    guard let x = p.x, let y = p.y else { return false }
    var point = CGPoint(x: bounds.minX + x, y: bounds.minY + y)
    let right = p.action == "right_click"
    func event(_ kind: CGEventType, count: Int64 = 1) -> CGEvent? {
      let e = CGEvent(
        mouseEventSource: nil, mouseType: kind, mouseCursorPosition: point,
        mouseButton: right ? .right : .left)
      e?.setIntegerValueField(.mouseEventClickState, value: count)
      return e
    }
    dispatch(event(.mouseMoved))
    if p.action == "move" { return true }
    if p.action == "drag", let endX = p.endX, let endY = p.endY {
      guard let down = event(.leftMouseDown), let up = event(.leftMouseUp) else { return false }
      dispatch(down)
      // Always release at the last dispatched position, including cancellation mid-drag.
      defer {
        up.location = point
        dispatch(up)
      }
      for step in 1...24 {
        try? await Task.sleep(nanoseconds: 10_000_000)
        guard !Task.isCancelled, frontPID() == targetPID else { return false }
        let t = Double(step) / 24
        point = CGPoint(x: bounds.minX + x + (endX - x) * t, y: bounds.minY + y + (endY - y) * t)
        dispatch(event(.leftMouseDragged))
      }
      return true
    }
    for count in 1...(p.action == "double_click" ? 2 : 1) {
      guard !Task.isCancelled,
        let down = event(right ? .rightMouseDown : .leftMouseDown, count: Int64(count)),
        let up = event(right ? .rightMouseUp : .leftMouseUp, count: Int64(count))
      else { return false }
      dispatch(down)
      dispatch(up)
    }
    return true
  }
}
