/// Web-safe editor AI workbench action execution. This library does
/// not import dart:io, does not auto-upload to a paid cloud, and does
/// not claim commercial license clearance.
/// Official V-017 remainingAcceptance stays exactly:
/// 4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。
library;

import 'dart:async';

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

const _touch = Size(48, 48);

/// Per-capability Run / Cancel workbench. Lives beside the catalog
/// panel and shares the same [EditorModelCatalogController].
class AiWorkbenchActionPanel extends StatefulWidget {
  const AiWorkbenchActionPanel({
    super.key,
    required this.controller,
    this.writeback,
  });

  final EditorAiActionController controller;
  final EditorAiWritebackController? writeback;

  @override
  State<AiWorkbenchActionPanel> createState() => _AiWorkbenchActionPanelState();
}

class _AiWorkbenchActionPanelState extends State<AiWorkbenchActionPanel> {
  final _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onChange);
    widget.writeback?.addListener(_onChange);
  }

  @override
  void didUpdateWidget(covariant AiWorkbenchActionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onChange);
      widget.controller.addListener(_onChange);
    }
    if (oldWidget.writeback != widget.writeback) {
      oldWidget.writeback?.removeListener(_onChange);
      widget.writeback?.addListener(_onChange);
    }
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChange);
    widget.writeback?.removeListener(_onChange);
    _input.dispose();
    super.dispose();
  }

  List<Widget> _writebackControls(EditorAiActionOutcome? outcome) {
    final writeback = widget.writeback!;
    final canApply =
        outcome != null &&
        outcome.status == EditorAiActionStatus.succeeded &&
        outcome.refusalCode == null;
    return [
      const SizedBox(height: 8),
      Text(
        'Project revision: ${writeback.revision}',
        key: const Key('ai-writeback-revision'),
      ),
      Text(
        'Applied entries: ${writeback.appliedCount}',
        key: const Key('ai-writeback-applied-count'),
      ),
      Text(
        'Writeback: ${writeback.lastStatus}'
        '${writeback.lastErrorCode == null ? '' : ' · ${writeback.lastErrorCode}'}',
        key: const Key('ai-writeback-status'),
      ),
      Text(
        'Manual editing available: ${writeback.manualEditingAvailable}',
        key: const Key('ai-writeback-manual-edit'),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton(
            key: const Key('ai-writeback-apply'),
            style: OutlinedButton.styleFrom(minimumSize: _touch),
            onPressed: canApply
                ? () => writeback.applySucceededOutcome(outcome)
                : null,
            child: const Text('Apply to Project'),
          ),
          OutlinedButton(
            key: const Key('ai-writeback-undo'),
            style: OutlinedButton.styleFrom(minimumSize: _touch),
            onPressed: writeback.canUndo ? writeback.undo : null,
            child: const Text('Undo'),
          ),
          OutlinedButton(
            key: const Key('ai-writeback-redo'),
            style: OutlinedButton.styleFrom(minimumSize: _touch),
            onPressed: writeback.canRedo ? writeback.redo : null,
            child: const Text('Redo'),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.controller;
    final outcome = action.outcome;
    return EditingBayTheme.wrap(
      panel: EditingBayPanelId.aiExecution,
      child: ExpansionTile(
        leading: editingBayPanelLeading(EditingBayPanelId.aiExecution),
        key: const Key('ai-workbench-action-panel'),
        title: const Text('AI workbench actions'),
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
            child: Text(
              'License warning: unknown / allow_with_warning. '
              'No commercial grant is minted here.',
              key: const Key('ai-action-license-banner'),
            ),
          ),
          Text(
            'Manual editing available: ${action.manualEditingAvailable}',
            key: const Key('ai-action-manual-edit'),
          ),
          Text(
            'Status: ${action.status.name}',
            key: const Key('ai-action-status'),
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
              OutlinedButton(
                key: const Key('ai-action-cancel'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: action.isRunning ? action.cancel : null,
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                key: const Key('ai-action-clear'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: action.isRunning ? null : action.clear,
                child: const Text('Clear'),
              ),
              OutlinedButton(
                key: const Key('ai-action-retry'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: action.isRunning || outcome == null
                    ? null
                    : () => action.run(
                        outcome.capabilityId,
                        inputPath: _input.text,
                      ),
                child: const Text('Retry'),
              ),
            ],
          ),
          if (widget.writeback != null) ..._writebackControls(outcome),
          if (outcome != null)
            Text(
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
            ),
          const SizedBox(height: 8),
          for (final capability in officialEditorAiCapabilities)
            Builder(
              builder: (context) {
                final preflight = action.catalog.preflight(capability.id);
                return ListTile(
                  key: Key('ai-action-row-${capability.id}'),
                  title: Text(capability.label),
                  subtitle: Text(
                    preflight.ready
                        ? 'ready · manual editing available'
                        : '${preflight.refusalCode} · manual editing available',
                    key: Key('ai-action-preflight-${capability.id}'),
                  ),
                  trailing: OutlinedButton(
                    key: Key('ai-action-run-${capability.id}'),
                    style: OutlinedButton.styleFrom(minimumSize: _touch),
                    onPressed: action.isRunning
                        ? null
                        : () =>
                              action.run(capability.id, inputPath: _input.text),
                    child: const Text('Run'),
                  ),
                  minVerticalPadding: 12,
                );
              },
            ),
        ],
      ),
    );
  }
}
