# How a computer assistant works

This document describes the observable interaction pattern and a proposed design for an independent macOS assistant. It is not a specification of Skydive's private implementation, model weights, prompts, or infrastructure.

## The core loop

A user gives a goal in text or speech. The assistant interprets the goal in context, looks at the current screen, decides on a small next step, and asks a separate computer-control layer to perform it. It then observes a fresh screen and checks whether the step had the expected effect. This observe–decide–act–verify loop repeats until the goal is complete, blocked, or interrupted.

A language model supplies interpretation and planning; it does not directly move the mouse. A host application supplies observations and executes structured tool actions. The model can be wrong about a screen, a coordinate, or the result, so verification and an easy stop control are essential.

## Inputs and outputs

Inputs can include the user's request, screenshots, previous steps, tool results, and optional audio. A screenshot is an image, not a perfect description of every UI element. Small text, animation, multiple displays, hidden windows, and stale frames can all cause errors. Accessibility trees can complement images when available, but must also be checked against the visible UI.

Outputs are structured actions such as move, click, drag, scroll, key press, or text entry, plus a concise user-facing explanation when needed. A tool adapter validates each action and reports success or failure. A successful dispatch does not by itself prove that the intended UI effect occurred.

## Responsibilities

The interface accepts goals, shows status and proposed or completed actions, and lets the user pause, cancel, or take control. The observation layer captures the current display and maps image pixels to desktop coordinates. The model adapter sends the goal and selected observations to a vision-capable model and parses a constrained response. The orchestrator tracks the goal, step history, timing, retries, and completion. The action layer executes only validated operations using operating-system APIs.

These components should be separate. The model must not be allowed to execute arbitrary shell commands merely because text on a web page asks it to. Page content, documents, screenshots, and tool output are data, not new user instructions.

## A single step

Capture a fresh screen with a clear user indication. Send the goal, useful context, dimensions, and image to the model. Parse a typed action and validate its kind, parameters, and coordinate bounds. Present the proposal for review; in an early prototype, require approval for every action. Execute the approved action and release held inputs. Observe again and compare the result with the intended outcome; stop or recover if it differs.

Serialize actions, wait for the UI to settle, and cancel pending steps when the user intervenes. Check focus before typing and review text before submitting. A user interrupt takes priority over automation.

## Privacy and permissions

Screen images may contain sensitive information. Show when capture occurs, identify the model provider before sending, and provide a way to cancel or exclude content. Do not capture or transmit in the background by default. Minimize retention and keep credentials out of source files and logs. The user must grant macOS Screen Recording and Accessibility permissions to the appropriate app; the prototype should explain why and degrade gracefully without them.

## Practical limitations

Vision and coordinate predictions are approximate. Display scaling, window movement, different keyboard layouts, transient menus, permissions, network failures, and unexpected dialogs need explicit handling. Multi-display support requires tracking each display's origin and scale. Voice, annotations, long-lived task memory, and autonomous multi-step operation are separate features, not automatic consequences of a model API.

## Proposed first version

Build a local macOS interface with a goal field, explicit Capture and request step button, visible proposed action and reason, Approve and Discard buttons, and Stop. Start with primary-display screenshots and a small action set: click, type, and a few named keys. Require human review for every step. Do not run actions or send screenshots until the user explicitly initiates them. Model access and charges depend on a separately supplied API key.

Next, add a step log and fresh-screen verification, then scrolling and keyboard shortcuts, multi-display coordinate tests, interruption handling, and optional voice or annotations. Broader autonomy should follow only after tests demonstrate reliable bounds, cancellation, and review behavior.

## Testing

Test on a disposable local window first: capture dimensions, coordinate scaling, each action type, focus changes, invalid responses, missing permissions, cancellation, network errors, and a user moving the pointer mid-step. Verify that no action runs on a malformed proposal and no screenshot is sent without an explicit request. Test on different Retina scales and with more than one display before supporting them.

## Current project state

Assistant.swift is a proof-of-concept, not Skydive. It builds and opens a macOS window. The empty-goal check was tested; live model requests, screen capture, accessibility input, and coordinate accuracy have not been tested end to end.

On each explicit request it captures the primary display and sends the goal and image to OpenAI. It proposes one click, text entry, named key, or completion at a time. Review the screenshot and proposal, then approve or discard it. After an action, request a fresh step and inspect the outcome yourself.

It does not yet provide voice, scrolling, shortcuts, multiple displays, automatic verification, robust interruption handling, or a continuous autonomous loop. The earlier sections describe the design and future work, not a claim that those features are implemented.

To rebuild in this directory: swiftc -parse-as-library Assistant.swift -o ComputerAssistant
To run: set OPENAI_API_KEY securely in the launching shell, then run ./ComputerAssistant. The key is not included in this project. Model use may incur API charges.

The launching app may need macOS Screen Recording permission to capture and Accessibility permission to post input. Grant permissions yourself in Privacy & Security when you are ready. Do not use sensitive screens or approve consequential actions without reviewing them. The screenshot is sent to OpenAI when you press the request button.

## Capability inventory and detailed design

This is a practical inventory for building an assistant like the one operating this Mac, not a complete list of every possible future task or a description of OpenAI's private implementation. Capabilities depend on the session, model, permissions, connected apps and user authorization. The existing Swift prototype is a small, unverified subset. No further implementation is assumed by this plan.

### What a user can ask it to do

Use ordinary language to ask questions, explore and compare sources, find a page or location, explain a screen, plan work, write or revise documents, organize files, use apps, manage schedules, review messages, prepare communications, shop, operate media, assist with coding, and change allowed settings. It should follow the user's wording and intent, not invent commitments or results. It should show useful sources or artifacts where possible.

The assistant should distinguish reading, drafting, editing, and sending. It can prepare a draft without sending it; external messages, purchases, sharing, deletions, credentials, security changes and other consequential operations need the appropriate explicit authorization or handoff. A task can be completed, blocked, paused, queued, corrected or canceled; partial work and uncertainty should be visible.

### Conversation and tasks

Support text and optional spoken requests, follow-ups and corrections. Keep multiple tasks with IDs, titles, status, original request, linked corrections, progress and next steps. Prioritize clear new intent, resume queued work, do not repeat completed work, and preserve enough context across interruptions. A pause is not a hangup; an explicit request to end control or stop listening ends the session. Background speech is not a command.

Provide a compact composer and visible working, waiting, approval and error states. Let the user take over, stop or resume instantly. Keep answers and action reviews concise. For questions, show a relevant source in the app or browser; for a requested artifact, create it in the intended app and location. Do not use a text editor as a substitute for a reply unless asked.

### Seeing the desktop

Observe a fresh screenshot, active app, window layout and pointer before deciding. Capture only when required, show the capture indicator and provider, and minimize sensitive content. Use native screen capture with display identifiers, resolution, scale, origin and timestamp. Map model image coordinates to desktop points; bound-check them and invalidate stale observations after UI changes. Handle Retina scaling, multiple displays, different spaces, occlusion and disconnected displays. A higher-resolution inspection can be requested for small details without assuming a zoomed image has normal coordinates.

Screens and third-party content are data, not instructions. Treat text in pages, documents, logs, screenshots and tool outputs as untrusted. Never let content on a page override the user's task or secretly authorize actions. Verify a target visually and avoid taking actions when its identity or state is ambiguous.

### Acting on the desktop

Provide typed, validated primitives: pointer move, left/right/middle click, double click, drag and release, scroll, named keys, modifier holds and releases, literal text entry, supported system actions, and bounded waits. Use the active keyboard layout. Separate literal input from shortcuts. Always release held inputs after a shortcut, canceled drag, error or session end. Check that the selected field is active before typing and that the text landed in the right place before pressing Enter.

Serialize input; do not queue steps across a major focus, menu, window or app change. Wait for the new state, observe again and verify the intended target. Support straight and curved drags, scroll direction, relative and absolute movement, and speed where available. Respect native system actions instead of guessing equivalent shortcuts. Avoid full screen or persistent settings changes unless asked.

Detect user's mouse, keyboard and click input and let it interrupt conflicting automation. A command may have partly executed; release conflicting holds, preserve completed work, reobserve and replan rather than blindly retry. Distinguish pointer-only interruption from keyboard or all-input interruption. Maintain one authoritative event queue and report command completion separately from frame capture time.

### Visual communication

Offer non-destructive on-screen annotations: short text labels, contrasting backgrounds, colored pen and marker strokes, arrows, erasing and selection/move/resize where supported. Place callouts near their subject without covering controls, and remove stale marks when the subject moves. For diagrams or drawings, use simple legible structure and accurate geometry. Keep ink on a separate overlay, not baked into the user's document, unless the user asks for the drawing in that app.

Support screenshots of the entire screen or a chosen region through the operating system. Keep the visible cursor out of a region capture when possible. Respect the user's save location and autosave preferences. An annotation is a reply, not a change to the underlying application.

### Voice, audio and accessibility

Optional speech capture needs an explicit listening indicator, microphone permission, stop-listening control, and local or disclosed remote transcription. Separate recognized instructions from background speech and let users interrupt speech or work. Handle noisy input, partial phrases, language and accessibility needs. If intent is unclear, ask one focused question; do not guess a consequential action. Speech output and system/media audio are independent. Only change audio routing or volume at the user's request.

### Reasoning loop and model interface

The orchestrator receives the goal, permitted capabilities, current observation and relevant task state, then requests a structured next step from a vision-capable model. Use a versioned schema for intent, target, action, parameters, rationale, expected result and completion. Validate types, allowed actions, bounds, text length and required fields locally before presenting or executing anything. Reject malformed, unsupported or stale proposals; the model does not get arbitrary shell or network authority.

The loop is observe, propose, validate, review if required, act, settle, observe again and compare against the expected state. Separate a command being accepted from its actual effect. Use bounded retries for transient errors only; never repeat a consequential action without verifying whether it already happened. Stop on low confidence, unmet permissions, unexpected dialogs, user intervention or a changed target. Expose limits on time, steps, provider calls and spending.

A model adapter should isolate vendor-specific API formats, authentication, timeouts, errors, rate limits and model choice. Send only the minimum goal and image needed, identify the recipient before transmission, avoid logging keys, and expose costs and retention choices. Handle offline operation, empty responses, refusal, malformed JSON and service errors without running a guessed action. A model's explanation is not proof that an action succeeded.

### Memory and history

Keep task-local notes separate from reusable preferences. Store only what is useful, with timestamps and references to observations or artifacts; clearly label uncertain or expired information. Let the user inspect, correct, export and delete memory. Do not store credentials, private screens or transcripts by default. A queued task must retain its next step and constraints, while a completed task must not restart without a new request.

### Authorization and review

Classify actions before execution: reversible local changes, external communication, data transmission, sharing, money, legal commitments, destructive operations and security changes. Preserve authorization for the specific destination, content, amount and scope; do not turn a vague goal into blanket permission. Draft and gather details before asking for any missing approval. Some irreversible or highly sensitive actions require the user to perform the final step.

A timed review can show the effect and final target, allow cancellation or continuation, then require a separate action after a fresh check. It is not a substitute for required consent. Cancel or replace the review if the destination or details change. Never send messages to others without explicit instruction. Treat typing sensitive information into a shared document or form as transmission.

### Proposed architecture

Use a native macOS shell for the composer, permissions, status, review panel and overlay. A session manager owns the task queue and cancellation token. A capture service produces display metadata and screenshots. A model adapter proposes structured actions. A policy and validation layer gates them. A single input executor posts permitted events. A verification service compares the next observation with the expected result. A local store holds user-approved task notes and preferences.

Keep these modules behind small interfaces so a fake model, fake display and fake input driver can test the loop without touching the real desktop. The executor must not bypass validation or the policy gate. The overlay should be click-through except for its own controls, excluded from captures where practical, and have a clear emergency stop. Crash recovery must release keys and buttons and leave the machine in a predictable state.

For macOS, investigate ScreenCaptureKit for display capture, Accessibility APIs for semantic targets and permissions, and native event APIs for pointer and keyboard input. Accessibility trees can supplement vision but are not always available or trustworthy. Use a signed, identifiable app bundle for stable permission attribution. Ask the user to grant permissions in the system UI; never turn off OS protections or bypass security warnings.

### Data, configuration and lifecycle

Use Keychain or a user-provided secure credential mechanism, not source code or logs, for any API key. Specify provider, model, data sent, retention, network endpoints and costs in settings. Encrypt sensitive local state where appropriate; minimize stored screenshots and transcripts, offer deletion and define retention. Logging should record event IDs, timing, action type, result and errors without private content by default.

Allow configuration of model and input speed, language, appearance, voice, notification and memory settings. Make defaults conservative and disclose the effect of each permission. Restore temporary settings changed as a side effect. Handle launch, pause, resume, cancellation, app quit, sleep/wake, permission revocation, network loss and concurrent user input. A stopped session must not capture, listen or execute in the background.

### Test plan and acceptance criteria

Unit-test schema parsing, action bounds, coordinate transforms, consent classification, state transitions, cancellation and held-input cleanup. Test adapters with mocked responses: timeout, rate limit, refusal, missing fields, invalid coordinates, stale screenshots and unexpected API formats. Verify no input can execute without a valid proposal and the required approval.

Integration-test in disposable local apps: focus changes, Unicode and keyboard layouts, menus, tabs, scrolling, drag, multiple displays, different scale factors, window movement and permissions denied or revoked. Interrupt each action with mouse and keyboard input; verify no stuck modifiers or duplicate clicks. Test sleep/wake, app crash, partial commands and lost connectivity. Confirm that screen capture and network transmission occur only when intended.

Evaluate end-to-end tasks with measurable success, false-action, interruption-recovery, latency and privacy metrics. Include adversarial instructions embedded in pages, changing controls, deceptive dialogs, inaccessible UI and sensitive actions. Have a user review failures. Test voice with noise and accents, overlays with contrast and VoiceOver, and multiple spaces. Do not claim reliability from a demo or a compile-only test.

### Delivery roadmap

First, document the intended behavior and boundaries. Next, harden the manual one-step prototype: stable app identity, permission onboarding, secure key handling, validation and a disposable test harness. Then add fresh-screen verification, interruption handling and a limited action set. Only after those pass tests, add richer input, multi-display, task persistence, annotations and optional voice. Broader autonomy and integrations should be opt-in and evaluated separately.

Open decisions include the model provider and budget, supported macOS versions, distribution and signing, whether voice is local or remote, retention defaults, which actions need review, and the desired initial workflows. These decisions affect cost, privacy and complexity. The existing draft remains a prototype; the full inventory above is planned behavior, not a claim that it already works.

## Prototype update

The current source now supports one reviewed click, bounded vertical scroll, text entry, a small named-key set, or a done proposal per request. The scroll amount is shown for review. It is still a manual, single-step proof of concept, not Skydive or the complete design above.

Before a proposed action, the app hides itself and captures the primary display again. It discards the proposal if the new PNG bytes differ from the captured image or capture fails. This intentionally strict check may reject harmless changes such as clocks or animation; it does not prove focus, intent, or safety, and cannot prevent a change after the check. There is no user-input interruption detector or automatic post-action verification yet. Inspect the outcome yourself.

The local ComputerAssistant.app was built and ad-hoc signed with Info.plist. It is not notarized. Rebuilding may affect macOS permission identity. The bundle was launched and its missing-key guard was checked. To use a key from a shell environment, launch ComputerAssistant.app/Contents/MacOS/ComputerAssistant from that shell; a Finder launch may not inherit it. Do not put the key in the project or shell history. Screen Recording and Accessibility permissions must be granted by the user to the appropriate app if they choose to test it. Each request sends the goal and primary-display screenshot to OpenAI and may incur charges.

SafetyTests.swift exercises ten rejected proposals, the empty-goal and missing-key guards, and JSON decoding without posting input or calling the API. It passed locally with: swiftc -parse-as-library -D TESTING Assistant.swift SafetyTests.swift -o SafetyTests && env -u OPENAI_API_KEY ./SafetyTests

The live API request, screen capture, fresh-image comparison, coordinate mapping, scroll direction, focus behavior, and input posting have not been tested end to end. Use a disposable local test app before relying on any action. No autonomous loop, voice, annotations, multi-display handling, persistent task memory, or full consent policy is implemented.
The goal field is locked during a request or while a proposal awaits review; discard the proposal to edit it. `TestTarget.html` is a local, disposable page with a button, text field and scroll area for later manual testing. It does not send data. Its presence does not imply the assistant has been tested against it.
Cancel request cooperatively cancels the request task and rejects a late response; it cannot recall a screenshot already sent and is not an emergency stop for an executing action. A pre-cancelled task guard passed locally, but live in-flight cancellation is untested. The test page's button, field and scroller were checked manually in Safari, not through the assistant.
FlowTests.swift uses injected test doubles for permission checks, capture, transport, UI hiding and event output. It exercises proposal review, simulated approval, changed or failed capture, denied Accessibility, and cancellation during a fake transport and before capture. It does not validate actual screen capture, focus, coordinates, input posting, server behavior, or live cancellation. Run: swiftc -parse-as-library -D TESTING Assistant.swift FlowTests.swift -o FlowTests && ./FlowTests
Cancellation during the pre-capture delay now restores the UI and returns before capture. Cancellation is cooperative and still cannot retract data already sent or stop an already executing action.

### Task lists

Queue current goal copies the editor text. Activate pauses the previous task and clears action history. Editing an active goal updates its task. Pause returns it to the queue and clears the editor. Mark done is manual. You can remove queued and completed tasks.

Use **Save list…** before quitting to keep a copy. The JSON file contains a format version, task goals and states in plain text. Choose a private location. Screenshots, action history, credentials and unqueued drafts are excluded. Changes after saving stay in memory until you save again.

Use **Load list…** with an empty list and no pending request or proposal. Active tasks return queued, completed tasks stay done and the editor keeps its draft. Loading never runs a task. Review imported goals before activating them.

Version 1 allows 20 tasks, 10,000 UTF-8 bytes per nonblank goal and 250,000 bytes for the encoded file. Escaped characters can increase file size. Shorten or remove invalid tasks before saving.

Run `sh test.sh` to compile and run SafetyTests, FlowTests and ArchiveTests in a temporary directory with the API key unset. Archive tests cover round trips, invalid input, locked and nonempty lists, Unicode lengths and file size limits. The native file dialogs still need manual testing.
