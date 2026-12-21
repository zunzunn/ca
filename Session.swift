import SwiftUI
import ScreenCaptureKit

@MainActor final class SessionControls {
    var panel: NSPanel?
    var monitor: Any?
    var shortcut: Any?
    func install(_ assistant: Assistant) {
        guard shortcut == nil else { return }
        shortcut = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak assistant] event in
            guard event.keyCode == 49, event.modifierFlags.intersection(.deviceIndependentFlagsMask) == [.option], !event.isARepeat else { return }
            Task { @MainActor in
                guard let assistant else { return }
                if assistant.requestTask != nil { assistant.cancelRequest() }
                else { NSApp.unhide(nil); NSApp.activate(ignoringOtherApps:true); NSApp.windows.first(where: { $0.canBecomeMain })?.makeKeyAndOrderFront(nil) }
            }
        }
    }
    func begin(_ assistant: Assistant) {
        let hud = NSPanel(contentRect:NSRect(x:0,y:0,width:260,height:46),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        hud.isOpaque = false
        hud.backgroundColor = .clear
        hud.level = .floating
        hud.hidesOnDeactivate = false
        hud.canHide = false
        hud.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary]
        hud.contentView = NSHostingView(rootView: StopBar(assistant:assistant))
        if let frame = NSScreen.screens.first?.visibleFrame { hud.setFrameOrigin(NSPoint(x:frame.midX-130,y:frame.maxY-54)) }
        hud.orderFrontRegardless()
        panel = hud
        // Ignore events tagged by our own dispatcher. Any other key or mouse press yields control.
        monitor = NSEvent.addGlobalMonitorForEvents(matching:[.keyDown,.leftMouseDown,.rightMouseDown,.otherMouseDown,.scrollWheel]) { [weak assistant] event in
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
            Image(systemName:"viewfinder")
            Text(assistant.status).lineLimit(1).font(.caption)
            Spacer()
            Button("Stop") { assistant.cancelRequest() }.tint(.red).buttonStyle(.borderedProminent)
        }.padding(8).frame(width:260,height:46).background(.regularMaterial,in:Capsule())
    }
}

extension Assistant {
    func startRequest(approved: Bool = false) {
        guard !busy, requestTask == nil, approved == (proposal != nil) else { return }
        if !approved { steps = 0 }
        requestTask = Task {
            let live = captureOverride == nil
            if live { controls.begin(self) }
            defer {
                if live { controls.end() }
                if hidden { showUI(); hidden = false }
                if Task.isCancelled { proposal = nil; status = "Request cancelled." }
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
                    guard followUp, steps < limit else {
                        if steps >= limit { status = "Step limit reached. Inspect the result." }
                        return
                    }
                    try? await Task.sleep(nanoseconds: settleNS)
                    guard !Task.isCancelled else { return }
                    await ask(previous: prior, previousAction: action)
                } else { await ask() }
                guard let next = proposal, !Task.isCancelled else { return }
                if next.action == "done" || next.action == "blocked" {
                    status = next.reason
                    proposal = nil
                    return
                }
                guard followUp, autoScroll, next.action == "scroll", steps < limit else { return }
                execute = true
            }
        }
    }
    func conceal() async {
        if !hidden {
            hideUI()
            hidden = true
            try? await Task.sleep(nanoseconds: pauseNS)
        }
    }
    func revealIfStandalone() {
        if requestTask == nil && hidden { showUI(); hidden = false }
    }
    func dispatch(_ event: CGEvent?) {
        event?.setIntegerValueField(.eventSourceUserData,value:879321)
        event?.post(tap:.cghidEventTap)
    }
}
