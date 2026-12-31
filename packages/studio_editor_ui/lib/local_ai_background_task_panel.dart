/// Inline local AI background task panel (Group A #4).
/// Web-safe: material_ui only, zero modal dialogs, dynamic palette,
/// five locales and RTL.
library;

import 'package:material_ui/material_ui.dart';

import 'local_ai_background_task_i18n.dart';
import 'local_ai_background_tasks.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_task_progress_badge.dart';

class LocalAiBackgroundTaskPanel extends StatefulWidget {
  const LocalAiBackgroundTaskPanel({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  static const Key panelKey = Key('a4-local-ai-panel');
  static const Key submitKey = Key('a4-local-ai-submit');
  static const Key ttsTextKey = Key('a4-local-ai-tts-text');
  static const Key maskPathKey = Key('a4-local-ai-mask-path');
  static const Key unavailableKey = Key('a4-local-ai-unavailable');
  static const Key emptyKey = Key('a4-local-ai-empty');
  static const Key messageKey = Key('a4-local-ai-message');

  static Key kindKey(LocalAiBackgroundKind kind) =>
      Key('a4-local-ai-kind-${kind.name}');
  static Key taskRowKey(String jobId) => Key('a4-local-ai-task-$jobId');

  @override
  State<LocalAiBackgroundTaskPanel> createState() =>
      _LocalAiBackgroundTaskPanelState();
}

class _LocalAiBackgroundTaskPanelState extends State<LocalAiBackgroundTaskPanel> {
  late LocalAiBackgroundTaskController _tasks;
  LocalAiBackgroundKind _kind = LocalAiBackgroundKind.stemSplit;
  final _mask = TextEditingController();
  final _tts = TextEditingController();
  final _style = TextEditingController();
  final _lyrics = TextEditingController();
  String _engine = 'acestep';
  String? _messageCode;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _tasks = LocalAiBackgroundTaskRegistry.of(widget.controller.session);
  }

  @override
  void didUpdateWidget(covariant LocalAiBackgroundTaskPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller.session, widget.controller.session)) {
      _tasks = LocalAiBackgroundTaskRegistry.of(widget.controller.session);
    }
  }

  @override
  void dispose() {
    // Shared session controller is owned by LocalAiBackgroundTaskRegistry.
    _mask.dispose();
    _tts.dispose();
    _style.dispose();
    _lyrics.dispose();
    super.dispose();
  }

  Map<String, String> _params() => switch (_kind) {
    LocalAiBackgroundKind.inpaint => {'maskPath': _mask.text.trim()},
    LocalAiBackgroundKind.tts => {'text': _tts.text.trim()},
    LocalAiBackgroundKind.musicGeneration => {
      'engine': _engine,
      if (_style.text.trim().isNotEmpty)
        ...(_engine == 'yue2'
            ? {'style': _style.text.trim()}
            : {'caption': _style.text.trim()}),
      if (_lyrics.text.trim().isNotEmpty) 'lyrics': _lyrics.text.trim(),
    },
    _ => const {},
  };

  Future<void> _submit() async {
    final clip = widget.controller.clip;
    final useClip = _kind.usesClipInput && clip != null;
    final id = await _tasks.submit(
      kind: _kind,
      clipId: useClip ? clip.id : null,
      params: _params(),
    );
    if (!mounted) return;
    setState(() {
      _messageCode = id == null ? _tasks.lastErrorCode : null;
      _messageIsError = id == null;
    });
  }

  void _showResult(String? code, LocalAiTextKey ok) {
    if (!mounted) return;
    setState(() {
      _messageIsError = code != null;
      _messageCode = code ?? (ok == LocalAiTextKey.appliedToMediaBin ? 'OK_BIN' : 'OK_TIMELINE');
    });
  }

  Widget _button({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    required EditingBayPalette palette,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Color(palette.textPrimary),
          side: BorderSide(color: Color(palette.hairline)),
        ),
        child: Text(label),
      ),
    );
  }

  String _stateLabel(LocalAiBackgroundStrings s, LocalAiTaskState state) =>
      switch (state) {
        LocalAiTaskState.queued => s.text(LocalAiTextKey.stateQueued),
        LocalAiTaskState.running => s.text(LocalAiTextKey.stateRunning),
        LocalAiTaskState.completed => s.text(LocalAiTextKey.stateCompleted),
        LocalAiTaskState.failed => s.text(LocalAiTextKey.stateFailed),
        LocalAiTaskState.canceled => s.text(LocalAiTextKey.stateCanceled),
        LocalAiTaskState.stale => s.text(LocalAiTextKey.stateStale),
        LocalAiTaskState.upstreamUnavailable => s.text(
          LocalAiTextKey.stateUpstreamUnavailable,
        ),
        LocalAiTaskState.discarded => s.text(LocalAiTextKey.stateDiscarded),
        LocalAiTaskState.interrupted => s.text(LocalAiTextKey.stateInterrupted),
      };

  Color _stateColor(LocalAiTaskState state, EditingBayPalette p) =>
      switch (state) {
        LocalAiTaskState.completed => Color(p.statusOk),
        LocalAiTaskState.stale || LocalAiTaskState.queued || LocalAiTaskState.interrupted => Color(p.statusWarn),
        LocalAiTaskState.running => Color(p.statusInfo),
        LocalAiTaskState.failed ||
        LocalAiTaskState.upstreamUnavailable => Color(p.statusError),
        LocalAiTaskState.canceled ||
        LocalAiTaskState.discarded => Color(p.textSecondary),
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _tasks,
      builder: (context, _) {
        final s = LocalAiBackgroundStrings.of(context);
        final palette = EditingBayPalette.of(context);
        final clip = widget.controller.clip;
        final available = _tasks.executorAvailable;
        final secondary = TextStyle(color: Color(palette.textSecondary));
        final primary = TextStyle(color: Color(palette.textPrimary));
        final message = _messageCode == null
            ? null
            : _messageCode == 'OK_BIN'
            ? s.text(LocalAiTextKey.appliedToMediaBin)
            : _messageCode == 'OK_TIMELINE'
            ? s.text(LocalAiTextKey.appliedToTimeline)
            : s.error(_messageCode);
        return Container(
          key: LocalAiBackgroundTaskPanel.panelKey,
          margin: const EdgeInsetsDirectional.symmetric(vertical: 8),
          padding: const EdgeInsetsDirectional.all(12),
          decoration: BoxDecoration(
            color: Color(palette.surface),
            border: Border.all(color: Color(palette.hairline)),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.text(LocalAiTextKey.title),
                style: primary.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(s.text(LocalAiTextKey.subtitle), style: secondary),
              const SizedBox(height: 8),
              if (!available)
                Text(
                  s.text(LocalAiTextKey.unavailable),
                  key: LocalAiBackgroundTaskPanel.unavailableKey,
                  style: TextStyle(color: Color(palette.statusWarn)),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in LocalAiBackgroundKind.values)
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: ChoiceChip(
                        key: LocalAiBackgroundTaskPanel.kindKey(kind),
                        label: Text(s.kind(kind.name)),
                        selected: _kind == kind,
                        selectedColor: Color(palette.accent),
                        backgroundColor: Color(palette.surfaceRaised),
                        labelStyle: TextStyle(
                          color: _kind == kind
                              ? Color(palette.onAccent)
                              : Color(palette.textPrimary),
                        ),
                        onSelected: (_) => setState(() => _kind = kind),
                      ),
                    ),
                ],
              ),
              if (_kind.usesClipInput)
                Padding(
                  padding: const EdgeInsetsDirectional.only(top: 8),
                  child: Wrap(
                    spacing: 6,
                    children: [
                      Text(s.text(LocalAiTextKey.targetClip), style: secondary),
                      if (clip == null)
                        Text(s.text(LocalAiTextKey.noTargetClip), style: secondary)
                      else
                        LocalAiLtrText(clip.id, style: primary),
                    ],
                  ),
                ),
              if (_kind == LocalAiBackgroundKind.inpaint)
                TextField(
                  key: LocalAiBackgroundTaskPanel.maskPathKey,
                  controller: _mask,
                  textDirection: TextDirection.ltr,
                  style: primary,
                  decoration: InputDecoration(
                    labelText: s.text(LocalAiTextKey.maskPathLabel),
                  ),
                ),
              if (_kind == LocalAiBackgroundKind.tts)
                TextField(
                  key: LocalAiBackgroundTaskPanel.ttsTextKey,
                  controller: _tts,
                  style: primary,
                  decoration: InputDecoration(
                    labelText: s.text(LocalAiTextKey.ttsTextLabel),
                  ),
                ),
              if (_kind == LocalAiBackgroundKind.musicGeneration) ...[
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(s.text(LocalAiTextKey.musicEngineLabel), style: secondary),
                    for (final engine in const ['acestep', 'yue2'])
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        child: ChoiceChip(
                          key: Key('a4-local-ai-engine-$engine'),
                          label: Text(
                            s.text(
                              engine == 'yue2'
                                  ? LocalAiTextKey.engineYue2
                                  : LocalAiTextKey.engineAceStep,
                            ),
                          ),
                          selected: _engine == engine,
                          onSelected: (_) => setState(() => _engine = engine),
                        ),
                      ),
                  ],
                ),
                TextField(
                  key: const Key('a4-local-ai-music-style'),
                  controller: _style,
                  style: primary,
                  decoration: InputDecoration(
                    labelText: s.text(LocalAiTextKey.musicStyleLabel),
                  ),
                ),
                TextField(
                  key: const Key('a4-local-ai-music-lyrics'),
                  controller: _lyrics,
                  style: primary,
                  decoration: InputDecoration(
                    labelText: s.text(LocalAiTextKey.musicLyricsLabel),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: _button(
                  key: LocalAiBackgroundTaskPanel.submitKey,
                  label: s.text(LocalAiTextKey.submit),
                  onPressed: (available && !_tasks.isRestoring) ? _submit : null,
                  palette: palette,
                ),
              ),
              if (message != null)
                Text(
                  message,
                  key: LocalAiBackgroundTaskPanel.messageKey,
                  style: TextStyle(
                    color: Color(
                      _messageIsError ? palette.statusError : palette.statusOk,
                    ),
                  ),
                ),
              const Divider(),
              LocalAiPersistenceBanners(
                session: widget.controller.session,
                tasks: _tasks,
              ),
              Text(s.text(LocalAiTextKey.taskListTitle), style: primary),
              if (_tasks.visibleTasks.isEmpty)
                Text(
                  s.text(LocalAiTextKey.emptyTasks),
                  key: LocalAiBackgroundTaskPanel.emptyKey,
                  style: secondary,
                ),
              for (final t in _tasks.visibleTasks.reversed)
                _taskRow(t, s, palette, primary, secondary),
            ],
          ),
        );
      },
    );
  }

  Widget _taskRow(
    LocalAiTaskRecord t,
    LocalAiBackgroundStrings s,
    EditingBayPalette palette,
    TextStyle primary,
    TextStyle secondary,
  ) {
    final active = !t.isTerminal;
    final ready = t.state == LocalAiTaskState.completed;
    final defaultTrack = t.artifacts.isNotEmpty && t.artifacts.first.mediaType == 'image'
        ? 'V1'
        : 'A1';
    return Container(
      key: LocalAiBackgroundTaskPanel.taskRowKey(t.jobId),
      margin: const EdgeInsetsDirectional.only(top: 8),
      padding: const EdgeInsetsDirectional.all(8),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s.kind(t.kind.name), style: primary),
              Text(
                _stateLabel(s, t.state),
                key: Key('a4-local-ai-state-${t.jobId}'),
                style: TextStyle(color: _stateColor(t.state, palette)),
              ),
              Text(s.text(LocalAiTextKey.jobId), style: secondary),
              LocalAiLtrText(t.jobId, style: secondary),
              LocalAiLtrText('${(t.progress * 100).round()}%', style: secondary),
            ],
          ),
          if (t.clipId != null)
            Wrap(
              spacing: 6,
              children: [
                Text(s.text(LocalAiTextKey.targetClip), style: secondary),
                LocalAiLtrText(t.clipId!, style: secondary),
              ],
            ),
          if (t.upstreamLabel != null)
            Text('${s.text(LocalAiTextKey.upstream)}: ${s.upstream(t.upstreamLabel!)}', style: secondary),
          if (t.errorCode != null && t.state != LocalAiTaskState.completed)
            Text(
              s.error(t.errorCode),
              style: TextStyle(color: Color(palette.statusError)),
            ),
          if (t.artifacts.isNotEmpty) ...[
            Text(s.text(LocalAiTextKey.artifacts), style: secondary),
            for (final a in t.artifacts)
              Wrap(
                spacing: 6,
                children: [
                  Text(s.role(a.role), style: primary),
                  LocalAiLtrText(a.path, style: secondary),
                ],
              ),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (active || t.state == LocalAiTaskState.interrupted)
                _button(
                  key: Key('a4-local-ai-cancel-${t.jobId}'),
                  label: s.text(LocalAiTextKey.cancel),
                  onPressed: () => _tasks.cancel(t.jobId),
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.interrupted)
                _button(
                  key: Key('a4-local-ai-resume-${t.jobId}'),
                  label: s.text(LocalAiTextKey.resume),
                  onPressed: _tasks.executorAvailable && !_tasks.isResuming
                      ? () => _tasks.resumeRecovered(recordId: t.recordId)
                      : null,
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.failed ||
                  t.state == LocalAiTaskState.canceled)
                _button(
                  key: Key('a4-local-ai-retry-${t.jobId}'),
                  label: s.text(LocalAiTextKey.retry),
                  onPressed: () => _tasks.retry(t.jobId),
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.stale ||
                  t.state == LocalAiTaskState.upstreamUnavailable)
                _button(
                  key: Key('a4-local-ai-rerun-${t.jobId}'),
                  label: s.text(LocalAiTextKey.rerun),
                  onPressed: () => _tasks.rerun(t.jobId),
                  palette: palette,
                ),
              if (ready) ...[
                _button(
                  key: Key('a4-local-ai-add-bin-${t.jobId}'),
                  label: s.text(LocalAiTextKey.addToMediaBin),
                  onPressed: () async => _showResult(
                    await _tasks.verifyAndApplyToMediaBin(t.jobId),
                    LocalAiTextKey.appliedToMediaBin,
                  ),
                  palette: palette,
                ),
                _button(
                  key: Key('a4-local-ai-add-timeline-${t.jobId}'),
                  label: s.text(LocalAiTextKey.addToTimeline),
                  onPressed: () async => _showResult(
                    await _tasks.verifyAndApplyToTimeline(
                      t.jobId,
                      trackId: defaultTrack,
                    ),
                    LocalAiTextKey.appliedToTimeline,
                  ),
                  palette: palette,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
