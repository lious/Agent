import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:studio_editor_ui/workbench_history_facade.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Timeline content of the workbench draft (clips, tracks, markers and the
/// professional payload), ignoring selection and the playhead so that the
/// comparison is about timeline data (plan G-1 / G-4).
String _timeline(DesktopWorkbenchSession s) {
  final j = jsonDecode(jsonEncode(s.toProjectJson())) as Map<String, dynamic>;
  j.remove('playheadUs');
  void stripSelection(dynamic node) {
    if (node is Map) {
      node.remove('selected');
      node.values.forEach(stripSelection);
    } else if (node is List) {
      node.forEach(stripSelection);
    }
  }

  stripSelection(j);
  return jsonEncode(j);
}

class _Step {
  _Step(this.name, this.run);
  final String name;
  final void Function(DesktopWorkbenchSession s) run;
}

void _roundtrip(_Step step) {
  final s = DesktopWorkbenchSession();
  addTearDown(s.dispose);
  step.run(s); // warm-up so one-off derived caches settle before the baseline
  s.undo();
  final facade = DesktopSessionHistoryFacade(s);
  final before = _timeline(s);
  final depth = s.undoDepth;
  step.run(s);
  final after = _timeline(s);
  expect(after, isNot(equals(before)), reason: '${step.name} must change timeline');
  expect(s.undoDepth, depth + 1, reason: '${step.name} must be exactly 1 undo step');
  s.undo();
  expect(_timeline(s), equals(before), reason: '${step.name} undo parity');
  expect(facade.canRedo, isTrue);
  s.redo();
  expect(_timeline(s), equals(after), reason: '${step.name} redo parity');
  s.undo();
  s.redo();
  expect(_timeline(s), equals(after), reason: '${step.name} second redo stable');
}

// ---------------------------------------------------------------------------
// C3 bypass write guard
// ---------------------------------------------------------------------------

final _writeRx = RegExp(
  r'(?<![\w.])(_clips|_tracks|_professional)\s*=(?!=)|(?<![\w])commitProfessional\s*\(|(?<![\w])commitProfessionalPanelPreview\s*\(',
);
final _memberRx = RegExp(r'^  (?:[\w<>?, ]+\s+)?(?:get\s+)?(\w+)\s*[(=]');
/// Two-space indented method whose return type is a Dart record, e.g.
/// `  ({bool ok, String message}) syncDynamicCaptionToTimeline() {` or
/// `  (A, B) foo(`.
final _recordMemberRx = RegExp(
  r'^  \([^\n]*\)\s+(?:get\s+)?(\w+)\s*[(=]',
);
/// Zero-indent top-level function declaration, including record returns, e.g.
/// `void _commit(` or `({Map<String, dynamic> next, List<String> suppressed}) _beginMutation(`.
final _topLevelMemberRx = RegExp(
  r'^(?:\([^\n]*\)|[\w<>?, ]+)\s+(?:get\s+)?(\w+)\s*[(=]',
);
const _controlFlowKeywords = <String>{
  'return',
  'if',
  'for',
  'while',
  'switch',
  'catch',
  'else',
  'try',
  'await',
};

String? _acceptedMember(String? name) {
  if (name == null || _controlFlowKeywords.contains(name)) return null;
  return name;
}
final _classRx = RegExp(r'^(?:final\s+|sealed\s+|abstract\s+)*class\s+(\w+)');

/// Audited allowlist: "`<file>`|`<enclosing member>`" -> number of direct
/// session-timeline writes / commitProfessional call sites at U3 audit time.
/// Every site is either a history-recording mutation (calls _pushUndo or
/// commitProfessional, which records history or joins the active panel
/// session), a constructor/initializer, a draft load/bind, an undo/redo
/// restore, or a selection-only view change.
const _allowlist = <String, int>{
  'pointer_timeline.dart|_tracks': 1,
  'professional_keymaps.dart|build': 1,
  'professional_keymaps.dart|_commit': 1,
  'professional_nle_adapter.dart|_publish': 1,
  'professional_workbench_controller.dart|_publishBeatNote': 1,
  'professional_workbench_controller.dart|_publishRelinkQuery': 1,
  'professional_workbench_controller.dart|_publishReviewNote': 1,
  'professional_workbench_controller.dart|_publishSubtitleNote': 1,
  'professional_workbench_controller.dart|_rebuildMulticamSession': 1,
  'professional_workbench_controller.dart|analyzeMasterQc': 1,
  'professional_workbench_controller.dart|applyBatchColorPreview': 1,
  'professional_workbench_controller.dart|applyBrandKit': 1,
  'professional_workbench_controller.dart|applySilenceRipple': 1,
  'professional_workbench_controller.dart|applyWordDeletes': 1,
  'professional_workbench_controller.dart|auditBrandKit': 1,
  'professional_workbench_controller.dart|buildPublishMetadata': 1,
  'professional_workbench_controller.dart|compileAiPipelinePreview': 1,
  'professional_workbench_controller.dart|compileAudioFxChain': 1,
  'professional_workbench_controller.dart|compileAutoDucking': 1,
  'professional_workbench_controller.dart|compileSpeedRampRetime': 1,
  'professional_workbench_controller.dart|composeThumbnail': 1,
  'professional_workbench_controller.dart|confirmBeatCandidates': 1,
  'professional_workbench_controller.dart|confirmMulticamFlatten': 1,
  'professional_workbench_controller.dart|decomposeCompoundClipPreview': 1,
  'professional_workbench_controller.dart|detectBeats': 1,
  'professional_workbench_controller.dart|duck': 1,
  'professional_workbench_controller.dart|evaluateCameraPath': 1,
  'professional_workbench_controller.dart|evaluateDataGraphic': 1,
  'professional_workbench_controller.dart|evaluateKeyframeCurve': 1,
  'professional_workbench_controller.dart|evaluateKineticTitle': 1,
  'professional_workbench_controller.dart|flattenMulticamToTimeline': 1,
  'professional_workbench_controller.dart|importTimeline': 1,
  'professional_workbench_controller.dart|packCompoundClipPreview': 1,
  'professional_workbench_controller.dart|planAdeclip': 1,
  'professional_workbench_controller.dart|planAemphasis': 1,
  'professional_workbench_controller.dart|planAudioPad': 1,
  'professional_workbench_controller.dart|planAvDelay': 1,
  'professional_workbench_controller.dart|planBatchColorSync': 1,
  'professional_workbench_controller.dart|planBookendAfade': 1,
  'professional_workbench_controller.dart|planBookendFade': 1,
  'professional_workbench_controller.dart|planBroadcastLegalize': 1,
  'professional_workbench_controller.dart|planBrollInsert': 1,
  'professional_workbench_controller.dart|planCaptionBurnin': 1,
  'professional_workbench_controller.dart|planChapterSuggest': 1,
  'professional_workbench_controller.dart|planChromaKey': 1,
  'professional_workbench_controller.dart|planChromaNr': 1,
  'professional_workbench_controller.dart|planChromaShift': 1,
  'professional_workbench_controller.dart|planClientReview': 1,
  'professional_workbench_controller.dart|planColorHold': 1,
  'professional_workbench_controller.dart|planColorspaceMatrix': 1,
  'professional_workbench_controller.dart|planDeband': 1,
  'professional_workbench_controller.dart|planDeblock': 1,
  'professional_workbench_controller.dart|planDeclick': 1,
  'professional_workbench_controller.dart|planDeflicker': 1,
  'professional_workbench_controller.dart|planDeinterlace': 1,
  'professional_workbench_controller.dart|planDeliverableMatrix': 1,
  'professional_workbench_controller.dart|planDeliveryBlackPad': 1,
  'professional_workbench_controller.dart|planDeliveryBumper': 1,
  'professional_workbench_controller.dart|planDeliveryCrop': 1,
  'professional_workbench_controller.dart|planDeliveryDelogo': 1,
  'professional_workbench_controller.dart|planDeliveryFillborders': 1,
  'professional_workbench_controller.dart|planDeliveryFlip': 1,
  'professional_workbench_controller.dart|planDeliveryOrientation': 1,
  'professional_workbench_controller.dart|planDeliveryPhotosensitivity': 1,
  'professional_workbench_controller.dart|planDeliveryScale': 1,
  'professional_workbench_controller.dart|planDeliveryWatermark': 1,
  'professional_workbench_controller.dart|planDenoise': 1,
  'professional_workbench_controller.dart|planDeskewRotate': 1,
  'professional_workbench_controller.dart|planDialogueCleanup': 1,
  'professional_workbench_controller.dart|planDirectionalBlur': 1,
  'professional_workbench_controller.dart|planDubConform': 1,
  'professional_workbench_controller.dart|planDynaudNorm': 1,
  'professional_workbench_controller.dart|planEditJoinSmooth': 1,
  'professional_workbench_controller.dart|planEditTransition': 1,
  'professional_workbench_controller.dart|planExpandRotate': 1,
  'professional_workbench_controller.dart|planExportBudget': 1,
  'professional_workbench_controller.dart|planExposureComp': 1,
  'professional_workbench_controller.dart|planExtraStereo': 1,
  'professional_workbench_controller.dart|planFillerCut': 1,
  'professional_workbench_controller.dart|planFinisherBake': 1,
  'professional_workbench_controller.dart|planFrameShear': 1,
  'professional_workbench_controller.dart|planFreezeHold': 1,
  'professional_workbench_controller.dart|planHardwareCodec': 1,
  'professional_workbench_controller.dart|planHighlightReel': 1,
  'professional_workbench_controller.dart|planHissLowpass': 1,
  'professional_workbench_controller.dart|planInverseTelecine': 1,
  'professional_workbench_controller.dart|planKeystonePerspective': 1,
  'professional_workbench_controller.dart|planLetterboxCrop': 1,
  'professional_workbench_controller.dart|planLookMatch': 1,
  'professional_workbench_controller.dart|planLoudnessConform': 1,
  'professional_workbench_controller.dart|planMainsHumNotch': 1,
  'professional_workbench_controller.dart|planMulticamSync': 1,
  'professional_workbench_controller.dart|planPlatformLoudness': 1,
  'professional_workbench_controller.dart|planPrivacyBlur': 1,
  'professional_workbench_controller.dart|planProxyCache': 1,
  'professional_workbench_controller.dart|planRoomTone': 1,
  'professional_workbench_controller.dart|planRumbleHighpass': 1,
  'professional_workbench_controller.dart|planSceneCutDetector': 1,
  'professional_workbench_controller.dart|planSharpen': 1,
  'professional_workbench_controller.dart|planSilenceJumpCut': 1,
  'professional_workbench_controller.dart|planSmartBlur': 1,
  'professional_workbench_controller.dart|planSocialFit': 1,
  'professional_workbench_controller.dart|planSpeakerEnergy': 1,
  'professional_workbench_controller.dart|planSplitEditHandle': 1,
  'professional_workbench_controller.dart|planStabilization': 1,
  'professional_workbench_controller.dart|planStemMastering': 1,
  'professional_workbench_controller.dart|planTimelineHealth': 1,
  'professional_workbench_controller.dart|planWhiteBalance': 1,
  'professional_workbench_controller.dart|previewFilmOpticalLook': 1,
  'professional_workbench_controller.dart|previewLutAndScopes': 1,
  'professional_workbench_controller.dart|previewSecondaryGrade': 1,
  'professional_workbench_controller.dart|previewVectorMask': 1,
  'professional_workbench_controller.dart|probeCompoundClipCycle': 1,
  'professional_workbench_controller.dart|rollbackSnapshot': 1,
  'professional_workbench_controller.dart|runBatchDeliveryMatrixAndPreflight': 1,
  'professional_workbench_controller.dart|runBeatSyncCutPreview': 1,
  'professional_workbench_controller.dart|runBusMixPreview': 1,
  'professional_workbench_controller.dart|runCaptionAiPostProcess': 1,
  'professional_workbench_controller.dart|runCaptionAutoFix': 1,
  'professional_workbench_controller.dart|runCaptionQaInspect': 1,
  'professional_workbench_controller.dart|runCrashRecoveryPlan': 1,
  'professional_workbench_controller.dart|runInterchangeRoundtripAudit': 1,
  'professional_workbench_controller.dart|runLocalPortraitMatte': 1,
  'professional_workbench_controller.dart|runLocalVisionTrack': 1,
  'professional_workbench_controller.dart|runLocalVoiceEnhance': 1,
  'professional_workbench_controller.dart|runLocalWhisperAsr': 1,
  'professional_workbench_controller.dart|runLoudnessComplianceAudit': 1,
  'professional_workbench_controller.dart|runMulticamSync': 1,
  'professional_workbench_controller.dart|runProjectArchivePlan': 1,
  'professional_workbench_controller.dart|runProjectSnapshotDiff': 1,
  'professional_workbench_controller.dart|runShotColorMatch': 1,
  'professional_workbench_controller.dart|set': 2,
  'professional_workbench_controller.dart|setMany': 2,
  'professional_workbench_controller.dart|setMixer': 2,
  'professional_workbench_controller.dart|setMixerTwoPassEnabled': 1,
  'professional_workbench_controller.dart|setMixerTwoPassTarget': 1,
  'professional_workbench_controller.dart|setMode': 1,
  'professional_workbench_controller.dart|stepInCompoundClipPreview': 1,
  'professional_workbench_controller.dart|syncAudio': 1,
  'professional_workbench_controller.dart|syncDynamicCaptionToTimeline': 1,
  'studio_workbench_models.dart|StudioWorkbenchController': 1,
  'studio_workbench_models.dart|_nudgeTrackOrder': 1,
  'studio_workbench_models.dart|_replaceClip': 1,
  'studio_workbench_models.dart|_replaceTrack': 1,
  'studio_workbench_models.dart|_restore': 1,
  'workbench_session.dart|DesktopWorkbenchSession': 3,
  'workbench_session.dart|_restore': 3,
  'workbench_session.dart|addTrack': 1,
  'workbench_session.dart|bindDraft': 3,
  'workbench_session.dart|clearSelection': 1,
  'workbench_session.dart|commitProfessional': 4,
  'workbench_session.dart|commitProfessionalPanelPreview': 3,
  'workbench_session.dart|deleteSelected': 1,
  'workbench_session.dart|duplicateSelected': 1,
  'workbench_session.dart|editClip': 1,
  'workbench_session.dart|extractSelected': 1,
  'workbench_session.dart|insertClip': 1,
  'workbench_session.dart|rateStretchSelected': 1,
  'workbench_session.dart|restoreProjectJson': 3,
  'workbench_session.dart|selectAll': 1,
  'workbench_session.dart|selectClip': 1,
  'workbench_session.dart|setClipGain': 1,
  'workbench_session.dart|setTrack': 1,
  'workbench_session.dart|slideSelected': 1,
  'workbench_session.dart|slipSelected': 1,
  'workbench_session.dart|splitAllAtPlayhead': 1,
  'workbench_session.dart|splitAtPlayhead': 1,
  'workbench_session.dart|toggleMuteSelected': 1,
  'workbench_session.dart|trimSelected': 1,
  'workbench_session.dart|trimSelectionToPlayhead': 1,
};

Map<String, int> scanBypassWrites(Map<String, String> sources) {
  final counts = <String, int>{};
  sources.forEach((path, src) {
    final file = path.split('/').last;
    String? member;
    String? cls;
    for (final raw in src.split('\n')) {
      final cm = _classRx.firstMatch(raw);
      if (cm != null) {
        cls = cm.group(1);
        member = null;
      }
      if (raw.startsWith('  ') &&
          !raw.startsWith('   ') &&
          raw.contains('(') &&
          !raw.trim().startsWith('//')) {
        final record = _recordMemberRx.firstMatch(raw);
        final mm = record ?? _memberRx.firstMatch(raw);
        final name = _acceptedMember(mm?.group(1));
        if (name != null) member = name;
      } else if (raw.isNotEmpty &&
          !raw.startsWith(' ') &&
          !raw.startsWith('\t') &&
          raw.contains('(') &&
          !raw.trim().startsWith('//')) {
        final top = _topLevelMemberRx.firstMatch(raw);
        final name = _acceptedMember(top?.group(1));
        if (name != null) member = name;
      }
      if (raw.trim().startsWith('//')) continue;
      if (_writeRx.hasMatch(raw)) {
        final key = '$file|${member ?? '<class $cls>'}';
        counts[key] = (counts[key] ?? 0) + 1;
      }
    }
  });
  return counts;
}

Directory _libDir() {
  for (final p in const ['lib', 'packages/studio_editor_ui/lib']) {
    final d = Directory(p);
    if (d.existsSync()) return d;
  }
  throw StateError('studio_editor_ui/lib not found');
}

void main() {
  group('U3 M-6: workbench clip gain / mute undo/redo', () {
    test('setClipGain is one undo step with exact parity', () {
      _roundtrip(_Step('M-6 setClipGain', (s) => s.setClipGain('clip-a1', -6)));
    });
    test('toggleMuteSelected is one undo step with exact parity', () {
      _roundtrip(
        _Step('M-6 toggleMuteSelected', (s) {
          s.selectClip('clip-v1');
          s.toggleMuteSelected();
        }),
      );
    });
  });

  group('U3 M-7: workbench track state undo/redo', () {
    test('setTrack mute/solo/visible/gain/lock roundtrip', () {
      _roundtrip(
        _Step('M-7 setTrack', (s) {
          s.setTrack('A1', muted: true, solo: true, visible: false, gainDb: -3);
        }),
      );
    });
    test('addTrack roundtrip', () {
      _roundtrip(_Step('M-7 addTrack', (s) => s.addTrack('V')));
    });
  });

  group('U3 M-8: professional per-clip panel config undo/redo', () {
    test('ProfessionalWorkbenchController.set roundtrip', () {
      _roundtrip(
        _Step('M-8 set(mask)', (s) {
          s.selectClip('clip-v1');
          s.professional.set('mask', 'circle');
        }),
      );
    });
  });

  group('U3 M-9: workbench mixer / ducking undo/redo', () {
    test('setMixer roundtrip', () {
      _roundtrip(
        _Step('M-9 setMixer', (s) => s.professional.setMixer('A1', 'gainDb', -4)),
      );
    });
    test('duck roundtrip', () {
      _roundtrip(_Step('M-9 duck', (s) => s.professional.duck(true)));
    });
  });

  group('U3 剪映-aligned panel session over M-6..M-9', () {
    test('Apply merges mixed M-6..M-9 edits into ONE undo step; undo/redo parity', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final facade = DesktopSessionHistoryFacade(s);
      final before = _timeline(s);
      final depth = s.undoDepth;
      facade.beginPanelSession(label: '音频 / 遮罩');
      s.setClipGain('clip-a1', -8);
      s.setTrack('A1', solo: true);
      s.selectClip('clip-v1');
      s.professional.set('maskInvert', true);
      s.professional.setMixer('A1', 'gainDb', -2);
      s.professional.duck(true);
      expect(s.undoDepth, depth, reason: 'live preview must not touch undo stack');
      expect(facade.activePanelSessionHasChanges, isTrue);
      final applied = s.applyPanelSession();
      expect(applied, isTrue);
      final after = _timeline(s);
      expect(s.undoDepth, depth + 1, reason: 'one confirm = one undo step');
      s.undo();
      expect(_timeline(s), equals(before));
      s.redo();
      expect(_timeline(s), equals(after));
    });

    test('Cancel returns to pre-panel state and keeps undo/redo stacks intact', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final facade = DesktopSessionHistoryFacade(s);
      s.setClipGain('clip-a1', -3);
      s.professional.setMixer('A1', 'gainDb', -1);
      s.undo();
      final before = _timeline(s);
      final undoDepth = s.undoDepth;
      final redoDepth = s.redoDepth;
      expect(redoDepth, 1);
      facade.beginPanelSession(label: '混音');
      s.setClipGain('clip-a1', -9);
      s.professional.duck(true);
      s.setTrack('V1', visible: false);
      facade.cancelPanelSession();
      expect(_timeline(s), equals(before));
      expect(s.undoDepth, undoDepth);
      expect(s.redoDepth, redoDepth);
      expect(s.canRedo, isTrue, reason: 'cancel must not clear existing redo');
      s.redo();
    });

    test('Apply with no net change does not add an undo step', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final depth = s.undoDepth;
      s.beginPanelSession(label: '空面板');
      s.setClipGain('clip-a1', -5);
      s.setClipGain('clip-a1', 0);
      expect(s.applyPanelSession(), isFalse);
      expect(s.undoDepth, depth);
    });
  });

  group('U3 C3: workbench bypass write guard', () {
    test('every direct session-timeline write is in the audited allowlist', () {
      final lib = _libDir();
      final sources = <String, String>{
        for (final e in lib.listSync(recursive: true))
          if (e is File && e.path.endsWith('.dart'))
            e.path: e.readAsStringSync(),
      };
      final found = scanBypassWrites(sources);
      final violations = <String>[];
      found.forEach((key, count) {
        final allowed = _allowlist[key];
        if (allowed == null) {
          violations.add('unregistered write site $key (x$count)');
        } else if (count > allowed) {
          violations.add('new write site in $key ($count > $allowed)');
        }
      });
      expect(violations, isEmpty, reason: violations.join('\n'));
      final total = found.values.fold<int>(0, (a, b) => a + b);
      expect(total, greaterThan(80), reason: 'scanner must actually find writes');
    });

    test('guard detects a bypass write in a new method', () {
      final fake = scanBypassWrites({
        'lib/rogue_panel.dart':
            'class Rogue {\n  void sneak(List x) {\n    _clips = x;\n  }\n}\n',
      });
      expect(fake.keys.single, 'rogue_panel.dart|sneak');
      expect(_allowlist.containsKey(fake.keys.single), isFalse);
    });
  });
}
