import AppKit

// Exercises the actual nonactivating panel without opening the microphone or sending events.
@main struct PanelTests {
  @MainActor static func main() async {
    _ = NSApplication.shared
    let host = Assistant()
    host.busy = true
    let friday = Friday.shared
    let voice = Voice()
    friday.install(host, voice: voice)
    guard !host.shortcutError else {
      print("Control-comma unavailable. Quit any running Friday first.")
      exit(1)
    }
    let start = ContinuousClock.now
    friday.toggle()
    guard let panel = friday.agent.controls.voicePanel, panel.isVisible, !panel.isKeyWindow,
      !friday.mic.active
    else { exit(1) }
    print("Control-comma registered. Panel ordered front in", start.duration(to: .now))
    try? await Task.sleep(nanoseconds: 400_000_000)
    friday.toggle()
    try? await Task.sleep(nanoseconds: 350_000_000)
    precondition(!panel.isVisible && !friday.visible)
    print("Panel closed without activating voice.")
  }
}
