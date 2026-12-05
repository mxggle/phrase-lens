<p align="center">
  <img src="packaging/AppLogo.png" width="128" height="128" alt="PhraseLens Logo" />
</p>

<h1 align="center">PhraseLens</h1>

<p align="center">
  <strong>Understand any text, right where you find it.</strong><br>
  A lightweight, blazing-fast native macOS language workspace and AI translation assistant.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Platform-macOS%2014%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/UI-SwiftUI-007AFF?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/badge/Runtime-100%25%20Native-5856D6?style=flat-square" alt="100% Native">
  <img src="https://img.shields.io/badge/Privacy-Encrypted%20Locally-34C759?style=flat-square" alt="Encrypted Locally">
  <img src="https://img.shields.io/badge/AI-Cloud%20%2B%20Ollama-8A2BE2?style=flat-square" alt="Cloud + Ollama">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-AGPL%20v3-blue?style=flat-square" alt="License: AGPL v3"></a>
</p>

---

## Overview

**PhraseLens** is a native macOS language companion designed for seamless translation, text polishing, grammar explanation, summarization, and neural speech synthesis. 

Whether you need a lightning-fast floating pop-up beside your selected text or a full multi-tab workspace for in-depth analysis, PhraseLens integrates directly into macOS without browser extensions, web wrappers, or bloated runtimes.

<p align="center">
  <a href="#key-features">Features</a> •
  <a href="#default-shortcuts">Shortcuts</a> •
  <a href="#supported-providers">AI Providers</a> •
  <a href="#build-and-run">Build & Run</a> •
  <a href="#privacy-and-security">Privacy & Security</a> •
  <a href="#license">License</a>
</p>

---

## ✨ Why PhraseLens?

- ⚡ **100% Native Swift & SwiftUI**: Zero Electron, zero webviews, zero heavy runtimes. Starts instantly with minimal memory usage.
- 🎯 **In-Context Workflow**: Select text in any macOS application and look it up immediately without breaking your concentration.
- 🔒 **Privacy-First Architecture**: Your API keys are encrypted on your own disk, bound to your Mac. Requests go directly from your Mac to the chosen provider or your local offline Ollama instance.
- 🎨 **macOS Native Aesthetics**: Carefully tuned native light and dark modes following Apple HIG principles.

---

## 🚀 Key Features

| Feature | Description |
| :--- | :--- |
| 🔍 **Global Selection Lookup** | Select text anywhere in Safari, Xcode, Slack, or any app and press <kbd>⌥</kbd> <kbd>F</kbd>: a compact pop-up opens right under the words and grows to fit the answer. With nothing selected, the same shortcut opens it as a field to type a word into. Looking something up never touches what the main window is showing; the expand button carries the lookup over to the main window when you want to keep going. |
| 🖥️ **Full Language Workspace** | Dedicated multi-tab workspace for translation, polishing, summarization, usage and context explanation, synonym comparison, and code analysis. |
| 💬 **Follow-Up Questions** | Keep asking about a result — examples, nuance, collocations, grammar — with one-tap suggested questions. The thread is saved with the result and reopens with it from History. |
| 📸 **Vision Screenshot OCR** | Snip any region on your screen to extract, recognize, and translate text on-device with Apple's Live Text; the result opens in a small pop-up right beside the pointer. |
| ✍️ **Compose in Japanese or English** | Write your message in Chinese in any chat box and press <kbd>⌥</kbd> <kbd>W</kbd>: a pop-up shows the translation, switches between friends (タメ口), coworkers (です・ます), and your boss (敬語) with <kbd>Tab</kbd>, lets you edit it, and <kbd>Return</kbd> puts it in place of what you wrote. The same pop-up runs Polish, or any action you turn on for writing, with <kbd>⌘</kbd> <kbd>1</kbd>–<kbd>9</kbd>. Compose is an ordinary action: its prompt and its options (friends, coworkers, boss) are edited together under Actions, and any other action can have options of its own, such as formal or concise for Translate, shown as a row under it in both pop-ups. It remembers the action, language, and option you used last in each app. |
| 🗣️ **Dual Speech Synthesizers** | Read the source text *or the translation* aloud — each in its own language's voice — using high-fidelity **Microsoft Edge Neural TTS** or offline native **macOS System Voices**. |
| 🈁 **Readings You Can Pronounce** | Words and short phrases come back with a reading: furigana for Japanese (`垂直な（すいちょくな）`), pinyin for Chinese (`词语（cíyǔ）`) — on the term you looked up and on the translation you have to say. |
| 🌐 **English & Simplified Chinese** | Choose English or 简体中文 in Settings, or follow your macOS language. The setup guide, menus, settings, accessibility labels, errors, and website are localized. |
| 📚 **History & Saved Words** | Every lookup is kept in History. Bookmark a word to save it with its explanation and add it to spaced review; saved words live in Study › Terms › Saved, filed by AI and opening on the term's page. Star the sentences and passages you want to keep. |
| 🧩 **Custom Prompt Templates** | Create custom AI actions using dynamic variables: `${sourceLang}`, `${targetLang}`, `${text}`, and `${context}`. Duplicate any built-in action to start from its shipped prompt. |
| 🎛️ **Menu Bar & Global Hotkeys** | Lightweight `MenuBarExtra` companion, customizable global Carbon shortcuts, and launch-at-login support. |

---

## ⌨️ Default Shortcuts

| Action | Shortcut | Required Permission |
| :--- | :---: | :--- |
| **Translate Selected Text** *(Compact Pop-up)* | <kbd>⌥</kbd> <kbd>F</kbd> | macOS Accessibility |
| **Toggle Full Workspace** | <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>F</kbd> | None |
| **Screenshot OCR** | <kbd>⌥</kbd> <kbd>S</kbd> | Screen Recording |
| **Writing** *(focused field)* | <kbd>⌥</kbd> <kbd>W</kbd> | macOS Accessibility |
| **Ask a Follow-Up** *(main window)* | <kbd>⌘</kbd> <kbd>K</kbd> | None |

In the main window and both pop-ups the same keys do the same thing: <kbd>Return</kbd> runs the surface's primary command (run the action in the main window, the result's main button in the ⌥F pop-up, Replace in the ⌥W pop-up), <kbd>Tab</kbd> / <kbd>⇧</kbd> <kbd>Tab</kbd> step through the action's options, <kbd>⌘</kbd> <kbd>1</kbd>…<kbd>9</kbd> pick an action, <kbd>⌘</kbd> <kbd>L</kbd> switches the target language, <kbd>⌘</kbd> <kbd>R</kbd> asks again, <kbd>⌘</kbd> <kbd>.</kbd> stops, and <kbd>⇧</kbd> <kbd>⌘</kbd> <kbd>C</kbd> copies the result. <kbd>⌘</kbd> <kbd>⇧</kbd> <kbd>]</kbd> / <kbd>[</kbd> step through the main window's actions. The menu bar item lists every global shortcut as you have set it.

> [!NOTE]
> Settings has a page for each way in — **Lookup Pop-up**, **Writing Pop-up**, and **Screen Text** — with its shortcut, the permission it needs and whether it is granted, and how it behaves; the main window's shortcut is under **General**.
> Selection lookup and in-place writing require **macOS Accessibility** permission. Screenshot OCR requires **Screen Recording** permission.

---

## 🤖 Supported AI Providers

PhraseLens supports direct streaming connections to major cloud providers, local offline models, and custom endpoints. In Settings, **Refresh** reads the selected provider's current model catalog using your credential. You can also type a model ID that is not listed. The catalog is cached per connection, endpoint, and credential identity, and the app checks for updates after a day. Your selected model does not change automatically.

| Provider | Model picker source |
| :--- | :--- |
| **OpenAI / ChatGPT API** | Platform Models API; ChatGPT sign-in uses the separate Codex account catalog |
| **Claude, Gemini, Groq, DeepSeek, Moonshot (China), Kimi (international), MiniMax, Cohere, Cerebras, ChatGLM** | Each provider's model listing API |
| **Ollama** | Models installed on the local Ollama server |
| **Azure OpenAI** | Type the deployment name configured in Azure Portal |
| **TeamoRouter / OpenAI-compatible** | The model listing API at the configured gateway, when available |

New Kimi profiles use the international API endpoint. Existing provider endpoints and selected models stay as configured; check that the endpoint matches the region of your API key.

---

## 📋 Requirements

- **Operating System**: macOS 14.0 (Sonoma) or newer (macOS 15 Sequoia fully supported)
- **Toolchain**: Swift 6.2 or Xcode 16+ (for compiling from source)
- **API Access**: A provider API key, supported ChatGPT sign-in, or a local running [Ollama](https://ollama.com) instance

---

## 📥 Install

### Homebrew

```bash
brew install --cask mxggle/tap/phraselens
```

PhraseLens updates itself in-app, so `brew upgrade` leaves it alone unless you pass `--greedy`. The first launch still needs the one-time approval below.

### Direct download

Grab the latest `PhraseLens.dmg` or `PhraseLens.zip` from the [Releases page](https://github.com/mxggle/phrase-lens/releases/latest), then drag **PhraseLens.app** into your **Applications** folder.

### Opening it the first time

Release builds are code-signed but **not yet notarized by Apple**, so macOS blocks the first launch with *"PhraseLens cannot be opened because Apple cannot check it for malicious software."* This is expected. To open it:

1. Right-click (or Control-click) **PhraseLens.app** in Applications and choose **Open**.
2. Click **Open** again in the dialog that appears.

Alternatively, launch it once normally, then go to **System Settings → Privacy & Security**, scroll to the Security section, and click **Open Anyway** next to the PhraseLens message.

macOS remembers approval for this installed app. Future downloads or changes to signing can still require approval.

> [!NOTE]
> Don't disable Gatekeeper system-wide to work around this. The steps above approve this one app and leave the rest of your Mac protected.

### Application updates

Updater-enabled builds use Sparkle 2.10.0. Install the first such release manually; Sparkle asks about automatic checks on the second launch, and automatic downloading requires a separate opt-in. You can also check manually and change update preferences in Settings. System profiling is disabled.

Archives and the feed are authenticated with Ed25519, and archives are verified before extraction. This works without a paid Apple account, but does not provide Apple notarization or remove initial macOS approval requirements. See [update setup, security, release workflow, and testing](docs/UPDATES.md).

### First-run setup

PhraseLens opens **Getting Started** on a fresh installation. Its five tabs cover Account, Connect, Model, Shortcuts, and Try it, with one task per tab and no page scrolling. Choose what you already have: a ChatGPT account, an OpenAI Platform API key, a key from another AI service, or Ollama on this Mac. The guide then shows the matching sign-in or key field and a model picker. OpenAI Platform keys come from the [API key dashboard](https://platform.openai.com/api-keys) and have separate billing from ChatGPT subscriptions. Ollama needs a running local server and a downloaded model instead of a key. Advanced Provider Settings remains available for custom configurations. Try the sample translation at the end; saved settings alone do not verify the connection.

The guide then offers **Accessibility** permission for translating selections in other apps and replacing focused text. Typed translation works without it. **Screenshot OCR** needs **Screen Recording** permission when you first use that feature. Both permissions can be managed in **System Settings → Privacy & Security**. You can skip the guide and reopen it from **Settings → Getting Started**. It does not occupy a permanent entry in the main sidebar.

---

## 🛠️ Build and Run

### Clone the Repository

```bash
git clone https://github.com/mxggle/phrase-lens.git
cd phrase-lens
```

### Quick Run (Development)

Incrementally builds the current architecture, signs the app with the same local identity, and restarts it:

```bash
./scripts/run.sh
```

Keep the command running to rebuild and restart automatically after source changes:

```bash
./scripts/run.sh --watch
```

The development command preserves the app bundle identity and does not create a ZIP or DMG or submit a notarization request. It closes running copies from this checkout or `/Applications/PhraseLens.app`, then opens the newly built `dist/PhraseLens.app`. It restarts the process after each successful edit rather than patching Swift code inside a running process. A build error leaves the current app running; fix the source and save again to retry.

> [!TIP]
> Always run via the packaged `.app` bundle (or `./scripts/run.sh`) rather than the raw SwiftPM binary, as macOS Accessibility and Screen Recording permissions are bound to the signed application bundle identifier.

### Automated Self-Tests

Run the built-in test suite to verify prompt isolation, context boundary enforcement (1,600 chars), SSE stream decoders, and hotkey parsing:

```bash
./scripts/test.sh
```

### Package DMG & ZIP Releases

Generate production artifacts inside the `dist/` directory:

```bash
./scripts/package-app.sh
```

Output artifacts:
```text
dist/
├── PhraseLens.app      # Signed application bundle
├── PhraseLens.zip      # Compressed archive
└── PhraseLens.dmg      # Drag-and-drop installer disk image
```

### Release automation

After changes are merged to `main`, run `./scripts/release.sh --dry-run` to inspect
the next version, then `./scripts/release.sh` to publish. The command chooses a
SemVer bump from commit messages (`feat` = minor, `!` or `BREAKING CHANGE:` =
major, other changes = patch; `RELEASE_BUMP=patch|minor|major` overrides it), updates the app bundle version, `CHANGELOG.md`,
and both landing pages, runs the self-tests, builds and signs universal DMG/ZIP
artifacts, creates checksums, and atomically pushes the release commit and tag.
It generates a signed Sparkle appcast and stages all assets in a draft GitHub
release. Only after downloading and comparing the uploaded bytes does it publish
the draft as latest. The existing Pages workflow deploys the landing pages when
`main` changes.

This local release command uses the Mac's code-signing identity, `gh`
authentication, and the existing `phraselens-updates` Ed25519 key in the login
Keychain. Missing or mismatched update keys stop the release. See
[UPDATES.md](docs/UPDATES.md) for key continuity and backup requirements.
Releases are notarized with the `phraselens-notary` keychain profile (or
`NOTARY_PROFILE`); a missing profile stops the release before any file changes.
See [Notarization](docs/UPDATES.md#notarization) for the one-time setup.
`ALLOW_UNNOTARIZED=1` publishes a signed but unnotarized build instead. If the GitHub asset upload fails after the
tag is pushed, run `./scripts/release.sh --resume` from the same checkout to
finish its draft. Published release assets are never replaced automatically.

---

## 🔒 Privacy and Security

PhraseLens is designed with a zero-trust, privacy-first mindset:

- **Encrypted Local Credentials**: Provider API keys and OAuth tokens are sealed with AES-GCM under a key derived from your Mac's hardware identity, and written to a `0600` file inside PhraseLens's own Application Support folder. Keys never touch `UserDefaults`, plaintext files, or application logs, and the file is inert if copied to another machine. This deliberately replaces Keychain storage: the Keychain gates every read on the access-control list of the signature that wrote the item, which made an ordinary provider switch ask for your login password.
- **Direct Network Communication**: API requests travel directly between your Mac and the target AI service. PhraseLens has no backend server, proxy, or analytics telemetry.
- **HTTPS Enforcement**: Plain HTTP connections are strictly blocked, with an explicit exception only allowed for local `localhost` / `127.0.0.1` Ollama endpoints.
- **Untrusted Context Isolation**: Text selected from external applications is bounded (1,600 characters max) and treated as untrusted prompt data to prevent prompt injection.
- **Local Data**: Translation history, vocabulary cards, custom action definitions, and user settings reside strictly on your local disk.

---

## 🧩 Custom Prompt Actions

The **Actions** workspace contains your own action collection. Every action, including Translate, can be edited or deleted. New installations start with Translate, Definition, and Polish; existing installations retain their collection.

- Use **+ > New Action** to write your own prompt, or **+ > Add from Templates** to add an individual preset. Installed templates are marked and cannot be added twice.
- To choose the action new translations start with, right-click any tab in the action strip and pick **Set as Default**. Actions behind the **More** menu are under **More > Default action**. A small dot marks the current default.
- **Restore default actions** adds all missing presets. It preserves existing prompts, model routing, visibility, relative order, and custom actions. Deleted presets return with their factory configuration.
- After deleting an action, use **Undo Delete** to recover its complete configuration, including edited prompts and its position. Consecutive deletions can be undone during the current app session; quitting clears the undo history.
- Deleting every action leaves an empty collection with recovery controls in the translator and selection pop-up. No translation runs until an action is added. Deleted presets stay deleted after restarting; future templates are not installed automatically.
- The writing shortcut requires the Translate preset. If it has been deleted, add it again from the templates menu.

In **Settings > AI Connections**, create named connections with independent credentials, including multiple accounts or OpenAI-compatible gateways. Selecting a connection edits it; **Make global default** explicitly changes the default connection and model. Referenced connections cannot be deleted until their actions and global default are reassigned.

In the main window's **Actions** section, choose **Use global default** or pin a connection and model. Switching connections selects that connection's remembered model. Duplicate and prompt reset preserve routing. The writing shortcut uses the Translate action; vocabulary tagging uses the global default. Follow-ups retain the original connection, model, prompts, language, and proxy context, including when restored from history. If the connection is removed or its endpoint, authentication, or credentials change, rerun the original action with an explicitly selected connection. Older history without route metadata needs a new original request before follow-ups.

Migration copies credentials from the app-owned encrypted store into stable connection identities and retains legacy data; it never automatically reads the old Keychain. Legacy action model choices are retained, with the previously active explicit choice migrated to a pinned route.

You can expand PhraseLens by defining custom prompt templates in the main window's **Actions** section. Templates support variable interpolation:

```text
${sourceLang} -> Detected or chosen source language
${targetLang} -> Target language for output
${text}       -> User input or selected text
${context}    -> Text surrounding the selection, when captured
```

Example custom action (Grammar & Style Doctor):
```text
Analyze the following ${sourceLang} text for grammatical issues, awkward phrasing, and tone improvements. Provide concise suggestions in ${targetLang}:

${text}
```

---

## 📂 Project Structure

```text
Sources/PhraseLens/
├── App/          # Application entry, lifecycle, and environment state
├── Models/       # Settings, provider profiles, action templates, history models
├── Services/     # Translation clients, Accessibility, Vision OCR, TTS, hotkeys
└── Views/        # SwiftUI workspace, compact pop-up, settings, history, actions
packaging/        # App icons (icns, png) and Info.plist metadata
scripts/          # Automation scripts for test, run, package, and icon generation
docs/             # Design system specifications and feature coverage matrix
```

---

## 📄 License & Acknowledgments

PhraseLens is released under the **GNU Affero General Public License v3.0 (AGPL-3.0)**. See the [LICENSE](LICENSE) and [NOTICE](NOTICE) files for details.

This project is a native Swift implementation built from the ground up, inspired by the concepts and behaviors of [NextAI Translator](https://github.com/nextai-translator/nextai-translator).
