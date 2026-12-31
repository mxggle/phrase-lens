# Changelog

All notable changes to PhraseLens are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.19.1] — 2026-12-31

### Changed

- drop the first-launch workaround now that 0.19.0 is notarized.
- Add developer X profile to About (#26).

## [0.19.0] — 2026-12-05

### Added

- open screen text in the lookup pop-up beside the pointer (#25).

## [0.18.2] — 2026-11-28

### Fixed

- read vertical Japanese in screenshots with Live Text (#24).

## [0.18.1] — 2026-11-21

### Fixed

- read the sentence around a selection in Chrome (#23).

## [0.18.0] — 2026-11-08

### Added

- own session, typing with no selection, adaptive size, inline errors (#21).
- one key grammar, actions per surface, settings by way in, one way to save a word (#22).

## [0.17.1] — 2026-11-06

### Fixed

- keep running when macOS takes the menu bar item away (#20).

## [0.17.0] — 2026-11-06

### Added

- add a Document option for text that goes into a document (#19).

## [0.16.0] — 2026-11-01

### Added

- give each action its own options, with Compose and Polish in the ⌥W pop-up (#18).

### Changed

- give the ⌥W compose pop-up a section of its own (#17).

## [0.15.0] — 2026-10-31

### Added

- write messages in Japanese or English from any chat box, with a register to pick (#16).

## [0.14.1] — 2026-10-19

### Fixed

- lay out rendered Markdown in a plain stack to stop a main-thread hang (#15).

## [0.14.0] — 2026-10-18

### Added

- study center that learns from your lookups, with review and an assistant (#14).

## [0.13.0] — 2026-10-15

### Added

- PhraseLens for iOS with a Share sheet lookup action (#9).

### Fixed

- stop sending temperature to models that reject it (#11).
- stage each architecture's release build before lipo (#12).
- never send temperature to Claude models (#13).

## [0.12.1] — 2026-10-14

### Fixed

- update a visible pop-up in place instead of replaying its entrance (#7).
- send the v2 Sec-MS-GEC token Edge TTS now requires (#8).

## [0.12.0] — 2026-10-13

### Added

- set the default action from the tab bar.

## [0.11.0] — 2026-10-13

### Changed

- show only the AI result and remove the offline dictionary (#5).

## [0.10.1] — 2026-10-12

### Added

- serve the site at phrase-lens.nihongo.day (#3).
- add Vercel Web Analytics (#4).

### Changed

- publish Homebrew cask to mxggle/homebrew-tap.
- notarize app and DMG with Developer ID.
- let RELEASE_BUMP override the computed version bump.
- isolate planning tests from RELEASE_BUMP.

### Fixed

- keep the caret and IME input stable in prompt editors.

## [0.10.0] — 2026-10-09

### Added

- Named AI connections with independent credentials, multiple accounts per provider,
  explicit global defaults, and per-action connection and model routes.
- Preserve result routing and prompt context for follow-ups and restored history;
  reject removed or changed connections without silently switching providers.
- Migrate saved provider configurations and action model choices while retaining
  legacy data, and isolate model catalogs by connection and credential identity.
- Split word lookup out of Translate into a new built-in **Definition** action:
  an offline Dictionary tab plus an AI Definition tab with senses and examples.
- Per-action **result buttons**: alongside Copy, an action can offer **Replace**
  (write the answer over the selection) and **Insert** (write it after the
  selection), and choose which one is the highlighted primary button.
  Translate offers all three; Polish puts Replace first. The writing buttons
  appear only when the text was selected in an editable field in another app.

### Changed

- Translate now returns only the translation, single words included — no
  dictionary entry, examples, or source-word reading.
- Fold the result pane's Dictionary/AI switch, language, and commands into one
  header row, and move follow-up suggestions to the end of the answer so the
  composer is a single row.
- Give AI results more reading room: section spacing, looser line height,
  bold-line labels such as **Examples** rendered as section headings, and an
  example's translation kept under its example in a quieter tone.

### Fixed

- Post ⌘C for selection capture with the key the current keyboard layout
  assigns to C, instead of the ANSI position, which was ⌘J on Dvorak.
- Silently skip the writing shortcut when no editable input is focused or the
  field is empty. Check editability before requesting a translation.
- Make the main-window global shortcut hide the focused window when pressed
  again, while still raising a visible window that is behind another app.

### Added

- add AI connections, Definition action, and result buttons.

## [0.9.0] — 2026-09-27

### Added

- Check for updates from the app menu or Settings → About. Automatic checks and
  background download/install are separate opt-in preferences.
- Authenticate both update feeds and archives with Ed25519 signatures; verify
  release artifacts before publishing a complete GitHub release.
- Existing users must manually install this first updater-enabled release.
  Initial installation still requires macOS approval for an unnotarized app.

### Added

- add signed automatic app updates.

## [0.8.0] — 2026-09-27

### Added

- Filter translation history to favorites and access open, copy, favorite, and
  delete commands directly on history rows. Vocabulary cards now offer speak,
  copy, and delete commands on hover or selection.

### Changed

- Keep action names visible in the translator toolbar and move overflow actions
  into a More menu while keeping the selected action visible.
- Place Translate / Look Up and transient status beside the source text, and
  combine dictionary result navigation and copy into a single header.
- Move the persistent Getting Started entry into Settings while preserving the
  automatic guide on a fresh installation.
- Simplify library toolbars, group export and history clearing under More, and
  avoid duplicate vocabulary organization buttons.

### Fixed

- Show readable history previews without raw Markdown formatting.
- Open shortcut settings directly from the shortcut conflict warning.
- Use self-hiding overlay scrollbars in text editors to avoid empty scrollbar tracks.

### Added

- improve translator and library workflows.

## [0.7.2] — 2026-09-27

### Fixed

- download the latest macOS installer directly from English and Chinese download buttons.

## [0.7.1] — 2026-09-24

### Changed

- automate PhraseLens releases.

## [0.7.0] — 2026-09-24

### Added

- **Look up Japanese and English offline.** PhraseLens now bundles attributed dictionary
  packs with readings, inflected forms, definitions, and links to each source and license.
  Dictionary results stay separate from AI translation, can be copied with their sources,
  and can be saved to Vocabulary. The Japanese pack has documented coverage limits.
- **Get started with a guided setup.** A five-step guide helps choose a sign-in method,
  connect a provider, select a model, configure shortcuts and permissions, and try a sample
  translation. Advanced provider settings remain available when needed.
- **Use PhraseLens in English or Simplified Chinese.** The app, setup flow, menus, settings,
  accessibility labels, errors, and landing page now have English and Simplified Chinese
  versions, with an in-app language preference and system-language default.
- **Explain Usage turns a selected word or expression into a practical usage guide.** It says
  where the expression fits, whether it belongs to speech, writing, casual or formal language,
  shows its common patterns, calls out the mistake a learner is most likely to make, and gives
  three natural bilingual examples without forcing the term into a register where it does not
  belong.
- **Read a selected word and its translation aloud.** Japanese readings and Chinese pinyin
  are added to relevant terms, and translated results can now be spoken in the target
  language's voice.

- **A word or short phrase comes back with a reading you can pronounce.** Japanese is
  annotated in hiragana and Chinese in Hanyu Pinyin with tone marks — `垂直な（すいちょくな）`,
  `词语（cíyǔ）` — on the term you looked up and, now, on the translation itself: an answer
  you cannot say out loud is half a translation. The reading is resolved from the whole word
  and the text around it rather than character by character, which is what separates 生ビール
  from 生活 and 银行 from 行走. Only terms are annotated, never the prose explaining them,
  and never text being rewritten in place in another app's field.
- **The translation can be read aloud.** The result pane and the pop-up footer each have their
  own speak button, in the target language's voice, alongside the one that reads the source
  text. A Markdown answer is flattened first, so a dictionary entry is spoken as its prose
  rather than as its asterisks and code fences.

### Fixed

- **"No focused application is available." no longer interrupts a selection capture.**
  Selection capture asks the accessibility system which application holds keyboard
  focus, and that question has no answer while a menu is tracking or while PhraseLens
  is on screen as an accessory with only its pop-up panel — precisely the moments the
  menu bar item and the ⌥F menu shortcut run. The dead end was reported as a provider
  failure, so an alert appeared where nothing had actually gone wrong. Those entry
  points now aim at the application the user was working in before PhraseLens came
  forward, which is the selection they meant all along; if there is genuinely no
  application to read, it counts as nothing selected and stays quiet like an empty
  selection already does.
- **A long answer no longer runs off the bottom while it is being written.** The result
  pane follows the end of its own text, but it decided whether to keep following by
  measuring how far the end sat below the viewport — and appended text moves the end down
  by exactly the same amount a reader scrolling away does. The first paragraph that outgrew
  the pane therefore read as the reader leaving, and following stopped for the rest of the
  answer, which is how a thread ended up frozen on a stale paragraph while the newest one
  was still arriving. Growth and gestures are now told apart by what else moved, the pane
  catches up after the new text has been laid out rather than aiming at where the text used
  to end, and asking a question returns the reader to the end: an answer you just asked for
  is the one thing you are waiting to see.
- **Words in the pop-up can be selected again.** The whole pop-up was a drag handle, so
  any drag across a result moved the window instead of selecting the words it passed over.
  Dragging is now limited to the header strip, the way a title bar works, and the result,
  the captured text and the footer are left to their content.

## [0.6.0] — 2026-08-22

### Added

- **Saved words are filed for you, and the collection can be cut apart.** A vocabulary
  list past a screenful was a wall: a headword, a fixed expression and a whole sentence
  kept for its shape tiled together with nothing to tell them apart, and the only way
  back to one of them was remembering how it was spelled. Every word is now filed along
  five dimensions as it is saved — what kind of thing it is, its part of speech, the
  subject it belongs to, its register, and how hard it is, with the native rung ("N2",
  "B1") kept alongside for the languages that have one. Four of the five are closed
  sets, which is what lets the filter rail draw stable rows; topic is open, because what
  a reader's material is about is decided by the material, and a request offers the
  topics already in use back to the model so a collection converges on a handful of
  buckets instead of coining a synonym every twenty words.
- **A filter rail with counts that stay honest.** Rows inside a dimension widen the
  result; rows across dimensions narrow it. Each dimension's counts are taken with its
  own choices lifted, so arming *Word* leaves *Phrase* and *Sentence* standing with
  their real totals rather than collapsing every sibling to zero — no click lands
  somewhere empty. The rail folds into a pull-down on a narrow window.
- **Grouping.** Break the collection into pinned sections by any of the same dimensions,
  or by the month you collected it. Closed dimensions keep their declared order rather
  than sorting by size, and a word filed under two topics is browsable under both.
- **Organize.** Words collected before this existed are picked up by one pass, twenty per
  request through the provider you already configured, saving each batch as it lands so
  a cancelled or dropped run keeps everything it finished.

Every tag is optional at every layer. Words saved before this existed decode untouched,
a model that cannot judge a dimension is told to leave it out rather than guess, and
anything unfiled stays reachable through a *Not tagged* row instead of dropping out of
the collection. Tags are read on every launch from the file that holds the words
themselves, so an unrecognized value costs that value and not the collection.

### Fixed

- **The answer comes back in the language you picked, even when the source is a wall of
  another one.** Summarize, Analyze and Explain in Context all ended their command
  prompt with the material itself, and a model that reads several hundred words of
  Japanese last answers in Japanese. Each now closes on the line naming the target
  language, and the shared answer-language rule states outright that the material never
  overrides it. Words, examples and quotes stay in the source language; everything
  written *about* them is in yours.

## [0.5.3] — 2026-08-22

### Fixed

- **The beachball after a screenshot capture is gone.** A crop holding no text raised
  the error alert, and that alert arrived while the main window was still coming back
  from being hidden for the capture — so its backing surfaces were allocated and
  synchronised against a render server that was already rebuilding the window behind
  it, and the main thread sat there. Sampling a capture over a blank region put 929 ms
  on the main thread, 668 ms of it inside a Core Animation commit; the same capture
  over text cost 138 ms, because that path raises no alert. An empty crop is an outcome
  rather than a failure, so it now takes the route an empty selection already takes — a
  line in the status bar — and the same capture costs 103 ms.

## [0.5.2] — 2026-08-22

### Fixed

- **Screenshot OCR reads Chinese and Japanese again.** The recognizer was handed a
  fixed language list with English at its head. Vision does not try those languages in
  turn — it picks one model from the head of the list — so a Latin language in first
  place meant CJK text was dropped outright: a screenshot of Chinese or Japanese came
  back empty as "no text was found", and one that mixed scripts kept the English and
  turned the rest into glyph soup. The script is now detected from the screenshot
  itself, and a shot carrying Japanese, both Chinese scripts and English at once reads
  correctly.
- A capture could be read before it had finished being written. `screencapture` hands
  the interactive selection to a helper and can exit before that helper has flushed the
  PNG, so the single check for the finished file sometimes ran first and the capture was
  reported as cancelled. It now waits for the file to settle.
- A click that never became a drag no longer raises an error. The empty capture it
  writes used to travel all the way to a failed recognition; it is treated as a
  cancelled selection now, the same as pressing Escape.

## [0.5.1] — 2026-08-22

### Changed

- **The source box is always editable.** Text captured from another app used to
  arrive read-only, and editing it meant reaching for a pencil button in the pane's
  footer first. The box is now a plain editor whatever the text came from: a click
  puts the caret where it lands, and looking one word up and typing the next no
  longer costs a trip to the footer.
- **The translator's controls moved into the chrome they belong to.** The strip that
  held the action tabs and both language pickers above the split is gone. The tabs
  sit beside the section title in the top bar, each language picker sits in the
  header of the pane it describes with the swap button between them, and Collect and
  Copy sit in the result header — leaving the foot of that pane to the follow-up
  question alone.

### Fixed

- Editing captured text now drops the sentence that was captured around it. A word
  typed over a selection was still translated against the surrounding sentence of the
  *previous* selection.
- The language and action pickers draw their own fill, border, and trailing chevron.
  The menu style they used handed the label to an AppKit cell that kept the text and
  discarded the rest, then drew the indicator on the wrong edge.

## [0.5.0] — 2026-08-19

### Added

- **Sign in with your ChatGPT account.** OpenAI and ChatGPT API providers now offer
  an authentication mode next to the API key: sign in through the browser with OAuth
  2.0 PKCE, and translations run on your ChatGPT subscription through the Codex
  Responses backend instead of a Platform API key. The token is refreshed on its own
  when it expires, the models the subscription actually serves are listed from the
  backend's own catalog, and signing out removes the token.
- **The selection pop-up can be pinned.** It used to close on any click outside it,
  so glancing at the source app while reading a result threw the result away and the
  lookup had to be repeated. The pin in its title bar keeps it on screen until you
  close it with Escape or the close button; the choice is remembered, and Settings ›
  Selection carries the same switch as "Keep the pop-up open".

### Changed

- **Credentials no longer live in the Keychain.** A Keychain item can only be read
  by the code signature that wrote it, so switching provider — which reads the key
  for the provider you switched to — asked for the login password every time. Keys
  and OAuth tokens now sit in a `0600` file in PhraseLens's own Application Support
  folder, sealed with AES-GCM under a key derived from this Mac's hardware UUID, and
  are read once per launch. Nothing reads the Keychain on its own any more: when an
  earlier build left a key there, the provider's credential section offers an
  "Import from Keychain" button, and only pressing it raises the password panel.
- **One model control instead of two.** The model pop-up and the "Model ID override"
  field both edited the same setting, so a catalog choice and a hand-typed id fought
  over one value. There is now a single searchable model field: type to filter the
  provider's catalog, or type an id it does not list and use that.
- **The model catalog is remembered.** It used to live in the settings pane's own
  state, so leaving the pane threw it away and every visit began with a manual
  fetch. Catalogs are now stored per provider, endpoint and authentication mode,
  refreshed in the background when they are more than a day old, and kept when a
  refresh fails.

### Fixed

- Gemini's model list is paged, and only the first page was ever read — most of the
  catalog was missing from the picker.
- Catalogs that carry publication dates (OpenAI-compatible providers, Groq) list the
  newest models first instead of alphabetically; undated catalogs keep the order the
  provider chose.
- Embedding, rerank, transcription, speech and image models are filtered out for
  every provider, not just OpenAI. Picking one produced a failure that read like a
  bad API key.
- A failed catalog refresh no longer empties the model list.
- **The ChatGPT OAuth model list was mostly wrong.** Two things went wrong at once.
  The picker merged the fetched catalog with a hardcoded list, and six of those eight
  built-in names — gpt-5.4-nano, gpt-5.3-codex, gpt-5.2, gpt-5.2-codex, gpt-5.1-codex,
  gpt-5.1-codex-mini — are refused by the Codex backend for a ChatGPT account, so most
  of what the menu offered could not be used. Meanwhile the catalog request claimed
  client version 0.115.0, and the backend only lists models a client that old could
  drive, which hid gpt-5.5 and the gpt-5.6 family. The fetched catalog now stands on
  its own, and the request claims a version that reaches the current models.
- Codex models are ordered by the backend's own ranking and hidden by its own
  `visibility` field, rather than by a hand-kept list of slugs that went stale and a
  guess at which names looked internal.

## [0.4.0] — 2026-08-16

### Added

- **Follow-up questions.** Keep asking about a result without leaving it. The thread
  renders directly under the answer and shares its scroller, so the text you asked
  about stays on screen.
  - One-tap suggested questions, chosen by what you are reading: a word offers
    examples, nuance, collocations, word parts and a memory hook; a sentence offers a
    breakdown, grammar and rephrasings; code offers a walkthrough, risks and a better
    version.
  - <kbd>⌘</kbd><kbd>L</kbd> puts the cursor in the composer, and answers stream in
    turn by turn.
  - The whole exchange is sent as a real multi-turn conversation to every provider
    (OpenAI-compatible, Anthropic, Gemini, Ollama, Cohere): your original request, the
    answer it produced, and up to eight earlier turns.
  - Threads are saved onto the result's history entry — reopening it from History
    brings the conversation back with it.
- Self-tests covering prompt substitution for every built-in action, the Compare
  Synonyms structure, and how a request decides whether its answer is Markdown.

### Changed

- **Built-in prompts are now the templates you can see.** Each action kept a second,
  hand-written copy of its prompt in code, and the two had drifted; the editable
  template in Settings is now literally what gets sent. Only the branches a static
  template cannot express remain in code — Translate's single-word dictionary lookup,
  its silent variant for rewriting a focused field, and Explain in Context's fallback
  when no surrounding text was captured.
- **Every built-in prompt rewritten** around what a reader actually needs back:
  answers stay in one language throughout, stay shaped for a narrow panel, and name
  the sections they must produce. Analyze breaks a passage into translation,
  chunk-by-chunk breakdown, what is worth learning, and what to watch out for;
  Compare Synonyms leads with the decision guide and always includes an example
  sentence per word; Explain Code separates how it works from what to watch out for;
  Polishing leaves an already-good passage alone and never changes the language.
- Summarize now renders as Markdown by default, which is what its bullets were always
  meant to be.

### Fixed

- A single-word translation came back as a dictionary entry written in Markdown but
  was rendered literally, showing raw `**` and `###`. Markdown rendering now follows
  what the request asked the model for.
- A sidebar collapsed by dragging its divider could not be reopened.
- Focusing the follow-up composer while an answer streamed could pin a CPU core:
  SwiftUI and AppKit fought over first-responder status on every rebuild.

### Documentation

- The landing page gained a live follow-up section, the ⌘L shortcut, and an FAQ entry
  on what a follow-up sends back to the provider.
- This changelog.

## [0.3.1] — 2026-08-15

### Fixed

- Clicking the Dock icon after closing the main window did nothing; it now reopens.
- Replies cut off by a provider's length or safety limit are labelled as truncated
  instead of silently looking finished, and partial results survive a failed request.
- Switching between the selection pop-up and the main window no longer cancels an
  in-flight translation.
- Low-contrast caption text across the app.

### Added

- Inline error recovery in the selection pop-up: Retry, Open Settings, Stop, and
  expandable captured text.
- Shortcut recorder flags a clash with another action by name, arms one field at a
  time, and records function and arrow keys.
- Settings flags unsaved API keys before you navigate away and lets you remove one.
- Confirmation before destructive deletes in the library; redesigned vocabulary cards.
- Visible keyboard focus on buttons and toggles, not just text fields.
- Optional notarization in `package-app.sh`.

### Changed

- Markdown rendering is cached across re-renders instead of re-parsed every frame.

## [0.3.0] — 2026-08-14

### Added

- Keyboard action switching (<kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd>, <kbd>⌘</kbd><kbd>⇧</kbd><kbd>[</kbd> / <kbd>]</kbd>) and selection-panel motion.
- Landing page, deployed to GitHub Pages.

## [0.2.0] — 2026-08-14

### Added

- Native macOS app icon and a unified logo across the sidebar, selection panel and
  settings.
- High-density Compare Synonyms analysis: anchor line, comparison cards, quick
  decision guide.

### Changed

- The About pane resolves the bundle version dynamically.

[Unreleased]: https://github.com/mxggle/phrase-lens/compare/v0.19.1...HEAD
[0.19.1]: https://github.com/mxggle/phrase-lens/compare/v0.19.0...v0.19.1
[0.19.0]: https://github.com/mxggle/phrase-lens/compare/v0.18.2...v0.19.0
[0.18.2]: https://github.com/mxggle/phrase-lens/compare/v0.18.1...v0.18.2
[0.18.1]: https://github.com/mxggle/phrase-lens/compare/v0.18.0...v0.18.1
[0.18.0]: https://github.com/mxggle/phrase-lens/compare/v0.17.1...v0.18.0
[0.17.1]: https://github.com/mxggle/phrase-lens/compare/v0.17.0...v0.17.1
[0.17.0]: https://github.com/mxggle/phrase-lens/compare/v0.16.0...v0.17.0
[0.16.0]: https://github.com/mxggle/phrase-lens/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/mxggle/phrase-lens/compare/v0.14.1...v0.15.0
[0.14.1]: https://github.com/mxggle/phrase-lens/compare/v0.14.0...v0.14.1
[0.14.0]: https://github.com/mxggle/phrase-lens/compare/v0.13.0...v0.14.0
[0.13.0]: https://github.com/mxggle/phrase-lens/compare/v0.12.1...v0.13.0
[0.12.1]: https://github.com/mxggle/phrase-lens/compare/v0.12.0...v0.12.1
[0.12.0]: https://github.com/mxggle/phrase-lens/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/mxggle/phrase-lens/compare/v0.10.1...v0.11.0
[0.10.1]: https://github.com/mxggle/phrase-lens/compare/v0.10.0...v0.10.1
[0.10.0]: https://github.com/mxggle/phrase-lens/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/mxggle/phrase-lens/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/mxggle/phrase-lens/compare/v0.7.2...v0.8.0
[0.7.2]: https://github.com/mxggle/phrase-lens/compare/v0.7.1...v0.7.2
[0.7.1]: https://github.com/mxggle/phrase-lens/compare/v0.7.0...v0.7.1
[0.7.0]: https://github.com/mxggle/phrase-lens/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/mxggle/phrase-lens/compare/v0.5.3...v0.6.0
[0.5.3]: https://github.com/mxggle/phrase-lens/compare/v0.5.2...v0.5.3
[0.5.2]: https://github.com/mxggle/phrase-lens/compare/v0.5.1...v0.5.2
[0.5.1]: https://github.com/mxggle/phrase-lens/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/mxggle/phrase-lens/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/mxggle/phrase-lens/compare/v0.3.1...v0.4.0
[0.3.1]: https://github.com/mxggle/phrase-lens/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/mxggle/phrase-lens/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/mxggle/phrase-lens/releases/tag/v0.2.0
