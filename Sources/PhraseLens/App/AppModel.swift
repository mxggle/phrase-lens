import AppKit
import Combine
import Foundation
import os

/// Whether the armed action got the surrounding text it works from.
enum SelectionContextState: Sendable {
  /// The action does not read the text around the selection.
  case unused
  case captured
  case missing
}

/// How far along a run of the vocabulary tagger is.
///
/// Only the runs a reader asked for report here. A word filed the moment it is
/// collected reports nothing: that work is meant to be invisible, and a
/// progress strip appearing on its own would be the only sign of it.
struct VocabularyOrganizeProgress: Equatable, Sendable {
  var completed: Int
  var total: Int
}

/// Which pane's text the speech service is reading.
///
/// One synthesizer serves both panes, so the pane is what tells the two speak
/// buttons apart: the one that started the audio offers to stop it, and the
/// other still offers to speak its own text.
enum SpokenPane: Sendable {
  case source
  case result
}

/// How the result pane should lay the output out.
enum OutputRendering: Sendable {
  /// The armed action asked for plain text.
  case plain
  /// The armed action asked for Markdown.
  case markdown
  /// No action speaks for this output — restored history whose action has
  /// since been deleted or renamed. Only here does the text itself decide.
  case undetermined
}

@MainActor
final class AppModel: ObservableObject {
  @Published var inputText = "" {
    didSet {
      if oldValue != inputText {
        stopTranslation()
        outputText = ""
        errorMessage = nil
        resetFollowUps()
        statusMessage = L10n.isChinese ? "就绪" : "Ready"
      }
    }
  }
  @Published private(set) var translatorFocusToken = UUID()
  @Published private(set) var actionsFocusToken = UUID()
  /// Changes whenever something asks for the study section, carrying the term
  /// to open there, if any.
  @Published private(set) var learningFocusToken = UUID()
  @Published var outputText = ""
  @Published private(set) var outputRendering: OutputRendering = .plain
  @Published var selectedActionID = TranslationAction.builtIns[0].id
  /// The app the current selection was read from, so an option picked
  /// there is remembered for that app.
  @Published private(set) var selectionBundleIdentifier: String?
  /// That app's name, for the pop-up's title and its write-back commands.
  @Published private(set) var selectionApplicationName: String?
  /// Where the selection sits on screen, in AppKit coordinates, so the pop-up
  /// can open under the words rather than wherever the pointer was left.
  private(set) var selectionAnchorRect: CGRect?
  /// The selection shortcut found nothing selected, and opened the pop-up as
  /// a field to type the word into instead.
  @Published private(set) var selectionWasEmpty = false
  /// Changes each time the selection shortcut fills the pop-up, so a pop-up
  /// that is already on screen knows to start over on the new lookup.
  @Published private(set) var selectionPopupSessionID = UUID()
  @Published var selectionContext: String?
  /// What the last selection capture managed to read. Drives the context
  /// badge, and gives a reader reporting "it did not pick up the sentence"
  /// something concrete to report.
  @Published private(set) var selectionDiagnostics: SelectionDiagnostics?
  /// The control the last selection was read from, for the commands that
  /// write an answer back. Only consulted while the input is that selection.
  @Published private(set) var insertionTarget: InsertionTarget?
  @Published var inputSource: InputSource = .manual
  @Published var isTranslating = false
  /// The questions asked about the current result, oldest first. The last one
  /// may still be streaming its answer.
  @Published private(set) var followUps: [FollowUpTurn] = []
  @Published private(set) var isAnsweringFollowUp = false
  /// Why the last follow-up failed. Shown beside the composer rather than in
  /// an alert: the result it belongs to is still on screen and still readable.
  @Published private(set) var followUpError: String?
  @Published var followUpDraft = ""
  /// Changes whenever a command outside the composer asks it for keyboard
  /// focus, which is the only way a menu item can reach a text field.
  @Published private(set) var followUpFocusToken = UUID()
  @Published var statusMessage = L10n.isChinese ? "就绪" : "Ready"
  @Published var errorMessage: String? {
    didSet {
      if errorMessage != oldValue { failedRequestCanRetry = false }
    }
  }
  /// The current error came from a request that running again might fix — a
  /// network or provider failure — rather than from setup that only Settings
  /// can change. Cleared by any other error, or none.
  @Published private(set) var failedRequestCanRetry = false
  @Published var history: [HistoryEntry] = []
  @Published var vocabulary: [VocabularyEntry] = []
  /// The filing run the reader started, or nil when none is running.
  @Published private(set) var vocabularyOrganizing: VocabularyOrganizeProgress?
  @Published var customActions: [TranslationAction] = []
  @Published private(set) var isActionLibraryLoaded = false
  private struct DeletedAction {
    var action: TranslationAction
    var index: Int
    var wasHidden: Bool
    var wasPopupHidden: Bool
    var wasDefault: Bool
    var wasSelected: Bool
  }
  @Published private var deletedActions: [DeletedAction] = []
  var lastDeletedActionName: String? { deletedActions.last?.action.name }
  var canUndoActionDeletion: Bool { !deletedActions.isEmpty }
  /// Why a global shortcut could not be registered, by the shortcut's action.
  @Published var shortcutErrors: [HotKeyAction: String] = [:]
  @Published private(set) var isAccessibilityTrusted = false
  /// Whether macOS lets this app capture the screen, which screen text (OCR)
  /// needs. Read without prompting; the prompt comes with the first capture.
  @Published private(set) var isScreenRecordingTrusted = false
  /// The global shortcuts used since launch. The setup guide's practice step
  /// ticks them off as the reader tries each one in another app.
  @Published private(set) var practicedHotKeys: Set<HotKeyAction> = []
  /// The pane whose text is being spoken, or nil when nothing is.
  @Published private(set) var speakingPane: SpokenPane?

  let settingsStore: SettingsStore
  let modelCatalog = ModelCatalogStore()
  let speech = SpeechService()
  let learning: LearningModel
  /// The writing shortcut's pop-up, which keeps its own state so a message
  /// being written never touches the translator's.
  let compose: ComposeModel

  private let client = TranslationClient()
  private let tagger = VocabularyTagger()
  private let library: LibraryStore
  private var actionPersistenceTask: Task<Void, Never>?
  private let accessibility = AccessibilityService()
  private let ocr = OCRService()
  private var translationTask: Task<Void, Never>?
  private var vocabularyTaggingTask: Task<Void, Never>?
  private var followUpTask: Task<Void, Never>?
  private var requestID = UUID()
  private var followUpRequestID = UUID()
  /// The history row the current result was filed under, so a thread built on
  /// top of it is saved to that same row instead of to a new one.
  private var currentHistoryID: UUID?
  private var currentResultRoute: ResultRoute?
  private var selectionCaptureID = UUID()
  private var restoredSourceLanguage: LanguageCode?
  /// The main window's work, set aside while the selection pop-up borrows
  /// the model for a lookup of its own.
  private var parkedWorkspace: ParkedWorkspace?
  private var cancellables = Set<AnyCancellable>()

  /// Everything the translator pane shows, as it stood before a lookup in the
  /// pop-up took the model over.
  private struct ParkedWorkspace {
    var inputText: String
    var outputText: String
    var outputRendering: OutputRendering
    var selectedActionID: UUID
    var selectionBundleIdentifier: String?
    var selectionApplicationName: String?
    var selectionContext: String?
    var selectionDiagnostics: SelectionDiagnostics?
    var insertionTarget: InsertionTarget?
    var inputSource: InputSource
    var followUps: [FollowUpTurn]
    var followUpDraft: String
    var currentHistoryID: UUID?
    var currentResultRoute: ResultRoute?
    var restoredSourceLanguage: LanguageCode?
    var errorMessage: String?
    var failedRequestCanRetry: Bool
    var statusMessage: String
  }

  init(settingsStore: SettingsStore = SettingsStore(), library: LibraryStore = LibraryStore(),
       integrateWithSystem: Bool = true) {
    self.settingsStore = settingsStore
    self.library = library
    learning = LearningModel(library: library, settingsStore: settingsStore)
    compose = ComposeModel(settingsStore: settingsStore)
    isActionLibraryLoaded = !integrateWithSystem
    isAccessibilityTrusted = integrateWithSystem && accessibility.isTrusted()
    selectedActionID =
      settingsStore.settings.resolvedDefaultAction(customActions: [])?.id
      ?? TranslationAction.builtIns[0].id
    speech.$errorMessage
      .compactMap { $0 }
      .sink { [weak self] message in self?.errorMessage = message }
      .store(in: &cancellables)
    // Audio that finished, failed, or was stopped from anywhere leaves no
    // pane speaking. Every start assigns the pane after calling `speak`,
    // which begins by stopping whatever was playing and lands here first.
    speech.$isSpeaking
      .filter { !$0 }
      .sink { [weak self] _ in self?.speakingPane = nil }
      .store(in: &cancellables)
    settingsStore.$settings
      .removeDuplicates { previous, current in
        previous.defaultActionID == current.defaultActionID
          && previous.installedBuiltInActionIDs == current.installedBuiltInActionIDs
          && previous.actionOrder == current.actionOrder
          && previous.hiddenActionIDs == current.hiddenActionIDs
          && previous.popupHiddenActionIDs == current.popupHiddenActionIDs
          && previous.builtInActionOverrides == current.builtInActionOverrides
      }
      .dropFirst()
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.reconcileActionSelection() }
      }
      .store(in: &cancellables)
    observeRuntimeSettings()
    connectLearning()
    if integrateWithSystem {
      Task { await loadLibrary() }
      configureHotKeys()
    }
  }

  /// Gives the study record what it needs from the rest of the app: the
  /// history it was filed from, and a way to save a word to Vocabulary.
  private func connectLearning() {
    learning.historyProvider = { [weak self] in self?.history ?? [] }
    learning.isCollected = { [weak self] term in
      guard let self else { return true }
      return self.vocabularyEntry(matching: term.display) != nil
        || self.vocabularyEntry(matching: term.headword) != nil
    }
    learning.onCollect = { [weak self] term, explanation in
      self?.collectFromLearning(term, explanation: explanation)
    }
  }

  /// Saves a term the reader keeps looking up to Vocabulary, filed like any
  /// other collected word.
  private func collectFromLearning(_ term: LearningTerm, explanation: String) {
    let entry = VocabularyEntry(
      word: term.headword,
      explanation: explanation,
      sourceLanguage: term.language,
      targetLanguage: settingsStore.settings.targetLanguage
    )
    guard !vocabulary.contains(where: { $0.matchesIdentity(of: entry) }) else { return }
    Task {
      do {
        try await library.addVocabulary(entry)
        vocabulary.insert(entry, at: 0)
        statusMessage = L10n.isChinese
          ? "反复查询的“\(term.headword)”已自动收藏"
          : "“\(term.headword)” keeps coming back, so it was saved"
        tagVocabulary([entry], announcing: false)
      } catch {
        // Unattended: the next sitting with this term tries again.
      }
    }
  }

  var allActions: [TranslationAction] {
    orderedActions
  }

  /// All available actions in the user's preferred display order. Hidden
  /// actions remain here so the Actions editor can manage them.
  var orderedActions: [TranslationAction] {
    settingsStore.settings.orderedActions(customActions: customActions)
  }

  /// The actions the main window offers.
  var visibleActions: [TranslationAction] {
    settingsStore.settings.orderedActions(
      customActions: customActions,
      includingHidden: false
    )
  }

  /// The actions the ⌥F pop-up offers, which the author sets apart from the
  /// main window's.
  var popupActions: [TranslationAction] {
    settingsStore.settings.popupActions(customActions: customActions)
  }

  /// The action the pop-up starts on: its own default, else the main
  /// window's, when the pop-up offers it, else the first one it does.
  var popupDefaultAction: TranslationAction? {
    let actions = popupActions
    let settings = settingsStore.settings
    return actions.first { $0.id == settings.popupDefaultActionID }
      ?? actions.first { $0.id == settings.defaultActionID }
      ?? actions.first
  }

  /// The option picked under the selected action, for the text on screen.
  var selectedOption: ActionOption? {
    selectedAction.flatMap { settingsStore.settings.chosenOption(for: $0, inApp: optionApp) }
  }

  /// Where an option choice is filed: the app a selection came from, or
  /// nowhere in particular for text typed or pasted into the window.
  private var optionApp: String? {
    inputSource == .selection ? selectionBundleIdentifier : nil
  }

  /// Clicking an option under the selected action picks it, and clicking the
  /// picked one takes it off. Either way the text on screen is asked again
  /// when `retranslate` says so, as picking another action does.
  func toggleOption(_ id: UUID, retranslate: Bool = true) {
    guard let action = selectedAction, action.availableOptions.contains(where: { $0.id == id }) else {
      return
    }
    let next = selectedOption?.id == id ? nil : id
    if !settingsStore.settings.remembersOption(next, for: action.id, inApp: optionApp) {
      settingsStore.settings.rememberOption(next, for: action.id, inApp: optionApp)
    }
    if retranslate, !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      translate()
    }
  }

  /// Tab and ⇧Tab: the next option under the selected action, starting from
  /// the first when none is picked, as in the writing pop-up. Returns whether
  /// the action had any options to step through.
  @discardableResult
  func cycleOption(backwards: Bool = false, retranslate: Bool = true) -> Bool {
    guard let options = selectedAction?.availableOptions, !options.isEmpty else { return false }
    let next: ActionOption
    if let index = options.firstIndex(where: { $0.id == selectedOption?.id }) {
      next = options[(index + (backwards ? -1 : 1) + options.count) % options.count]
    } else {
      next = backwards ? options[options.count - 1] : options[0]
    }
    toggleOption(next.id, retranslate: retranslate)
    return true
  }

  var selectedAction: TranslationAction? {
    // Either surface's: a lookup handed over from the pop-up keeps running the
    // action it was started with, even one the main window does not offer.
    (visibleActions + popupActions).first(where: { $0.id == selectedActionID })
      ?? settingsStore.settings.resolvedDefaultAction(customActions: customActions)
  }

  /// Whether the result is laid out as Markdown rather than shown literally.
  ///
  /// What the request asked the model for is the authority (see
  /// `PromptBuilder.expectsMarkdown`): a model that answers in Markdown anyway
  /// does not get to override an author who turned the switch off. Inspecting
  /// the text is a last resort, for output whose action no longer exists.
  var outputUsesMarkdown: Bool {
    switch outputRendering {
    case .markdown: true
    case .plain: false
    case .undetermined: MarkdownParser.looksLikeMarkdown(outputText)
    }
  }

  var visibleSourceLanguages: [LanguageCode] {
    let favorites = normalizedFavoriteLanguages()
    return [.auto] + favorites
  }

  var visibleTargetLanguages: [LanguageCode] {
    normalizedFavoriteLanguages()
  }

  /// Whether the armed action has the surrounding text it needs.
  ///
  /// Only actions that read `${context}` report anything: for the rest there
  /// is no such thing as a missing context, and a badge saying so would be
  /// noise on every capture.
  var selectionContextState: SelectionContextState {
    guard inputSource == .selection, selectedAction?.usesSelectionContext == true else { return .unused }
    return PromptBuilder.hasMeaningfulContext(selectionContext, for: inputText)
      ? .captured
      : .missing
  }

  /// The captured surrounding text, trimmed to something a tooltip can hold.
  var selectionContextPreview: String? {
    guard
      let context = selectionContext?.trimmingCharacters(in: .whitespacesAndNewlines),
      !context.isEmpty
    else { return nil }
    let preview = context.count > 320 ? String(context.prefix(320)) + "…" : context
    return "Surrounding text captured with the selection:\n\n\(preview)"
  }

  /// What the capture actually saw, for the reader whose sentence was not
  /// picked up. Roles and counts only — the text itself is theirs.
  var selectionCaptureSummary: String {
    var lines = [
      "No surrounding text could be read from the source app, "
        + "so this action explains the selection on its own."
    ]
    if let diagnostics = selectionDiagnostics {
      let timedOut = diagnostics.traversalTruncated ? " · search hit its time limit" : ""
      lines.append(
        "Focused control: \(diagnostics.focusedRole ?? "unknown") · "
          + "\(diagnostics.candidateCount) elements · "
          + "\(diagnostics.textSegmentCount) text blocks\(timedOut)"
      )
    }
    return lines.joined(separator: "\n\n")
  }

  var isAccessibilityPermissionError: Bool {
    errorMessage == TranslationError.accessibilityPermissionRequired.localizedDescription
  }

  /// Whether the current failure is something only Settings can fix, so a
  /// surface showing it can offer that route instead of a retry that would
  /// reproduce the same error. Matched against the errors themselves rather
  /// than against copied strings, as the accessibility case above is.
  var isConfigurationError: Bool {
    guard let errorMessage else { return false }
    return errorMessage == TranslationError.missingAPIKey.localizedDescription
      || errorMessage == TranslationError.missingOAuthCredentials.localizedDescription
      || errorMessage == TranslationError.oauthExpired.localizedDescription
      || errorMessage.hasPrefix(TranslationError.invalidEndpoint("").localizedDescription)
  }

  var canCopyResult: Bool { !outputText.isEmpty }

  /// Whether the answer on screen was asked for the text, action, option and
  /// language now set. Until one of them changes, running again only asks
  /// for another answer, so the run command steps down from primary and the
  /// follow-up composer is the one lit command in the window.
  var resultIsCurrent: Bool {
    guard !outputText.isEmpty, let route = currentResultRoute, let action = selectedAction else { return false }
    return route.text == inputText.trimmingCharacters(in: .whitespacesAndNewlines)
      && route.action.id == action.id
      && route.option?.id == selectedOption?.id
      && (!action.usesTargetLanguage || route.target == settingsStore.settings.targetLanguage)
  }

  func translate() {
    translateWithAI()
  }

  func translateWithAI(actionOverride: TranslationAction? = nil) {
    guard let action = actionOverride ?? selectedAction else { return }
    let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else {
      errorMessage = TranslationError.noInput.localizedDescription
      return
    }

    translationTask?.cancel()
    requestID = UUID()
    let activeRequest = requestID
    outputText = ""
    // The thread hangs off the answer that is about to be replaced.
    resetFollowUps()
    errorMessage = nil
    isTranslating = true

    let settings = settingsStore.settings
    let source = TranslationSourceResolver.resolve(
      text,
      configuredSource: settings.sourceLanguage,
      inputSource: inputSource,
      restoredSource: restoredSourceLanguage
    )
    let target = settings.targetLanguage
    outputRendering = PromptBuilder.expectsMarkdown(action, text: text) ? .markdown : .plain
    let context = selectionContext
    let option = settings.chosenOption(for: action, inApp: optionApp)
    let prompt = PromptBuilder.build(
      text: text,
      source: source,
      target: target,
      action: action,
      selectionContext: context,
      option: option,
      memory: learning.memory(for: text, language: source)
    )
    let connection: AIConnection
    let configuration: ProviderConfiguration
    do { (connection, configuration) = try settingsStore.resolve(action) }
    catch { isTranslating = false; errorMessage = error.localizedDescription; return }
    statusMessage = L10n.isChinese
      ? "正在连接 \(connection.name)…"
      : "Connecting to \(connection.name)…"
    let resultRoute = ResultRoute(connectionID: connection.id, configuration: configuration, credentialRevision: connection.credentialRevision, proxy: settings.proxy, action: action, source: source, target: target, text: text, selectionContext: context, option: option)
    currentResultRoute = resultRoute
    let proxy = settings.proxy

    translationTask = Task {
      // Held outside the `do` so a failure can still flush it: the UI is
      // updated on a 50 ms throttle, and text that arrived inside the last
      // tick is as real as the rest of the answer.
      var streamedText = ""
      do {
        let (key, accountId) = try await settingsStore.validCredentials(for: connection, proxy: proxy)
        streamedText.reserveCapacity(min(max(text.utf8.count, 1_024), 65_536))
        let clock = ContinuousClock()
        var nextUIUpdate = clock.now

        for try await chunk in client.stream(
          prompt: prompt,
          configuration: configuration,
          apiKey: key,
          accountId: accountId,
          proxy: proxy
        ) {
          guard requestID == activeRequest else { return }
          streamedText.append(chunk)
          let now = clock.now
          if now >= nextUIUpdate {
            outputText = streamedText
            statusMessage = action.progressTitle
            nextUIUpdate = now.advanced(by: .milliseconds(50))
          }
        }
        guard requestID == activeRequest else { return }
        outputText = streamedText
        isTranslating = false
        statusMessage = L10n.isChinese ? "完成" : "Completed"
        guard !streamedText.isEmpty else {
          throw TranslationError.invalidResponse
        }
        try await recordHistory(
          HistoryEntry(
            sourceText: text,
            translatedText: streamedText,
            sourceLanguage: source,
            targetLanguage: target,
            actionName: action.name,
            provider: configuration.provider,
            model: configuration.model,
            selectionContext: context, resultRoute: resultRoute
          )
        )
        if settings.autoSpeakSelection {
          speech.speak(
            text,
            language: source,
            rate: settings.speechRate,
            volume: settings.speechVolume,
            provider: settings.resolvedTTSProvider
          )
          speakingPane = .source
        }
      } catch let error as TranslationError where error == .cancelled {
        guard requestID == activeRequest else { return }
        outputText = streamedText
        isTranslating = false
        statusMessage = L10n.isChinese ? "已停止" : "Stopped"
      } catch {
        guard requestID == activeRequest else { return }
        outputText = streamedText
        isTranslating = false
        statusMessage = L10n.isChinese ? "失败" : "Failed"
        errorMessage = error.localizedDescription
        failedRequestCanRetry = !isConfigurationError
        // A provider that stopped early still answered. The text on screen is
        // as real as any other result and belongs in history; the message
        // above is what says it is a fragment.
        if case TranslationError.streamInterrupted = error, !streamedText.isEmpty {
          try? await recordHistory(
            HistoryEntry(
              sourceText: text,
              translatedText: streamedText,
              sourceLanguage: source,
              targetLanguage: target,
              actionName: action.name,
              provider: configuration.provider,
              model: configuration.model,
              selectionContext: context, resultRoute: resultRoute
            )
          )
        }
      }
    }
  }

  private func recordHistory(_ entry: HistoryEntry) async throws {
    try await library.addHistory(entry)
    history.insert(entry, at: 0)
    currentHistoryID = entry.id
    learning.record(entry)
  }

  /// Calls off everything the translator is running, the follow-up thread
  /// included: both stream into the same pane, so one Stop has to reach both.
  func stopTranslation() {
    requestID = UUID()
    translationTask?.cancel()
    translationTask = nil
    isTranslating = false
    stopFollowUp()
    statusMessage = L10n.isChinese ? "已停止" : "Stopped"
  }

  /// Typing over text that arrived from somewhere else makes it the user's
  /// own. The provenance badge and the surrounding sentence captured with the
  /// selection both stop describing what is in the box on the first keystroke,
  /// so a keystroke is what drops them — sending the old context along with
  /// edited text would quietly translate the word against a sentence it is no
  /// longer part of.
  func editInputText(_ newValue: String) {
    guard newValue != inputText else { return }
    inputText = newValue
    guard inputSource != .manual else { return }
    inputSource = .manual
    selectionContext = nil
    selectionDiagnostics = nil
    restoredSourceLanguage = nil
  }

  func clear() {
    stopTranslation()
    inputText = ""
    outputText = ""
    outputRendering = .plain
    selectionContext = nil
    selectionDiagnostics = nil
    inputSource = .manual
    restoredSourceLanguage = nil
    resetFollowUps()
    errorMessage = nil
    statusMessage = L10n.isChinese ? "就绪" : "Ready"
  }

  func swapLanguages() {
    let source = settingsStore.settings.sourceLanguage
    guard source != .auto else { return }
    settingsStore.settings.sourceLanguage = settingsStore.settings.targetLanguage
    settingsStore.settings.targetLanguage = source
    if !outputText.isEmpty {
      let previousInput = inputText
      inputText = outputText
      outputText = previousInput
      outputRendering = .plain
      // The questions were asked about the answer that just became the input.
      resetFollowUps()
    }
  }

  func copyOutput() {
    let text = outputText
    guard !text.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(text, forType: .string)
    statusMessage = L10n.isChinese ? "已拷贝" : "Copied"
  }

  // MARK: - Result commands

  /// The editable control the current input was selected in, or nil when the
  /// input was typed, recognized, restored, or read from something that
  /// cannot be written to.
  var writableSource: InsertionTarget? {
    guard inputSource == .selection, let insertionTarget, insertionTarget.isEditable else {
      return nil
    }
    return insertionTarget
  }

  /// The commands drawn under the current answer, primary first.
  ///
  /// The action decides which commands its answer is good for; the source
  /// decides which of those can run. A selection read from a web page or a
  /// PDF leaves nothing to write back to, so the writing commands are left
  /// out rather than drawn disabled, and Copy moves up to primary.
  var offeredResultCommands: [ResultCommand] {
    let commands = (selectedAction?.resultCommands ?? [.copy])
      .filter { !$0.writesToSource || writableSource != nil }
    return commands.isEmpty ? [.copy] : commands
  }

  var primaryResultCommand: ResultCommand { offeredResultCommands.first ?? .copy }

  func canPerform(_ command: ResultCommand) -> Bool {
    guard command.writesToSource else { return canCopyResult }
    // Half an answer is not worth writing into someone's document.
    return writableSource != nil && !outputText.isEmpty && !isTranslating
  }

  func perform(_ command: ResultCommand) {
    guard canPerform(command) else { return }
    switch command {
    case .copy: copyOutput()
    case .replace: writeBack(.replace)
    case .insert: writeBack(.after)
    }
  }

  private func writeBack(_ placement: InsertionPlacement) {
    guard let target = writableSource else { return }
    let text = outputText
    let appName = target.applicationName ?? (L10n.isChinese ? "原应用" : "the source app")
    // The pop-up holds key focus while it is open, and the source app needs it
    // back before it will take a paste. Closing it is also simply what is
    // wanted: the answer has gone where it was meant to.
    let fromPanel = SelectionPanelCoordinator.shared.isVisible
    let lookup = selectionCaptureID
    // Not a dismissal: the lookup is still the pop-up's until the write lands,
    // and a failed write brings the pop-up back to say so.
    SelectionPanelCoordinator.shared.close(as: .suspension)
    Task {
      do {
        let method = try await accessibility.write(text, placement: placement, into: target)
        // The captured range now holds the answer. A second write would
        // either fail its check or repeat the insertion, so the commands go.
        insertionTarget = nil
        statusMessage = placement == .replace
          ? (L10n.isChinese ? "已替换 \(appName) 中的文字" : "Replaced in \(appName)")
          : (L10n.isChinese ? "已插入到 \(appName)" : "Inserted into \(appName)")
        Self.writeBackLog.info(
          "write-back placement=\(placement == .replace ? "replace" : "after", privacy: .public) method=\(method == .accessibility ? "accessibility" : "paste", privacy: .public)"
        )
        // The answer went where it was meant to, which ends the lookup: the
        // main window gets back what the pop-up set aside. Unless the next
        // lookup has already started, in which case it is that one's to end.
        if fromPanel, selectionCaptureID == lookup {
          selectionPopupDidClose(handingOff: false)
        }
      } catch {
        guard selectionCaptureID == lookup else { return }
        errorMessage = error.localizedDescription
        if fromPanel {
          SelectionPanelCoordinator.shared.show(model: self)
        } else {
          WindowCoordinator.showMain()
        }
      }
    }
  }

  private static let writeBackLog = Logger(
    subsystem: Bundle.main.bundleIdentifier ?? "com.phraselens.app",
    category: "write-back"
  )

  /// Whether this pane is the one currently being read aloud.
  func isSpeaking(_ pane: SpokenPane) -> Bool {
    speech.isSpeaking && speakingPane == pane
  }

  func speakInput() {
    guard !isSpeaking(.source) else {
      speech.stop()
      return
    }
    let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return }
    let settings = settingsStore.settings
    let language = TranslationSourceResolver.resolve(
      text,
      configuredSource: settings.sourceLanguage,
      inputSource: inputSource,
      restoredSource: restoredSourceLanguage
    )
    speech.speak(
      text,
      language: language,
      rate: settings.speechRate,
      volume: settings.speechVolume,
      provider: settings.resolvedTTSProvider
    )
    speakingPane = .source
  }

  /// Reads the result aloud, in the language it was translated into.
  ///
  /// A reader who cannot pronounce the answer has half a translation, so the
  /// result pane speaks for itself rather than borrowing the source pane's
  /// voice: the target language chooses the voice, and a Markdown answer is
  /// flattened first so its markup is not read out as words.
  func speakOutput() {
    guard !isSpeaking(.result) else {
      speech.stop()
      return
    }
    let text = SpokenText.from(outputText, isMarkdown: outputUsesMarkdown)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return }
    let settings = settingsStore.settings
    speech.speak(
      text,
      language: settings.targetLanguage,
      rate: settings.speechRate,
      volume: settings.speechVolume,
      provider: settings.resolvedTTSProvider
    )
    speakingPane = .result
  }

  // MARK: - Follow-up thread

  /// Whether there is a finished result to ask about. A question asked while
  /// the answer is still arriving would be about half a paragraph.
  var canAskFollowUp: Bool {
    !isTranslating && !outputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  /// One-tap questions for the current result, minus the ones already asked —
  /// a chip that would repeat an answer already in the thread is noise.
  var followUpSuggestions: [FollowUpSuggestion] {
    guard canAskFollowUp else { return [] }
    let asked = Set(followUps.map(\.question))
    let suggestions = FollowUpSuggestion.suggestions(for: inputText, mode: selectedAction?.mode)
      .filter { !asked.contains($0.question) }
    return learning.ranked(suggestions, forTerm: FollowUpSuggestion.isShortPhrase(inputText))
  }

  /// Total streamed text in the result pane. The pane follows its own tail
  /// while text is arriving, and text arrives in both the result and the
  /// thread, so one measure has to cover both.
  var resultLength: Int {
    followUps.reduce(outputText.utf8.count) { total, turn in
      total + turn.question.utf8.count + turn.answer.utf8.count
    }
  }

  /// Asks about the result currently on screen.
  ///
  /// The question is appended before the request is made, so the thread shows
  /// what was asked while the answer is still on its way.
  func prepareFollowUp(_ question: String) throws -> (connection: AIConnection, configuration: ProviderConfiguration, prompt: TranslationPrompt, proxy: ProxySettings) {
    guard let route = currentResultRoute,
      let connection = settingsStore.settings.connections.first(where: { $0.id == route.connectionID }),
      connection.credentialRevision == route.credentialRevision else {
      throw TranslationError.provider(L10n.isChinese ? "原连接不可用。请明确选择连接并重新运行原动作。" : "The original connection is unavailable. Choose a connection and rerun the original action.")
    }
    var expected = connection.configuration
    expected.catalogIdentity = route.configuration.catalogIdentity
    expected.model = route.configuration.model
    guard expected == route.configuration else {
      throw TranslationError.provider(L10n.isChinese ? "原连接已更改。请重新运行原动作。" : "The original connection changed. Rerun the original action.")
    }
    let prompt = PromptBuilder.followUp(
      question: question,
      base: PromptBuilder.build(
        text: route.text, source: route.source, target: route.target, action: route.action,
        selectionContext: route.selectionContext,
        option: route.option
      ),
      answer: outputText, turns: followUps, target: route.target
    )

    return (connection, route.configuration, prompt, route.proxy)
  }

  func askFollowUp(_ rawQuestion: String) {
    let question = rawQuestion.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !question.isEmpty, canAskFollowUp else { return }
    // Follow-ups are only asked in the main window.
    mainWindowTookOverLookup()

    stopFollowUp()
    followUpError = nil
    followUpDraft = ""

    let prepared: (connection: AIConnection, configuration: ProviderConfiguration, prompt: TranslationPrompt, proxy: ProxySettings)
    do { prepared = try prepareFollowUp(question) }
    catch { followUpError = error.localizedDescription; return }
    let connection = prepared.connection
    let prompt = prepared.prompt
    let turn = FollowUpTurn(question: question, answer: "")
    followUps.append(turn)
    isAnsweringFollowUp = true
    statusMessage = L10n.isChinese ? "正在回答…" : "Answering…"

    followUpRequestID = UUID()
    let activeRequest = followUpRequestID
    let configuration = prepared.configuration
    let proxy = prepared.proxy

    followUpTask = Task {
      // Held outside the `do` for the same reason the translation stream holds
      // its own: text that arrived inside the last UI tick is part of the
      // answer even when the stream then failed.
      var streamedText = ""
      do {
        let (key, accountId) = try await settingsStore.validCredentials(for: connection, proxy: proxy)
        let clock = ContinuousClock()
        var nextUIUpdate = clock.now
        for try await chunk in client.stream(
          prompt: prompt,
          configuration: configuration,
          apiKey: key,
          accountId: accountId,
          proxy: proxy
        ) {
          guard followUpRequestID == activeRequest else { return }
          streamedText.append(chunk)
          let now = clock.now
          if now >= nextUIUpdate {
            update(turn.id, answer: streamedText)
            nextUIUpdate = now.advanced(by: .milliseconds(50))
          }
        }
        guard followUpRequestID == activeRequest else { return }
        update(turn.id, answer: streamedText)
        isAnsweringFollowUp = false
        guard !streamedText.isEmpty else { throw TranslationError.invalidResponse }
        statusMessage = L10n.isChinese ? "完成" : "Completed"
        await persistFollowUps()
      } catch let error as TranslationError where error == .cancelled {
        guard followUpRequestID == activeRequest else { return }
        await settleFollowUp(
          turn.id,
          question: question,
          text: streamedText,
          status: L10n.isChinese ? "已停止" : "Stopped"
        )
      } catch {
        guard followUpRequestID == activeRequest else { return }
        await settleFollowUp(
          turn.id,
          question: question,
          text: streamedText,
          status: L10n.isChinese ? "失败" : "Failed",
          error: error.localizedDescription
        )
      }
    }
  }

  func stopFollowUp() {
    followUpRequestID = UUID()
    followUpTask?.cancel()
    followUpTask = nil
    guard isAnsweringFollowUp else { return }
    isAnsweringFollowUp = false
    // A question with nothing under it is not a turn, only a stray heading.
    if let last = followUps.last, last.answer.isEmpty {
      followUps.removeLast()
      followUpDraft = last.question
    }
  }

  #if DEBUG
  /// Seeds one answered follow-up, so the thread can be photographed without
  /// a provider. `followUps` is private to the model, so the seed lives here.
  func seedPreviewFollowUp(question: String, answer: String) {
    followUps.append(FollowUpTurn(question: question, answer: answer))
  }

  /// A preview model does not integrate with the system, which is also what
  /// normally loads the library. A preview pointed at a library copy asks.
  func loadPreviewLibrary() {
    Task { await loadLibrary() }
  }

  /// Reads a real selection from another application and shows it in the
  /// pop-up with a canned answer, so Replace and Insert can be driven end to
  /// end without a provider. The source is brought back to the front first,
  /// as it is when the reader presses the shortcut over it.
  func previewCapture(from processIdentifier: pid_t, action: ActionMode, result: String) {
    Task {
      NSRunningApplication(processIdentifier: processIdentifier)?.activate(from: .current, options: [])
      try? await Task.sleep(for: .milliseconds(600))
      do {
        let snapshot = try await accessibility.currentSelection(
          from: processIdentifier,
          allowCopyFallback: false
        )
        inputSource = .selection
        inputText = snapshot.text
        insertionTarget = accessibility.insertionTarget(for: processIdentifier, selectedText: snapshot.text)
        selectedActionID = TranslationAction.builtIn(for: action).id
        outputText = result
        outputRendering = .plain
        statusMessage = "Ready"
        SelectionPanelCoordinator.shared.show(model: self)
      } catch {
        print("PREVIEW capture failed: \(error.localizedDescription)")
      }
    }
  }
  #endif

  func removeFollowUp(_ id: UUID) {
    guard let index = followUps.firstIndex(where: { $0.id == id }) else { return }
    if isAnsweringFollowUp, followUps[index].id == followUps.last?.id {
      stopFollowUp()
      return
    }
    followUps.remove(at: index)
    Task { await persistFollowUps() }
  }

  func copyFollowUpAnswer(_ id: UUID) {
    guard let turn = followUps.first(where: { $0.id == id }), !turn.answer.isEmpty else { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(turn.answer, forType: .string)
    statusMessage = L10n.isChinese ? "已拷贝" : "Copied"
  }

  func dismissFollowUpError() {
    followUpError = nil
  }

  /// Hands keyboard focus to the composer from a menu command.
  func requestFollowUpFocus() {
    guard canAskFollowUp else { return }
    followUpFocusToken = UUID()
  }

  private func update(_ id: UUID, answer: String) {
    guard let index = followUps.firstIndex(where: { $0.id == id }) else { return }
    followUps[index].answer = answer
  }

  /// Closes out a follow-up that stopped early. Whatever streamed before it
  /// stopped is a real partial answer and stays; a turn with nothing under it
  /// hands its question back to the composer so it can be asked again.
  private func settleFollowUp(
    _ id: UUID,
    question: String,
    text: String,
    status: String,
    error: String? = nil
  ) async {
    isAnsweringFollowUp = false
    statusMessage = status
    followUpError = error
    if text.isEmpty {
      followUps.removeAll { $0.id == id }
      if followUpDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        followUpDraft = question
      }
      return
    }
    update(id, answer: text)
    await persistFollowUps()
  }

  private func resetFollowUps() {
    stopFollowUp()
    followUps = []
    followUpDraft = ""
    followUpError = nil
    currentHistoryID = nil
    currentResultRoute = nil
  }

  /// Files the thread with the result it belongs to, so reopening that history
  /// row brings the whole conversation back rather than the first answer alone.
  private func persistFollowUps() async {
    guard let currentHistoryID,
      let index = history.firstIndex(where: { $0.id == currentHistoryID })
    else { return }
    let answered = followUps.filter { !$0.answer.isEmpty }
    history[index].followUps = answered.isEmpty ? nil : answered
    let updated = history[index]
    learning.recordFollowUps(for: updated)
    do {
      try await library.updateHistory(updated)
    } catch {
      errorMessage = error.localizedDescription
    }
  }

  func vocabularyEntry(matching text: String) -> VocabularyEntry? {
    let word = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !word.isEmpty else { return nil }
    return vocabulary.first {
      $0.dictionarySnapshot == nil && $0.word.localizedCaseInsensitiveCompare(word) == .orderedSame
    }
  }

  var isCurrentWordCollected: Bool {
    vocabularyEntry(matching: inputText) != nil
  }

  func toggleCollectCurrentWord() {
    let word = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !word.isEmpty else { return }
    if let existing = vocabularyEntry(matching: word) {
      removeCollectedWord(existing)
    } else {
      collectCurrentWord()
    }
  }

  private func removeCollectedWord(_ entry: VocabularyEntry) {
    vocabulary.removeAll { $0.id == entry.id }
    Task {
      do {
        try await library.removeVocabulary(ids: [entry.id])
        statusMessage = L10n.isChinese ? "已取消收藏" : "Removed from Saved"
      } catch {
        vocabulary.insert(entry, at: 0)
        errorMessage = error.localizedDescription
      }
    }
  }

  func collectCurrentWord() {
    let word = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !word.isEmpty, !outputText.isEmpty else { return }
    let settings = settingsStore.settings
    let source = TranslationSourceResolver.resolve(
      word,
      configuredSource: settings.sourceLanguage,
      inputSource: inputSource,
      restoredSource: restoredSourceLanguage
    )
    collect(word: word, explanation: outputText, source: source, target: settings.targetLanguage)
  }

  /// Whether a history row's word is saved. Only rows that looked up a word
  /// or a phrase can be: a sentence is kept with the history star instead.
  func isCollected(_ entry: HistoryEntry) -> Bool {
    vocabularyEntry(matching: entry.sourceText) != nil
  }

  /// Saves the word a history row looked up, with the answer it got then, or
  /// takes it back out.
  func toggleCollect(_ entry: HistoryEntry) {
    if let existing = vocabularyEntry(matching: entry.sourceText) {
      removeCollectedWord(existing)
    } else {
      collect(
        word: entry.sourceText.trimmingCharacters(in: .whitespacesAndNewlines),
        explanation: entry.translatedText,
        source: entry.sourceLanguage,
        target: entry.targetLanguage
      )
    }
  }

  /// The bookmark means "I want to learn this": the word is saved with its
  /// explanation, and its term joins the review queue. Taking the bookmark
  /// off later leaves the review alone; Study's term page removes it.
  private func collect(word: String, explanation: String, source: LanguageCode, target: LanguageCode) {
    guard !word.isEmpty, !explanation.isEmpty else { return }
    var entry = VocabularyEntry(
      word: word,
      explanation: explanation,
      sourceLanguage: source,
      targetLanguage: target
    )
    if let existing = vocabulary.first(where: { $0.matchesIdentity(of: entry) }) { entry.id = existing.id }
    let savedEntry = entry
    Task {
      let entry = savedEntry
      do {
        try await library.addVocabulary(entry)
        vocabulary.removeAll { $0.matchesIdentity(of: entry) }
        vocabulary.insert(entry, at: 0)
        let enrolled = enrollCollected(word: word, language: source)
        statusMessage = enrolled
          ? (L10n.isChinese ? "已收藏，并加入复习" : "Saved, and added to review")
          : (L10n.isChinese ? "已收藏" : "Saved")
        // Filed straight away, so the word is already browsable by the time
        // the reader next opens the library. It runs unattended: a failure
        // here leaves the word saved and unfiled, which the Organize command
        // picks up later.
        tagVocabulary([entry], announcing: false)
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  /// Puts a saved word's term into review, first due tomorrow like any term
  /// just looked up. Returns whether it was newly enrolled.
  @discardableResult
  private func enrollCollected(word: String, language: LanguageCode) -> Bool {
    guard learning.isEnabled, let term = learning.term(for: word, language: language), term.review == nil
    else { return false }
    learning.enroll(term.id, dueNow: false)
    return true
  }

  /// The saved words whose terms are recorded but not in review: those saved
  /// before the bookmark also meant review.
  var collectedTermsOutsideReview: [LearningTerm] {
    guard learning.isEnabled else { return [] }
    return vocabulary.compactMap { entry in
      learning.term(for: entry.word, language: entry.sourceLanguage)
    }
    .filter { $0.review == nil }
  }

  /// Enrolls every saved word that is not in review yet, spread over the
  /// coming days the way an imported backlog is.
  func enrollCollectedBacklog() {
    learning.enrollSpread(collectedTermsOutsideReview.map(\.id))
  }

  func restore(_ entry: HistoryEntry, showWindow: Bool = true) {
    stopTranslation()
    resetFollowUps()
    inputText = entry.sourceText
    outputText = entry.translatedText
    selectionContext = entry.selectionContext
    selectionDiagnostics = nil
    inputSource = .history
    restoredSourceLanguage = entry.sourceLanguage
    // The thread is reopened against its own history row, so questions asked
    // now are saved back to the same entry.
    followUps = entry.followUps ?? []
    currentResultRoute = entry.resultRoute
    currentHistoryID = entry.id
    settingsStore.settings.targetLanguage = entry.targetLanguage
    if let action = visibleActions.first(where: { $0.name == entry.actionName }) {
      selectedActionID = action.id
      outputRendering =
        PromptBuilder.expectsMarkdown(action, text: entry.sourceText)
        ? .markdown
        // Before Definition was split out, Translate answered a single word
        // with a Markdown dictionary entry, and history still holds those.
        : (action.mode == .translate ? .undetermined : .plain)
    } else {
      // The action that produced this entry is gone, so nothing here states
      // the author's intent — the stored text is all there is to go on.
      selectDefaultAction()
      outputRendering = .undetermined
    }
    // Lookups saved by the offline dictionary that Definition used to show.
    // They restore as Definition's plain-text answer.
    if entry.dictionarySnapshot != nil {
      selectedActionID = TranslationAction.builtIn(for: .definition).id
      outputRendering = .plain
    }
    statusMessage = entry.dictionarySnapshot == nil
      ? (L10n.isChinese ? "已恢复历史记录" : "History restored")
      : (L10n.isChinese ? "词典 · 历史查询" : "Dictionary · Saved lookup")
    if showWindow {
      openTranslator()
    }
  }

  func openActions() {
    actionsFocusToken = UUID()
    WindowCoordinator.showMain()
  }

  /// Opens the study section, on one term when given.
  func openLearning(termID: UUID? = nil, tab: LearningTab? = nil) {
    if let termID { learning.select(termID) }
    if let tab { learning.tab = tab }
    learningFocusToken = UUID()
    WindowCoordinator.showMain()
  }

  /// The language the text in the source box is read as, worked out the way a
  /// translation of it would work it out.
  var currentSourceLanguage: LanguageCode {
    TranslationSourceResolver.resolve(
      inputText,
      configuredSource: settingsStore.settings.sourceLanguage,
      inputSource: inputSource,
      restoredSource: restoredSourceLanguage
    )
  }

  func openTranslator() {
    translatorFocusToken = UUID()
    WindowCoordinator.showMain()
  }

  func toggleFavorite(_ entry: HistoryEntry) {
    guard let index = history.firstIndex(where: { $0.id == entry.id }) else { return }
    history[index].favorite.toggle()
    let updated = history[index]
    Task {
      do {
        try await library.updateHistory(updated)
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  func deleteHistory(ids: Set<UUID>) {
    history.removeAll { ids.contains($0.id) }
    learning.forget(historyIDs: ids)
    Task {
      do {
        try await library.removeHistory(ids: ids)
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  // MARK: - Filing saved words

  /// Words that have never been filed, or were filed under an older taxonomy.
  var unfiledVocabulary: [VocabularyEntry] {
    vocabulary.filter {
      ($0.tags?.taxonomyVersion ?? 0) < VocabularyTagger.taxonomyVersion
    }
  }

  /// How many there are, without building the list to find out — the library
  /// view asks on every layout pass.
  var unfiledVocabularyCount: Int {
    vocabulary.reduce(into: 0) { total, entry in
      if (entry.tags?.taxonomyVersion ?? 0) < VocabularyTagger.taxonomyVersion { total += 1 }
    }
  }

  var isOrganizingVocabulary: Bool { vocabularyOrganizing != nil }

  /// Files everything that is not filed yet.
  func organizeVocabulary() {
    tagVocabulary(unfiledVocabulary, announcing: true)
  }

  /// Files the given words again, whatever they are filed under now.
  func retagVocabulary(ids: Set<UUID>) {
    tagVocabulary(vocabulary.filter { ids.contains($0.id) }, announcing: true)
  }

  func cancelVocabularyOrganizing() {
    vocabularyTaggingTask?.cancel()
    vocabularyTaggingTask = nil
    vocabularyOrganizing = nil
    statusMessage = L10n.isChinese ? "已停止整理" : "Organizing stopped"
  }

  /// Sends words to the tagger in batches, saving each batch as it lands.
  ///
  /// Saving per batch rather than at the end is what makes a long run
  /// survivable: cancelling it, or losing the connection halfway through,
  /// keeps everything filed so far instead of spending the whole run for
  /// nothing.
  private func tagVocabulary(_ entries: [VocabularyEntry], announcing: Bool) {
    let entries = entries.filter { $0.dictionarySnapshot?.matches.allSatisfy { $0.dictionary.canUseWithAI } ?? true }
    guard !entries.isEmpty else { return }
    if announcing {
      vocabularyTaggingTask?.cancel()
    }

    let batches = stride(from: 0, to: entries.count, by: VocabularyTagger.batchSize).map {
      Array(entries[$0..<min($0 + VocabularyTagger.batchSize, entries.count)])
    }
    guard let (connection, configuration) = try? settingsStore.resolve(TranslationAction(name: "Vocabulary tagging")) else { return }
    let proxy = settingsStore.settings.proxy
    var topics = VocabularyFacets.rankedTopics(of: vocabulary)

    if announcing {
      vocabularyOrganizing = VocabularyOrganizeProgress(completed: 0, total: entries.count)
    }

    let task = Task { [tagger, library, settingsStore] in
      var filed = 0
      do {
        let (key, accountId) = try await settingsStore.validCredentials(for: connection, proxy: proxy)
        for batch in batches {
          try Task.checkCancellation()
          let tags = try await tagger.tag(
            batch,
            knownTopics: topics,
            configuration: configuration,
            apiKey: key,
            accountId: accountId,
            proxy: proxy
          )
          let updated = try await library.applyVocabularyTags(tags)
          vocabulary = updated
          // Later batches are offered the topics the earlier ones named, so a
          // single run converges on one set of buckets instead of coining a
          // synonym every twenty words.
          topics = VocabularyFacets.rankedTopics(of: updated)
          filed += batch.count
          if announcing {
            vocabularyOrganizing = VocabularyOrganizeProgress(
              completed: filed,
              total: entries.count
            )
          }
        }
        if announcing {
          statusMessage = L10n.isChinese
            ? "已智能分类 \(filed) 个生词"
            : (filed == 1 ? "1 word organized" : "\(filed) words organized")
        }
      } catch is CancellationError {
        // Stopped on purpose; whatever landed before the stop is already saved.
      } catch TranslationError.cancelled {
      } catch {
        if announcing { errorMessage = error.localizedDescription }
      }
      if announcing {
        vocabularyOrganizing = nil
        vocabularyTaggingTask = nil
      }
    }

    if announcing { vocabularyTaggingTask = task }
  }

  func deleteVocabulary(ids: Set<UUID>) {
    vocabulary.removeAll { ids.contains($0.id) }
    Task {
      do {
        try await library.removeVocabulary(ids: ids)
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  func saveCustomActions(_ actions: [TranslationAction]) {
    customActions = actions
    reconcileActionConfiguration()
    // Deleting and undoing can enqueue writes back-to-back. Preserve their order
    // so an older snapshot can never resurrect a later deletion on disk.
    let previous = actionPersistenceTask
    actionPersistenceTask = Task {
      await previous?.value
      do {
        try await library.saveCustomActions(actions)
        statusMessage = L10n.isChinese ? "动作已保存" : "Actions saved"
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }

  func flushActionPersistence() async {
    await actionPersistenceTask?.value
  }

  func updateAction(_ action: TranslationAction) {
    if action.isBuiltIn {
      settingsStore.settings.setBuiltInOverride(action)
      reconcileActionSelection()
      return
    }
    guard let index = customActions.firstIndex(where: { $0.id == action.id }) else { return }
    var updated = customActions
    updated[index] = action
    saveCustomActions(updated)
  }

  func setActionHidden(_ id: UUID, hidden: Bool) {
    guard orderedActions.contains(where: { $0.id == id }) else { return }
    if hidden {
      guard visibleActions.count > 1 else { return }
      settingsStore.settings.hiddenActionIDs.insert(id)
    } else {
      settingsStore.settings.hiddenActionIDs.remove(id)
    }
    reconcileActionSelection()
  }

  func moveAction(_ id: UUID, to destination: Int) {
    var ids = orderedActions.map(\.id)
    guard let source = ids.firstIndex(of: id) else { return }
    let moved = ids.remove(at: source)
    ids.insert(moved, at: min(max(destination, 0), ids.count))
    settingsStore.settings.actionOrder = ids
  }

  func restoreActionDefaults(_ id: UUID) {
    guard TranslationAction.factoryBuiltIn(for: id) != nil else { return }
    settingsStore.settings.resetBuiltInAction(id)
    reconcileActionSelection()
  }

  func addActionTemplates(_ ids: [UUID]) {
    guard isActionLibraryLoaded else { return }
    let missing = Set(ids).subtracting(settingsStore.settings.installedBuiltInActionIDs)
    settingsStore.settings.addActionTemplates(ids, customActions: customActions)
    // Re-adding a template is an explicit choice of the factory version.
    deletedActions.removeAll { missing.contains($0.action.id) }
    reconcileActionSelection()
  }

  func restoreMissingDefaultActions() {
    addActionTemplates(TranslationAction.defaultOrder)
  }

  func deleteAction(_ id: UUID) {
    guard isActionLibraryLoaded,
      let index = orderedActions.firstIndex(where: { $0.id == id }) else { return }
    let action = orderedActions[index]
    let settings = settingsStore.settings
    deletedActions.append(DeletedAction(action: action, index: index,
      wasHidden: settings.hiddenActionIDs.contains(id),
      wasPopupHidden: settings.popupHiddenActionIDs.contains(id),
      wasDefault: settings.defaultActionID == id, wasSelected: selectedActionID == id))
    if selectedActionID == id {
      stopTranslation()
    }
    var updated = settings
    updated.installedBuiltInActionIDs.remove(id)
    updated.builtInActionOverrides.removeAll { $0.id == id }
    updated.actionOrder.removeAll { $0 == id }
    updated.hiddenActionIDs.remove(id)
    updated.popupHiddenActionIDs.remove(id)
    customActions.removeAll { $0.id == id }
    settingsStore.settings = updated
    if !action.isBuiltIn { saveCustomActions(customActions) }
    reconcileActionSelection()
  }

  /// Restores only the deleted item, so edits to other actions remain intact.
  func undoActionDeletion() {
    guard isActionLibraryLoaded, let deleted = deletedActions.popLast() else { return }
    let action = deleted.action
    var updated = settingsStore.settings
    var order = orderedActions.map(\.id).filter { $0 != action.id }
    order.insert(action.id, at: min(deleted.index, order.count))
    updated.actionOrder = order
    if action.isBuiltIn {
      updated.installedBuiltInActionIDs.insert(action.id)
      updated.setBuiltInOverride(action)
    } else {
      customActions.removeAll { $0.id == action.id }
      customActions.append(action)
    }
    if deleted.wasHidden { updated.hiddenActionIDs.insert(action.id) }
    else { updated.hiddenActionIDs.remove(action.id) }
    if deleted.wasPopupHidden { updated.popupHiddenActionIDs.insert(action.id) }
    else { updated.popupHiddenActionIDs.remove(action.id) }
    if deleted.wasDefault { updated.defaultActionID = action.id }
    settingsStore.settings = updated
    if !action.isBuiltIn { saveCustomActions(customActions) }
    if deleted.wasSelected { selectedActionID = action.id }
    reconcileActionSelection()
  }

  func setDefaultAction(_ id: UUID) {
    guard orderedActions.contains(where: { $0.id == id }) else {
      reconcileActionSelection(preferDefault: true)
      return
    }
    settingsStore.setDefaultAction(id)
    selectedActionID = id
  }

  /// Whether the lookup pop-up has key focus. A pinned pop-up stays up while
  /// the reader works in the main window, so being visible is not enough to
  /// make a shared command the pop-up's.
  var popupHasFocus: Bool { SelectionPanelCoordinator.shared.isKey }

  /// The main menu's commands act on the window with focus. When that is the
  /// main window while a pinned pop-up is still up, the main window takes the
  /// lookup over first, the way editing it or clicking its tabs does.
  func mainMenuCommandWillRun() {
    guard !popupHasFocus else { return }
    mainWindowTookOverLookup()
  }

  /// Arms an action from a surface that holds no binding of its own — the
  /// Translation menu and its ⌘1…⌘9 shortcuts. Mirrors what the tab bar does
  /// on click, so a keyboard switch re-runs the same way a click does.
  func selectAction(_ id: UUID) {
    let surfaceActions = popupHasFocus ? popupActions : visibleActions
    guard id != selectedActionID, surfaceActions.contains(where: { $0.id == id }) else { return }
    mainMenuCommandWillRun()
    selectedActionID = id
    guard settingsStore.settings.autoTranslate,
      !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    else { return }
    translate()
  }

  /// Steps through the visible actions, wrapping at both ends, for ⌘⇧] / ⌘⇧[.
  func cycleAction(by offset: Int) {
    let actions = popupHasFocus ? popupActions : visibleActions
    guard actions.count > 1 else { return }
    let current = actions.firstIndex(where: { $0.id == selectedActionID }) ?? 0
    let next = (current + offset % actions.count + actions.count) % actions.count
    selectAction(actions[next].id)
  }

  /// ⌘L: the next of the reader's target languages, the same key the writing
  /// pop-up uses for its language. An answer already on screen is asked
  /// again in the new one, since reading it in another language is the point.
  func cycleTargetLanguage() {
    let languages = visibleTargetLanguages
    guard languages.count > 1 else { return }
    let current = languages.firstIndex(of: settingsStore.settings.targetLanguage) ?? -1
    settingsStore.settings.targetLanguage = languages[(current + 1) % languages.count]
    if !outputText.isEmpty || isTranslating {
      regenerate()
    }
  }

  /// The action editor's "Try it": an action as the editor has it, unsaved
  /// edits included, run on a sample without touching the workbench or
  /// filing anything in history. Writing-only actions are asked the way the
  /// writing pop-up asks them.
  func tryAction(
    _ action: TranslationAction,
    on text: String,
    option: ActionOption?
  ) async throws -> AsyncThrowingStream<String, Error> {
    let settings = settingsStore.settings
    let writingOnly = settings.writingActionIDs.contains(action.id)
      && settings.hiddenActionIDs.contains(action.id)
      && settings.popupHiddenActionIDs.contains(action.id)
    let prompt = PromptBuilder.build(
      text: text,
      source: writingOnly ? .auto : TranslationSourceResolver.resolve(
        text, configuredSource: settings.sourceLanguage, inputSource: .manual
      ),
      target: settings.targetLanguage,
      action: action,
      writing: writingOnly,
      option: option
    )
    let (connection, configuration) = try settingsStore.resolve(action)
    let (key, accountId) = try await settingsStore.validCredentials(for: connection, proxy: settings.proxy)
    return client.stream(
      prompt: prompt,
      configuration: configuration,
      apiKey: key,
      accountId: accountId,
      proxy: settings.proxy
    )
  }

  /// ⌘R: asks again for the text on screen, for a different answer.
  func regenerate() {
    guard !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, selectedAction != nil else {
      return
    }
    translate()
  }

  func configureHotKeys() {
    shortcutErrors = GlobalHotKeyManager.shared.register(
      shortcuts: settingsStore.settings.shortcuts
    ) { [weak self] action, sourceProcessIdentifier in
      self?.handleHotKey(action, sourceProcessIdentifier: sourceProcessIdentifier)
    }
  }

  /// Applies settings whose effects live outside SwiftUI's view tree. These
  /// subscriptions remain active for the lifetime of the app, so changing a
  /// setting does not depend on a particular Settings pane being on screen.
  private func observeRuntimeSettings() {
    settingsStore.$settings
      .map(\.shortcuts)
      .removeDuplicates()
      .dropFirst()
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in self?.configureHotKeys() }
      }
      .store(in: &cancellables)

    settingsStore.$settings
      .map(\.showDockIcon)
      .removeDuplicates()
      .dropFirst()
      .sink { visible in
        Task { @MainActor in
          NSApp.setActivationPolicy(visible ? .regular : .accessory)
        }
      }
      .store(in: &cancellables)

    settingsStore.$settings
      .map(\.alwaysOnTop)
      .removeDuplicates()
      .dropFirst()
      .sink { alwaysOnTop in
        Task { @MainActor in
          WindowCoordinator.mainWindow()?.level = alwaysOnTop ? .floating : .normal
        }
      }
      .store(in: &cancellables)

    settingsStore.$settings
      .map(\.learningEnabled)
      .removeDuplicates()
      .dropFirst()
      .filter { $0 }
      .sink { [weak self] _ in
        Task { @MainActor [weak self] in
          guard let self else { return }
          await self.learning.backfillIfNeeded(history: self.history)
        }
      }
      .store(in: &cancellables)

    settingsStore.$settings
      .map(\.appLanguage)
      .removeDuplicates()
      .dropFirst()
      .sink { [weak self] _ in
        guard let self else { return }
        if self.statusMessage == "Ready" || self.statusMessage == "就绪" {
          self.statusMessage = L10n.isChinese ? "就绪" : "Ready"
        }
      }
      .store(in: &cancellables)
  }

  /// The failures in the order the shortcuts are listed, each led by the
  /// page and the keys it concerns.
  var shortcutErrorMessages: [String] {
    let shortcuts = settingsStore.settings.shortcuts
    return HotKeyAction.allCases.compactMap { action in
      shortcutErrors[action].map {
        "\(action.displayName) \(shortcuts.value(for: action))\(L10n.isChinese ? "：" : ": ")\($0)"
      }
    }
  }

  func handleHotKey(_ action: HotKeyAction, sourceProcessIdentifier: pid_t? = nil) {
    practicedHotKeys.insert(action)
    switch action {
    case .showWindow:
      WindowCoordinator.toggleMain()
    case .translateSelection:
      captureSelectionAndTranslate(
        compact: settingsStore.settings.useCompactSelectionPreview,
        sourceProcessIdentifier: sourceProcessIdentifier
      )
    case .screenshotOCR:
      captureOCR()
    case .writing:
      if settingsStore.settings.writingShowsPreview {
        compose.toggle(
          sourceProcessIdentifier: sourceProcessIdentifier,
          actions: settingsStore.settings.writingActions(customActions: customActions)
        )
      } else {
        translateFocusedInput(sourceProcessIdentifier: sourceProcessIdentifier)
      }
    }
  }

  func captureSelectionAndTranslate(
    compact: Bool = true,
    sourceProcessIdentifier: pid_t? = nil
  ) {
    stopTranslation()
    // The lookup is about to take the model over, so whatever the main window
    // was showing is set aside first. It comes back when the pop-up is
    // dismissed: a word looked up in passing must not cost the reader the
    // paragraph they were working on.
    parkWorkspace()
    selectionCaptureID = UUID()
    let activeCapture = selectionCaptureID
    inputText = ""
    outputText = ""
    outputRendering = .plain
    selectionContext = nil
    selectionDiagnostics = nil
    insertionTarget = nil
    selectionAnchorRect = nil
    selectionWasEmpty = false
    inputSource = .selection
    restoredSourceLanguage = nil
    resetFollowUps()
    errorMessage = nil
    statusMessage = L10n.isChinese ? "正在读取划选文字…" : "Reading selection…"

    // The menu bar extra and the ⌥F menu item reach this without a source
    // process, and by the time they run PhraseLens is the active application.
    // The selection the user means belongs to whichever app was in front
    // before, so fall back to that instead of inspecting ourselves.
    let sourceApplication =
      sourceProcessIdentifier ?? ActiveApplicationTracker.shared.lastExternalProcessIdentifier
    let runningApplication = sourceApplication.flatMap { NSRunningApplication(processIdentifier: $0) }
    selectionBundleIdentifier = runningApplication?.bundleIdentifier
    selectionApplicationName = runningApplication?.localizedName

    Task {
      do {
        let snapshot = try await accessibility.currentSelection(
          from: sourceApplication,
          allowCopyFallback: settingsStore.settings.useClipboardFallback
        )
        guard selectionCaptureID == activeCapture else { return }
        guard !snapshot.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
          throw TranslationError.selectionUnavailable
        }
        inputText = snapshot.text
        selectionContext = snapshot.surroundingText
        selectionDiagnostics = snapshot.diagnostics
        selectionAnchorRect = snapshot.screenRect.flatMap {
          AccessibilityService.appKitRect(fromAccessibility: $0)
        }
        insertionTarget = accessibility.insertionTarget(
          for: sourceApplication,
          selectedText: snapshot.text
        )
        statusMessage = L10n.isChinese ? "就绪" : "Ready"
        if compact { selectPopupDefaultAction() } else { selectDefaultAction() }
        if compact {
          selectionPopupSessionID = UUID()
          SelectionPanelCoordinator.shared.show(model: self)
        } else {
          // The main window is where this lookup lives, so there is nothing
          // to give back to it afterwards.
          parkedWorkspace = nil
          WindowCoordinator.showMain()
        }
        if settingsStore.settings.autoTranslate {
          translate()
        }
      } catch {
        guard selectionCaptureID == activeCapture else { return }
        // Nothing selected is not a failure. The pop-up opens as a field to
        // type the word into, rather than the shortcut doing nothing at all,
        // which reads as broken.
        if let error = error as? TranslationError, error == .selectionUnavailable {
          inputSource = .manual
          selectionBundleIdentifier = nil
          selectionApplicationName = nil
          statusMessage = L10n.isChinese ? "就绪" : "Ready"
          if compact { selectPopupDefaultAction() } else { selectDefaultAction() }
          if compact {
            selectionWasEmpty = true
            selectionPopupSessionID = UUID()
            SelectionPanelCoordinator.shared.show(model: self)
          } else {
            // The main window's own work comes back, with the caret in it.
            unparkWorkspace()
            openTranslator()
          }
          return
        }
        statusMessage = L10n.isChinese ? "未能读取选中文本" : "Selection unavailable"
        let message = error.localizedDescription
        if compact {
          errorMessage = message
          selectionPopupSessionID = UUID()
          SelectionPanelCoordinator.shared.show(model: self)
        } else {
          unparkWorkspace()
          errorMessage = message
          WindowCoordinator.showMain()
        }
      }
    }
  }

  // MARK: - Pop-up workspace

  /// Sets the translator's work aside before a lookup takes the model over.
  ///
  /// Only the main window's own work is parked. With the pop-up already on
  /// screen the model is holding the pop-up's last lookup, and what the window
  /// had is parked already. The empty state is parked too: an empty window
  /// should be empty again once the pop-up is gone, not show its leftovers.
  private func parkWorkspace() {
    guard parkedWorkspace == nil, !SelectionPanelCoordinator.shared.isVisible else { return }
    parkedWorkspace = ParkedWorkspace(
      inputText: inputText,
      outputText: outputText,
      outputRendering: outputRendering,
      selectedActionID: selectedActionID,
      selectionBundleIdentifier: selectionBundleIdentifier,
      selectionApplicationName: selectionApplicationName,
      selectionContext: selectionContext,
      selectionDiagnostics: selectionDiagnostics,
      insertionTarget: insertionTarget,
      inputSource: inputSource,
      followUps: followUps,
      followUpDraft: followUpDraft,
      currentHistoryID: currentHistoryID,
      currentResultRoute: currentResultRoute,
      restoredSourceLanguage: restoredSourceLanguage,
      errorMessage: errorMessage,
      failedRequestCanRetry: failedRequestCanRetry,
      statusMessage: statusMessage
    )
  }

  /// The reader worked in the main window while the pop-up was up — typed,
  /// ran an action, asked a follow-up. The two show the same lookup, and what
  /// the window shows is now theirs, so the lookup is handed over: the pop-up
  /// goes, and closing it can no longer put the old work back over the new.
  func mainWindowTookOverLookup() {
    guard SelectionPanelCoordinator.shared.isVisible else { return }
    SelectionPanelCoordinator.shared.close(as: .handOff)
  }

  /// Puts the main window's work back the way the lookup found it.
  private func unparkWorkspace() {
    guard let parked = parkedWorkspace else { return }
    parkedWorkspace = nil
    stopTranslation()
    // First, because setting the input clears the result, the thread, and
    // the error that belong to it.
    inputText = parked.inputText
    outputText = parked.outputText
    outputRendering = parked.outputRendering
    if visibleActions.contains(where: { $0.id == parked.selectedActionID }) {
      selectedActionID = parked.selectedActionID
    } else {
      selectDefaultAction()
    }
    selectionBundleIdentifier = parked.selectionBundleIdentifier
    selectionApplicationName = parked.selectionApplicationName
    selectionContext = parked.selectionContext
    selectionDiagnostics = parked.selectionDiagnostics
    insertionTarget = parked.insertionTarget
    inputSource = parked.inputSource
    followUps = parked.followUps
    followUpDraft = parked.followUpDraft
    followUpError = nil
    currentHistoryID = parked.currentHistoryID
    currentResultRoute = parked.currentResultRoute
    restoredSourceLanguage = parked.restoredSourceLanguage
    errorMessage = parked.errorMessage
    failedRequestCanRetry = parked.failedRequestCanRetry
    statusMessage = parked.statusMessage
    selectionAnchorRect = nil
    selectionWasEmpty = false
  }

  /// The pop-up is gone.
  ///
  /// Handed off — to the main window, or to Settings on the way to fixing
  /// it — the lookup stays and becomes the main window's. Dismissed, the main
  /// window gets back what it was showing, and a capture still in flight is
  /// called off, so it cannot reopen a pop-up the reader just waved away.
  func selectionPopupDidClose(handingOff: Bool) {
    guard !handingOff else {
      parkedWorkspace = nil
      return
    }
    selectionCaptureID = UUID()
    let closedLookup = selectionCaptureID
    // The panel draws from this model until its exit has finished, so giving
    // the work back at once would flash the main window's text in the pop-up
    // on its way out. A lookup started in the meantime keeps it parked.
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(PanelMotion.closeDuration))
      guard selectionCaptureID == closedLookup, !SelectionPanelCoordinator.shared.isVisible else { return }
      unparkWorkspace()
    }
  }

  /// Reads text off a part of the screen the reader drags across.
  ///
  /// From the shortcut or the menu bar, the text opens in the lookup pop-up
  /// beside the pointer, the way a selection does, unless the reader turned
  /// that off. From the main window's own capture button it fills the
  /// window's input instead: that is where the reader asked from.
  func captureOCR(intoWorkbench: Bool = false) {
    let settings = settingsStore.settings
    let inPopup = !intoWorkbench && settings.screenTextShowsPopup
    let concealed = settings.screenTextHidesMainWindow
      ? WindowCoordinator.concealMainWindowForCapture()
      : nil
    Task {
      let recognized: Result<String, any Error>
      do {
        recognized = .success(try await ocr.captureAndRecognize())
      } catch {
        recognized = .failure(error)
      }
      WindowCoordinator.revealAfterCapture(concealed)
      if inPopup {
        showScreenTextInPopup(recognized)
      } else {
        showScreenTextInWorkbench(recognized)
      }
    }
  }

  /// The recognized text as a lookup in the pop-up, with the main window's
  /// own work set aside until the pop-up is gone, as ⌥F does.
  private func showScreenTextInPopup(_ recognized: Result<String, any Error>) {
    var text = ""
    var failure: String?
    switch recognized {
    case .success(let recognizedText):
      text = recognizedText
    case .failure(let error as TranslationError) where error == .cancelled:
      // Escape, or a click that never became a drag: nothing was asked for,
      // so nothing opens.
      return
    case .failure(let error as TranslationError) where error == .noTextRecognized:
      // Nothing readable in the crop. The pop-up still opens, as a field to
      // type into, the way ⌥F does with nothing selected.
      break
    case .failure(let error):
      failure = error.localizedDescription
    }

    // Everything from here to showing the pop-up runs in one go. Parking any
    // earlier, before the drag, would race a pinned or closing pop-up: the
    // drag itself is a click outside it.
    stopTranslation()
    parkWorkspace()
    selectionCaptureID = UUID()
    // First, because setting the input clears the result and the error.
    inputText = text
    outputText = ""
    outputRendering = .plain
    selectionContext = nil
    selectionDiagnostics = nil
    insertionTarget = nil
    selectionAnchorRect = nil
    selectionWasEmpty = false
    selectionBundleIdentifier = nil
    selectionApplicationName = nil
    inputSource = .ocr
    restoredSourceLanguage = nil
    resetFollowUps()
    errorMessage = failure
    statusMessage = L10n.isChinese ? "就绪" : "Ready"
    selectPopupDefaultAction()
    selectionPopupSessionID = UUID()
    SelectionPanelCoordinator.shared.show(model: self)
    if !text.isEmpty, failure == nil, settingsStore.settings.autoTranslate {
      translate()
    }
  }

  /// The recognized text in the main window's input, which the window then
  /// comes forward to show.
  private func showScreenTextInWorkbench(_ recognized: Result<String, any Error>) {
    do {
      let text = try recognized.get()
      inputText = text
      selectionContext = nil
      selectionDiagnostics = nil
      inputSource = .ocr
      restoredSourceLanguage = nil
      resetFollowUps()
      selectDefaultAction()
      WindowCoordinator.showMain()
      if settingsStore.settings.autoTranslate {
        self.translate()
      }
    } catch let error as TranslationError where error == .cancelled {
      WindowCoordinator.showMain()
      statusMessage = L10n.isChinese ? "已取消截屏识别" : "OCR cancelled"
    } catch let error as TranslationError where error == .noTextRecognized {
      // A crop that holds no text is an outcome, not a failure, and it is
      // reported the way an empty selection already is. The modal this used to
      // raise arrived while the window was still coming back from being hidden,
      // and its backing surfaces blocked the main thread in the render server
      // for most of a second — the beachball the user actually saw.
      WindowCoordinator.showMain()
      statusMessage = error.localizedDescription
    } catch {
      WindowCoordinator.showMain()
      errorMessage = error.localizedDescription
    }
  }

  /// The writing shortcut with the pop-up turned off: the action, language,
  /// and option the pop-up would open with in this app run straight away, and
  /// the answer replaces the text in the field.
  func translateFocusedInput(sourceProcessIdentifier: pid_t? = nil) {
    let settings = settingsStore.settings
    let actions = settings.writingActions(customActions: customActions)
    guard !actions.isEmpty else {
      errorMessage = L10n.isChinese
        ? "请先在动作配置里给一个动作打开“写作时可用”，再使用写作快捷键。"
        : "Turn on “Use when writing” for an action in Actions before using the writing shortcut."
      return
    }
    let bundleIdentifier = (sourceProcessIdentifier ?? ActiveApplicationTracker.shared.lastExternalProcessIdentifier)
      .flatMap { NSRunningApplication(processIdentifier: $0)?.bundleIdentifier }
    let style = settings.writingStyle(forApp: bundleIdentifier)
    let action = actions.first { $0.id == style.actionID } ?? actions[0]
    let option = settings.chosenOption(for: action, inApp: bundleIdentifier)
    Task {
      do {
        let original = try accessibility.currentEditableText()
        let source = LanguageDetector.detect(original)
        let prompt = PromptBuilder.build(
          text: original,
          source: source,
          target: style.language,
          action: action,
          writing: true,
          option: option
        )
        let (connection, configuration) = try settingsStore.resolve(action)
        let (key, accountId) = try await settingsStore.validCredentials(for: connection, proxy: settings.proxy)
        var replacement = ""
        for try await chunk in client.stream(
          prompt: prompt,
          configuration: configuration,
          apiKey: key,
          accountId: accountId,
          proxy: settings.proxy
        ) {
          replacement += chunk
        }
        guard !replacement.isEmpty else { throw TranslationError.invalidResponse }
        try accessibility.replaceCurrentEditableText(with: replacement)
      } catch let error as TranslationError where error.isUnavailableFocusedInput {
        // Missing, empty, and read-only fields are normal shortcut no-ops.
        // Preserve the current result and leave the user's app in front.
        return
      } catch {
        errorMessage = error.localizedDescription
        WindowCoordinator.showMain()
      }
    }
  }

  func requestAccessibilityPermission() {
    updateAccessibilityPermission(
      accessibility.isTrusted(prompt: true)
    )
  }

  func refreshAccessibilityPermission() {
    updateAccessibilityPermission(accessibility.isTrusted())
  }

  func refreshScreenRecordingPermission() {
    isScreenRecordingTrusted = CGPreflightScreenCaptureAccess()
  }

  /// System Settings, at Screen Recording. macOS only offers the switch for an
  /// app that has asked once, so asking comes first; the system shows its own
  /// prompt the first time and does nothing after that.
  func openScreenRecordingSettings() {
    if !CGPreflightScreenCaptureAccess() {
      _ = CGRequestScreenCaptureAccess()
    }
    refreshScreenRecordingPermission()
    guard !isScreenRecordingTrusted else { return }
    guard
      let url = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
      ),
      NSWorkspace.shared.open(url)
    else {
      errorMessage = L10n.isChinese ? "无法打开屏幕录制设置。" : "Could not open Screen Recording settings."
      return
    }
  }

  func openAccessibilitySettings() {
    requestAccessibilityPermission()
    guard !isAccessibilityTrusted else { return }
    guard
      let url = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
      ),
      NSWorkspace.shared.open(url)
    else {
      errorMessage = L10n.isChinese ? "无法打开辅助功能设置。" : "Could not open Accessibility settings."
      return
    }
  }

  func applyLaunchAtLogin(_ enabled: Bool) {
    do {
      try LaunchAtLoginService.setEnabled(enabled)
      settingsStore.settings.launchAtLogin = enabled
    } catch {
      errorMessage = error.localizedDescription
      settingsStore.settings.launchAtLogin = LaunchAtLoginService.isEnabled
    }
  }

  private func updateAccessibilityPermission(_ trusted: Bool) {
    isAccessibilityTrusted = trusted
    if trusted, isAccessibilityPermissionError {
      errorMessage = nil
    }
  }

  private func normalizedFavoriteLanguages() -> [LanguageCode] {
    let filtered = settingsStore.settings.favoriteLanguages
      .filter { $0 != .auto }
    let unique = filtered.reduce(into: [LanguageCode]()) { result, language in
      if !result.contains(language) { result.append(language) }
    }
    return unique.isEmpty ? [.simplifiedChinese, .japanese, .english] : unique
  }

  private func loadLibrary() async {
    do {
      async let loadedHistory = library.history()
      async let loadedVocabulary = library.vocabulary()
      async let loadedActions = library.customActions()
      customActions = try await loadedActions
      for index in customActions.indices { settingsStore.migrateAction(&customActions[index]) }
      try await library.saveCustomActions(customActions)
      isActionLibraryLoaded = true
      reconcileActionConfiguration()
      // A saved default may refer to a custom action, which is unavailable
      // until the library finishes loading. Apply it now instead of leaving
      // the temporary built-in fallback selected for the rest of the session.
      reconcileActionSelection(preferDefault: true)
      history = try await loadedHistory
      vocabulary = try await loadedVocabulary
      await learning.load(history: history)
    } catch {
      errorMessage = L10n.isChinese
        ? "无法载入本地资料库：\(error.localizedDescription)"
        : "Could not load local library: \(error.localizedDescription)"
    }
  }

  private func selectDefaultAction() {
    if let action = settingsStore.settings.resolvedDefaultAction(customActions: customActions) {
      selectedActionID = action.id
    }
  }

  private func selectPopupDefaultAction() {
    if let action = popupDefaultAction {
      selectedActionID = action.id
    }
  }

  /// Removes references to deleted actions and guarantees that both the saved
  /// default and the live selection resolve to a visible action.
  private func reconcileActionConfiguration() {
    let availableIDs = Set(
      (settingsStore.settings.resolvedBuiltInActions + customActions).map(\.id)
    )
    // Every write to `settings` persists it and re-renders every window, even
    // an unchanged one, and this runs each time an edited prompt is saved.
    if settingsStore.settings.actionOrder.contains(where: { !availableIDs.contains($0) }) {
      settingsStore.settings.actionOrder.removeAll { !availableIDs.contains($0) }
    }
    if !settingsStore.settings.hiddenActionIDs.isSubset(of: availableIDs) {
      settingsStore.settings.hiddenActionIDs.formIntersection(availableIDs)
    }
    if !settingsStore.settings.popupHiddenActionIDs.isSubset(of: availableIDs) {
      settingsStore.settings.popupHiddenActionIDs.formIntersection(availableIDs)
    }
    if let id = settingsStore.settings.popupDefaultActionID, !availableIDs.contains(id) {
      settingsStore.settings.popupDefaultActionID = nil
    }
    reconcileActionSelection()
  }

  private func reconcileActionSelection(preferDefault: Bool = false) {
    guard isActionLibraryLoaded else { return }
    if visibleActions.isEmpty, let firstAvailable = orderedActions.first {
      settingsStore.settings.hiddenActionIDs.remove(firstAvailable.id)
    }
    if popupActions.isEmpty, let firstAvailable = orderedActions.first {
      settingsStore.settings.popupHiddenActionIDs.remove(firstAvailable.id)
    }
    guard
      let fallback = settingsStore.settings.resolvedDefaultAction(customActions: customActions)
    else { return }

    if settingsStore.settings.defaultActionID != fallback.id {
      settingsStore.settings.defaultActionID = fallback.id
    }
    let surfaceActions = SelectionPanelCoordinator.shared.isVisible ? popupActions : visibleActions
    if preferDefault || !surfaceActions.contains(where: { $0.id == selectedActionID }) {
      selectedActionID = SelectionPanelCoordinator.shared.isVisible
        ? (popupDefaultAction?.id ?? fallback.id) : fallback.id
    }
  }
}

@MainActor
enum WindowCoordinator {
  static let mainWindowIdentifier = NSUserInterfaceItemIdentifier(
    "PhraseLens.MainWindow"
  )

  /// The main `WindowGroup`'s scene id, so a closed main window can be built
  /// again rather than the app quietly doing nothing when it is asked for.
  static let mainWindowSceneID = "PhraseLens.MainWindow"

  /// SwiftUI's `openWindow` action, captured by the main window's own content
  /// while it is on screen. Closing the last window tears the scene down but
  /// not the action, so this is what brings the window back afterwards.
  private static var openMainWindowScene: (() -> Void)?

  static func registerMainWindowOpener(_ open: @escaping () -> Void) {
    openMainWindowScene = open
  }

  static func showMain() {
    // Asking for the full window while the pop-up is up means carrying the
    // lookup on there: the window takes the pop-up's lookup over, and a
    // translation still streaming continues rather than being cancelled.
    SelectionPanelCoordinator.shared.close(as: .handOff)
    let settings = AppDelegate.sharedModel?.settingsStore.settings
    NSApp.setActivationPolicy(settings?.showDockIcon == false ? .accessory : .regular)
    NSApp.activate(ignoringOtherApps: true)
    if let window = mainWindow() {
      raiseMainWindow(window)
      return
    }
    // The user closed the last main window, so there is nothing to raise:
    // ask SwiftUI for a new one and raise that once it exists. Without this
    // the request lands on whatever other window the app still owns.
    guard let openMainWindowScene else { return }
    openMainWindowScene()
    DispatchQueue.main.async {
      guard let window = mainWindow() else { return }
      raiseMainWindow(window)
    }
  }

  /// Shows the main window unless it already has focus, in which case the
  /// shortcut puts it away and hands focus back to the previous application.
  /// A visible window behind another app is raised instead of hidden.
  static func toggleMain() {
    if let window = mainWindow(), shouldHideMainWindow(
      isVisible: window.isVisible,
      isKeyWindow: window.isKeyWindow
    ) {
      window.orderOut(nil)
      NSApp.deactivate()
      return
    }
    showMain()
  }

  /// Takes the main window out of the way of a screen capture without moving
  /// it: it turns see-through and lets clicks pass, so the drag can go over
  /// it and the text behind it is captured. Ordering it out and back in
  /// instead would bring it back in front of whatever the reader was working
  /// in — the big window popping up that the pop-up is there to avoid.
  /// Returns the window to bring back, or nil when none was on screen.
  static func concealMainWindowForCapture() -> NSWindow? {
    guard let window = mainWindow(), window.isVisible, window.alphaValue > 0 else { return nil }
    window.alphaValue = 0
    window.ignoresMouseEvents = true
    return window
  }

  /// Puts back a window `concealMainWindowForCapture` took out of the way,
  /// where it was in the stack and with the focus it had.
  static func revealAfterCapture(_ window: NSWindow?) {
    guard let window else { return }
    window.alphaValue = 1
    window.ignoresMouseEvents = false
  }

  nonisolated static func shouldHideMainWindow(isVisible: Bool, isKeyWindow: Bool) -> Bool {
    isVisible && isKeyWindow
  }

  /// Brings a main window forward. It is raised above everything first because
  /// the request usually comes from a hotkey pressed in another app, then
  /// dropped back to its configured level once it holds focus.
  private static func raiseMainWindow(_ window: NSWindow) {
    let settings = AppDelegate.sharedModel?.settingsStore.settings
    window.level = .floating
    window.makeKeyAndOrderFront(nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
      if !window.isKeyWindow {
        window.makeKeyAndOrderFront(nil)
      }
      window.level = settings?.alwaysOnTop == true ? .floating : .normal
    }
  }

  /// Clears the way for the Settings scene before it is opened.
  ///
  /// The selection pop-up is a non-activating panel, usually on an app with no
  /// Dock icon, so nothing has activated the app by the time Settings is asked
  /// for: without this the window opens behind whatever the user was reading.
  /// The pop-up is handed off rather than dismissed, so a translation it was
  /// running survives the trip.
  static func prepareForSettings() {
    SelectionPanelCoordinator.shared.close(as: .handOff)
    let settings = AppDelegate.sharedModel?.settingsStore.settings
    NSApp.setActivationPolicy(settings?.showDockIcon == false ? .accessory : .regular)
    NSApp.activate(ignoringOtherApps: true)
  }

  /// A window restored onto a display that no longer exists is resized by
  /// AppKit *after* the split view has laid out for the saved size, which
  /// leaves the sidebar and the detail column clipped until the user resizes
  /// the window. Re-applying the frame forces one correct layout pass.
  static func revalidateMainWindowLayout() {
    guard let window = mainWindow() else { return }
    let frame = window.frame
    var nudged = frame
    nudged.size.width -= 1
    window.setFrame(nudged, display: false)
    window.setFrame(frame, display: true)
  }

  /// Claims a window as the main one.
  ///
  /// Called from the main window's own content view, which is the only place
  /// that knows for certain which window it is: every other test is a guess
  /// from the outside, and guessing once cost the app a Settings window
  /// standing in for the translator.
  static func adoptMainWindow(_ window: NSWindow) {
    window.identifier = mainWindowIdentifier
    guard !window.styleMask.contains(.fullSizeContentView) else { return }
    configureChrome(of: window)
  }

  /// Last-resort identification for a main window that has not adopted itself
  /// yet — during launch, before its content view has a window. The Settings
  /// window is excluded outright: it is the same shape as the main window, so
  /// a match on size alone would hand it back as the translator.
  static func tagMainWindowIfNeeded() {
    let candidates = NSApp.windows.filter {
      $0.identifier != mainWindowIdentifier && $0.canBecomeKey && !($0 is NSPanel)
        && !isSettingsWindow($0)
    }
    guard
      let window = candidates.first(where: { $0.title == "PhraseLens" })
        ?? candidates.first(where: { $0.frame.width >= AppMetrics.windowMinWidth })
    else { return }
    adoptMainWindow(window)
  }

  /// The app draws its own top bar, so the window's content has to reach the
  /// top edge. `.hiddenTitleBar` hides the title and makes the bar
  /// transparent, but it leaves the content below the bar: without
  /// `fullSizeContentView` the sidebar starts 28pt down and the gap it
  /// reserves for the traffic lights lands under them instead of behind them.
  ///
  /// SwiftUI re-applies the scene's own style mask after launch, so this also
  /// runs from `WindowChrome` once the content view has a window.
  static func configureChrome(of window: NSWindow) {
    window.styleMask.insert(.fullSizeContentView)
    window.titlebarAppearsTransparent = true
    window.titleVisibility = .hidden
    // Content, not chrome, fills the bar area now, so dragging from anywhere
    // in the window would start a move the moment a drag misses a control.
    window.isMovableByWindowBackground = false
  }

  static func mainWindow() -> NSWindow? {
    if let tagged = taggedMainWindow() {
      return tagged
    }
    tagMainWindowIfNeeded()
    return taggedMainWindow()
  }

  /// The tag is checked against the Settings window as well, so a stale tag
  /// left by an earlier mis-identification cannot keep answering for the
  /// translator.
  private static func taggedMainWindow() -> NSWindow? {
    NSApp.windows.first {
      $0.identifier == mainWindowIdentifier && !isSettingsWindow($0)
    }
  }

  /// The SwiftUI `Settings` scene's window, which macOS may restore or
  /// auto-present during launch or activation.
  static func settingsWindow() -> NSWindow? {
    NSApp.windows.first(where: isSettingsWindow)
  }

  /// Settings keeps its title even with the title bar hidden, and SwiftUI
  /// stamps its own identifier on the scene, so either one identifies it.
  private static func isSettingsWindow(_ window: NSWindow) -> Bool {
    window.title == "PhraseLens Settings"
      || (window.identifier?.rawValue.contains("SwiftUI_Settings") ?? false)
  }

  /// Dismisses a Settings window that macOS or SwiftUI presented without an
  /// explicit user action. Settings should only appear on request.
  static func dismissAutoPresentedSettingsWindow() {
    guard let window = settingsWindow() else { return }
    window.isRestorable = false
    if window.isVisible {
      window.close()
    }
  }
}
