import AppKit
import SwiftUI

struct TranslatorView: View {
  @EnvironmentObject private var model: AppModel
  @EnvironmentObject private var settingsStore: SettingsStore
  @Environment(\.palette) private var palette
  @Environment(\.layoutWidth) private var layoutWidth
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.openSettings) private var openSettings

  @FocusState private var inputFocused: Bool
  @State private var swapAngle = 0.0
  @State private var didCopy = false
  @State private var copyResetTask: Task<Void, Never>?
  @State private var splitFraction = 0.5

  private var motion: Animation? {
    AppMotion.state(reduceMotion: reduceMotion)
  }

  /// The source box is always editable, whatever the text came from. Captured
  /// text used to arrive read-only behind a pencil button, which cost a click
  /// on the way to the common move: look a word up, then type the next one.
  /// Typing is what makes the text the user's own, so the binding — not a
  /// mode — is where the capture's provenance is dropped.
  private var inputBinding: Binding<String> {
    Binding(
      get: { model.inputText },
      set: {
        guard $0 != model.inputText else { return }
        model.mainWindowTookOverLookup()
        model.editInputText($0)
      }
    )
  }

  var body: some View {
    VStack(spacing: 0) {
      if model.visibleActions.isEmpty {
        NoActionsView()
      } else {
        if let action = model.selectedAction, !settingsStore.isConfigured(action) {
          HStack(spacing: AppSpacing.sm) {
            Image(systemName: "exclamationmark.circle.fill")
              .font(.system(size: 12))
              .foregroundStyle(palette.warning)
            Text(L10n.isChinese ? "连接服务商以使用 AI 翻译。" : "Connect a provider to use AI translation.")
              .font(AppFont.caption)
              .foregroundStyle(palette.secondaryForeground)
              .frame(maxWidth: .infinity, alignment: .leading)
            Button(L10n.isChinese ? "配置服务商" : "Set up provider") {
              SettingsNavigation.show(.provider) { openSettings() }
            }
            .appButton(.outline, size: .xs)
          }
          .padding(.horizontal, AppSpacing.lg)
          .padding(.vertical, AppSpacing.sm)
          .background(palette.warning.opacity(0.07))
          Hairline()
        }
        // An action with options shows them above both panes: they change
        // what is asked, as the action itself does.
        if let options = model.selectedAction?.availableOptions, !options.isEmpty {
          ActionOptionsBar(
            options: options,
            selectedID: model.selectedOption?.id,
            language: model.selectedAction?.usesTargetLanguage == true
              ? settingsStore.settings.targetLanguage : nil,
            toggle: {
              model.mainWindowTookOverLookup()
              model.toggleOption($0, retranslate: settingsStore.settings.autoTranslate)
            }
          )
          .frame(height: AppMetrics.controlHeightSmall)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, AppSpacing.lg)
          .padding(.vertical, AppSpacing.sm)
          Hairline()
        }
        // The two panes share the content panel and one hairline between them,
        // the way a sheet of paper is folded rather than two cards laid side by
        // side: the source and its translation are one piece of work.
        ResizableSplit(
          fraction: $splitFraction,
          leadingMin: AppMetrics.paneMinWidth,
          trailingMin: AppMetrics.paneMinWidth
        ) {
          sourcePane
        } trailing: {
          resultPane
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(palette.background)
    .onChange(of: model.inputText) { _, _ in
      copyResetTask?.cancel()
      didCopy = false
    }
    .onDisappear { copyResetTask?.cancel() }
    .animation(motion, value: model.isTranslating)
    .animation(motion, value: model.outputText.isEmpty)
    .animation(motion, value: model.followUps.count)
  }

  // MARK: - Language pickers

  /// A language belongs to the pane it describes, so each picker sits in that
  /// pane's own strip rather than in a band of its own above the split. The
  /// swap sits between them, on the edge the two panes share.
  private var swapButton: some View {
    Button {
      model.swapLanguages()
      if let animation = AppMotion.interactive(reduceMotion: reduceMotion) {
        withAnimation(animation) { swapAngle += 180 }
      }
    } label: {
      Image(systemName: "arrow.left.arrow.right")
        .font(.system(size: 11, weight: .semibold))
        .rotationEffect(.degrees(swapAngle))
    }
    .appButton(.ghost, size: .iconSmall)
    .disabled(settingsStore.settings.sourceLanguage == .auto)
    .help(
      settingsStore.settings.sourceLanguage == .auto
        ? (L10n.isChinese ? "请选择具体的源语言以切换" : "Choose a source language to swap")
        : (L10n.isChinese ? "切换源语言与目标语言" : "Swap the source and target languages")
    )
    .accessibilityLabel(L10n.isChinese ? "切换语言" : "Swap languages")
  }

  // MARK: - Source pane

  private var sourcePane: some View {
    PaneContainer {
      PaneHeader(label: L10n.isChinese ? "原文" : "Source") {
        AppSelect(
          title: L10n.isChinese ? "源语言" : "Source language",
          selection: $settingsStore.settings.sourceLanguage,
          options: model.visibleSourceLanguages,
          label: { $0.shortDisplayName },
          isGhost: true
        )
        swapButton
      } trailing: {
        if let sourceBadge { sourceBadge }
      }

      sourceBody

      PaneFooter {
        IconButton(
          title: L10n.isChinese ? (model.isSpeaking(.source) ? "停止朗读" : "朗读原文") : (model.isSpeaking(.source) ? "Stop speaking" : "Speak source text"),
          symbol: model.isSpeaking(.source) ? "speaker.slash.fill" : "speaker.wave.2",
          isDisabled: model.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ) {
          model.speakInput()
        }

        // Asked for from the window, so the text comes back here rather than
        // opening in the pop-up the shortcut uses.
        IconButton(title: L10n.isChinese ? "截屏识别文字 (OCR)" : "Capture text from the screen", symbol: "viewfinder") {
          model.captureOCR(intoWorkbench: true)
        }

        IconButton(
          title: L10n.isChinese ? "清空" : "Clear",
          symbol: "eraser",
          isDisabled: model.inputText.isEmpty && model.outputText.isEmpty
        ) {
          model.clear()
        }

        statusLine
          .padding(.leading, AppSpacing.xs)
          .layoutPriority(-1)

        Spacer(minLength: AppSpacing.xs)

        Text("\(model.inputText.count)")
          .font(AppFont.caption)
          .monospacedDigit()
          .foregroundStyle(palette.faintForeground)
          .padding(.trailing, AppSpacing.xs)
          .accessibilityLabel(L10n.isChinese ? "原文共 \(model.inputText.count) 个字符" : "\(model.inputText.count) characters in the source text")

        // The run command sits at the foot of the text it runs on, where the
        // eye and the pointer already are once the text is typed. In the
        // window's top-right corner it was the farthest point on screen from
        // the source box.
        TranslateButton()
      }
    }
  }

  private var sourceBadge: Badge? {
    switch model.inputSource {
    case .selection: Badge(text: L10n.isChinese ? "划选" : "Selection", variant: .outline, symbol: "cursorarrow")
    case .ocr: Badge(text: L10n.isChinese ? "截屏" : "Screen", variant: .outline, symbol: "viewfinder")
    case .history: Badge(text: L10n.isChinese ? "历史" : "History", variant: .outline, symbol: "clock")
    case .manual: nil
    }
  }

  private var sourceBody: some View {
    ZStack(alignment: .topLeading) {
      TextEditor(text: inputBinding)
        .font(.system(size: settingsStore.settings.fontSize))
        .lineSpacing(3)
        .foregroundStyle(palette.foreground)
        .scrollContentBackground(.hidden)
        .textEditorOverlayScrollers()
        .focused($inputFocused)
        .onKeyPress(keys: [.return], phases: .down) { press in
          guard press.modifiers.isEmpty else { return .ignored }
          // Let the input method confirm its marked text or candidate first.
          guard (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() != true else {
            return .ignored
          }
          if model.isTranslating {
            model.stopTranslation()
          } else if !model.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            model.mainWindowTookOverLookup()
            model.translate()
          }
          return .handled
        }
        .onKeyPress(keys: [.tab], phases: .down) { press in
          // Tab steps through the action's options, as in both pop-ups. An
          // action without any leaves Tab to the editor.
          guard press.modifiers.subtracting(.shift).isEmpty,
            (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() != true,
            model.selectedAction?.availableOptions.isEmpty == false
          else { return .ignored }
          model.mainWindowTookOverLookup()
          guard model.cycleOption(
              backwards: press.modifiers.contains(.shift),
              retranslate: settingsStore.settings.autoTranslate
            )
          else { return .ignored }
          return .handled
        }
        .padding(.horizontal, AppMetrics.readingInset - 5)
        .padding(.vertical, AppMetrics.readingInset - 8)

      // During IME composition the editor shows marked text before its binding
      // changes. Hiding the hint on focus keeps it from covering those glyphs.
      if model.inputText.isEmpty && !inputFocused {
        Text(L10n.isChinese ? "在此输入或粘贴文本…" : "Type or paste text here.")
          .font(.system(size: settingsStore.settings.fontSize))
          .foregroundStyle(palette.mutedForeground)
          .padding(.horizontal, AppMetrics.readingInset)
          .padding(.vertical, AppMetrics.readingInset - 8)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  // MARK: - Result pane

  private var resultPane: some View {
    PaneContainer {
      resultHeader

      resultBody

      // The composer belongs to the result, not to the window: it appears
      // once there is an answer to ask about and goes away with it.
      //
      // It is also the pane's only bottom strip, and it is one row high.
      // Collect and Copy live in the header, and the suggested questions sit
      // at the end of the answer, where a reader arrives once they have read
      // it — so the foot of the pane never stacks rows of chrome under the
      // text it is meant to leave room for.
      if !model.outputText.isEmpty {
        FollowUpComposer()
          .transition(.opacity)
      }
    }
  }

  private var resultHeader: some View {
    PaneHeader(label: L10n.isChinese ? "译文与结果" : "Result") {
      resultLanguageControls
    } trailing: {
      resultCommands
    }
  }

  @ViewBuilder
  private var resultLanguageControls: some View {
    AppSelect(
      title: L10n.isChinese ? "目标语言" : "Target language",
      selection: $settingsStore.settings.targetLanguage,
      options: model.visibleTargetLanguages,
      label: { $0.shortDisplayName },
      isGhost: true
    )
    if model.isTranslating {
      Spinner(size: 12, isLive: true)
        .transition(.opacity)
    }
    LearningLookupBadge()
  }

  private var resultCommands: some View {
    HStack(spacing: 0) {
      IconButton(
        title: model.isCurrentWordCollected
          ? (L10n.isChinese ? "取消收藏" : "Remove from Saved")
          : (L10n.isChinese ? "收藏这个词并加入复习" : "Save this word and add it to review"),
        symbol: model.isCurrentWordCollected ? "bookmark.fill" : "bookmark",
        isDisabled: !model.isCurrentWordCollected
          && (model.outputText.isEmpty || model.inputText.count > 80)
      ) {
        model.toggleCollectCurrentWord()
      }
      .accessibilityLabel(model.isCurrentWordCollected ? (L10n.isChinese ? "已收藏" : "Collected") : (L10n.isChinese ? "收藏" : "Collect"))

      // The result is what a learner has to say out loud, so it speaks in the
      // target language's voice rather than sharing the source pane's button.
      IconButton(
        title: model.isSpeaking(.result) ? (L10n.isChinese ? "停止朗读" : "Stop speaking") : (L10n.isChinese ? "朗读译文" : "Speak the translation"),
        // A speaker with a bubble: the answer being spoken, told apart at a
        // glance from the plain speaker that reads the source text.
        symbol: model.isSpeaking(.result) ? "speaker.slash.fill" : "speaker.wave.2.bubble.left",
        // Half an answer is not worth hearing, but audio already playing when
        // the next translation starts still has to be stoppable.
        isDisabled: model.outputText.isEmpty
          || (model.isTranslating && !model.isSpeaking(.result))
      ) {
        model.speakOutput()
      }
      .accessibilityLabel(L10n.isChinese ? "朗读译文" : "Speak translation")

      // Replace and Insert, when the action offers them and the input was
      // selected in an editable field elsewhere. Copy keeps its own place.
      ForEach(model.offeredResultCommands.filter(\.writesToSource)) { command in
        IconButton(
          title: command.help(sourceApplication: model.writableSource?.applicationName),
          symbol: command.symbol,
          isDisabled: !model.canPerform(command)
        ) {
          model.perform(command)
        }
      }

      IconButton(
        title: didCopy ? (L10n.isChinese ? "已拷贝" : "Copied") : (L10n.isChinese ? "拷贝译文 (⇧⌘C)" : "Copy the translation (⇧⌘C)"),
        symbol: didCopy ? "checkmark" : "doc.on.doc",
        isDisabled: model.outputText.isEmpty
      ) {
        copyOutput()
      }
      .accessibilityLabel(didCopy ? (L10n.isChinese ? "已拷贝" : "Copied") : (L10n.isChinese ? "拷贝译文" : "Copy translation"))
    }
  }

  @ViewBuilder
  private var resultBody: some View {
    if model.outputText.isEmpty {
      EmptyState(
        symbol: model.isTranslating ? "ellipsis" : (model.selectedAction?.displaySymbol ?? "character.bubble"),
        title: model.isTranslating
          ? (model.selectedAction?.progressTitle ?? (L10n.isChinese ? "正在处理…" : "Working…"))
          : (L10n.isChinese ? "还没有结果" : "No result yet"),
        message: model.inputText.isEmpty
          ? (L10n.isChinese ? "在左侧输入文本，或在其他应用中划选文字后按下 ⌥F。" : "Enter text on the left, or press ⌥F while text is selected in another app.")
          : runHint
      )
      .transition(.opacity)
    } else {
      // Only the follow-up thread follows its stream. A translation or an
      // analysis is read from the top down, so dragging the view along with
      // the tokens pulls the opening lines away from someone who is still
      // reading them; an answer to a question they just asked is the one
      // thing they are waiting to see appear at the bottom.
      FollowingScrollView(
        isFollowing: model.isAnsweringFollowUp,
        trigger: model.resultLength
      ) {
        VStack(alignment: .leading, spacing: 0) {
          if model.outputUsesMarkdown {
            MarkdownText(model.outputText, baseFontSize: settingsStore.settings.fontSize)
          } else {
            Text(model.outputText)
              .font(.system(size: settingsStore.settings.fontSize))
              .lineSpacing(3)
              .textSelection(.enabled)
          }

          FollowUpThread()
          FollowUpSuggestionList()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(AppMetrics.readingInset)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .transition(.opacity)
    }
  }

  private var runHint: String {
    let name = model.selectedAction?.displayName ?? (L10n.isChinese ? "运行" : "Run")
    return L10n.isChinese ? "按下 ↩ 开始\(name)。" : "Press Return to run \(name)."
  }

  // MARK: - Status

  /// Transient feedback — translating, copied, saved — in the source pane's
  /// own strip rather than on a line of its own under both cards. The resting
  /// "Ready" says nothing an idle window does not, so it is not drawn.
  @ViewBuilder
  private var statusLine: some View {
    let idle = model.statusMessage == "Ready" || model.statusMessage == "就绪"
    if !idle || model.isTranslating {
      HStack(spacing: AppSpacing.xs + 2) {
        StatusDot(
          color: model.isTranslating ? palette.accent : palette.faintForeground,
          isActive: model.isTranslating
        )
        Text(model.statusMessage)
          .lineLimit(1)
          .truncationMode(.tail)
      }
      .font(AppFont.caption)
      .foregroundStyle(palette.mutedForeground)
      .transition(.opacity)
      .accessibilityElement(children: .combine)
      .accessibilityLabel(L10n.isChinese ? "状态：\(model.statusMessage)" : "Status: \(model.statusMessage)")
    }
  }

  private func copyOutput() {
    model.copyOutput()
    didCopy = true
    copyResetTask?.cancel()
    copyResetTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(1.6))
      guard !Task.isCancelled else { return }
      didCopy = false
    }
  }
}

// MARK: - Pane chrome

/// A content pane: a header, a body, and a command footer, laid directly on
/// the content panel. The panel already gives the work an edge; a card per
/// pane inside it only added a second frame around the same text.
struct PaneContainer<Content: View>: View {
  @ViewBuilder var content: Content

  @Environment(\.palette) private var palette

  var body: some View {
    VStack(spacing: 0) {
      content
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(palette.background)
  }
}

/// A pane's command strip: the language the pane is in, its state, and the
/// commands scoped to it.
///
/// The strip used to open with the pane's name and a glyph. In a two-pane
/// translator those words are the one thing the layout already says on its
/// own, and they were spending the room the language picker needed — so the
/// picker leads instead, and the name survives where it still does work: in
/// the accessibility label.
struct PaneHeader<Leading: View, Trailing: View>: View {
  let label: String
  @ViewBuilder var leading: Leading
  @ViewBuilder var trailing: Trailing

  @Environment(\.palette) private var palette

  var body: some View {
    HStack(spacing: AppSpacing.xs + 2) {
      leading
      Spacer(minLength: AppSpacing.sm)
      trailing
    }
    // A ghost select pads its label by 9pt, so this inset lands the language
    // name on the same left edge as the text in the pane's body.
    .padding(.leading, AppMetrics.readingInset - (AppSpacing.sm + 1))
    .padding(.trailing, AppSpacing.sm + 2)
    .frame(height: AppMetrics.paneHeaderHeight)
    .background(palette.chrome)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(label)
  }
}

/// A pane's command strip. It carries no rule of its own: the commands sit
/// at the foot of the text they act on, the way a composer's toolbar does.
struct PaneFooter<Content: View>: View {
  @ViewBuilder var content: Content

  @Environment(\.palette) private var palette

  var body: some View {
    HStack(spacing: AppSpacing.xs) {
      content
    }
    .padding(.horizontal, AppSpacing.sm + 2)
    .frame(height: AppMetrics.paneFooterHeight)
    // The result pane's composer is a 40pt box 12pt off the panel's floor, so
    // this strip shares its centre line: the run command and the send command
    // read as one row across the fold.
    .padding(.top, AppSpacing.sm)
    .padding(.bottom, AppSpacing.md)
    .background(palette.chrome)
  }
}

// MARK: - Run command

/// The translator's one primary command, named after the action it runs.
/// Its own view so that the source pane footer it sits in does not have to
/// know how it is labelled.
///
/// Once the answer on screen is for the text as it stands, running again only
/// asks for another wording: the button steps down to a secondary "run again"
/// so the follow-up composer's send is the one lit command in the window,
/// and it lights up again as soon as the text, action or option changes.
private struct TranslateButton: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.palette) private var palette
  @Environment(\.layoutWidth) private var layoutWidth

  private var isInputEmpty: Bool {
    model.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  private var isRerun: Bool { !model.isTranslating && model.resultIsCurrent }

  private var actionName: String {
    model.selectedAction?.displayName ?? (L10n.isChinese ? "运行" : "Run")
  }

  private var title: String {
    if model.isTranslating { return L10n.isChinese ? "停止" : "Stop" }
    if isRerun { return L10n.isChinese ? "重新\(actionName)" : "\(actionName) Again" }
    return actionName
  }

  private var help: String {
    if model.isTranslating {
      return L10n.isChinese ? "停止 (⌘.)" : "Stop (⌘.)"
    }
    if isRerun {
      return L10n.isChinese ? "再问一次，换一个结果 (⌘R)" : "Ask again for another answer (⌘R)"
    }
    return "\(title) (↩)"
  }

  var body: some View {
    HStack(spacing: AppSpacing.sm) {
      Button {
        if model.isTranslating {
          model.stopTranslation()
        } else {
          model.mainWindowTookOverLookup()
          model.translate()
        }
      } label: {
        HStack(spacing: AppSpacing.xs + 2) {
          if model.isTranslating {
            Image(systemName: "stop.fill")
              .font(.system(size: 9, weight: .bold))
          } else if isRerun {
            Image(systemName: "arrow.clockwise")
              .font(.system(size: 10, weight: .semibold))
          }
          if !layoutWidth.isCompact || (!model.isTranslating && !isRerun) {
            Text(title)
              .font(AppFont.label.weight(.semibold))
              .lineLimit(1)
          }
          if !model.isTranslating, !isRerun, !layoutWidth.isCompact {
            // The key that runs it, inside the command rather than in a
            // keycap beside it: one object to find, not two.
            Image(systemName: "return")
              .font(.system(size: 9.5, weight: .bold))
              .opacity(0.55)
              .accessibilityHidden(true)
          }
        }
        .padding(.horizontal, AppSpacing.xs)
      }
      .appButton(model.isTranslating || isRerun ? .secondary : .brand, size: .sm, capsule: true)
      .disabled(!model.isTranslating && (isInputEmpty || model.selectedAction == nil))
      .help(help)
      .accessibilityLabel(title)
    }
  }
}
