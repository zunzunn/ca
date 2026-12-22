# Voice commands in Friday for macOS

Hold **Control + Space** and say **“Open Safari and open YouTube and scroll down.”** Keep holding the keys through the whole sentence. Friday can start opening Safari while you finish speaking.

![Hold Control and Space to talk. Press Escape twice to stop.](assets/talk-shortcut.svg)

## Install Friday

Already using Friday? Skip to [Before your first command](#before-your-first-command).

On an Apple silicon Mac running macOS 14 or later, install Xcode or its command-line tools and [uv](https://docs.astral.sh/uv/getting-started/installation/). Run these commands in Terminal.

```sh
git clone https://github.com/zunzunn/friday.git
cd friday
sh build.sh --install
open ~/Applications/Friday.app
```

Keep the project folder in place. Friday runs its local service from that folder. If you move it, quit Friday and rerun the build command from its new location.

## Before your first command

1. Complete [Friday setup](../README.md#start). Open the menu-bar app and check **Settings → Shortcuts** for your Talk shortcut. Some Macs use **Control + Shift + Space** because Control + Space switches input sources.
2. Allow **Microphone** and **Speech Recognition** when macOS asks. You can review both under **System Settings → Privacy & Security**. Follow the app’s prompts for screen and input permissions.
3. Choose **Dry-run** to preview a request without sending input. To see Safari open for real, switch to **Background** and try a non-sensitive test window. **Guide** only shows directions. **Drive** can control your desktop and requires separate consent.

![Friday setup screen with sample account details](../previews/Friday-setup.png)

## Try a continuous request

1. Hold the Talk shortcut until the listening indicator appears. No wake word is needed.
2. Say **“Open Safari”**, pause briefly, then continue **“and open YouTube”**. Keep the keys down. You can add **“and scroll down”** while the earlier steps run.
3. Release the keys after the last word. This closes the microphone and lets the recognizer finish the last phrase. Actions already queued can still run.
4. Open the menu-bar popover to check **Now** and **Recent**. If the app asks for confirmation, review the proposed action before approving it.

![Speech timeline showing the three actions in order, starting with Safari and ending with scrolling](assets/talk-sequence.svg)

**To cancel**, click **Stop** in **Now** or press **Escape twice**. This ends the active task and discards waiting voice commands. It leaves completed actions in place, so a tab that already opened stays open.

## What runs while you speak?

The recognizer looks for complete phrases. A short pause or a connector such as “and then open” can mark a boundary. Actions run one at a time. The examples below use English.

| Say this | What to expect |
| --- | --- |
| “Open YouTube” | Opens YouTube in your default browser. |
| “Open a new tab in Safari and open YouTube” | Starts Safari, then requests YouTube in Safari. Browser settings can affect tab placement. |
| “Open Chrome and then open GitHub” | Opens Chrome and directs GitHub there. |
| “Scroll down and then scroll up” | Queues two scroll commands in order. |
| “Open Safari and search for red shoes” | Safari can open early. The search goes to the planner after release. |
| “Type open Safari and open YouTube” | Keeps the dictated sentence together until release. |

Early recognition covers opening Safari, Chrome or Firefox, visiting YouTube, Google, GitHub or Gmail, scrolling up or down, navigating back or forward, and opening a new tab. Leave a brief pause between steps. For sensitive work, use Dry-run first. A later spoken correction cannot undo a completed action.

## Choose how to speak

| Control | When to use it |
| --- | --- |
| **Hold Talk** | Give several instructions in one continuous utterance. Release to finish. |
| **Control + comma** | Open Friday’s voice panel for a single request. Pause to submit. |
| **Local Live** | Listen hands-free. Start each request with “Friday” while Local Live is on. |

## If something goes wrong

| Symptom | What to check |
| --- | --- |
| The shortcut switches languages or does nothing | Check **Settings → Shortcuts**. Choose an unused binding and quit any other copy of the app using it. |
| Actions wait until release | Check Speech Recognition permission, your voice language and on-device Dictation support. Try “Open Safari” with a brief pause. Complex requests normally wait for release. |
| The cursor moves but nothing opens | Check whether you selected Guide or Dry-run. Review any pending confirmation or permission prompt. |
| Speech changed after an action | Check Recent, then repeat only the unfinished instruction. |
| You want everything to stop | Release the keys and press Escape twice. If Live is enabled, turn it off as well. |

### Privacy

Streaming recognition uses Apple’s on-device speech recognizer. If it is unavailable, the regular push-to-talk path may use your configured transcription provider after release. Recognized instructions go to the app’s command handler. Planning can share text and screen context according to your provider and sharing settings. Review these settings before speaking over private windows.
