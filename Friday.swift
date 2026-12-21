import Carbon.HIToolbox
import SwiftUI

@MainActor final class Friday: ObservableObject {
  static let shared = Friday()
  let agent = Assistant()
  let mic = Voice()
  weak var main: Assistant?
  weak var editorMic: Voice?
  private var hotkey: EventHotKeyRef?
  private var handler: EventHandlerRef?
  private var panel: NSPanel?
  private var generation = UUID()
  @Published var visible = false
  @Published var expanded = false
  @Published var modelStatus = "Warming up"
  private var lastPress = Date.distantPast
  func install(_ assistant: Assistant, voice: Voice) {
    main = assistant
    editorMic = voice
    if panel == nil || !configured { assistant.onDevice = true }
    configured = true
    prepare()
    assistant.shortcutError = registrationFailed
  }
  private var registrationFailed = false
  private var configured = false
  func prepare() {
    guard panel == nil else { return }
    let p = NSPanel(
      contentRect: NSRect(x: 0, y: 0, width: 490, height: 100),
      styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    p.backgroundColor = .clear
    p.isOpaque = false
    p.hasShadow = false
    p.level = .statusBar
    p.hidesOnDeactivate = false
    p.canHide = false
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    p.contentView = NSHostingView(rootView: FridayBar(friday: self, agent: agent, mic: mic))
    p.contentView?.layoutSubtreeIfNeeded()
    panel = p
    agent.controls.voicePanel = p
    agent.onDevice = true
    agent.quickVoice = true
    agent.navigation = true
    agent.followUp = false
    agent.hideUI = { if NSApp.isActive { NSApp.hide(nil) } }
    agent.showUI = {}
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    let installed = InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, _ in
        var id = EventHotKeyID()
        guard let event,
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
            MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr, id.signature == 0x4652_4459
        else { return OSStatus(eventNotHandledErr) }
        Task { @MainActor in Friday.shared.toggle() }
        return noErr
      }, 1, &spec, nil, &handler)
    let result = RegisterEventHotKey(
      UInt32(kVK_ANSI_Comma), UInt32(controlKey), EventHotKeyID(signature: 0x4652_4459, id: 1),
      GetApplicationEventTarget(), 0, &hotkey)
    registrationFailed = installed != noErr || result != noErr
    Task {
      do {
        try await Brain.shared.warm()
        modelStatus = "Ready"
      } catch { modelStatus = "Check Ollama" }
    }
  }

  func resize(_ large: Bool) {
    guard let panel,
      let screen = NSScreen.screens.first(where: {
        ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
          == agent.displayID
      }) ?? NSScreen.main
    else { return }
    let height: CGFloat = large ? 392 : 106
    let frame = screen.visibleFrame
    panel.setFrame(
      NSRect(x: frame.midX - 245, y: frame.maxY - height, width: 490, height: height), display: true
    )
    expanded = large
  }

  func toggle() {
    guard Date().timeIntervalSince(lastPress) > 0.25 else { return }
    lastPress = Date()
    if visible {
      close()
      return
    }
    if main?.requestTask != nil {
      main?.cancelRequest()
      return
    }
    guard agent.requestTask == nil else { return }

    generation = UUID()
    agent.displayID = main?.displayID ?? CGMainDisplayID()
    agent.bounds = CGDisplayBounds(agent.displayID)
    agent.expectedPID = NSApp.isActive ? nil : agent.frontPID()
    agent.preview = nil
    agent.lastImage = nil
    agent.goal = ""
    agent.proposal = nil
    agent.status = "Starting microphone…"
    agent.steps = 0
    agent.didPost = false
    resize(false)
    panel?.orderFrontRegardless()
    visible = true
    guard editorMic?.active != true, main?.workLocked != true else {
      agent.status = "Finish the current Friday task first."
      return
    }
    let token = generation
    Task { [self] in
      try? await Task.sleep(nanoseconds: 100_000_000)
      guard token == generation, visible else { return }
      mic.toggle(agent) { [weak self] in self?.submit() }
    }
  }

  func submit() {
    mic.stop()
    let command = agent.goal.trimmingCharacters(in: .whitespacesAndNewlines)
    guard visible, !command.isEmpty, !agent.workLocked else { return }
    let lower = command.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " .!?"))
    if lower == "cancel" || lower == "stop" {
      close()
      return
    }
    if let bundle = Self.apps[lower],
      let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
    {
      let token = generation
      agent.status = "Opening " + url.deletingPathExtension().lastPathComponent
      NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) {
        _, error in
        Task { @MainActor in
          guard self.generation == token else { return }
          if error != nil {
            self.agent.status = "Could not open the app."
          } else {
            self.dismissSoon()
          }
        }
      }
      return
    }
    agent.localOnly = Local.Plan(command) != nil
    agent.startRequest()
    observe()
  }
  static let apps = [
    "open safari": "com.apple.Safari", "open notes": "com.apple.Notes",
    "open calculator": "com.apple.calculator", "open calendar": "com.apple.iCal",
    "open finder": "com.apple.finder", "open mail": "com.apple.mail",
    "open music": "com.apple.Music", "open reminders": "com.apple.reminders",
    "open messages": "com.apple.MobileSMS", "open chrome": "com.google.Chrome",
    "open settings": "com.apple.systempreferences",
  ]
  func approve() {
    resize(false)
    agent.startRequest(approved: true)
    observe()
  }
  func observe() {
    let token = generation
    let task = agent.requestTask
    Task {
      await task?.value
      guard generation == token else { return }
      if agent.proposal != nil || agent.highlight != nil || agent.status.count > 78 {
        resize(true)
      } else if agent.didPost && agent.steps > 0 {
        dismissSoon()
      }
    }
  }
  func dismissSoon() {
    let token = generation
    Task {
      try? await Task.sleep(nanoseconds: 1_400_000_000)
      if token == generation { close() }
    }
  }
  func close() {
    mic.stop()
    agent.cancelRequest()
    generation = UUID()
    let token = generation
    visible = false
    Task {
      try? await Task.sleep(nanoseconds: 200_000_000)
      guard token == generation else { return }
      panel?.orderOut(nil)
      agent.goal = ""
      agent.preview = nil
      agent.proposal = nil
      agent.lastImage = nil
    }
  }
}

struct FridayBar: View {
  @ObservedObject var friday: Friday
  @ObservedObject var agent: Assistant
  @ObservedObject var mic: Voice
  @Environment(\.accessibilityReduceMotion) var reduce
  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 13) {
        TimelineView(.animation(minimumInterval: 1 / 45, paused: !mic.active || reduce)) { tick in
          let time = tick.date.timeIntervalSinceReferenceDate
          HStack(spacing: 3) {
            ForEach(0..<7, id: \.self) { i in
              let phase = time * 7 + Double(i) * 1.4
              let height = mic.active ? 7 + 18 * abs(sin(phase)) : Double(7 + (3 - abs(i - 3)) * 5)
              Capsule().fill(
                LinearGradient(
                  colors: [.mint, .cyan, .indigo], startPoint: .top, endPoint: .bottom)
              ).frame(width: 3, height: CGFloat(height))
            }
          }
        }.frame(width: 42, height: 40)
        VStack(alignment: .leading, spacing: 4) {
          Text("FRIDAY").font(.system(size: 10, weight: .bold)).tracking(2).foregroundStyle(.mint)
          Text(mic.active && !agent.goal.isEmpty ? agent.goal : agent.status)
            .font(.system(size: 14, weight: .medium)).lineLimit(
              friday.expanded && agent.proposal == nil ? 10 : 2
            ).frame(maxWidth: .infinity, alignment: .leading)
        }
        if mic.active && !agent.goal.isEmpty {
          Button {
            friday.submit()
          } label: {
            Image(systemName: "arrow.up.circle.fill").font(.title2)
          }.help("Run instruction")
        }
        Button {
          friday.close()
        } label: {
          Image(systemName: "xmark").font(.system(size: 12, weight: .bold)).frame(
            width: 27, height: 27
          ).background(.white.opacity(0.12), in: Circle())
        }.help("Stop Friday")
      }
      if friday.expanded {
        if let p = agent.proposal {
          Text(
            [p.action, p.key, p.text, p.dy.map(String.init)].compactMap { $0 }.joined(
              separator: "  ")
          ).font(.headline).lineLimit(2)
        }
        if let image = agent.preview, agent.proposal != nil || agent.highlight != nil {
          Image(nsImage: image).resizable().scaledToFit().overlay {
            GeometryReader { geo in
              let sx = geo.size.width / agent.bounds.width
              let sy = geo.size.height / agent.bounds.height
              if let rect = agent.highlight {
                Rectangle().stroke(.yellow, lineWidth: 2).frame(
                  width: rect.width * sx, height: rect.height * sy
                ).position(x: rect.midX * sx, y: rect.midY * sy)
              }
              if let x = agent.proposal?.x, let y = agent.proposal?.y, x >= 0, y >= 0,
                x < agent.bounds.width, y < agent.bounds.height
              {
                Circle().stroke(.red, lineWidth: 3).frame(width: 18, height: 18).position(
                  x: x * sx, y: y * sy)
              }
            }
          }.frame(maxHeight: 175)
        }
        if let p = agent.proposal {
          if (p.text?.count ?? 0) <= 60 && p.action != "drag" {
            Button("Approve step") { friday.approve() }.buttonStyle(.borderedProminent).tint(
              .indigo)
          } else {
            Text("Use the main window for long text or dragging.").font(.caption)
          }
        }
      }
    }.buttonStyle(.plain).foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 15)
      .background(
        LinearGradient(
          colors: [
            Color(red: 0.09, green: 0.1, blue: 0.16), Color(red: 0.025, green: 0.03, blue: 0.06),
          ], startPoint: .topLeading, endPoint: .bottomTrailing),
        in: RoundedRectangle(cornerRadius: 30, style: .continuous)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 30).stroke(
          LinearGradient(
            colors: [.mint.opacity(0.7), .white.opacity(0.15), .indigo], startPoint: .topLeading,
            endPoint: .bottomTrailing), lineWidth: 1)
      )
      .shadow(color: .black.opacity(0.32), radius: 9, y: 5)
      .scaleEffect(friday.visible || reduce ? 1 : 0.52, anchor: .top)
      .offset(y: friday.visible || reduce ? 0 : -42)
      .opacity(friday.visible ? 1 : 0)
      .animation(
        reduce ? .linear(duration: 0.12) : .spring(duration: 0.32, bounce: 0.18),
        value: friday.visible
      )
      .padding(.horizontal, 15).padding(.top, 6).frame(maxHeight: .infinity, alignment: .top)
  }
}
