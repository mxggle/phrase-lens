# Desktop feature coverage

This file maps the original desktop behaviors to their native implementation.

| Capability | Native implementation |
|---|---|
| Streaming translate | `TranslationClient` with provider-specific SSE/JSON decoders |
| Translate, polish, summarize, analyze, usage, context, synonyms, code | `PromptBuilder` and action tabs |
| OpenAI, ChatGPT API, Azure, Claude, Gemini, Ollama, Groq, DeepSeek, Moonshot, MiniMax, Cohere, Cerebras, ChatGLM, Kimi, TeamoRouter, custom | Editable provider profiles and native `URLSession` requests |
| Follow-up questions | Multi-turn thread under the result, suggested questions per content type, saved onto the result's history row |
| Selected-text lookup | macOS Accessibility API plus bounded surrounding context |
| Compact selection preview | Native SwiftUI preview with speech and explicit Edit actions |
| Selection pop-up | Compact translation panel under the selected text (from the selection's accessibility bounds, above it when there is no room below, beside the pointer when the bounds are unavailable), with its own compact action tab strip and a pin that keeps it open when you click elsewhere. Its height follows the content up to 70% of the display (640 pt at most) and its width can be dragged between 400 and 760 pt. With nothing selected, ⌥F opens it as a field to type into. A lookup parks the main window's work (`AppModel.parkWorkspace`) and gives it back when the pop-up is dismissed; the expand button hands the lookup to the main window instead (`SelectionPanelCoordinator.Exit`) |
| Screenshot OCR | Interactive `screencapture` region read with Live Text (VisionKit), Vision as the fallback. The text opens in the lookup pop-up beside the pointer, or in the workbench when Settings › Screen Text says so; the main window can turn see-through while you drag |
| Writing pop-up | `ComposeModel` reads the focused field (or its selection) through Accessibility, runs one of the actions in `writingActionIDs` (Compose and Polish by default) through `PromptBuilder.build(writing: true, option:)`, and writes the edited result back with `AccessibilityService.replaceComposed` — through Accessibility in native controls, pasted over ⌘A in web editors. An action's `options` (Compose ships Friends, Coworkers, Boss, Document) show as a chip row under it in both pop-ups and the main window; the picked option's instruction is appended to the system prompt, and clicking it again takes it off. The language switch shows only for actions that use `${targetLang}`. Action and language are remembered per app in `writingStylesByApp`, the option per app and action in `actionOptionChoices`. An option shipped later reaches a Compose saved with its own options once, through `shippedOptionsRevision`. Putting the pop-up away without writing keeps its finished answers (edits included) for two minutes: ⌥W on the same text in the same app brings them straight back |
| Result buttons | Per-action Copy, Replace, and Insert with a chosen primary button; Replace and Insert write back to the selection's own app through Accessibility or a verified paste — [design](result-commands.md) |
| TTS | `AVSpeechSynthesizer` with source-text autoplay, manual source and result playback in each pane's own language, and cancellation |
| Pronunciation readings | `PronunciationGuide` per language, applied by `PromptBuilder` to the looked-up term and to short translations |
| History | Atomic JSON storage, search, restore, delete; the star is offered for sentences and passages, while a word row carries the bookmark |
| Saved words | The bookmark (`AppModel.collect`) saves a word with its explanation to `vocabulary.json` and enrolls its term in review, first due tomorrow. Listed in Study › Terms › Saved (`LearningTermFilter.collected`) with AI filing and facets; double-clicking a card opens the term's page. Words saved before the bookmark meant review can be enrolled together, ten a day (`LearningModel.enrollSpread`) |
| Study record | `LearningLedger` files lookups into `learning.json`: repeats, sentences, senses, follow-ups — [design](learning-assistant.md) |
| Learner memory | `PromptBuilder.applyingLearnerMemory` hands the record to explanations; follow-up chips ordered by habit |
| Related terms and cards | Local candidates (`LearningRelations`) judged by `LearningAnnotator`; memory cards and weekly diagnosis by `LearningCoach` |
| Review | `ReviewScheduler` spaced repetition, with a re-lookup counted as a lapse |
| Study assistant | Tool-using chat over the record (`AgentClient`, `LearningTools`), native for Anthropic and OpenAI-compatible connections |
| Custom actions | Editable prompts with source, target, and text variables, an icon of their own (`symbol`), and where each action appears: the main window (`hiddenActionIDs`), the ⌥F pop-up (`popupHiddenActionIDs`, with its own default in `popupDefaultActionID`) and the ⌥W pop-up (`writingActionIDs`). The editor has a "Try it" box that runs the unsaved draft through `AppModel.tryAction` without touching history. An unrenamed preset is shown in the interface language (`displayName`) |
| Global shortcuts | Carbon hot-key registration with conflict reporting by action (`AppModel.shortcutErrors`), shown on the Settings page that holds the shortcut (`HotKeyAction.settingsPane`). Inside the app one key grammar holds on every surface: ↩ primary command, Tab option, ⌘1–9 action, ⌘L language, ⌘R ask again, ⌘. stop, ⇧⌘C copy, and ⌘K follow-up in the main window |
| Menu bar | `MenuBarExtra` with every entry point (look up, write, OCR, main window) beside the shortcut the reader set, today's review count, settings and quit |
| Launch at login | `SMAppService.mainApp` |
| Proxy | Ephemeral `URLSessionConfiguration` proxy settings |
| Theme and window behavior | System/light/dark, always-on-top, auto-hide, Dock policy |
| Settings | One page per way in (`SettingsPane`): General (languages, main window, appearance), AI Connections, Lookup Pop-up, Writing Pop-up, Screen Text, then Speech, Study, Network, Getting Started, About. Each entry page leads with its shortcut and the permission it needs (Accessibility, or Screen Recording via `CGPreflightScreenCaptureAccess`) |
| Setup guide | Five steps ending in practice: the guide ticks ⌥F and ⌥W off as they are pressed in other apps (`AppModel.practicedHotKeys`) |
| Credential storage | AES-GCM sealed file in Application Support, key derived from the Mac's hardware UUID |

## Verification boundaries

The built-in self-test verifies prompt isolation, the 1,600-character context
bound, endpoint policy, provider stream decoding, shortcut parsing, credential
storage round-trips, and model catalog paging, ordering and cache keying. The
release build runs with warnings treated as errors and the bundle is checked by
strict `codesign` verification.

Live provider calls require the user's own credentials or local Ollama model.
Accessibility and Screen Recording behaviors require the matching macOS
permissions, so those boundaries must be accepted on the target Mac before the
global selection, writing, and screenshot workflows can complete.
