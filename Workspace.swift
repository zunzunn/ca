import AVFoundation
import ApplicationServices
import SwiftUI

struct Workspace: View {
  @ObservedObject private var friday = Friday.shared
  @ObservedObject var assistant: Assistant
  @StateObject private var voice = Voice()
  @State private var key = ""
  @State private var testing = false
  @State private var result = ""
  @State private var settings = false
  @State private var talk = false
  @State private var speaker = AVSpeechSynthesizer()
  @Environment(\.scenePhase) var phase
  var body: some View {
    VStack(spacing: 0) {
      HStack {
        Image(systemName: "waveform.circle.fill").font(.title).foregroundStyle(.teal)
        Text("Friday").font(.title2.bold())
        Spacer()
        Button {
          friday.toggle()
        } label: {
          Label("⌃ ,", systemImage: "mic.fill")
        }.help("Talk to Friday")
        Text(assistant.latency).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        Button {
          settings.toggle()
        } label: {
          Label("Settings", systemImage: "gearshape")
        }
        .disabled(assistant.workLocked || voice.active)
      }
      .padding()
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          HStack {
            Text("What would you like to do?").font(.headline)
            Spacer()
            Button {
              voice.toggle(assistant)
            } label: {
              Label(
                voice.active ? "Stop dictation" : "Dictate",
                systemImage: voice.active ? "stop.fill" : "mic")
            }.disabled(assistant.workLocked)
          }
          TextEditor(text: $assistant.goal).font(.body).frame(height: 68).padding(8)
            .scrollContentBackground(.hidden).background(
              .background, in: RoundedRectangle(cornerRadius: 10)
            ).disabled(assistant.workLocked || voice.active)
          if assistant.shortcutError {
            Text("Control–comma is already in use. Use the mic above.").foregroundStyle(.orange)
          }
          Picker(
            "Mode",
            selection: Binding(
              get: { assistant.localOnly ? 2 : (assistant.onDevice ? 0 : 1) },
              set: { mode in
                assistant.localOnly = mode == 2
                assistant.onDevice = mode == 0
              })
          ) {
            Text("Friday · On device").tag(0)
            Text("NVIDIA vision").tag(1)
            Text("Local commands").tag(2)
          }.pickerStyle(.segmented).disabled(assistant.workLocked || voice.active)
          if assistant.localOnly {
            Text(
              "One command per line. Try “Press Tab then Type Hello” or “Find pricing”. Find scans up to five scrolls and must come last."
            ).font(.caption)
            Toggle("Continue scrolling and navigating after approval", isOn: $assistant.navigation)
              .disabled(assistant.workLocked)
            if assistant.navigation {
              Text(
                "After approval, Scroll, Find, Tab, Home, End and Page Up/Down can continue in the same app. Other steps pause for review."
              ).font(.caption).foregroundStyle(.secondary)
            }
            if !assistant.plan.isEmpty {
              VStack(alignment: .leading, spacing: 6) {
                ForEach(assistant.plan.indices, id: \.self) { i in
                  HStack {
                    Image(
                      systemName: i < assistant.index
                        ? "checkmark.circle.fill"
                        : i == assistant.index ? "arrow.right.circle.fill" : "circle"
                    )
                    .foregroundStyle(i <= assistant.index ? Color.teal : Color.secondary)
                    Text(verbatim: assistant.plan[i]).font(.callout)
                  }
                }
              }
            }
          } else {
            HStack {
              Toggle("Recheck after actions", isOn: $assistant.followUp)
              Toggle("Auto-scroll", isOn: $assistant.autoScroll).disabled(!assistant.followUp)
              Spacer()
              Stepper("Limit  \(assistant.limit)", value: $assistant.limit, in: 1...20)
            }.disabled(assistant.workLocked)
            Text(
              assistant.onDevice
                ? "Qwen3-VL 2B · " + friday.modelStatus
                  + " · Screenshots stay on this Mac. Press Control–comma to talk."
                : "Each step sends your goal, selected display and recent action labels to NVIDIA. Hide private content first. Only scrolling can run automatically."
            ).font(.caption).foregroundStyle(.secondary)
          }
          HStack {
            Image(systemName: "waveform.path.ecg").foregroundStyle(.teal)
            Text(assistant.status).textSelection(.enabled)
            Spacer()
            Text(
              assistant.localOnly
                ? "\(assistant.steps) actions" : "\(assistant.steps) / \(assistant.limit)"
            ).monospacedDigit()
          }.padding(12).background(.teal.opacity(0.09), in: RoundedRectangle(cornerRadius: 10))
          if let p = assistant.proposal {
            Text(p.action.capitalized).font(.headline)
            Text(p.reason).textSelection(.enabled)
            if let value = p.text {
              Text(verbatim: value).font(.body.monospaced()).textSelection(.enabled).padding()
                .background(.background)
            }
            if let value = p.key { Text("Key  " + value) }
            if let x = p.endX, let y = p.endY { Text("Drag to  " + String(x) + ", " + String(y)) }
            if let dy = p.dy { Text("Scroll  \(dy) px (positive up)") }
            if let x = p.x, let y = p.y {
              Text("Target  \(String(x)), \(String(y))").monospacedDigit()
            }
          }
          if let image = assistant.preview {
            Image(nsImage: image).resizable().scaledToFit().overlay {
              GeometryReader { geo in
                if let r = assistant.highlight {
                  let sx = geo.size.width / assistant.bounds.width
                  let sy = geo.size.height / assistant.bounds.height
                  RoundedRectangle(cornerRadius: 4).fill(.yellow.opacity(0.35)).overlay(
                    RoundedRectangle(cornerRadius: 4).stroke(.orange, lineWidth: 2)
                  )
                  .frame(width: r.width * sx + 8, height: r.height * sy + 6).position(
                    x: r.midX * sx, y: r.midY * sy)
                }
                if let p = assistant.proposal,
                  ["click", "move", "right_click", "double_click", "scroll", "drag"].contains(
                    p.action), !assistant.busy
                {
                  Color.clear.contentShape(Rectangle()).onTapGesture { point in
                    guard assistant.requestTask == nil else { return }
                    assistant.proposal?.x = point.x / geo.size.width * assistant.bounds.width
                    assistant.proposal?.y = point.y / geo.size.height * assistant.bounds.height
                    assistant.status = "Target adjusted. Check the marker before approving."
                  }
                }
                if let p = assistant.proposal, let x = p.x, let y = p.y,
                  x.isFinite && y.isFinite && x >= 0 && y >= 0 && x < assistant.bounds.width
                    && y < assistant.bounds.height
                {
                  Circle().stroke(.red, lineWidth: 3).background(.white.opacity(0.35), in: Circle())
                    .allowsHitTesting(false).frame(width: 22, height: 22).position(
                      x: geo.size.width * x / assistant.bounds.width,
                      y: geo.size.height * y / assistant.bounds.height)
                }
              }
            }.frame(maxHeight: 280)
            if assistant.proposal?.x != nil {
              Text("Click the preview to adjust the target.").font(.caption)
            }
          }
          if !assistant.history.isEmpty {
            Text("Attempts  " + assistant.history.joined(separator: " → ")).font(.caption)
          }
          Divider()
          Group {
            DisclosureGroup("Tasks") {
              Button("Queue current goal") { assistant.queueGoal() }
              ScrollView {
                VStack(alignment: .leading) {
                  ForEach(assistant.work) { item in
                    HStack {
                      Text("\(item.state.rawValue): \(item.goal)").lineLimit(1)
                      Spacer()
                      if item.state == .queued {
                        Button("Activate") { assistant.activateWork(item.id) }
                      }
                      if item.state == .active {
                        Button("Pause") { assistant.pauseWork(item.id) }
                        Button("Mark done") { assistant.finishWork(item.id) }
                      } else {
                        Button("Remove") { assistant.removeWork(item.id) }
                      }
                    }
                  }
                }
              }.frame(maxHeight: 120)
            }.disabled(assistant.workLocked)
            HStack {
              Button("Save list…") { assistant.saveTasks() }.disabled(assistant.work.isEmpty)
              Button("Load list…") { assistant.loadTasks() }.disabled(!assistant.work.isEmpty)
              Text("Plain-text JSON · no autosave").font(.caption).foregroundStyle(.secondary)
            }
          }.disabled(assistant.workLocked || voice.active)
        }.padding(20)
      }
      Divider()
      HStack {
        if assistant.requestTask != nil {
          Button("Stop") { assistant.cancelRequest() }.keyboardShortcut(.cancelAction)
        } else if assistant.proposal != nil {
          Button("Discard") {
            assistant.proposal = nil
            assistant.status = "Discarded. Edit the goal or try again."
          }
          Spacer()
          Button("Approve and execute") { assistant.startRequest(approved: true) }.buttonStyle(
            .borderedProminent)
        } else {
          Button("Clear session") {
            assistant.goal =
              assistant.work.contains(where: { $0.state == .active }) ? assistant.goal : ""
            assistant.history = []
            assistant.preview = nil
            assistant.lastImage = nil
            assistant.plan = []
            assistant.highlight = nil
            assistant.steps = 0
            assistant.status = "Session cleared."
          }.disabled(voice.active)
          Spacer()
          Button("Start session") { assistant.startRequest() }.keyboardShortcut(
            .return, modifiers: .command
          ).buttonStyle(.borderedProminent).disabled(
            voice.active || assistant.goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }.padding()
    }.frame(minWidth: 590, idealWidth: 650, minHeight: 540, idealHeight: 750)
      .disabled(friday.visible)
      .sheet(isPresented: $settings) { preferences }
      .onAppear { friday.install(assistant, voice: voice) }
      .onDisappear {
        voice.stop()
        speaker.stopSpeaking(at: .immediate)
        assistant.cancelRequest()
      }
      .onChange(of: phase) { _, next in if next == .background && voice.active { voice.stop() } }
      .onChange(of: assistant.requestTask != nil) { _, running in
        if talk && !voice.active && !running {
          speaker.stopSpeaking(at: .immediate)
          speaker.speak(AVSpeechUtterance(string: assistant.proposal?.reason ?? assistant.status))
        }
      }
  }
  var preferences: some View {
    VStack(alignment: .leading, spacing: 15) {
      Text("NVIDIA NIM").font(.title2.bold())
      Link("Get an API key ↗", destination: URL(string: "https://build.nvidia.com/")!)
      SecureField("NVIDIA API key", text: $key)
      HStack {
        Button("Save to Keychain") {
          let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
          assistant.status =
            Credentials.save(value) ? "Key saved in Keychain." : "Could not save the key."
          key = ""
          settings = false
        }.disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        Button("Remove saved key") {
          assistant.status =
            Credentials.save(nil) ? "Keychain entry removed." : "Could not remove the saved key."
          settings = false
        }
      }
      Text("Vision model").font(.headline)
      TextField("Model ID", text: $assistant.model)
      Button("Restore Nemotron default") { assistant.model = NIM.model }
      Button(testing ? "Checking…" : "Test vision with a sample image") {
        let entered = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let secret = entered.isEmpty ? Credentials.read() : entered else {
          result = "Enter a key first."
          return
        }
        testing = true
        Task {
          result = await NIM.probe(key: secret, model: assistant.model).1
          testing = false
        }
      }.disabled(testing)
      if !result.isEmpty { Text(result).font(.caption) }
      Text(
        "Requests go to integrate.api.nvidia.com. Usage limits and charges may apply. NVIDIA_API_KEY is used when no Keychain entry is available."
      ).font(.caption)
      Divider()
      Picker("Display", selection: $assistant.displayID) {
        ForEach(NSScreen.screens, id: \.self) { screen in
          Text(screen.localizedName).tag(
            (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?
              .uint32Value ?? 0)
        }
      }.onChange(of: assistant.displayID) { _, next in
        assistant.bounds = CGDisplayBounds(next)
        assistant.lastImage = nil
        assistant.preview = nil
        assistant.history = []
      }
      Text("Mac permissions").font(.headline)
      HStack {
        Button("Screen Recording") { _ = CGRequestScreenCaptureAccess() }
        Button("Accessibility") {
          _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        }
      }
      Text(
        "Restart after granting access. Control–comma starts or stops Friday voice. Press a key or click during a request to interrupt it."
      ).font(.caption)
      Toggle("Read status and proposals aloud", isOn: $talk)
      HStack {
        Spacer()
        Button("Done") { settings = false }.keyboardShortcut(.defaultAction)
      }
    }.padding(24).frame(width: 475).onDisappear {
      key = ""
      result = ""
      UserDefaults.standard.set(assistant.model, forKey: "visionModel")
    }
  }
}
