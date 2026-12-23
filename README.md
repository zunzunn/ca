# Friday for macOS

Friday is a menu-bar assistant for Apple silicon Macs running macOS 14 or later. Its top-center voice panel uses the original Friday on-device dictation flow. The action planner, safety checks, setup, and desktop tools come from the MIT-licensed [Freefall engine](Engine/LICENSE), with local changes for Friday.

<p align="center">
  <img src="previews/Friday-setup.png" width="63%" alt="Friday setup in dark mode with a paper plane above a mountain sunset, account choices and the Continue button">
  <img src="previews/Friday-panel.png" width="31%" alt="Friday’s dark command panel showing the microphone, Live switch, mode selector, sharing notice and recent tasks">
</p>

## Setup and menu bar

Friday’s setup and command panel stay dark in both macOS appearances. On macOS 26 and later, the controls use Liquid Glass. Earlier releases use translucent materials. The interface respects Reduce Motion and Reduce Transparency.

1. **Choose an agent.** Select a connected account, configure a model manually, or try the demo. Review what Friday shares before you agree.
2. **Review permissions and voice.** Choose which permissions to grant, then set up speech recognition. The optional practice screen lets you try a task safely.
3. **Open the panel.** Click the paper plane in the menu bar. Type a request or use the microphone, choose a mode, and check recent tasks. Use **Stop** during a task to cancel it.

To revisit setup, open **Settings → General → Run onboarding again**. Your saved settings and consent stay in place. The previews above use sample accounts and tasks.

## Talk while Friday works

Hold **Control + Space** and say **“Open Safari and open YouTube and scroll down.”** Friday can begin the first step while you’re still speaking. Release to finish the request. Press **Escape twice** to cancel.

[![One continuous voice request with three actions in sequence](docs/assets/talk-sequence.svg)](docs/voice-commands.md)

**[Read the illustrated voice guide](docs/voice-commands.md)** for setup, supported commands, privacy and troubleshooting.

## Start

Open **Friday** in your user Applications folder. Choose **Ollama** under manual configuration to use Ollama with `qwen3-vl:4b-instruct`. Review the sharing details and grant the permissions you want Friday to have. Settings can reopen setup. The new signature may require fresh permissions. The old Friday and Freefall can register conflicting keyboard shortcuts, so quit them before using this build.

- Press **Control + comma** once to open the plane at the top of the display under the mouse. Allow Speech Recognition when asked. Speak one request, then pause for about a second. The panel listens for up to 45 seconds. Press again or click × to cancel. This shortcut transcribes speech on device and sends the text to the selected planner.
- Click the plane in the menu bar to type, change modes, inspect recent activity or open settings. **Control + Space** is the default hold-to-talk shortcut unless macOS reserves it. Check Settings → Shortcuts for the active bindings.
- In Local mode, **Live** listens for “Friday” before each request using on-device transcription. The shortcut does not require a wake word. Other realtime providers can receive microphone and screen data according to the sharing settings.
- Try **Open Safari** to switch to Safari, even when it is already running. Multi-step Background requests keep their apps behind your current window. Guide draws directions. Dry-run plans actions without posting input. Drive requires separate consent. Press **Escape twice** to stop.
- The paper plane follows action targets. Reduce Motion is honored. A model can make mistakes. Review confirmations, use a test window first, and choose private app sharing for sensitive work.

## Build and verify

Install Xcode or its command-line tools and uv. From this folder run:

```sh
sh build.sh                    # build Friday.app in the project
sh build.sh --install          # also update ~/Applications/Friday.app
open ~/Applications/Friday.app
Engine/app/scripts/test.sh
Engine/app/build/Friday.app/Contents/MacOS/Friday --self-test /tmp/friday-check
```

The local build requires this project to stay in place. It uses Engine/.venv, a separate local brain on port 8865, ~/Library/Application Support/Friday, ~/.friday and ~/.config/friday/config.toml. Rebuild if you move the folder. The release updater cannot install upstream Freefall builds over Friday. The underlying Python module and CLI keep the freefall name for compatibility. See [engine documentation](Engine/README.md) for model providers, MCP, CLI and platform-specific clients. Those instructions describe upstream defaults. Use this project's build.sh for Friday.

## Original workspace

The original NVIDIA editor, task archive and workflow UI remain available in [Friday Classic](CLASSIC.md). Build separately with `sh build-classic.sh` and open `.build/Friday-classic.app` after quitting Friday. Existing classic workspaces are preserved independently of the new history. Run `sh test.sh` for the original Swift suites.
