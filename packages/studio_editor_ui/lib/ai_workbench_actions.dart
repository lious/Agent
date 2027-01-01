/// Web-safe editor AI workbench action execution. This library does
/// not import dart:io, does not auto-upload to a paid cloud, and does
/// not claim commercial license clearance.
/// Official V-017 remainingAcceptance stays exactly:
/// 4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。
library;

import 'dart:async';

import 'package:studio_editor_ui/workbench_shell_speedcurve_ai_preview_4panels_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_voice/voice_codes.dart';
import 'package:studio_voice/voice_consent.dart';

import 'model_pack_manager.dart';
import 'ai_project_writeback.dart';

import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const localRuntimeUnavailable = 'LOCAL_RUNTIME_UNAVAILABLE';
const aiActionInProgress = 'AI_ACTION_IN_PROGRESS';
const aiActionInputRequired = 'AI_ACTION_INPUT_REQUIRED';

enum EditorAiActionStatus { idle, running, succeeded, failed, canceled }

final class EditorAiActionRequest {
  const EditorAiActionRequest({
    required this.capabilityId,
    this.inputPath,
    this.params = const {},
  });

  final String capabilityId;
  final String? inputPath;
  final Map<String, String> params;
}

final class EditorAiActionOutcome {
  const EditorAiActionOutcome({
    required this.capabilityId,
    required this.status,
    this.refusalCode,
    this.summary = '',
    this.artifactPath,
    this.elapsedMs = 0,
    this.networkRequestCount = 0,
    this.licenseStatus = 'unknown',
    this.licenseDisposition = 'allow_with_warning',
    this.manualEditingAvailable = true,
    this.runnerInvoked = false,
  });

  final String capabilityId;
  final EditorAiActionStatus status;
  final String? refusalCode;
  final String summary;
  final String? artifactPath;
  final int elapsedMs, networkRequestCount;
  final String licenseStatus, licenseDisposition;
  final bool manualEditingAvailable, runnerInvoked;

  Map<String, Object?> toJson() => {
    'capabilityId': capabilityId,
    'status': status.name,
    'refusalCode': refusalCode,
    'summary': summary,
    'artifactPath': artifactPath,
    'elapsedMs': elapsedMs,
    'networkRequestCount': networkRequestCount,
    'licenseStatus': licenseStatus,
    'licenseDisposition': licenseDisposition,
    'manualEditingAvailable': manualEditingAvailable,
    'runnerInvoked': runnerInvoked,
  };

  @override
  String toString() =>
      'EditorAiActionOutcome($capabilityId, ${status.name}, '
      'code=$refusalCode, net=$networkRequestCount)';
}

/// Platform runner. Implementations that use dart:io must live in a
/// desktop host such as studio_demo and must not be imported by
/// studio_web.
abstract class EditorAiActionRunner {
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  });
}

/// Explicit Web / unconfigured runner. Never pretends inference ran.
final class LocalRuntimeUnavailableRunner implements EditorAiActionRunner {
  const LocalRuntimeUnavailableRunner();

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    return EditorAiActionOutcome(
      capabilityId: request.capabilityId,
      status: EditorAiActionStatus.failed,
      refusalCode: localRuntimeUnavailable,
      summary:
          'Local inference runtime is not available on this profile. '
          'No cloud job was started. Manual editing stays available.',
      runnerInvoked: true,
    );
  }
}

/// Business-layer executor. Preflight runs before the platform runner.
/// The raw Hugging Face token is never stored here.
final class EditorAiActionController extends ChangeNotifier {
  EditorAiActionController({
    required this.catalog,
    EditorAiActionRunner? runner,
    this.voiceConsentLedger,
    this.voiceProfileId = 'profile-local-user',
  }) : runner = runner ?? const LocalRuntimeUnavailableRunner();

  final EditorModelCatalogController catalog;
  final EditorAiActionRunner runner;
  final VoiceConsentLedger? voiceConsentLedger;
  final String voiceProfileId;

  String? _checkVoiceCloneConsent() {
    final ledger = voiceConsentLedger;
    if (ledger == null) return consentRequired;
    try {
      ledger.require(voiceProfileId, 'voiceClone');
      return null;
    } on StudioException catch (e) {
      return e.code;
    }
  }

  EditorAiActionStatus _status = EditorAiActionStatus.idle;
  EditorAiActionOutcome? _outcome;
  Completer<void>? _cancel;
  var _generation = 0;
  var runnerInvocationCount = 0;
  bool get manualEditingAvailable => true;
  EditorAiActionStatus get status => _status;
  EditorAiActionOutcome? get outcome => _outcome;
  bool get isRunning => _status == EditorAiActionStatus.running;

  Future<void> run(String capabilityId, {String? inputPath}) async {
    if (_status == EditorAiActionStatus.running) {
      _outcome = EditorAiActionOutcome(
        capabilityId: capabilityId,
        status: EditorAiActionStatus.failed,
        refusalCode: aiActionInProgress,
        summary: 'Another AI action is already running. Manual editing stays available.',
        licenseStatus: _licenseStatus(capabilityId),
        licenseDisposition: _licenseDisposition(capabilityId),
      );
      notifyListeners();
      return;
    }
    if (capabilityId == 'voiceClone') {
      final consentRefusal = _checkVoiceCloneConsent();
      if (consentRefusal != null) {
        _status = EditorAiActionStatus.failed;
        _outcome = EditorAiActionOutcome(
          capabilityId: capabilityId,
          status: EditorAiActionStatus.failed,
          refusalCode: consentRefusal,
          summary:
              'Capability $capabilityId refused with $consentRefusal. '
              'Manual editing stays available. No runner was invoked.',
          licenseStatus: _licenseStatus(capabilityId),
          licenseDisposition: _licenseDisposition(capabilityId),
          runnerInvoked: false,
        );
        notifyListeners();
        return;
      }
    }
    final preflight = catalog.preflight(capabilityId);
    if (!preflight.ready) {
      _status = EditorAiActionStatus.failed;
      _outcome = EditorAiActionOutcome(
        capabilityId: capabilityId,
        status: EditorAiActionStatus.failed,
        refusalCode: preflight.refusalCode,
        summary:
            'Capability $capabilityId refused with ${preflight.refusalCode}. '
            'Manual editing stays available. No runner was invoked.',
        licenseStatus: _licenseStatus(capabilityId),
        licenseDisposition: _licenseDisposition(capabilityId),
        runnerInvoked: false,
      );
      notifyListeners();
      return;
    }
    final cancel = Completer<void>();
    _cancel = cancel;
    _status = EditorAiActionStatus.running;
    _outcome = null;
    final generation = ++_generation;
    notifyListeners();
    final started = DateTime.now();
    runnerInvocationCount++;
    try {
      final result = await runner.run(
        EditorAiActionRequest(capabilityId: capabilityId, inputPath: inputPath),
        cancelled: cancel.future,
      );
      if (generation != _generation) return;
      final elapsed = DateTime.now().difference(started).inMilliseconds;
      if (cancel.isCompleted) {
        _status = EditorAiActionStatus.canceled;
        _outcome = EditorAiActionOutcome(
          capabilityId: capabilityId,
          status: EditorAiActionStatus.canceled,
          summary: result.summary.isEmpty
              ? 'Action canceled. Manual editing stays available.'
              : result.summary,
          artifactPath: result.artifactPath,
          elapsedMs: elapsed,
          networkRequestCount: 0,
          licenseStatus: result.licenseStatus,
          licenseDisposition: result.licenseDisposition,
          runnerInvoked: true,
        );
      } else {
        _status = result.status;
        _outcome = EditorAiActionOutcome(
          capabilityId: result.capabilityId,
          status: result.status,
          refusalCode: result.refusalCode,
          summary: result.summary,
          artifactPath: result.artifactPath,
          elapsedMs: elapsed,
          networkRequestCount: 0,
          licenseStatus: result.licenseStatus,
          licenseDisposition: result.licenseDisposition,
          runnerInvoked: true,
        );
      }
    } catch (error) {
      if (generation != _generation) return;
      _status = EditorAiActionStatus.failed;
      _outcome = EditorAiActionOutcome(
        capabilityId: capabilityId,
        status: EditorAiActionStatus.failed,
        refusalCode: error is StudioException ? error.code : 'AI_ACTION_FAILED',
        summary:
            'Action failed. Manual editing stays available. '
            'No paid cloud job was started.',
        elapsedMs: DateTime.now().difference(started).inMilliseconds,
        licenseStatus: _licenseStatus(capabilityId),
        licenseDisposition: _licenseDisposition(capabilityId),
        runnerInvoked: true,
      );
    } finally {
      if (generation == _generation) {
        _cancel = null;
        notifyListeners();
      }
    }
  }

  void cancel() {
    if (_status != EditorAiActionStatus.running) return;
    _cancel?.complete();
  }

  void clear() {
    if (_status == EditorAiActionStatus.running) return;
    _status = EditorAiActionStatus.idle;
    _outcome = null;
    notifyListeners();
  }

  String _licenseStatus(String capabilityId) {
    final capability = _capability(capabilityId);
    if (capability == null) return 'unknown';
    if (capability.requiresGatedSfx) {
      return catalog.v017Entry.licenseStatus;
    }
    if (capability.requiredPackIds.isEmpty) return 'unknown';
    return catalog.entryFor(capability.requiredPackIds.first).licenseStatus;
  }

  String _licenseDisposition(String capabilityId) {
    final capability = _capability(capabilityId);
    if (capability == null) return 'allow_with_warning';
    if (capability.requiresGatedSfx) {
      return catalog.v017Entry.licenseDisposition;
    }
    if (capability.requiredPackIds.isEmpty) return 'allow_with_warning';
    return catalog
        .entryFor(capability.requiredPackIds.first)
        .licenseDisposition;
  }

  EditorAiCapability? _capability(String capabilityId) {
    for (final item in officialEditorAiCapabilities) {
      if (item.id == capabilityId) return item;
    }
    return null;
  }
}

const _touch = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);

/// Per-capability Run / Cancel workbench. Lives beside the catalog
/// panel and shares the same [EditorModelCatalogController].
class AiWorkbenchActionPanel extends StatefulWidget {
  const AiWorkbenchActionPanel({
    super.key,
    required this.controller,
    this.writeback,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('ai-workbench-action-status-badge');
  static const Key copySummaryKey = Key('ai-workbench-action-copy-summary');
  static const Key copiedNoticeKey = Key('ai-workbench-action-copied-notice');

  static const List<String> permanentHonestyLocks = <String>[
    'noPaidCloudAutoUpload=true',
    'commercialLicenseGranted=false',
    'manualEditingAlwaysAvailable=true',
    'burnInToMp4OrPreview=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  static String buildDeterministicActionSummary(
    EditorAiActionController controller, {
    EditorAiWritebackController? writeback,
  }) {
    final outcome = controller.outcome;
    final lines = <String>[
      'status=${controller.status.name}',
      'manualEditingAvailable=${controller.manualEditingAvailable}',
      'outcomeCapability=${outcome?.capabilityId ?? 'none'}',
      'outcomeStatus=${outcome?.status.name ?? 'none'}',
      'outcomeRefusalCode=${outcome?.refusalCode ?? 'none'}',
      'outcomeElapsedMs=${outcome?.elapsedMs ?? 0}',
      'outcomeNetworkRequestCount=${outcome?.networkRequestCount ?? 0}',
      'outcomeLicenseStatus=${outcome?.licenseStatus ?? 'unknown'}',
      'outcomeLicenseDisposition=${outcome?.licenseDisposition ?? 'allow_with_warning'}',
    ];
    if (writeback != null) {
      lines.addAll(<String>[
        'writebackRevision=${writeback.revision}',
        'writebackAppliedCount=${writeback.appliedCount}',
        'writebackLastStatus=${writeback.lastStatus}',
        'writebackLastErrorCode=${writeback.lastErrorCode ?? 'none'}',
      ]);
    }
    lines.addAll(permanentHonestyLocks);
    return lines.join('\n');
  }

  final EditorAiActionController controller;
  final EditorAiWritebackController? writeback;
  final ValueChanged<String>? onSummaryCopied;

  @override
  State<AiWorkbenchActionPanel> createState() => _AiWorkbenchActionPanelState();
}

class _AiWorkbenchActionPanelState extends State<AiWorkbenchActionPanel> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  final _input = TextEditingController();
  bool _copiedNoticeVisible = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
    widget.writeback?.addListener(_onChange);
  }

  @override
  void didUpdateWidget(covariant AiWorkbenchActionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    var controllerChanged = false;
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChange);
      widget.controller.addListener(_onChange);
      controllerChanged = true;
    }
    if (oldWidget.writeback != widget.writeback) {
      oldWidget.writeback?.removeListener(_onChange);
      widget.writeback?.addListener(_onChange);
      controllerChanged = true;
    }
    if (controllerChanged && _copiedNoticeVisible) {
      _copiedNoticeVisible = false;
    }
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {
      _copiedNoticeVisible = false;
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    widget.writeback?.removeListener(_onChange);
    _input.dispose();
    super.dispose();
  }

  (String, Color) _statusBadgeSpec(
    StudioUiLocale locale,
    EditorAiActionStatus status,
    EditorAiActionOutcome? outcome,
  ) {
    return switch (status) {
      EditorAiActionStatus.idle => (
          m67AiStatusIdle(locale),
          Color(_palette.textSecondary),
        ),
      EditorAiActionStatus.running => (
          m67AiStatusRunning(locale),
          Color(_palette.statusInfo),
        ),
      EditorAiActionStatus.succeeded => (
          m67AiStatusSucceeded(locale),
          Color(_palette.statusOk),
        ),
      EditorAiActionStatus.failed => (
          m67AiStatusFailed(locale, outcome?.refusalCode ?? 'FAILED'),
          Color(_palette.statusError),
        ),
      EditorAiActionStatus.canceled => (
          m67AiStatusCanceled(locale),
          Color(_palette.statusWarn),
        ),
    };
  }

  Widget _semanticButton({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
  }) {
    final enabled = onPressed != null;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: OutlinedButton(
          key: key,
          style: OutlinedButton.styleFrom(
            minimumSize: _touch,
            side: BorderSide(
              color: Color(
                enabled ? _palette.accent : _palette.hairline,
              ),
            ),
            foregroundColor: Color(
              enabled ? _palette.textPrimary : _palette.disabled,
            ),
          ),
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    );
  }

  Widget _sectionCard({required Widget child}) {
    return Material(
      color: Color(_palette.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(_palette.hairline)),
      ),
      child: child,
    );
  }

  Future<void> _copySummary() async {
    final summary = AiWorkbenchActionPanel.buildDeterministicActionSummary(
      widget.controller,
      writeback: widget.writeback,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    widget.onSummaryCopied?.call(summary);
    if (!mounted) return;
    setState(() {
      _copiedNoticeVisible = true;
    });
  }

  Widget _writebackCard(EditorAiActionOutcome? outcome) {
    final writeback = widget.writeback!;
    final canApply =
        outcome != null &&
        outcome.status == EditorAiActionStatus.succeeded &&
        outcome.refusalCode == null;
    return _sectionCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Project revision: ${writeback.revision}',
              key: const Key('ai-writeback-revision'),
              style: TextStyle(color: Color(_palette.textPrimary)),
            ),
            Text(
              'Applied entries: ${writeback.appliedCount}',
              key: const Key('ai-writeback-applied-count'),
              style: TextStyle(color: Color(_palette.textSecondary)),
            ),
            Semantics(
              liveRegion: true,
              child: Text(
                'Writeback: ${writeback.lastStatus}'
                '${writeback.lastErrorCode == null ? '' : ' · ${writeback.lastErrorCode}'}',
                key: const Key('ai-writeback-status'),
                style: TextStyle(color: Color(_palette.textPrimary)),
              ),
            ),
            Text(
              'Manual editing available: ${writeback.manualEditingAvailable}',
              key: const Key('ai-writeback-manual-edit'),
              style: TextStyle(color: Color(_palette.textSecondary)),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _semanticButton(
                  key: const Key('ai-writeback-apply'),
                  label: 'Apply to Project',
                  onPressed: canApply
                      ? () => writeback.applySucceededOutcome(outcome)
                      : null,
                ),
                _semanticButton(
                  key: const Key('ai-writeback-undo'),
                  label: 'Undo',
                  onPressed: writeback.canUndo ? writeback.undo : null,
                ),
                _semanticButton(
                  key: const Key('ai-writeback-redo'),
                  label: 'Redo',
                  onPressed: writeback.canRedo ? writeback.redo : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.controller;
    final outcome = action.outcome;
    final locale = m67LocaleOf(context);
    final (badgeText, badgeColor) = _statusBadgeSpec(locale, action.status, outcome);

    return EditingBayTheme.wrap(
      panel: EditingBayPanelId.aiExecution,
      child: ExpansionTile(
        leading: editingBayPanelLeading(EditingBayPanelId.aiExecution),
        key: const Key('ai-workbench-action-panel'),
        title: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Directionality(
              key: Key('m67_ai_workbench_actions_technical_ltr'),
              textDirection: TextDirection.ltr,
              child: Text('AI workbench actions'),
            ),
            Semantics(
              liveRegion: true,
              child: Container(
                key: AiWorkbenchActionPanel.statusBadgeKey,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Color(_palette.surfaceRaised),
                  borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                  border: Border.all(color: badgeColor),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                EditingBayHonestyFrame(
                  child: const Text(
                    'Run a local AI capability after catalog preflight. '
                    'Missing, unready, or gated packs refuse immediately. '
                    'Web and unconfigured profiles fail closed with '
                    'LOCAL_RUNTIME_UNAVAILABLE. No paid cloud job is started. '
                    'Manual editing stays available.',
                  ),
                ),
                const SizedBox(height: 8),
                EditingBayHonestyFrame(
                  child: Semantics(
                    liveRegion: true,
                    child: const Text(
                      'License warning: unknown / allow_with_warning. '
                      'No commercial grant is minted here.',
                      key: Key('ai-action-license-banner'),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Manual editing available: ${action.manualEditingAvailable}',
                      key: const Key('ai-action-manual-edit'),
                      style: TextStyle(color: Color(_palette.textSecondary),
                      ),
                    ),
                    Text(
                      'Status: ${action.status.name}',
                      key: const Key('ai-action-status'),
                      style: TextStyle(color: Color(_palette.textPrimary),
                      ),
                    ),
                    if (outcome != null)
                      _semanticButton(
                        key: AiWorkbenchActionPanel.copySummaryKey,
                        label: m67AiCopySummaryLabel(locale),
                        onPressed: _copySummary,
                      ),
                    if (_copiedNoticeVisible)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          m67AiCopiedNotice(locale),
                          key: AiWorkbenchActionPanel.copiedNoticeKey,
                          style: TextStyle(color: Color(_palette.statusOk),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const Key('ai-action-input'),
                  controller: _input,
                  decoration: const InputDecoration(
                    labelText: 'Local input path (never uploaded)',
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _semanticButton(
                      key: const Key('ai-action-cancel'),
                      label: 'Cancel',
                      onPressed: action.isRunning ? action.cancel : null,
                    ),
                    _semanticButton(
                      key: const Key('ai-action-clear'),
                      label: 'Clear',
                      onPressed: action.isRunning ? null : action.clear,
                    ),
                    _semanticButton(
                      key: const Key('ai-action-retry'),
                      label: 'Retry',
                      onPressed: action.isRunning || outcome == null
                          ? null
                          : () => action.run(
                              outcome.capabilityId,
                              inputPath: _input.text,
                            ),
                    ),
                  ],
                ),
                if (widget.writeback != null) ...[
                  const SizedBox(height: 8),
                  _writebackCard(outcome),
                ],
                if (outcome != null) ...[
                  const SizedBox(height: 8),
                  _sectionCard(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          '${outcome.status.name}'
                          '${outcome.refusalCode == null ? '' : ' · ${outcome.refusalCode}'}'
                          ' · ${outcome.summary}'
                          '${outcome.artifactPath == null ? '' : ' · artifact=${outcome.artifactPath}'}'
                          ' · elapsedMs=${outcome.elapsedMs}'
                          ' · networkRequestCount=${outcome.networkRequestCount}'
                          ' · licenseStatus=${outcome.licenseStatus}'
                          ' · ${outcome.licenseDisposition}'
                          ' · manual editing available',
                          key: const Key('ai-action-banner'),
                          style: TextStyle(color: Color(_palette.textPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                for (final capability in officialEditorAiCapabilities) ...[
                  Builder(
                    builder: (context) {
                      final preflight = action.catalog.preflight(capability.id);
                      return _sectionCard(
                        child: ListTile(
                          key: Key('ai-action-row-${capability.id}'),
                          title: Text(
                            capability.label,
                            style: TextStyle(color: Color(_palette.textPrimary),
                            ),
                          ),
                          subtitle: Text(
                            preflight.ready
                                ? 'ready · manual editing available'
                                : '${preflight.refusalCode} · manual editing available',
                            key: Key('ai-action-preflight-${capability.id}'),
                            style: TextStyle(
                              color: Color(
                                preflight.ready
                                    ? _palette.statusOk
                                    : _palette.statusWarn,
                              ),
                            ),
                          ),
                          trailing: _semanticButton(
                            key: Key('ai-action-run-${capability.id}'),
                            label: 'Run',
                            onPressed: action.isRunning
                                ? null
                                : () => action.run(
                                    capability.id,
                                    inputPath: _input.text,
                                  ),
                          ),
                          minVerticalPadding: 12,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
