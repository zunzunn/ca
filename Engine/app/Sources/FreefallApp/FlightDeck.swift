import SwiftUI
import AppKit
import FreefallClient
import Combine

/// Kept separate so the cached hosting view never owns its controller.
@MainActor private final class FlightReadout: ObservableObject {
    @Published var goal = ""
    @Published var status = ""
    @Published var submitted = false
    @Published var visible = false
}

/// Owns Friday's original one-utterance shortcut separately from continuous Live.
@MainActor final class FlightDeck {
    let voice = FridayVoice()
    let state: AppState
    private let readout = FlightReadout()
    var goal: String { get { readout.goal } set { if readout.goal != newValue { readout.goal = newValue } } }
    var status: String { get { readout.status } set { readout.status = newValue } }
    var submitted: Bool { get { readout.submitted } set { readout.submitted = newValue } }
    private var panel: NSPanel?
    private var lastPress = Date.distantPast
    private var observations = Set<AnyCancellable>()
    private var dismissal: DispatchWorkItem?
    var workLocked: Bool { state.live || state.listening || state.current != nil || state.overlay.model.confirm != nil }

    init(_ state: AppState) {
        self.state = state
        state.$answer.compactMap { $0 }.receive(on: DispatchQueue.main).sink { [weak self] text in
            guard let self, self.submitted else { return }
            self.status = text
            self.hideLater(9)
        }.store(in: &observations)
        state.$tasks.receive(on: DispatchQueue.main).sink { [weak self] tasks in
            guard let self, self.submitted, let latest = tasks.first(where: { $0.title == self.goal }) else { return }
            if latest.state == "done" || latest.state == "stopped" {
                if self.status == "Working…" { self.status = latest.state == "done" ? "Done" : "Stopped" }
                self.hideLater(self.status == "Done" ? 2 : 8)
            }
        }.store(in: &observations)
    }

    func hideLater(_ seconds: Double) {
        dismissal?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.close(cancel: false) }
        dismissal = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func close(cancel: Bool) {
        dismissal?.cancel()
        voice.stop()
        let stop = submitted && cancel && (state.current != nil || status == "Working…")
        submitted = false
        panel?.orderOut(nil)
        readout.visible = false
        goal = ""
        status = ""
        if stop { state.stop() }
    }

    /// Build and lay out once without ordering the window in or opening audio.
    func prepare() {
        guard panel == nil else { return }
        let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 450, height: 90),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.sharingType = .none
        let host = NSHostingView(rootView: FlightBar(deck: readout, voice: voice) { [weak self] in
            self?.close(cancel: true)
        })
        p.contentView = host
        host.layoutSubtreeIfNeeded()
        panel = p
    }

    func toggle() {
        guard Date().timeIntervalSince(lastPress) > 0.25 else { return }
        lastPress = Date()
        if readout.visible {
            let active = submitted && (state.current != nil || status == "Working…")
            let retry = submitted && !active
            close(cancel: active)
            if !retry { return }
        }
        guard state.onboarded else { NSApp.activate(ignoringOtherApps: true); state.runOnboarding(); return }
        guard state.disclosureAccepted else { state.showDisclosure(); return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let frame = screen.visibleFrame
        prepare()
        guard let p = panel else { return }
        p.setFrameOrigin(NSPoint(x: frame.midX - 225, y: frame.maxY - 91))
        goal = ""
        status = "Listening…"
        readout.visible = true
        p.orderFrontRegardless()
        guard !workLocked else {
            status = state.live ? "Live is on. Say “Friday” before your request." : "Finish the current request first."
            hideLater(3)
            return
        }
        state.session?.stopSpeaking()
        voice.toggle(self) { [weak self] in
            guard let self, self.readout.visible, !self.workLocked, self.state.disclosureAccepted else { return }
            let text = self.goal.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { self.close(cancel: false); return }
            self.goal = text
            self.status = "Working…"
            self.submitted = true
            let draft = self.state.draft
            self.state.ask(text)
            self.state.draft = draft
        }
    }
}

private struct FlightBar: View {
    @ObservedObject var deck: FlightReadout
    @ObservedObject var voice: FridayVoice
    @Environment(\.accessibilityReduceMotion) var reduce
    let close: () -> Void
    @Environment(\.accessibilityReduceTransparency) private var solid
    @ViewBuilder private var backing: some View {
        if solid {
            Capsule().fill(Color(nsColor: .windowBackgroundColor))
        } else if #available(macOS 26.0, *) {
            Color.clear.glassEffect(.regular.tint(.indigo.opacity(0.09)), in: Capsule())
        } else {
            Capsule().fill(.regularMaterial)
        }
    }
    var body: some View {
        HStack(spacing: 12) {
            Group {
                if deck.visible { FlyingPlane() } else { Plane() }
            }.frame(width: 38, height: 38)
                .background(Circle().fill(.indigo.opacity(0.15)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text("Friday").font(.system(size: 14, weight: .semibold))
                    if voice.active {
                        Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: !reduce)
                            .foregroundStyle(Color.indigo)
                    }
                    if deck.submitted && deck.status == "Working…" { ProgressView().controlSize(.small) }
                }
                Text(voice.active && !deck.goal.isEmpty ? deck.goal : deck.status)
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                    .lineLimit(2).truncationMode(.tail)
            }
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                    .frame(width: 28, height: 28).background(.primary.opacity(0.09), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Stop and close Friday")
        }
        .foregroundStyle(.primary).padding(.horizontal, 15)
        .frame(width: 380, height: 62)
        .background { backing }
        .shadow(color: .black.opacity(0.14), radius: 6, y: 3)
        .offset(y: deck.visible || reduce ? 0 : -9)
        .opacity(deck.visible ? 1 : 0)
        .animation(reduce || !deck.visible ? nil : .easeOut(duration: 0.15), value: deck.visible)
        .frame(width: 450, height: 90)
    }
}
