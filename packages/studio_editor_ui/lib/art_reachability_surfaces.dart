/// Store-level page shells for hub reachability (slice 1).
/// Layout / empty states / honesty chips. Web-safe: no dart:io.
/// Does not claim store / real-device / paid acceptance.
library;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_multistep_composer.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_agent/agent_harness.dart';
import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/nerf_3dgs_l1_inspection_panel.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';
import 'package:studio_play/studio_play.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';
import 'package:studio_voice/voice_clone_surface.dart';
import 'package:studio_voice/voice_consent.dart';

class ArtSurfaceScaffold extends StatelessWidget {
  const ArtSurfaceScaffold({
    super.key,
    required this.title,
    required this.bodyKey,
    required this.child,
    required this.onBack,
    this.honesty,
    this.compact = false,
  });

  final String title;
  final Key bodyKey;
  final Widget child;
  final VoidCallback onBack;
  final String? honesty;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: bodyKey,
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(compact ? 8 : 12, 8, 12, 8),
              child: Row(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: minTouchLogicalPx,
                      minHeight: minTouchLogicalPx,
                    ),
                    child: IconButton(
                      key: const Key('shell-surface-back'),
                      tooltip: '返回首页',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: onBack,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (honesty != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _HonestyChip(text: honesty!),
            ),
          const Divider(height: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _HonestyChip extends StatelessWidget {
  const _HonestyChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Chip(
        key: const Key('art-honesty-chip'),
        avatar: const Icon(Icons.info_outline, size: 16),
        label: Text(text),
        visualDensity: VisualDensity.compact,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Color(palette.accent)),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

/// B. Agent conversation — sessions / proposals / confirm·reject shell.
///
/// When [harness] is provided, wires [AgentHarness.previewTimelinePlan],
/// [AgentHarness.approveTimelinePlan], [AgentHarness.applyTimelinePlan],
/// [AgentHarness.pendingTimelinePreviews], and [AgentHarness.undoTimeline]
/// through [AgentTimelinePlanApprovalCard] (inline diff + structured errors +
/// `REVISION_CONFLICT` recovery). When [harness] is omitted, preserves the
/// lightweight text proposal shell for backwards compatibility.
class AgentConversationPage extends StatefulWidget {
  const AgentConversationPage({
    super.key,
    required this.onBack,
    required this.onOpenWorkbench,
    this.compact = false,
    this.harness,
    this.initialPlan,
    this.planBuilder,
    this.hostContextProvider,
    this.multistepContextProvider,
    this.onPlanApplied,
  });

  final VoidCallback onBack;
  final VoidCallback onOpenWorkbench;
  final bool compact;
  final AgentHarness? harness;
  final TimelineEditPlan? initialPlan;
  final TimelineEditPlan Function(String prompt, BigInt expectedRevision)?
  planBuilder;
  final AgentWorkbenchHostContext Function()? hostContextProvider;
  final AgentMultistepContext Function()? multistepContextProvider;
  final void Function(TimelinePlanResult result)? onPlanApplied;

  @override
  State<AgentConversationPage> createState() => _AgentConversationPageState();
}

class _AgentConversationPageState extends State<AgentConversationPage> {
  final _sessions = <String>['默认会话'];
  int _selected = 0;
  String? _proposal;
  bool _confirmed = false;
  final _input = TextEditingController();

  TimelineEditPlan? _activePlan;
  TimelinePlanResult? _activeResult;
  AgentPasteApprovalBinding? _activePasteBinding;
  AgentNestedApprovalBinding? _activeNestedBinding;
  bool _planBusy = false;
  final List<AgentAppliedHistoryEntry> _appliedHistory = [];
  String? _historyUndoError;
  bool _planApplied = false;
  bool _planRejected = false;
  bool _planUndone = false;

  // Group A #2 multi-step composer state
  bool _msActive = false;
  List<AgentMultistepStep> _msSteps = const [];
  AgentMultistepPreview? _msPreview;
  AgentMultistepContext? _msDraftSnapshot;
  int _msDraftSeq = 0;
  int _msPreviewSeq = 0;
  int _msStepUidSeq = 0;
  int _msCompileEpoch = 0;
  bool _msApplied = false;
  bool _msUndone = false;
  BigInt? _msAppliedRevision;
  BigInt? _msUndoneRevision;
  String? _msAppliedProjectId;
  int? _msAppliedGeneration;
  String? _msBannerError;
  bool _msNeedsRepreview = false;
  ({int index, AgentMultistepStep step})? _msLastRemoved;
  String? _msPendingReplacePrompt;
  DesktopWorkbenchSession? _observedSession;

  @override
  void initState() {
    super.initState();
    _attachSessionListener();
    _hydrateFromHarness();
  }

  @override
  void didUpdateWidget(covariant AgentConversationPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.harness != widget.harness) {
      _detachSessionListener();
      _attachSessionListener();
      _msCompileEpoch++;
      _msActive = false;
      _msSteps = const [];
      _msPreview = null;
      _msDraftSnapshot = null;
      _msApplied = false;
      _msUndone = false;
      _msAppliedRevision = null;
      _msUndoneRevision = null;
      _msBannerError = null;
      _msNeedsRepreview = false;
      _msLastRemoved = null;
      _msPendingReplacePrompt = null;
      _planBusy = false;
    }
  }

  void _attachSessionListener() {
    final port = widget.harness?.timelineRouter?.port;
    if (port is WorkbenchTimelineEditPort) {
      _observedSession = port.session;
      _observedSession!.addListener(_onObservedSessionChanged);
    }
  }

  void _detachSessionListener() {
    _observedSession?.removeListener(_onObservedSessionChanged);
    _observedSession = null;
  }

  void _onObservedSessionChanged() {
    if (!mounted || !_msActive) return;
    if (!_msApplied && _msSteps.isNotEmpty && !_planBusy) {
      final live = _readLiveMultistepContext();
      if (live != null &&
          _msDraftSnapshot != null &&
          (!setEquals(
                live.sessionLockedTrackIds,
                _msDraftSnapshot!.sessionLockedTrackIds,
              ) ||
              live.hasActivePanelSession !=
                  _msDraftSnapshot!.hasActivePanelSession)) {
        _msDraftSnapshot = AgentMultistepContext(
          document: _msDraftSnapshot!.document,
          revision: _msDraftSnapshot!.revision,
          playhead: _msDraftSnapshot!.playhead,
          selectedClipIds: _msDraftSnapshot!.selectedClipIds,
          draftId: _msDraftSnapshot!.draftId,
          projectGeneration: _msDraftSnapshot!.projectGeneration,
          sessionLockedTrackIds: live.sessionLockedTrackIds,
          hasActivePanelSession: live.hasActivePanelSession,
          nestedActive: live.nestedActive,
        );
        _recompileMultistep();
        return;
      }
    }
    setState(() {});
  }

  AgentMultistepContext? _readLiveMultistepContext() {
    if (widget.multistepContextProvider != null) {
      return widget.multistepContextProvider!();
    }
    final port = widget.harness?.timelineRouter?.port;
    if (port == null) return null;
    final hostCtx = widget.hostContextProvider?.call();
    if (port is WorkbenchTimelineEditPort) {
      final sess = port.session;
      return AgentMultistepContext(
        document: port.current,
        revision: port.revision,
        playhead: Q(BigInt.from(sess.playheadUs), BigInt.from(1000000)),
        selectedClipIds: [for (final c in sess.selected) c.id],
        draftId: hostCtx?.draftId ?? sess.boundDraftId,
        projectGeneration: hostCtx?.projectGeneration ?? sess.projectGeneration,
        sessionLockedTrackIds: {
          for (final t in sess.tracks)
            if (t.locked) t.id,
        },
        hasActivePanelSession:
            (hostCtx?.hasActivePanelSession ?? false) || sess.hasActivePanelSession,
        nestedActive:
            hostCtx?.nestedState != null && hostCtx!.nestedState!.layers.isNotEmpty,
      );
    }
    return AgentMultistepContext(
      document: port.current,
      revision: port.revision,
      playhead: Q.of(0),
      selectedClipIds: const [],
      draftId: hostCtx?.draftId,
      projectGeneration: hostCtx?.projectGeneration ?? 0,
      sessionLockedTrackIds: const {},
      hasActivePanelSession: hostCtx?.hasActivePanelSession ?? false,
      nestedActive:
          hostCtx?.nestedState != null && hostCtx!.nestedState!.layers.isNotEmpty,
    );
  }

  StudioUiLocale get _currentUiLocale {
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    return store.locale;
  }

  bool get _canConfirmMultistep {
    if (!_msActive ||
        _planBusy ||
        _msApplied ||
        _msNeedsRepreview ||
        _msSteps.isEmpty) {
      return false;
    }
    final prev = _msPreview;
    if (prev == null || !prev.isValid) return false;
    final live = _readLiveMultistepContext();
    final snap = _msDraftSnapshot;
    if (live == null || snap == null) return false;
    if (live.hasActivePanelSession || live.nestedActive) return false;
    if (live.projectId != snap.projectId ||
        live.projectGeneration != snap.projectGeneration ||
        live.draftId != snap.draftId) {
      return false;
    }
    return true;
  }

  bool get _canUndoMultistep {
    if (!_msActive || !_msApplied || _msUndone || _planBusy) return false;
    final live = _readLiveMultistepContext();
    if (live == null || live.hasActivePanelSession) return false;
    return live.revision == _msAppliedRevision &&
        live.projectId == _msAppliedProjectId &&
        live.projectGeneration == _msAppliedGeneration;
  }

  bool get _canRedoMultistep {
    if (!_msActive || !_msApplied || !_msUndone || _planBusy) return false;
    final live = _readLiveMultistepContext();
    if (live == null || live.hasActivePanelSession) return false;
    return live.revision == _msUndoneRevision &&
        live.projectId == _msAppliedProjectId &&
        live.projectGeneration == _msAppliedGeneration;
  }

  void _openEmptyMultistep() {
    if (widget.harness == null || _planBusy) return;
    final live = _readLiveMultistepContext();
    if (live == null) return;
    setState(() {
      _msActive = true;
      _msDraftSeq++;
      _msDraftSnapshot = live;
      _msSteps = const [];
      _msPreview = const AgentMultistepPreview(stepResults: []);
      _msApplied = false;
      _msUndone = false;
      _msAppliedRevision = null;
      _msUndoneRevision = null;
      _msBannerError = null;
      _msNeedsRepreview = false;
      _msLastRemoved = null;
      _msPendingReplacePrompt = null;
      _activePlan = null;
      _activeResult = null;
    });
  }

  void _openMultistepWithPrompt(String rawPrompt) {
    final live = _readLiveMultistepContext();
    if (live == null) return;
    final locale = _currentUiLocale;
    List<String> segments;
    try {
      segments = splitAgentMultistepSegments(rawPrompt);
    } on FormatException catch (e) {
      setState(() {
        _msActive = true;
        _msDraftSeq++;
        _msDraftSnapshot = live;
        _msSteps = [
          AgentMultistepStep(
            uid: ++_msStepUidSeq,
            rawText: rawPrompt,
            action: AgentMultistepAction.invalid,
            parseError: e.message,
          ),
        ];
        _msPreview = null;
        _msApplied = false;
        _msUndone = false;
        _msBannerError = e.message;
        _msNeedsRepreview = false;
        _msPendingReplacePrompt = null;
        _activePlan = null;
        _activeResult = null;
      });
      _recompileMultistep();
      return;
    }
    if (segments.length > kAgentMultistepMaxSteps) {
      setState(() {
        _msActive = true;
        _msDraftSeq++;
        _msDraftSnapshot = live;
        _msSteps = const [];
        _msPreview = const AgentMultistepPreview(stepResults: []);
        _msBannerError = agentMultistepTr(locale, 'limitExceeded');
        _msPendingReplacePrompt = null;
      });
      return;
    }
    final parsed = <AgentMultistepStep>[];
    for (final seg in segments) {
      parsed.add(
        parseAgentMultistepStep(
          uid: ++_msStepUidSeq,
          rawText: seg,
          precedingSteps: parsed,
        ),
      );
    }
    setState(() {
      _msActive = true;
      _msDraftSeq++;
      _msDraftSnapshot = live;
      _msSteps = parsed;
      _msPreview = null;
      _msApplied = false;
      _msUndone = false;
      _msAppliedRevision = null;
      _msUndoneRevision = null;
      _msBannerError = null;
      _msNeedsRepreview = false;
      _msLastRemoved = null;
      _msPendingReplacePrompt = null;
      _activePlan = null;
      _activeResult = null;
    });
    _recompileMultistep();
  }

  void _addMultistepRaw(String rawText) {
    if (_planBusy || _msApplied) return;
    final locale = _currentUiLocale;
    List<String> segments;
    try {
      segments = splitAgentMultistepSegments(rawText);
    } on FormatException catch (e) {
      setState(() => _msBannerError = e.message);
      return;
    }
    if (segments.isEmpty) return;
    if (_msSteps.length + segments.length > kAgentMultistepMaxSteps) {
      setState(() => _msBannerError = agentMultistepTr(locale, 'limitExceeded'));
      return;
    }
    final next = List<AgentMultistepStep>.from(_msSteps);
    for (final seg in segments) {
      next.add(
        parseAgentMultistepStep(
          uid: ++_msStepUidSeq,
          rawText: seg,
          precedingSteps: next,
        ),
      );
    }
    _invalidateMultistepPending();
    setState(() {
      _msSteps = next;
      _msBannerError = null;
      _msNeedsRepreview = false;
    });
    _recompileMultistep();
  }

  void _editMultistep(int uid, String newRaw) {
    if (_planBusy || _msApplied) return;
    final idx = _msSteps.indexWhere((s) => s.uid == uid);
    if (idx < 0) return;
    final next = List<AgentMultistepStep>.from(_msSteps);
    next[idx] = parseAgentMultistepStep(
      uid: uid,
      rawText: newRaw,
      precedingSteps: next.sublist(0, idx),
    );
    _invalidateMultistepPending();
    setState(() {
      _msSteps = next;
      _msBannerError = null;
      _msNeedsRepreview = false;
    });
    _recompileMultistep();
  }

  void _moveMultistep(int uid, int delta) {
    if (_planBusy || _msApplied) return;
    final idx = _msSteps.indexWhere((s) => s.uid == uid);
    final targetIdx = idx + delta;
    if (idx < 0 || targetIdx < 0 || targetIdx >= _msSteps.length) return;
    final next = List<AgentMultistepStep>.from(_msSteps);
    final moved = next.removeAt(idx);
    next.insert(targetIdx, moved);
    _invalidateMultistepPending();
    setState(() {
      _msSteps = next;
      _msBannerError = null;
      _msNeedsRepreview = false;
    });
    _recompileMultistep();
  }

  void _removeMultistep(int uid) {
    if (_planBusy || _msApplied) return;
    final idx = _msSteps.indexWhere((s) => s.uid == uid);
    if (idx < 0) return;
    final next = List<AgentMultistepStep>.from(_msSteps);
    final removed = next.removeAt(idx);
    _invalidateMultistepPending();
    setState(() {
      _msLastRemoved = (index: idx, step: removed);
      _msSteps = next;
      _msBannerError = null;
      _msNeedsRepreview = false;
    });
    _recompileMultistep();
  }

  void _restoreMultistep() {
    if (_planBusy || _msApplied || _msLastRemoved == null) return;
    if (_msSteps.length >= kAgentMultistepMaxSteps) {
      setState(
        () => _msBannerError = agentMultistepTr(_currentUiLocale, 'limitExceeded'),
      );
      return;
    }
    final saved = _msLastRemoved!;
    final next = List<AgentMultistepStep>.from(_msSteps);
    final insertAt = saved.index.clamp(0, next.length);
    next.insert(insertAt, saved.step);
    _invalidateMultistepPending();
    setState(() {
      _msLastRemoved = null;
      _msSteps = next;
      _msBannerError = null;
      _msNeedsRepreview = false;
    });
    _recompileMultistep();
  }

  void _invalidateMultistepPending() {
    final harness = widget.harness;
    final oldPlanId = _msPreview?.plan?.planId;
    if (harness != null && oldPlanId != null) {
      harness.pendingTimelinePlans.remove(oldPlanId);
      harness.pendingTimelinePreviews.remove(oldPlanId);
      harness.approvedTimelineTokens.remove(oldPlanId);
    }
    _msPreview = null;
  }

  Future<void> _recompileMultistep({bool refreshDocument = false}) async {
    final harness = widget.harness;
    if (harness == null) return;
    final epoch = ++_msCompileEpoch;
    final live = _readLiveMultistepContext();
    final snap = _msDraftSnapshot;
    if (live == null || snap == null) return;

    final compileCtx = refreshDocument
        ? AgentMultistepContext(
            document: live.document,
            revision: live.revision,
            playhead: snap.playhead,
            selectedClipIds: snap.selectedClipIds,
            draftId: live.draftId,
            projectGeneration: live.projectGeneration,
            sessionLockedTrackIds: live.sessionLockedTrackIds,
            hasActivePanelSession: live.hasActivePanelSession,
            nestedActive: live.nestedActive,
          )
        : AgentMultistepContext(
            document: live.document,
            revision: live.revision,
            playhead: snap.playhead,
            selectedClipIds: snap.selectedClipIds,
            draftId: snap.draftId,
            projectGeneration: snap.projectGeneration,
            sessionLockedTrackIds: live.sessionLockedTrackIds,
            hasActivePanelSession: live.hasActivePanelSession,
            nestedActive: live.nestedActive,
          );
    if (refreshDocument) {
      _msDraftSnapshot = compileCtx;
    }

    setState(() {
      _planBusy = true;
      _msNeedsRepreview = false;
    });

    final result = await compileAgentMultistepPreview(
      harness: harness,
      context: compileCtx,
      steps: _msSteps,
      draftSeq: _msDraftSeq,
      previewSeq: ++_msPreviewSeq,
      locale: _currentUiLocale,
    );
    if (!mounted || epoch != _msCompileEpoch || !_msActive) {
      final staleId = result.plan?.planId;
      if (staleId != null) {
        harness.pendingTimelinePlans.remove(staleId);
        harness.pendingTimelinePreviews.remove(staleId);
        harness.approvedTimelineTokens.remove(staleId);
      }
      return;
    }
    setState(() {
      _planBusy = false;
      _msPreview = result;
      if (live.hasActivePanelSession) {
        _msBannerError = agentMultistepTr(_currentUiLocale, 'panelActive');
      }
    });
  }

  Future<void> _confirmMultistep() async {
    final harness = widget.harness;
    final preview = _msPreview;
    final plan = preview?.plan;
    final snap = _msDraftSnapshot;
    if (harness == null || preview == null || plan == null || snap == null) return;
    if (_planBusy || _msApplied) return;

    final locale = _currentUiLocale;
    final live = _readLiveMultistepContext();
    if (live == null) return;

    if (live.projectId != snap.projectId ||
        live.projectGeneration != snap.projectGeneration ||
        live.draftId != snap.draftId) {
      setState(() {
        _msBannerError = agentMultistepTr(locale, 'projectChanged');
        _msNeedsRepreview = false;
      });
      return;
    }
    if (live.hasActivePanelSession) {
      setState(() => _msBannerError = agentMultistepTr(locale, 'panelActive'));
      return;
    }
    if (live.nestedActive) {
      setState(() => _msBannerError = agentMultistepTr(locale, 'nestedActive'));
      return;
    }
    if (live.revision != plan.expectedRevision) {
      setState(() {
        _msNeedsRepreview = true;
        _msBannerError = agentMultistepTr(locale, 'revisionConflict');
      });
      return;
    }

    setState(() => _planBusy = true);
    // Re-verify locks right before apply.
    final recheck = await compileAgentMultistepPreview(
      harness: harness,
      context: AgentMultistepContext(
        document: live.document,
        revision: live.revision,
        playhead: snap.playhead,
        selectedClipIds: snap.selectedClipIds,
        draftId: snap.draftId,
        projectGeneration: snap.projectGeneration,
        sessionLockedTrackIds: live.sessionLockedTrackIds,
        hasActivePanelSession: live.hasActivePanelSession,
        nestedActive: live.nestedActive,
      ),
      steps: _msSteps,
      draftSeq: _msDraftSeq,
      previewSeq: ++_msPreviewSeq,
      locale: locale,
    );
    if (!mounted) return;
    if (!recheck.isValid || recheck.plan == null) {
      setState(() {
        _planBusy = false;
        _msPreview = recheck;
        _msBannerError = recheck.errorMessage;
      });
      return;
    }

    final finalPlan = recheck.plan!;
    final token = harness.pendingTimelinePlans.containsKey(finalPlan.planId)
        ? harness.approveTimelinePlan(finalPlan.planId)
        : harness.approveTimelinePlanDirect(finalPlan);
    final applied = await harness.applyTimelinePlan(finalPlan, approvalToken: token);
    if (!mounted) return;

    setState(() {
      _planBusy = false;
      _msPreview = recheck;
      if (applied.ok) {
        _msApplied = true;
        _msUndone = false;
        _msAppliedRevision = applied.predictedRevision;
        _msAppliedProjectId = live.projectId;
        _msAppliedGeneration = live.projectGeneration;
        _msBannerError = null;
        _msNeedsRepreview = false;
        _confirmed = true;
        final capSummary = finalPlan.steps.map((s) => s.capabilityId).join(', ');
        _appliedHistory.insert(
          0,
          AgentAppliedHistoryEntry(
            planId: finalPlan.planId,
            title: finalPlan.label ?? capSummary,
            capabilitySummary: capSummary,
            affectedEntityCount: applied.diff == null
                ? 0
                : applied.diff!.added.length +
                    applied.diff!.removed.length +
                    applied.diff!.modified.length,
            appliedRevision: applied.predictedRevision,
          ),
        );
        if (_appliedHistory.length > 10) {
          _appliedHistory.removeRange(10, _appliedHistory.length);
        }
      } else {
        if (applied.error?.code == revisionConflict) {
          _msNeedsRepreview = true;
          _msBannerError = agentMultistepTr(locale, 'revisionConflict');
        } else {
          _msBannerError = applied.error?.message ?? 'APPLY_FAILED';
        }
      }
    });
    if (applied.ok) {
      widget.onPlanApplied?.call(applied);
    }
  }

  Future<void> _undoMultistep() async {
    final harness = widget.harness;
    if (harness == null || !_canUndoMultistep) return;
    setState(() {
      _planBusy = true;
      _msBannerError = null;
    });
    try {
      await harness.undoTimeline();
      if (!mounted) return;
      final port = harness.timelineRouter?.port;
      setState(() {
        _planBusy = false;
        _msUndone = true;
        _msUndoneRevision = port?.revision;
        if (_appliedHistory.isNotEmpty && !_appliedHistory.first.undone) {
          _appliedHistory[0] = _appliedHistory[0].copyWith(undone: true);
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _planBusy = false;
        _msBannerError = _formatUndoFailure(err);
      });
    }
  }

  Future<void> _redoMultistep() async {
    final harness = widget.harness;
    if (harness == null || !_canRedoMultistep) return;
    setState(() {
      _planBusy = true;
      _msBannerError = null;
    });
    try {
      await harness.redoTimeline();
      if (!mounted) return;
      final port = harness.timelineRouter?.port;
      setState(() {
        _planBusy = false;
        _msUndone = false;
        _msAppliedRevision = port?.revision;
        if (_appliedHistory.isNotEmpty && _appliedHistory.first.undone) {
          _appliedHistory[0] = _appliedHistory[0].copyWith(undone: false);
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _planBusy = false;
        _msBannerError = _formatUndoFailure(err);
      });
    }
  }

  void _discardMultistep() {
    _msCompileEpoch++;
    _invalidateMultistepPending();
    setState(() {
      _msActive = false;
      _msSteps = const [];
      _msPreview = null;
      _msDraftSnapshot = null;
      _msApplied = false;
      _msUndone = false;
      _msAppliedRevision = null;
      _msUndoneRevision = null;
      _msBannerError = null;
      _msNeedsRepreview = false;
      _msLastRemoved = null;
      _msPendingReplacePrompt = null;
      _planBusy = false;
    });
  }

  void _hydrateFromHarness() {
    final harness = widget.harness;
    if (harness == null) return;
    if (widget.initialPlan != null) {
      _runDryRunPreview(widget.initialPlan!);
      return;
    }
    if (harness.pendingTimelinePreviews.isNotEmpty) {
      final latestPlanId = harness.pendingTimelinePreviews.keys.last;
      final preview = harness.pendingTimelinePreviews[latestPlanId];
      final plan = harness.pendingTimelinePlans[latestPlanId];
      if (plan != null && preview != null) {
        _activePlan = plan;
        _activeResult = preview;
        final port = harness.timelineRouter?.port;
        if (port is WorkbenchTimelineEditPort) {
          _activePasteBinding = port.pasteApprovalBindingFor(latestPlanId);
          _activeNestedBinding = port.nestedApprovalBindingFor(latestPlanId);
        } else {
          _activePasteBinding = null;
          _activeNestedBinding = null;
        }
        _proposal = (plan.label != null && plan.label!.isNotEmpty) ? plan.label! : plan.planId;
      }
    }
  }

  @override
  void dispose() {
    _detachSessionListener();
    _input.dispose();
    super.dispose();
  }

  Future<void> _runDryRunPreview(TimelineEditPlan plan) async {
    final harness = widget.harness;
    if (harness == null) return;
    AgentPasteApprovalBinding? pasteBinding;
    final pasteStep = plan.steps
        .where((s) => s.capabilityId == 'timeline.clip.paste')
        .firstOrNull;
    if (pasteStep != null) {
      final ctx = widget.hostContextProvider?.call();
      final clip = ctx?.clipboard;
      if (ctx != null && clip != null) {
        pasteBinding = AgentPasteApprovalBinding(
          draftId: ctx.draftId,
          copySequence: clip.copySequence,
          clipboardHash: clip.payload.hash,
          mode: pasteStep.args['mode'] as String? ?? 'reject',
        );
      }
    }
    AgentNestedApprovalBinding? nestedBinding;
    final nestStep = plan.steps
        .where((s) => s.capabilityId == 'timeline.nest.commitWriteback')
        .firstOrNull;
    if (nestStep != null) {
      final ctx = widget.hostContextProvider?.call();
      final nested = ctx?.nestedState;
      if (ctx != null && nested != null) {
        nestedBinding = AgentNestedApprovalBinding.fromState(nested);
      }
    }
    setState(() {
      _planBusy = true;
      _activePlan = plan;
      _activePasteBinding = pasteBinding;
      _activeNestedBinding = nestedBinding;
      _proposal = (plan.label != null && plan.label!.isNotEmpty) ? plan.label! : plan.planId;
      _planApplied = false;
      _planRejected = false;
      _planUndone = false;
      _confirmed = false;
    });
    final hostCtx = widget.hostContextProvider?.call();
    final port = harness.timelineRouter?.port;
    final isExtendPreview =
        isNestedExtendWritebackPlan(plan, hostCtx) &&
        port is WorkbenchTimelineEditPort;
    final res = isExtendPreview
        ? port.previewNestedExtendWriteback(plan)
        : await harness.previewTimelinePlan(plan);
    if (port is WorkbenchTimelineEditPort) {
      if (res.ok && !isExtendPreview && pasteBinding != null) {
        port.recordPasteApprovalBinding(plan.planId, pasteBinding);
      } else {
        port.clearPasteApprovalBinding(plan.planId);
      }
      if (res.ok && !isExtendPreview && nestedBinding != null) {
        port.recordNestedApprovalBinding(plan.planId, nestedBinding);
      } else {
        port.clearNestedApprovalBinding(plan.planId);
      }
    }
    if (isReadOnlyTimelinePlan(plan, catalog: harness.timelineRouter?.catalog)) {
      harness.pendingTimelinePlans.remove(plan.planId);
      harness.pendingTimelinePreviews.remove(plan.planId);
      harness.approvedTimelineTokens.remove(plan.planId);
    }
    if (!mounted) return;
    setState(() {
      _planBusy = false;
      _activeResult = res;
    });
  }

  Future<void> _confirmAndApplyPlan() async {
    final harness = widget.harness;
    final plan = _activePlan;
    final currentResult = _activeResult;
    if (harness == null || plan == null || currentResult == null) return;
    if (isReadOnlyTimelinePlan(plan, catalog: harness.timelineRouter?.catalog)) {
      return;
    }
    final approvalError = verifyAgentPlanHostApproval(
      plan: plan,
      hostContext: widget.hostContextProvider?.call(),
      pasteBinding: _activePasteBinding,
      nestedBinding: _activeNestedBinding,
    );
    if (approvalError != null) {
      final code = approvalError.split(':').first.trim();
      final rev = harness.timelineRouter?.port.revision ?? plan.expectedRevision;
      setState(() {
        _activeResult = TimelinePlanResult(
          ok: false,
          baseRevision: rev,
          predictedRevision: rev,
          steps: const [],
          error: TimelineRouteError(
            code: code,
            path: 'hostApproval',
            message: approvalError,
            recoverable: true,
          ),
        );
      });
      return;
    }
    setState(() => _planBusy = true);
    final hostCtx = widget.hostContextProvider?.call();
    final port = harness.timelineRouter?.port;
    final TimelinePlanResult applied;
    if (isNestedExtendWritebackPlan(plan, hostCtx) &&
        port is WorkbenchTimelineEditPort) {
      applied = await port.applyNestedExtendWriteback(plan);
    } else {
      final token = harness.pendingTimelinePlans.containsKey(plan.planId)
          ? harness.approveTimelinePlan(plan.planId)
          : harness.approveTimelinePlanDirect(plan);
      applied = await harness.applyTimelinePlan(plan, approvalToken: token);
    }
    if (!mounted) return;
    setState(() {
      _planBusy = false;
      _activeResult = applied;
      if (applied.ok) {
        _planApplied = true;
        _planRejected = false;
        _planUndone = false;
        _confirmed = true;
        _historyUndoError = null;
        final capSummary = plan.steps.map((s) => s.capabilityId).join(', ');
        _appliedHistory.insert(
          0,
          AgentAppliedHistoryEntry(
            planId: plan.planId,
            title: (plan.label != null && plan.label!.trim().isNotEmpty)
                ? plan.label!.trim()
                : capSummary,
            capabilitySummary: capSummary,
            affectedEntityCount: applied.diff == null ? 0 : applied.diff!.added.length + applied.diff!.removed.length + applied.diff!.modified.length,
            appliedRevision: applied.predictedRevision,
          ),
        );
        if (_appliedHistory.length > 10) {
          _appliedHistory.removeRange(10, _appliedHistory.length);
        }
      }
    });
    if (applied.ok) {
      if (port is WorkbenchTimelineEditPort) {
        port.clearPasteApprovalBinding(plan.planId);
        port.clearNestedApprovalBinding(plan.planId);
      }
      widget.onPlanApplied?.call(applied);
    }
  }

  void _rejectPlan() {
    final harness = widget.harness;
    final plan = _activePlan;
    if (harness != null && plan != null) {
      harness.pendingTimelinePlans.remove(plan.planId);
      harness.pendingTimelinePreviews.remove(plan.planId);
      harness.approvedTimelineTokens.remove(plan.planId);
      final port = harness.timelineRouter?.port;
      if (port is WorkbenchTimelineEditPort) {
        port.clearPasteApprovalBinding(plan.planId);
        port.clearNestedApprovalBinding(plan.planId);
      }
    }
    setState(() {
      _activePasteBinding = null;
      _activeNestedBinding = null;
      _planRejected = true;
      _planApplied = false;
      _planUndone = false;
      _confirmed = false;
    });
  }

  Future<void> _replanAtLatestRevision() async {
    final harness = widget.harness;
    final prev = _activePlan;
    if (harness == null || prev == null) return;
    final latestRev = harness.timelineRouter?.port.revision ?? prev.expectedRevision;
    final rebuilt = widget.planBuilder != null
        ? widget.planBuilder!(
            _input.text.trim().isNotEmpty ? _input.text.trim() : (prev.label ?? prev.planId),
            latestRev,
          )
        : TimelineEditPlan(
            planId: prev.planId,
            expectedRevision: latestRev,
            mode: TimelinePlanMode.dryRun,
            steps: prev.steps,
            label: prev.label,
          );
    await _runDryRunPreview(rebuilt);
  }

  static String _formatUndoFailure(Object error) {
    if (error is StudioException) {
      return switch (error.code) {
        'PANEL_SESSION_ACTIVE' =>
          '工作台面板会话正在编辑中（PANEL_SESSION_ACTIVE），请先应用或取消面板后再撤销。',
        'NOTHING_TO_UNDO' => '当前没有可撤销的历史记录（NOTHING_TO_UNDO）。',
        _ => '撤销被拒绝（${error.code}），工程未改动。',
      };
    }
    return '撤销未完成，工程未改动。';
  }

  Future<void> _undoAppliedPlan() async {
    final harness = widget.harness;
    if (harness == null || !_planApplied || _planUndone || _planBusy) return;
    setState(() {
      _planBusy = true;
      _historyUndoError = null;
    });
    try {
      await harness.undoTimeline();
      if (!mounted) return;
      setState(() {
        _planBusy = false;
        _planUndone = true;
        if (_appliedHistory.isNotEmpty && !_appliedHistory.first.undone) {
          _appliedHistory[0] = _appliedHistory[0].copyWith(undone: true);
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _planBusy = false;
        _historyUndoError = _formatUndoFailure(err);
      });
    }
  }

  Future<void> _undoLatestFromHistory() async {
    final harness = widget.harness;
    if (harness == null || _planBusy || _appliedHistory.isEmpty) return;
    final latest = _appliedHistory.first;
    if (latest.undone) return;
    setState(() {
      _planBusy = true;
      _historyUndoError = null;
    });
    try {
      await harness.undoTimeline();
      if (!mounted) return;
      setState(() {
        _planBusy = false;
        _appliedHistory[0] = latest.copyWith(undone: true);
        if (_activePlan?.planId == latest.planId) {
          _planUndone = true;
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _planBusy = false;
        _historyUndoError = _formatUndoFailure(err);
      });
    }
  }

  void _triggerQuickIntent(String prompt) {
    _input.text = prompt;
    _stageProposal();
  }

  static const _quickIntents = <({String keyId, String label, String prompt})>[
    (keyId: 'caption', label: '播放头加字幕', prompt: '加一条字幕：开场字幕'),
    (keyId: 'marker', label: '播放头打点', prompt: '在播放头打点标记：转场点'),
    (keyId: 'split', label: '播放头切分', prompt: '在播放头切分'),
    (keyId: 'gain', label: '压低音频增益', prompt: '降低音频增益'),
    (keyId: 'rename', label: '重命名工程', prompt: '重命名工程：剪辑成片'),
  ];

  int _fallbackPlanSeq = 0;

  void _stageProposal() {
    if (_planBusy) return;
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final harness = widget.harness;
    if (harness != null) {
      if (isCompoundMultistepInput(text)) {
        if (_msActive && !_msApplied && _msSteps.isNotEmpty) {
          setState(() => _msPendingReplacePrompt = text);
          return;
        }
        _openMultistepWithPrompt(text);
        return;
      }
      if (_msActive) {
        _discardMultistep();
      }
      final port = harness.timelineRouter?.port;
      final rev = port?.revision ?? BigInt.zero;
      final plan = widget.planBuilder != null
          ? widget.planBuilder!(text, rev)
          : buildAgentTimelinePlanFromIntent(
              prompt: text,
              document: port!.current,
              sequence: ++_fallbackPlanSeq,
              hostContext: widget.hostContextProvider?.call(),
            );
      _runDryRunPreview(plan);
      return;
    }
    setState(() {
      _proposal = text;
      _confirmed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final sessionPane = _sessionList();
    final dialoguePane = _dialoguePane();
    final briefPane = _briefPane();

    final body = widget.compact
        ? ListView(
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              dialoguePane,
              const Divider(height: 1),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: briefPane,
                ),
              ),
            ],
          )
        : Row(
            children: [
              SizedBox(width: 220, child: sessionPane),
              const VerticalDivider(width: 1),
              Expanded(child: dialoguePane),
              const VerticalDivider(width: 1),
              SizedBox(width: 280, child: briefPane),
            ],
          );

    return ArtSurfaceScaffold(
      title: 'Agent 对话',
      bodyKey: const Key('shell-agent-surface'),
      onBack: widget.onBack,
      compact: widget.compact,
      honesty: '确认前不写时间线 · 禁止自动写回',
      child: body,
    );
  }

  Widget _sessionList() {
    return ListView(
      padding: const EdgeInsets.all(8),
      children: [
        for (var i = 0; i < _sessions.length; i++)
          ListTile(
            key: Key('agent-session-$i'),
            selected: _selected == i,
            title: Text(_sessions[i]),
            onTap: () => setState(() => _selected = i),
          ),
        const Divider(),
        ListTile(
          key: const Key('agent-session-new'),
          leading: const Icon(Icons.add),
          title: const Text('新建会话'),
          onTap: () => setState(() {
            _sessions.add('会话 ${_sessions.length + 1}');
            _selected = _sessions.length - 1;
            _proposal = null;
            _confirmed = false;
            _activePlan = null;
            _activeResult = null;
            _planApplied = false;
            _planRejected = false;
            _planUndone = false;
            _appliedHistory.clear();
            _historyUndoError = null;
            _msActive = false;
            _msSteps = const [];
            _msPreview = null;
            _msDraftSnapshot = null;
            _msApplied = false;
            _msUndone = false;
            _msBannerError = null;
            _msNeedsRepreview = false;
            _msPendingReplacePrompt = null;
          }),
        ),
      ],
    );
  }

  Widget _dialoguePane() {
    final proposalContent = _buildProposalBody();
    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: widget.compact ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Text('对话与提案', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (widget.compact)
          proposalContent
        else
          Expanded(
            child: SingleChildScrollView(child: proposalContent),
          ),
        const SizedBox(height: 8),
        Wrap(
          key: const Key('agent-quick-intents-bar'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in _quickIntents)
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: minTouchLogicalPx,
                  minWidth: minTouchLogicalPx,
                ),
                child: OutlinedButton(
                  key: Key('agent-quick-intent-${item.keyId}'),
                  onPressed: _planBusy
                      ? null
                      : () => _triggerQuickIntent(item.prompt),
                  child: Text(item.label),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('agent-input'),
          controller: _input,
          decoration: const InputDecoration(
            hintText: '描述想改的剪辑意图…',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          minLines: 1,
          maxLines: 3,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.harness != null)
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: minTouchLogicalPx,
                  minWidth: 120,
                ),
                child: OutlinedButton(
                  key: const Key('agent-multistep-toggle'),
                  onPressed: _planBusy
                      ? null
                      : () {
                          if (_msActive) {
                            _discardMultistep();
                          } else {
                            _openEmptyMultistep();
                          }
                        },
                  child: Text(agentMultistepTr(_currentUiLocale, 'toggle')),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 120,
              ),
              child: OutlinedButton(
                key: const Key('shell-agent-stage-demo'),
                onPressed: _planBusy ? null : _stageProposal,
                child: const Text('放入候选'),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 120,
              ),
              child: OutlinedButton(
                key: const Key('shell-agent-confirm'),
                onPressed: _msActive
                    ? (_canConfirmMultistep ? _confirmMultistep : null)
                    : (_activePlan != null && _activeResult != null
                    ? (!isReadOnlyTimelinePlan(
                                _activePlan!,
                                catalog: widget.harness?.timelineRouter?.catalog,
                              ) &&
                              !_planBusy &&
                              !_planApplied &&
                              !_planRejected &&
                              _activeResult!.ok
                          ? _confirmAndApplyPlan
                          : null)
                    : (_proposal == null || _confirmed
                          ? null
                          : () => setState(() => _confirmed = true))),
                child: const Text('确认'),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 120,
              ),
              child: OutlinedButton(
                key: const Key('shell-agent-reject'),
                onPressed: _msActive
                    ? (!_planBusy ? _discardMultistep : null)
                    : (_activePlan != null && _activeResult != null
                    ? (!_planBusy && !_planApplied && !_planRejected
                          ? _rejectPlan
                          : null)
                    : (_proposal == null
                          ? null
                          : () => setState(() {
                              _proposal = null;
                              _confirmed = false;
                            }))),
                child: const Text('拒绝'),
              ),
            ),
          ],
        ),
      ],
    );
    return Padding(padding: const EdgeInsets.all(16), child: inner);
  }

  Widget _buildProposalBody() {
    final Widget primary;
    if (_msActive) {
      primary = AgentMultistepComposerPanel(
        steps: _msSteps,
        preview: _msPreview,
        isBusy: _planBusy,
        isApplied: _msApplied,
        isUndone: _msUndone,
        canConfirm: _canConfirmMultistep,
        canUndo: _canUndoMultistep,
        canRedo: _canRedoMultistep,
        canRestoreRemoved: _msLastRemoved != null && !_msApplied,
        needsRepreview: _msNeedsRepreview,
        bannerError: _msBannerError,
        pendingReplacePrompt: _msPendingReplacePrompt,
        onAddSteps: _addMultistepRaw,
        onEditStep: _editMultistep,
        onMoveStep: _moveMultistep,
        onRemoveStep: _removeMultistep,
        onRestoreRemoved: _restoreMultistep,
        onConfirm: _confirmMultistep,
        onDiscard: _discardMultistep,
        onRepreview: () => _recompileMultistep(refreshDocument: true),
        onUndo: _undoMultistep,
        onRedo: _redoMultistep,
        onReplaceConfirm: () {
          final nextPrompt = _msPendingReplacePrompt;
          if (nextPrompt != null) _openMultistepWithPrompt(nextPrompt);
        },
        onReplaceKeep: () => setState(() => _msPendingReplacePrompt = null),
      );
    } else if (_activePlan != null && _activeResult != null) {
      primary = AgentTimelinePlanApprovalCard(
        plan: _activePlan!,
        result: _activeResult!,
        isBusy: _planBusy,
        isApplied: _planApplied,
        isRejected: _planRejected,
        isUndone: _planUndone,
        onConfirm: _confirmAndApplyPlan,
        onReject: _rejectPlan,
        onReplan: _replanAtLatestRevision,
        onUndo: _undoAppliedPlan,
      );
    } else if (_proposal == null) {
      primary = const _EmptyState(
        icon: Icons.forum_outlined,
        title: '还没有提案',
        body: '输入意图后点「放入候选」。确认前不会写入时间线。',
      );
    } else {
      primary = Card(
        key: const Key('agent-proposal-card'),
        child: ListTile(
          title: const Text('候选提案'),
          subtitle: Text(_proposal!),
          trailing: Text(_confirmed ? '已确认' : '待确认'),
        ),
      );
    }
    if (_appliedHistory.isEmpty) {
      return primary;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        primary,
        const SizedBox(height: 12),
        AgentAppliedHistoryStrip(
          entries: _appliedHistory,
          busy: _planBusy,
          onUndoLatest: _undoLatestFromHistory,
          inlineError: _historyUndoError,
        ),
      ],
    );
  }

  Widget _briefPane() {
    final String policyText;
    if (_activeResult != null && _activeResult!.error != null) {
      policyText = _activeResult!.error!.code == revisionConflict
          ? '检测到时间线版本冲突，请按最新修订重预览后再确认。'
          : '预演校验未通过，请查看结构化错误提示。';
    } else if (_planRejected) {
      policyText = '已拒绝当前提案，未写入时间线。';
    } else if (_planUndone) {
      policyText = '已一步撤销最近应用的 Agent 变更。';
    } else if (_proposal == null) {
      policyText = '确认后可带到剪辑台精修。本页不自动应用。';
    } else {
      policyText = _confirmed ? '已确认，可带到剪辑台。' : '请先确认或拒绝提案。';
    }

    return ListView(
      shrinkWrap: widget.compact,
      physics: widget.compact ? const NeverScrollableScrollPhysics() : null,
      padding: EdgeInsets.all(widget.compact ? 4 : 16),
      children: [
        Text('Brief / 候选', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(policyText, key: const Key('shell-agent-policy')),
        const SizedBox(height: 16),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: minTouchLogicalPx,
            minWidth: 160,
          ),
          child: FilledButton(
            key: const Key('shell-agent-to-workbench'),
            onPressed: _confirmed ? widget.onOpenWorkbench : null,
            child: const Text('带到剪辑台'),
          ),
        ),
      ],
    );
  }
}

/// C. Scene / AI-script workflow page shell.
class SceneWorkflowPage extends StatefulWidget {
  const SceneWorkflowPage({
    super.key,
    required this.entry,
    required this.draft,
    required this.onBack,
    required this.onOpenWorkbench,
    this.compact = false,
  });

  final StudioFeatureEntry entry;
  final CreationDraft draft;
  final VoidCallback onBack;
  final VoidCallback onOpenWorkbench;
  final bool compact;

  @override
  State<SceneWorkflowPage> createState() => _SceneWorkflowPageState();
}

class _SceneWorkflowPageState extends State<SceneWorkflowPage> {
  static const _steps = ['槽位', '预检', '镜头表', '批准', '生成 / QA', '交付'];
  int _step = 0;
  bool _shotsConfirmed = false;

  @override
  Widget build(BuildContext context) {
    final side = _sidePanel();
    final main = _mainPanel();
    final body = widget.compact
        ? ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _stepper(),
              const SizedBox(height: 16),
              main,
              const SizedBox(height: 16),
              side,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _stepper(),
                    const SizedBox(height: 16),
                    main,
                  ],
                ),
              ),
              const VerticalDivider(width: 1),
              SizedBox(
                width: 280,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: side,
                ),
              ),
            ],
          );

    return ArtSurfaceScaffold(
      title: '${featureEntryTitle(widget.entry)} · 场景工作流',
      bodyKey: const Key('shell-scene-surface'),
      onBack: widget.onBack,
      compact: widget.compact,
      honesty: '未确认镜头不可付费 · 交付在本页完成',
      child: body,
    );
  }

  Widget _stepper() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < _steps.length; i++)
          ChoiceChip(
            key: Key('scene-step-$i'),
            label: Text('${i + 1}. ${_steps[i]}'),
            selected: _step == i,
            onSelected: (_) {
              if (i > _step && i > 0 && !_shotsConfirmed && i >= 3) {
                return;
              }
              setState(() => _step = i);
            },
          ),
      ],
    );
  }

  Widget _mainPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '草稿：${widget.draft.title}（${draftKindLabel(widget.draft.kind)}）',
          key: const Key('shell-scene-draft'),
        ),
        const SizedBox(height: 12),
        Text(
          '当前步骤：${_steps[_step]}',
          key: const Key('shell-scene-note'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (_step == 0)
          const _EmptyState(
            icon: Icons.view_agenda_outlined,
            title: '填写槽位',
            body: '用途、素材和脚本槽位在本页完成。不会打开空剪辑台。',
          )
        else if (_step < 3)
          Text(_shotsConfirmed ? '镜头表已确认。' : '请确认镜头表后再进入批准与生成。')
        else if (_step == 5)
          const Text(
            '交付区：使用已有导出预设与渲染队列。本页壳不新开导出协议。',
            key: Key('shell-scene-delivery-zone'),
          )
        else
          Text(_shotsConfirmed ? '可继续生成 / QA。' : '请先确认镜头。'),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 120,
              ),
              child: OutlinedButton(
                key: const Key('shell-scene-confirm-shots'),
                onPressed: () => setState(() {
                  _shotsConfirmed = true;
                  if (_step < 3) _step = 3;
                }),
                child: const Text('确认全部镜头'),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 120,
              ),
              child: OutlinedButton(
                key: const Key('shell-scene-next'),
                onPressed: () {
                  if (_step >= _steps.length - 1) return;
                  if (_step >= 2 && !_shotsConfirmed) return;
                  setState(() => _step += 1);
                },
                child: const Text('下一步'),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 140,
              ),
              child: OutlinedButton(
                key: const Key('shell-scene-to-workbench'),
                onPressed: widget.onOpenWorkbench,
                child: const Text('打开剪辑台精修'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _sidePanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('侧栏', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('镜头确认：${_shotsConfirmed ? '是' : '否'}'),
        const SizedBox(height: 8),
        const Text('付费 CTA 在未确认前保持禁用（本页壳）。'),
      ],
    );
  }
}

/// D. Cast / murder presentation using studio_play vocabulary.
class PlayPresentationPage extends StatefulWidget {
  const PlayPresentationPage({
    super.key,
    required this.entry,
    required this.onBack,
    this.compact = false,
  });

  final StudioFeatureEntry entry;
  final VoidCallback onBack;
  final bool compact;

  @override
  State<PlayPresentationPage> createState() => _PlayPresentationPageState();
}

class _PlayPresentationPageState extends State<PlayPresentationPage> {
  int _tab = 0;

  bool get _isCast => widget.entry == StudioFeatureEntry.castCrew;

  @override
  Widget build(BuildContext context) {
    final director = PlayPresentationViewer(
      audience: _isCast
          ? PlayPresentationAudience.crewDirector
          : PlayPresentationAudience.mysteryGm,
    );
    final performer = PlayPresentationViewer(
      audience: _isCast
          ? PlayPresentationAudience.crewPerformer
          : PlayPresentationAudience.mysteryPlayer,
      characterId: 'role-a',
    );
    final publicScreen = _isCast
        ? null
        : PlayPresentationViewer(
            audience: PlayPresentationAudience.mysteryPublicScreen,
          );

    final sampleCards = [
      PlayRoleCard(
        characterId: 'role-a',
        name: '角色 A',
        scriptVersionId: 'script-demo',
        bibleSlots: const {
          'motive': '找出真相',
          'relationship': '与 B 对立',
          'accent': '标准',
          'action': '搜查现场',
          'emotionArc': '冷静 → 动摇',
        },
        sides: '仅本牌台词',
        showsFullScript: director.seesFullScript,
        showsMysteryTruth: director.seesMysteryTruth,
      ),
      PlayRoleCard(
        characterId: 'role-b',
        name: '角色 B',
        scriptVersionId: 'script-demo',
        bibleSlots: const {
          'motive': '隐瞒行踪',
          'relationship': '与 A 对立',
          'accent': '轻口音',
          'action': '转移视线',
          'emotionArc': '防备 → 崩溃',
        },
        sides: '仅本牌台词',
        showsFullScript: false,
        showsMysteryTruth: false,
      ),
    ];

    final markers = [
      PlaySceneMarker(
        kind: PlaySceneMarkerKind.scene,
        id: 'scene-1',
        title: '开场',
        isPublic: true,
        body: '公共通告',
      ),
      PlaySceneMarker(
        kind: PlaySceneMarkerKind.publishedClue,
        id: 'clue-1',
        title: '公开线索',
        isPublic: true,
        body: '大厅发现的纸条',
      ),
    ];

    Widget castBody() {
      final rolePane = _roleCardsPane(sampleCards, performer);
      final callPane = _callSheetPane(markers);
      final scriptPane = _scriptBindingPane(director);
      if (widget.compact) {
        return Column(
          children: [
            Expanded(child: rolePane),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: rolePane),
          const VerticalDivider(width: 1),
          Expanded(child: callPane),
          const VerticalDivider(width: 1),
          SizedBox(width: 260, child: scriptPane),
        ],
      );
    }

    Widget murderBody() {
      final panes = [
        _roleCardsPane(
          [sampleCards.first],
          performer,
          title: '玩家本牌',
        ),
        _gmPane(director, sampleCards),
        _publicPane(publicScreen!, markers),
      ];
      if (widget.compact) {
        const labels = ['玩家', '主持', '公开屏'];
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Wrap(
                key: const Key('murder-tabs'),
                spacing: 8,
                children: [
                  for (var i = 0; i < labels.length; i++)
                    ChoiceChip(
                      key: Key('murder-tab-$i'),
                      label: Text(labels[i]),
                      selected: _tab == i,
                      onSelected: (_) => setState(() => _tab = i),
                    ),
                ],
              ),
            ),
            Expanded(child: panes[_tab]),
          ],
        );
      }
      return Row(
        children: [
          Expanded(child: panes[0]),
          const VerticalDivider(width: 1),
          Expanded(child: panes[1]),
          const VerticalDivider(width: 1),
          Expanded(child: panes[2]),
        ],
      );
    }

    return ArtSurfaceScaffold(
      title: featureEntryTitle(widget.entry),
      bodyKey: Key(_isCast ? 'shell-cast-surface' : 'shell-murder-surface'),
      onBack: widget.onBack,
      compact: widget.compact,
      honesty: '页内呈现 · 不改 LAN / 信任域 / schema v10 · 加入角色 ≠ 肖像或声线授权',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              _isCast
                  ? '剧组：角色牌 / 通告与场景标记 / 脚本版本只读'
                  : '剧本杀：玩家 / 主持 / 公开屏。不可见内容标为不可见。',
              key: const Key('shell-play-policy'),
            ),
          ),
          Expanded(child: _isCast ? castBody() : murderBody()),
        ],
      ),
    );
  }

  Widget _roleCardsPane(
    List<PlayRoleCard> cards,
    PlayPresentationViewer viewer, {
    String title = '角色牌',
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          '观众：${viewer.audience.name}',
          key: const Key('shell-play-performer'),
        ),
        const SizedBox(height: 8),
        for (final card in cards)
          Card(
            key: Key('play-role-${card.characterId}'),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(card.name, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  for (final slot in officialRoleCardBibleSlots)
                    if (card.bibleSlots[slot] != null)
                      Text('$slot：${card.bibleSlots[slot]}'),
                  Text('sides：${card.sides}'),
                  Text(
                    '肖像授权：${card.portraitReuseConsentGranted ? '已授' : '未授'} · '
                    '声线授权：${card.voiceReuseConsentGranted ? '已授' : '未授'}',
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _callSheetPane(List<PlaySceneMarker> markers) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('通告与场景标记', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final marker in markers)
          ListTile(
            key: Key('play-marker-${marker.id}'),
            title: Text(marker.title),
            subtitle: Text(marker.body),
            trailing: Text(marker.isPublic ? '公开' : '不可见'),
          ),
      ],
    );
  }

  Widget _scriptBindingPane(PlayPresentationViewer director) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('脚本版本', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(
          '导演/GM 可见全本：${director.seesFullScript}',
          key: const Key('shell-play-director'),
        ),
        const SizedBox(height: 8),
        const Text('绑定：script-demo（只读）'),
        const Text('不发送剪辑命令。'),
      ],
    );
  }

  Widget _gmPane(PlayPresentationViewer gm, List<PlayRoleCard> cards) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('主持人', style: Theme.of(context).textTheme.titleMedium),
        Text(
          'GM 可见真相：${gm.seesMysteryTruth}',
          key: const Key('shell-play-truth'),
        ),
        const SizedBox(height: 8),
        for (final card in cards)
          ListTile(
            title: Text(card.name),
            subtitle: Text(card.showsMysteryTruth ? '含真相注记' : '本牌'),
          ),
      ],
    );
  }

  Widget _publicPane(
    PlayPresentationViewer screen,
    List<PlaySceneMarker> markers,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('公开屏', style: Theme.of(context).textTheme.titleMedium),
        Text('公开屏：${screen.isPublicScreen}'),
        const SizedBox(height: 8),
        for (final marker in markers.where((m) => m.isPublic))
          ListTile(title: Text(marker.title), subtitle: Text(marker.body)),
        const ListTile(
          key: Key('play-hidden-truth'),
          title: Text('真相'),
          subtitle: Text('不可见'),
        ),
      ],
    );
  }
}

/// E. Characters page: prefab lane + VoiceCloneSurface wiring (no I-036 kernel).
class CharactersPage extends StatefulWidget {
  const CharactersPage({
    super.key,
    required this.onBack,
    this.compact = false,
    this.voiceRuntimeAvailable = false,
    this.voiceQualityMet = false,
    this.voiceCloneSurface,
    this.sampleProvider,
    this.prefabLoader,
    this.lookCatalog,
  });

  final VoidCallback onBack;
  final bool compact;
  final bool voiceRuntimeAvailable;
  final bool voiceQualityMet;
  final VoiceCloneSurface? voiceCloneSurface;
  final List<int> Function()? sampleProvider;
  final PrefabAssetLoader? prefabLoader;
  final LookCatalog? lookCatalog;

  @override
  State<CharactersPage> createState() => _CharactersPageState();
}

class _CharactersPageState extends State<CharactersPage> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  bool _showVoice = false;
  bool _lastGenerateOk = false;
  int _attemptSeq = 0;
  String? _status;
  late VoiceCloneSurface _voiceSurface;

  static const _lane = [
    ('look-anchor', '安可', 'look_example_traveler'),
    ('look-blaze', '布莱兹', 'look_mystery_detective'),
    ('look-cove', '寇芙', 'look_urban_director'),
  ];

  String _selectedLookId = _lane.first.$3;

  VoiceCloneSurface _createDefaultSurface() => VoiceCloneSurface(
    ledger: VoiceConsentLedger(),
    voiceProfileId: 'profile-local-user',
    subjectPersonId: 'subject-local-user',
    consentId: 'consent-local-user',
    runtimeAvailable: widget.voiceRuntimeAvailable,
    v015Passed: widget.voiceQualityMet,
  );

  @override
  void initState() {
    super.initState();
    _voiceSurface = widget.voiceCloneSurface ?? _createDefaultSurface();
  }

  @override
  void didUpdateWidget(covariant CharactersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.voiceCloneSurface != oldWidget.voiceCloneSurface) {
      _voiceSurface = widget.voiceCloneSurface ?? _createDefaultSurface();
      _lastGenerateOk = false;
    } else if (widget.voiceCloneSurface == null &&
        (widget.voiceRuntimeAvailable != oldWidget.voiceRuntimeAvailable ||
            widget.voiceQualityMet != oldWidget.voiceQualityMet)) {
      _voiceSurface = _createDefaultSurface();
      _lastGenerateOk = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showVoice) return _voiceCloneSurface();

    return ArtSurfaceScaffold(
      title: '人物',
      bodyKey: const Key('shell-characters-surface'),
      onBack: widget.onBack,
      compact: widget.compact,
      honesty: '预制角色巷 · 完整人物库由 I-036 工程提供 · 本页不接内核',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Text('预制角色巷', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in _lane)
                SizedBox(
                  width: widget.compact ? double.infinity : 180,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: minTouchLogicalPx,
                      minHeight: minTouchLogicalPx,
                    ),
                    child: Card(
                      key: Key('character-lane-${item.$1}'),
                      color: Color(
                        _selectedLookId == item.$3
                            ? _palette.surfaceRaised
                            : _palette.surface,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: Color(
                            _selectedLookId == item.$3
                                ? _palette.accent
                                : _palette.hairline,
                          ),
                          width: _selectedLookId == item.$3 ? 1.5 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _selectedLookId = item.$3),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Icon(
                                Icons.person_outline,
                                size: 40,
                                color: Color(_palette.accent),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.$2,
                                style: TextStyle(
                                  color: Color(_palette.textPrimary),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _selectedLookId == item.$3
                                    ? '当前预览'
                                    : '点击预览三视图',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(
                                    _selectedLookId == item.$3
                                        ? _palette.accent
                                        : _palette.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text('声线', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: minTouchLogicalPx,
                minWidth: 160,
              ),
              child: OutlinedButton.icon(
                key: const Key('characters-open-voice-clone'),
                onPressed: () => setState(() {
                  _showVoice = true;
                  _status = null;
                }),
                icon: const Icon(Icons.record_voice_over_outlined),
                label: const Text('声线克隆'),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text('三视图与表情预览', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          CharacterLookPreview(
            loader: widget.prefabLoader,
            catalog: widget.lookCatalog,
            selectedLookId: _selectedLookId,
            onLookSelected: (lookId) =>
                setState(() => _selectedLookId = lookId),
          ),
        ],
        ),
      ),
    );
  }

  Widget _voiceCloneSurface() {
    final view = _voiceSurface.view;
    final sampleAvailability = _voiceSurface.sampleAvailability;
    return ArtSurfaceScaffold(
      title: '声线克隆',
      bodyKey: const Key('shell-voice-clone-surface'),
      onBack: () => setState(() => _showVoice = false),
      compact: widget.compact,
      honesty: '不下载模型权重 · 不调用付费 API · 不把 TTS 当唱歌 · 不接 I-036',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!view.v015Passed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Chip(
                key: const Key('voice-quality-chip'),
                avatar: const Icon(Icons.warning_amber_outlined, size: 16),
                label: Text(view.qualityChipText),
              ),
            ),
          if (view.unavailableChipText != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Chip(
                key: const Key('voice-unavailable-chip'),
                avatar: const Icon(Icons.block, size: 16),
                label: Text(view.unavailableChipText!),
              ),
            ),
          SwitchListTile(
            key: const Key('voice-consent-switch'),
            title: const Text('我同意用于本人声线克隆'),
            subtitle: const Text('未同意时采集与生成不可用；同意与撤销不依赖本地运行时'),
            value: view.consented,
            onChanged: _voiceSurface.canGrantConsent
                ? (v) => setState(() {
                    _voiceSurface.setConsentEnabled(
                      v,
                      at: DateTime.now().toUtc(),
                    );
                    if (!v) {
                      _lastGenerateOk = false;
                      _status = '已撤销同意';
                    } else {
                      _status = '已记录同意';
                    }
                  })
                : null,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: minTouchLogicalPx,
                  minWidth: 120,
                ),
                child: OutlinedButton(
                  key: const Key('voice-capture'),
                  onPressed:
                      sampleAvailability ==
                          VoiceCloneSampleAvailability.unavailable
                      ? null
                      : () => setState(() {
                          final pcm =
                              widget.sampleProvider?.call() ??
                              const <int>[1, 2, 3, 4];
                          _voiceSurface.recordSample(pcm);
                          _status = _voiceSurface.view.hasSample
                              ? '已记录样本（不下载权重、不上传付费服务）'
                              : '样本为空，未记录';
                        }),
                  child: const Text('采集或上传'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: minTouchLogicalPx,
                  minWidth: 120,
                ),
                child: FilledButton(
                  key: const Key('voice-generate'),
                  onPressed: (!view.consented || !view.hasSample)
                      ? null
                      : () => setState(() {
                          _attemptSeq += 1;
                          final outcome = _voiceSurface.generate(
                            jobId: 'voice-job-$_attemptSeq',
                            traceId: 'voice-trace-$_attemptSeq',
                          );
                          _lastGenerateOk = outcome.ok;
                          if (outcome.ok) {
                            _status =
                                '已执行本地声线克隆（第 ${_voiceSurface.view.executionCount} 次，无结果缓存）';
                          } else {
                            final parts = <String>[
                              if (outcome.refusalCodes.isNotEmpty)
                                outcome.refusalCodes.join(', '),
                              ...outcome.statusMessages,
                            ];
                            _status = parts.isEmpty
                                ? '已诚实拒绝'
                                : parts.join(' · ');
                          }
                        }),
                  child: const Text('生成'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: minTouchLogicalPx,
                  minWidth: 120,
                ),
                child: OutlinedButton(
                  key: const Key('voice-revoke'),
                  onPressed: _voiceSurface.canRevokeConsent
                      ? () => setState(() {
                          _voiceSurface.revokeConsent(
                            at: DateTime.now().toUtc(),
                          );
                          _lastGenerateOk = false;
                          _status = '已撤销同意';
                        })
                      : null,
                  child: const Text('撤销'),
                ),
              ),
            ],
          ),
          if (_status != null) ...[
            const SizedBox(height: 12),
            Text(_status!, key: const Key('voice-status')),
          ],
          if (_lastGenerateOk && !view.v015Passed)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('V-015 未通过，无结果缓存，非商业声线模型输出。'),
            ),
        ],
      ),
    );
  }
}

/// E. 3D preview tool surface — reuses Preview3DPanel. No NeRF/3DGS.
class Preview3dToolPage extends StatefulWidget {
  const Preview3dToolPage({
    super.key,
    required this.onBack,
    this.compact = false,
    this.nerf3dgsHeaderTextPicker,
  });

  final VoidCallback onBack;
  final bool compact;

  /// Optional host picker for the I-061 L1 metadata inspection panel.
  /// When null, the panel falls back to inline paste (Web-safe).
  final Nerf3dgsHeaderTextPicker? nerf3dgsHeaderTextPicker;

  @override
  State<Preview3dToolPage> createState() => _Preview3dToolPageState();
}

class _Preview3dToolPageState extends State<Preview3dToolPage> {
  late final EditorPreview3DController _controller;

  @override
  void initState() {
    super.initState();
    _controller = EditorPreview3DController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ArtSurfaceScaffold(
      title: '3D 预览',
      bodyKey: const Key('shell-preview3d-surface'),
      onBack: widget.onBack,
      compact: widget.compact,
      honesty: '受限 glTF / 线框工具面 · NeRF/3DGS 另拆立项 · I-061 仍为 planned',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: Text(
              'L0 · 3D 线框 / 受限 glTF 预览（不是 NeRF/3DGS）',
              key: Key('preview3d-l0-layer-label'),
            ),
          ),
          Preview3DPanel(controller: _controller),
          Nerf3dgsL1InspectionPanel(
            headerTextPicker: widget.nerf3dgsHeaderTextPicker,
          ),
        ],
      ),
    );
  }
}
