import SwiftUI
import AppKit
import FreefallClient
import Combine

/// Owns Friday's original one-utterance shortcut separately from continuous Live.
@MainActor final class FlightDeck: ObservableObject {
    let voice = FridayVoice()
    let state: AppState
    @Published var goal = ""
    @Published var status = ""
    @Published var submitted = false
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
        panel?.contentView = nil
        panel = nil
        if stop { state.stop() }
    }

    func toggle() {
        guard Date().timeIntervalSince(lastPress) > 0.25 else { return }
        lastPress = Date()
        if panel != nil {
            let active = submitted && (state.current != nil || status == "Working…")
            let retry = submitted && !active
            close(cancel: active)
            if !retry { return }
        }
        guard state.onboarded else { NSApp.activate(ignoringOtherApps: true); state.runOnboarding(); return }
        guard state.disclosureAccepted else { state.showDisclosure(); return }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        let frame = screen.visibleFrame
        let p = NSPanel(contentRect: NSRect(x: frame.midX - 225, y: frame.maxY - 91, width: 450, height: 90),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = .statusBar
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.sharingType = .none
        goal = ""
        status = "Listening…"
        panel = p
        p.contentView = NSHostingView(rootView: FlightBar(deck: self, voice: voice))
        p.orderFrontRegardless()
        guard !workLocked else {
            status = state.live ? "Live is on. Say “Friday” before your request." : "Finish the current request first."
            hideLater(3)
            return
        }
        state.session?.stopSpeaking()
        voice.toggle(self) { [weak self] in
            guard let self, self.panel != nil, !self.workLocked, self.state.disclosureAccepted else { return }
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
    @ObservedObject var deck: FlightDeck
    @ObservedObject var voice: FridayVoice
    @Environment(\.accessibilityReduceMotion) var reduce
    @ViewState private var appeared = false
    var body: some View {
        HStack(spacing: 12) {
            FlyingPlane().frame(width: 44, height: 44)
                .background(Circle().fill(Color(red: 0.38, green: 0.30, blue: 0.83).opacity(0.34)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text("Friday").font(.system(size: 14, weight: .semibold))
                    if voice.active {
                        Image(systemName: "waveform").symbolEffect(.variableColor.iterative, isActive: !reduce)
                            .foregroundStyle(Color(red: 0.71, green: 0.66, blue: 1))
                    }
                    if deck.submitted && deck.status == "Working…" { ProgressView().controlSize(.small) }
                }
                Text(voice.active && !deck.goal.isEmpty ? deck.goal : deck.status)
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.83))
                    .lineLimit(2).truncationMode(.tail)
            }
            Spacer(minLength: 0)
            Button { deck.close(cancel: true) } label: {
                Image(systemName: "xmark").font(.system(size: 11, weight: .bold))
                    .frame(width: 28, height: 28).background(.white.opacity(0.12), in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Stop and close Friday")
        }
        .foregroundStyle(.white).padding(.horizontal, 14)
        .frame(width: 416, height: 68)
        .background(LinearGradient(colors: [Color(red:0.14, green:0.12, blue:0.25), Color(red:0.052,green:0.05,blue:0.09)], startPoint: .leading, endPoint: .trailing), in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.18)))
        .shadow(color: .black.opacity(0.23), radius: 8, y: 4)
        .offset(y: appeared || reduce ? 0 : -36).opacity(appeared ? 1 : 0)
        .frame(width: 450, height: 90)
        .onAppear { withAnimation(reduce ? nil : .spring(duration: 0.32, bounce: 0.14)) { appeared = true } }
    }
}
