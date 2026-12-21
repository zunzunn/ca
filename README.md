# Computer Assistant

A native macOS assistant for spoken and typed desktop tasks. Use **Local commands** for precise actions and short workflows, or **NVIDIA vision** for a goal that needs screen interpretation. The app previews the target and lets you correct it before acting.

## Run on your Mac

Use macOS 14 or later with Xcode and its command-line tools. The build targets your current Mac architecture, uses an ad-hoc signature and has no third-party packages.

```sh
sh build.sh
open ComputerAssistant.app
```

1. Open Settings and choose the display to share. Grant Screen Recording for observation and Accessibility for input in System Settings. Restart the app if prompted. Rebuilding can change macOS permission identity.
2. Open [TestTarget.html](TestTarget.html) in a browser. Bring the assistant forward, choose **Local commands**, enter `Scroll down` and start a session with ⌘Return. Inspect the target, then approve or discard. Local mode needs no API key.
3. For a spoken goal, select **Dictate**. Grant microphone and speech access if desired. The app requires on-device recognition in your current language. Stop dictation and check the text before starting.
4. For cloud use, get an API key from [NVIDIA](https://build.nvidia.com/). Enter it in Settings, select **Test vision with a sample image**, then save it in Keychain. The test sends a generated button image and checks whether the returned coordinates fall inside it. It never clicks. HTTP 403 means the service refused access. Check the key and your access to the selected model.
5. Choose **NVIDIA vision** and enter a goal. Hide private windows on the selected display before starting. Click the preview to adjust a pointer target. Discard to edit the goal. Press **Stop** on the floating bar to interrupt a request.

The app checks Keychain first, then the launching process's NVIDIA_API_KEY. Finder may lack your shell environment. Removing the Keychain entry leaves the environment variable alone. Never commit a key or put it in a goal.

## Local workflows

Choose **Local commands** and enter up to 12 commands. For example, to move focus and prepare a draft, try the following on a disposable form.

```text
Press Tab
Type Hello
```

You can also dictate “Press Tab then Type Hello”. Use a newline after Type or Click. The word “then” inside a text value or label is preserved. The app checks the entire command list before capturing. Review the active command and the upcoming steps in the list.

**Continue scrolling and navigating after approval** is off by default. If you enable it, the first action still needs approval. Later scrolls, Tab, Home, End, Page Up and Page Down can run automatically in the same foreground app. Tab may change the focused control. Clicks, text entry and other keys pause for review. Review the focused field before approving text. If interrupted, edit out any finished commands before starting again.

Use `Find pricing` to highlight the first matching text on the selected display. If necessary, Find proposes up to five downward scrolls at the display center. Place the document under that point. Find must come last. It never clicks a match. Fast OCR may miss small or stylized text.

## Controls and limits

- Local commands include `Press Tab`, `Type Hello`, `Scroll up` and `Click Continue`. Apple Vision must find one exact visible line for a click. Local mode keeps the screenshot on this Mac.
- Cloud mode supports move, click, double-click, right-click, drag, scroll, plain text and selected named keys. Recheck requests the next step after an attempted action. The default session cap is eight attempts. Auto-scroll is optional and requires rechecking. Other actions require approval.
- Option–Space brings the app forward from another app or interrupts an active request. Global input monitoring depends on macOS permissions. A physical key press, mouse press or scroll in another app also requests cancellation. Cancellation cannot recall a sent request or undo posted input.
- The assistant hides during capture. It checks the frontmost app and compares full PNGs before acting. Animation, a clock or a blinking caret can stop a valid step. Same pixels cannot guarantee the same focus. Follow-up waits for two matching captures different from the original, with a 1.4-second polling budget. Unchanged or continuously changing screens pause the workflow. Inspect the outcome yourself.
- Save task lists explicitly. JSON exports contain unencrypted goals and states. Loading an empty workspace queues previously active tasks. Clear session removes the preview and attempts, preserving active task text.

## Model and performance

The default [Nemotron 3.5 Super VL](https://build.nvidia.com/nvidia/nemotron-3.5-super-vl-120b-a12b/modelcard) is configurable. Cloud requests send the selected display as JPEG (PNG fallback), goal, display size and recent action names to NVIDIA at `https://integrate.api.nvidia.com/v1/chat/completions`. Service charges, limits and provider data policies apply. Spoken audio stays local. Dictated text is included when starting a cloud goal.

[OpenAI describes Skydive](https://openai.com/index/meet-skydive/) as using real-time audio and image streaming with specialized inference. This independent app makes one HTTP request per cloud observation. The timing badge measures request construction and transport, excluding capture, local checks and human review. The app reuses an ephemeral session, compresses uploads and keeps its window hidden between automatic steps. Local commands avoid inference latency entirely. Continuous audio conversation and unattended cross-app control are outside this build.

## Verification

Run `sh test.sh` offline for validation, fake transport and input, cancellation, archives, session bounds, provider errors and synthetic OCR, workflow permissions and transient frames. Run `sh check-vision.sh` with NVIDIA_API_KEY set for the optional live synthetic test. It may consume API quota. Both tests avoid real desktop input.

For live validation, use the disposable page first. Check the pointer marker, scroll direction, keyboard focus, drag cancellation, screen changes during review and the stop button. Repeat on each display scale. See [design notes](HOW_IT_WORKS.md) for planned capabilities and archive details.
