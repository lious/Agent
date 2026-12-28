import 'dart:convert';
import 'dart:io';

import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'timeline_capability_router_a2_test.dart' as a2;

Map<String, Object?> _qJson(int n, [int d = 1]) => Q.of(n, d).toJson();

const _maskBlobHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

const _maskBlob = <String, Object?>{
  'hash': _maskBlobHash,
  'bytes': '256',
  'mime': 'image/png',
  'packagePath': 'assets/mask-a.png',
  'role': 'mask',
};

const _audioBlobHash =
    'sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

const _greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
''';

/// Builds a rich multi-track ProjectDocument fixture based on A2's CapCut
/// fixture, adding font-1 and an optional source-anchored caption for A3 C2.
ProjectDocument buildA3Fixture({bool withSourceAnchoredCaption = false}) {
  final docJson = a2.buildA2Fixture(revision: BigInt.one).toJson();
  final blobHash = ((docJson['blobs'] as List).first as Map)['hash'] as String;
  (docJson['fontRefs'] as List).add({
    'id': 'font-1',
    'family': 'DejaVu Sans',
    'style': 'Regular',
    'hash': blobHash,
    'licenseRef': null,
    'embedAllowed': true,
    'fallbackFamilies': <String>[],
  });
  if (withSourceAnchoredCaption) {
    final cap = (docJson['captions'] as List).first as Map;
    cap['anchor'] = {
      'kind': 'source',
      'clipId': 'clip-v1',
      'range': {'start': _qJson(2), 'duration': _qJson(2)},
    };
  }
  return ProjectDocument.fromJson(docJson);
}

String _contentHashIgnoringRevision(ProjectDocument doc) {
  final j = Map<String, dynamic>.from(doc.toJson())..remove('revision');
  return contentHash(j);
}

/// Runs full C2 verification:
/// 1. dryRun succeeds without mutating port
/// 2. If expectApprovalGate, apply without approvalToken fails with APPROVAL_REQUIRED
/// 3. apply commits, matches dryRun diff, bumps revision
/// 4. undo restores exact pre-apply content hash
/// 5. redo restores exact post-apply content hash
Future<ProjectDocument> verifyA3RoundTrip({
  required ProjectDocument seed,
  required String capabilityId,
  required Map<String, Object?> args,
  required Set<String> covered,
  bool expectApprovalGate = false,
}) async {
  covered.add(capabilityId);
  final port = MemoryTimelineEditPort(seed, supportsCompound: true);
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );

  final beforeHash = _contentHashIgnoringRevision(port.current);
  final beforeRev = port.revision;
  final planId = 'a3-${capabilityId.replaceAll('.', '-')}';

  final dryPlan = TimelineEditPlan(
    planId: planId,
    expectedRevision: beforeRev,
    mode: TimelinePlanMode.dryRun,
    steps: [
      TimelinePlanStep(stepId: 's1', capabilityId: capabilityId, args: args),
    ],
  );

  final dryRes = await router.execute(dryPlan);
  expect(
    dryRes.ok,
    isTrue,
    reason: 'dryRun failed for $capabilityId: ${dryRes.error?.toJson()}',
  );
  expect(dryRes.noDocumentChange, isFalse, reason: '$capabilityId should mutate doc');
  expect(_contentHashIgnoringRevision(port.current), beforeHash);
  expect(port.revision, beforeRev);
  expect(port.canUndo, isFalse);

  final applyPlanNoToken = TimelineEditPlan(
    planId: planId,
    expectedRevision: beforeRev,
    mode: TimelinePlanMode.apply,
    steps: dryPlan.steps,
  );

  if (expectApprovalGate) {
    final blocked = await router.execute(applyPlanNoToken);
    expect(blocked.ok, isFalse, reason: '$capabilityId must require approval');
    expect(blocked.error?.code, approvalRequired);
    expect(_contentHashIgnoringRevision(port.current), beforeHash);
    expect(port.revision, beforeRev);
  }

  final applyPlan = expectApprovalGate
      ? TimelineEditPlan(
          planId: planId,
          expectedRevision: beforeRev,
          mode: TimelinePlanMode.apply,
          steps: dryPlan.steps,
          approvalToken: router.approvalTokenFor(applyPlanNoToken),
        )
      : applyPlanNoToken;

  final applyRes = await router.execute(applyPlan);
  expect(
    applyRes.ok,
    isTrue,
    reason: 'apply failed for $capabilityId: ${applyRes.error?.toJson()}',
  );
  expect(applyRes.diff?.toJson(), dryRes.diff?.toJson());
  expect(port.revision, beforeRev + BigInt.one);

  final afterDoc = port.current;
  final afterHash = _contentHashIgnoringRevision(afterDoc);
  expect(afterHash, isNot(beforeHash), reason: '$capabilityId hash unchanged');

  // Undo round-trip
  final undone = await port.undo(expectedRevision: port.revision);
  expect(
    _contentHashIgnoringRevision(undone),
    beforeHash,
    reason: 'undo hash mismatch for $capabilityId',
  );

  // Redo round-trip
  final redone = await port.redo(expectedRevision: port.revision);
  expect(
    _contentHashIgnoringRevision(redone),
    afterHash,
    reason: 'redo hash mismatch for $capabilityId',
  );

  return afterDoc;
}

/// Scans packages/studio_document/lib/ for all EditOperation subclasses and
/// extracts their toJson()['kind'] string.
Map<String, String> scanEditOperationSubclasses() {
  Directory? docLib;
  for (final candidate in const [
    '../studio_document/lib',
    'packages/studio_document/lib',
  ]) {
    final d = Directory(candidate);
    if (d.existsSync()) {
      docLib = d;
      break;
    }
  }
  if (docLib == null) {
    throw StateError('Could not locate packages/studio_document/lib');
  }

  final classPattern = RegExp(r'class\s+(\w+)\s+extends\s+EditOperation\b');
  final kindPattern = RegExp(r"'kind'\s*:\s*'([^']+)'");
  final out = <String, String>{};

  for (final entity in docLib.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final m = classPattern.firstMatch(lines[i]);
      if (m == null) continue;
      final className = m.group(1)!;
      var depth = 0;
      var started = false;
      String? kind;
      for (var j = i; j < lines.length && j < i + 120; j++) {
        final line = lines[j];
        final km = kindPattern.firstMatch(line);
        if (km != null) kind ??= km.group(1);
        for (var k = 0; k < line.length; k++) {
          final ch = line[k];
          if (ch == '{') {
            depth++;
            started = true;
          } else if (ch == '}') {
            depth--;
          }
        }
        if (started && depth == 0) break;
      }
      if (kind == null) {
        throw StateError('Could not extract kind for EditOperation $className');
      }
      out[className] = kind;
    }
  }
  return out;
}

void main() {
  group('A3 C1 Exhaustiveness Guard & Catalog Discovery', () {
    test('C1: ALL 81 EditOperation subclasses are routed, explicitly exempted, or registered as transaction container', () {
      final scanned = scanEditOperationSubclasses();
      expect(scanned.length, 81, reason: 'Expected 81 EditOperation subclasses as of U3');

      final catalog = TimelineCapabilityCatalog.defaults();
      final routedKinds = <String, String>{};
      final exemptKinds = <String, String>{};
      final pendingEntries = <String>[];

      for (final d in catalog.allDescriptors) {
        if (d.supportStatus == TimelineSupportStatus.pendingU3) {
          pendingEntries.add(d.capabilityId);
        }
        for (final kind in d.editOperationKinds) {
          if (d.supportStatus == TimelineSupportStatus.routed) {
            expect(
              routedKinds.containsKey(kind),
              isFalse,
              reason: 'Duplicate routed EditOperation kind $kind',
            );
            routedKinds[kind] = d.capabilityId;
          } else if (d.supportStatus == TimelineSupportStatus.exempt) {
            expect(d.exemptCode, isNotNull);
            expect(d.exemptCode!.isNotEmpty, isTrue);
            expect(d.exemptReason, isNotNull);
            expect(d.exemptReason!.isNotEmpty, isTrue);
            exemptKinds[kind] = d.capabilityId;
          }
        }
      }

      expect(pendingEntries, isEmpty, reason: 'All pendingU3 entries must be promoted in A3');

      final txKinds = TimelineCapabilityCatalog.transactionContainerKinds;
      expect(txKinds, equals({'compoundEdit'}));
      for (final txKind in txKinds) {
        expect(
          routedKinds.containsKey(txKind),
          isFalse,
          reason: 'Transaction container $txKind must NOT be directly callable as a capability',
        );
        expect(exemptKinds.containsKey(txKind), isFalse);
      }

      final unregistered = <String>[];
      for (final entry in scanned.entries) {
        final kind = entry.value;
        final inRouted = routedKinds.containsKey(kind);
        final inExempt = exemptKinds.containsKey(kind);
        final inTx = txKinds.contains(kind);
        final totalBuckets = (inRouted ? 1 : 0) + (inExempt ? 1 : 0) + (inTx ? 1 : 0);
        if (totalBuckets == 0) {
          unregistered.add('${entry.key}($kind)');
        } else {
          expect(
            totalBuckets,
            1,
            reason: '${entry.key}($kind) appeared in multiple coverage buckets',
          );
        }
      }

      expect(
        unregistered,
        isEmpty,
        reason: 'Unregistered EditOperation subclasses: ${unregistered.join(', ')}',
      );
      expect(routedKinds.length, 77); // 24 A2 + 53 A3
      expect(exemptKinds.length, 3); // 3 controlled import
      expect(txKinds.length, 1); // CompoundEditOperation
      expect(routedKinds.length + exemptKinds.length + txKinds.length, scanned.length);
    });

    test('timeline.query.capabilities outputs complete deterministic catalog hash and transactionContainerKinds', () async {
      final port = MemoryTimelineEditPort(buildA3Fixture());
      final catalog = TimelineCapabilityCatalog.defaults();
      final router = TimelineCapabilityRouter(catalog: catalog, port: port);

      final res = await router.execute(
        TimelineEditPlan(
          planId: 'a3-caps-query',
          expectedRevision: port.revision,
          mode: TimelinePlanMode.dryRun,
          steps: const [
            TimelinePlanStep(
              stepId: 'q1',
              capabilityId: 'timeline.query.capabilities',
              args: {'includeUnsupported': true},
            ),
          ],
        ),
      );
      expect(res.ok, isTrue);
      final data = res.steps.single.data!;
      expect(data['catalogHash'], catalog.hash);
      expect(data['transactionContainerKinds'], ['compoundEdit']);
      expect(data['count'], 83); // 3 query + 24 A2 + 52 A3 + 4 exempt

      final reversed = TimelineCapabilityCatalog();
      for (final d in catalog.allDescriptors.reversed) {
        reversed.register(d);
      }
      expect(reversed.hash, catalog.hash);
    });
  });

  group('A3 C2 Full Undo/Redo Round-Trip for All 52 Newly Routed Capabilities', () {
    final coveredA3 = <String>{};

    test('1. Clipboard & Grouping (group, ungroup, lift [approval], paste)', () async {
      final base = buildA3Fixture();

      final grouped = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.clip.group',
        args: {
          'clipIds': ['clip-v1', 'clip-v2'],
        },
        covered: coveredA3,
      );
      final groupId = (grouped.toJson()['sequences'][0]['tracks'][0]['items'][0]
          as Map)['selectionGroupId'] as String;

      await verifyA3RoundTrip(
        seed: grouped,
        capabilityId: 'timeline.clip.ungroup',
        args: {
          'groupIds': [groupId],
        },
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.clip.lift',
        args: {
          'clipIds': ['clip-v1'],
        },
        covered: coveredA3,
        expectApprovalGate: true,
      );

      final payload = buildClipboard(base, const ['clip-v1']);
      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.clip.paste',
        args: {
          'payload': payload.toJson(),
          'at': _qJson(12),
          'targetTrackMap': {'track-video-main': 'track-video-main'},
          'mode': 'reject',
        },
        covered: coveredA3,
      );
    });

    test('2. Remaining 7 Transitions — Set & Remove (14 capabilities)', () async {
      final base = buildA3Fixture();
      final transitionPairs = <(String, String, Map<String, Object?>)>[
        (
          'timeline.transition.setLumaWipe',
          'timeline.transition.removeLumaWipe',
          {'softness': 0.2, 'invert': false},
        ),
        (
          'timeline.transition.setPush',
          'timeline.transition.removePush',
          {'direction': 'left'},
        ),
        (
          'timeline.transition.setSlide',
          'timeline.transition.removeSlide',
          {'direction': 'right'},
        ),
        (
          'timeline.transition.setDipToColor',
          'timeline.transition.removeDipToColor',
          {
            'colorRgb': [0, 0, 0],
          },
        ),
        (
          'timeline.transition.setIrisWipe',
          'timeline.transition.removeIrisWipe',
          {'mode': 'open'},
        ),
        (
          'timeline.transition.setClockWipe',
          'timeline.transition.removeClockWipe',
          {'direction': 'clockwise'},
        ),
        (
          'timeline.transition.setZoom',
          'timeline.transition.removeZoom',
          {'mode': 'zoomIn'},
        ),
      ];

      for (final (setCap, removeCap, extraArgs) in transitionPairs) {
        final withTransition = await verifyA3RoundTrip(
          seed: base,
          capabilityId: setCap,
          args: {
            'leftClipId': 'clip-v1',
            'rightClipId': 'clip-v2',
            'before': _qJson(1, 2),
            'after': _qJson(1, 2),
            ...extraArgs,
          },
          covered: coveredA3,
        );
        final effects = (withTransition.toJson()['effects'] as List).cast<Map>();
        expect(effects, isNotEmpty, reason: '$setCap should create effect');
        final effectId = effects.last['id'] as String;

        await verifyA3RoundTrip(
          seed: withTransition,
          capabilityId: removeCap,
          args: {'effectId': effectId},
          covered: coveredA3,
        );
      }
    });

    test('3. Keyframes — Opacity, Transform, RasterEffect, Gain (8 capabilities)', () async {
      final base = buildA3Fixture();

      final withOpKf = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.keyframe.setOpacity',
        args: {
          'clipId': 'clip-v1',
          'localTime': _qJson(1),
          'value': 0.5,
          'interpolation': 'linear',
        },
        covered: coveredA3,
      );
      await verifyA3RoundTrip(
        seed: withOpKf,
        capabilityId: 'timeline.keyframe.removeOpacity',
        args: {'clipId': 'clip-v1', 'localTime': _qJson(1)},
        covered: coveredA3,
      );

      final withTrKf = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.keyframe.setTransform',
        args: {
          'clipId': 'clip-v1',
          'localTime': _qJson(1),
          'param': 'scaleX',
          'value': 1.25,
          'interpolation': 'linear',
        },
        covered: coveredA3,
      );
      await verifyA3RoundTrip(
        seed: withTrKf,
        capabilityId: 'timeline.keyframe.removeTransform',
        args: {
          'clipId': 'clip-v1',
          'localTime': _qJson(1),
          'param': 'scaleX',
        },
        covered: coveredA3,
      );

      final withRasterKf = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.keyframe.setRasterEffect',
        args: {
          'clipId': 'clip-v1',
          'effectType': 'colorBasic',
          'localTime': _qJson(1),
          'param': 'contrast',
          'value': 1.2,
          'interpolation': 'hold',
        },
        covered: coveredA3,
      );
      await verifyA3RoundTrip(
        seed: withRasterKf,
        capabilityId: 'timeline.keyframe.removeRasterEffect',
        args: {
          'clipId': 'clip-v1',
          'effectType': 'colorBasic',
          'localTime': _qJson(1),
          'param': 'contrast',
        },
        covered: coveredA3,
      );

      final withGainKf = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.keyframe.setGain',
        args: {
          'clipId': 'clip-a1',
          'localTime': _qJson(1),
          'gainDb': -6.0,
          'interpolation': 'linear',
        },
        covered: coveredA3,
      );
      await verifyA3RoundTrip(
        seed: withGainKf,
        capabilityId: 'timeline.keyframe.removeGain',
        args: {'clipId': 'clip-a1', 'localTime': _qJson(1)},
        covered: coveredA3,
      );
    });

    test('4. Effects — Crop, ColorBasic, SpeedCurve, FileLut, SetEffectEnabled (7 capabilities)', () async {
      final base = buildA3Fixture();

      final withCrop = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.effect.setCrop',
        args: {'clipId': 'clip-v1', 'left': 0.1, 'right': 0.9},
        covered: coveredA3,
      );
      final cropEff = (withCrop.toJson()['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'crop');
      expect((cropEff['parameters'] as Map)['top'], 0.0);
      expect((cropEff['parameters'] as Map)['bottom'], 1.0);

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.effect.setColorBasic',
        args: {'clipId': 'clip-v1', 'saturation': 1.3},
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: withCrop,
        capabilityId: 'timeline.effect.setEnabled',
        args: {'effectId': cropEff['id'] as String, 'enabled': false},
        covered: coveredA3,
      );

      final withSpeed = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.effect.setSpeedCurve',
        args: {
          'clipId': 'clip-v1',
          'points': [
            {'u': _qJson(0), 'rate': _qJson(1, 2)},
            {'u': _qJson(4), 'rate': _qJson(3, 2)},
          ],
        },
        covered: coveredA3,
      );
      final speedEff = (withSpeed.toJson()['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == speedCurveEffectType);
      await verifyA3RoundTrip(
        seed: withSpeed,
        capabilityId: 'timeline.effect.removeSpeedCurve',
        args: {'effectId': speedEff['id'] as String},
        covered: coveredA3,
      );

      final withLut = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.effect.setFileLut',
        args: {'cubeText': _greenCube},
        covered: coveredA3,
      );
      final lutEff = (withLut.toJson()['effects'] as List)
          .cast<Map>()
          .singleWhere((e) => e['type'] == 'fileLut');
      await verifyA3RoundTrip(
        seed: withLut,
        capabilityId: 'timeline.effect.removeFileLut',
        args: {'effectId': lutEff['id'] as String},
        covered: coveredA3,
      );
    });

    test('5. Masks — U3 Promoted (set, remove, setTransform, setTransformKeyframe, removeTransformKeyframe)', () async {
      final base = buildA3Fixture();

      final withMask = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.mask.set',
        args: {
          'clipId': 'clip-v1',
          'blobHash': _maskBlobHash,
          'blob': _maskBlob,
          'invert': false,
          'enabled': true,
        },
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: withMask,
        capabilityId: 'timeline.mask.setTransform',
        args: {
          'clipId': 'clip-v1',
          'transform': [1.0, 0.0, 0.0, 1.0, 0.1, -0.05],
        },
        covered: coveredA3,
      );

      final withMaskKf = await verifyA3RoundTrip(
        seed: withMask,
        capabilityId: 'timeline.mask.setTransformKeyframe',
        args: {
          'clipId': 'clip-v1',
          'localTime': _qJson(1),
          'transform': [0.8, 0.0, 0.0, 0.8, 0.1, 0.1],
          'interpolation': 'linear',
        },
        covered: coveredA3,
      );
      await verifyA3RoundTrip(
        seed: withMaskKf,
        capabilityId: 'timeline.mask.removeTransformKeyframe',
        args: {'clipId': 'clip-v1', 'localTime': _qJson(1)},
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: withMask,
        capabilityId: 'timeline.mask.remove',
        args: {'clipId': 'clip-v1'},
        covered: coveredA3,
      );
    });

    test('6. Captions — U3 Style + Motion + ExplicitSourceCaptionCrop (4 capabilities)', () async {
      final base = buildA3Fixture();

      final withStyle = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.caption.setStyle',
        args: {
          'captionId': 'cap-manual-1',
          'parameters': {'fontRef': 'font-1', 'fontSizePx': 42},
          'enabled': true,
        },
        covered: coveredA3,
      );
      expect(readProjectCaptionStyle(withStyle.toJson(), 'cap-manual-1'), isNotNull);

      await verifyA3RoundTrip(
        seed: withStyle,
        capabilityId: 'timeline.caption.removeStyle',
        args: {'captionId': 'cap-manual-1'},
        covered: coveredA3,
      );

      final withMotion = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.caption.setMotion',
        args: {
          'captionId': 'cap-manual-1',
          'spec': {
            'timeBase': 'captionLocalMs',
            'enter': {
              'preset': 'fadeIn',
              'durationMs': 300,
              'easing': 'easeOut',
            },
          },
        },
        covered: coveredA3,
      );
      await verifyA3RoundTrip(
        seed: withMotion,
        capabilityId: 'timeline.caption.setMotion',
        args: {'captionId': 'cap-manual-1'},
        covered: coveredA3,
      );

      final anchoredBase = buildA3Fixture(withSourceAnchoredCaption: true);
      await verifyA3RoundTrip(
        seed: anchoredBase,
        capabilityId: 'timeline.caption.explicitSourceCrop',
        args: {
          'captionId': 'cap-manual-1',
          'removeStart': _qJson(2),
          'removeDuration': _qJson(1, 2),
          'confirmed': true,
        },
        covered: coveredA3,
        expectApprovalGate: true,
      );
    });

    test('7. Audio — BusRoutes, Extract, Unlink, Link, AppendAsset (5 capabilities)', () async {
      final base = buildA3Fixture();

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.audio.setBusRoutes',
        args: {
          'masterId': 'bus-master',
          'buses': [
            {
              'id': 'bus-master',
              'name': 'Master',
              'inputBusIds': ['bus-sfx'],
              'gainDb': 0.0,
              'pan': 0.0,
              'muted': false,
              'solo': false,
              'outputBusId': null,
              'effectIds': <String>[],
            },
            {
              'id': 'bus-sfx',
              'name': 'SFX',
              'inputBusIds': <String>[],
              'gainDb': -2.0,
              'pan': 0.0,
              'muted': false,
              'solo': false,
              'outputBusId': 'bus-master',
              'effectIds': <String>[],
            },
          ],
          'trackBusIds': {'track-audio-1': 'bus-sfx'},
        },
        covered: coveredA3,
      );

      final extracted = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.audio.extract',
        args: {'videoClipId': 'clip-v3', 'audioStreamId': 'stream-a1'},
        covered: coveredA3,
      );
      final extractedVideo = (extracted.toJson()['sequences'][0]['tracks'][0]
          ['items'] as List)
          .cast<Map>()
          .singleWhere((c) => c['id'] == 'clip-v3');
      final linkGroupId = extractedVideo['linkGroupId'] as String;

      final unlinked = await verifyA3RoundTrip(
        seed: extracted,
        capabilityId: 'timeline.audio.unlink',
        args: {'groupId': linkGroupId},
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: unlinked,
        capabilityId: 'timeline.audio.link',
        args: {'videoClipId': 'clip-v1', 'audioClipId': 'clip-a1'},
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.audio.appendAsset',
        args: {
          'targetTrackId': 'track-audio-1',
          'newClipId': 'clip-a-appended',
          'blob': {
            'bytes': '1024',
            'hash': _audioBlobHash,
            'mime': 'audio/wav',
            'packagePath': 'originals/${_audioBlobHash.substring(7)}',
            'role': 'original',
          },
          'rights': {
            'allowedUses': <Object?>[],
            'assetIds': ['asset-bgm'],
            'consentId': null,
            'evidenceBlobHash': null,
            'expiresAt': null,
            'holder': 'owner',
            'id': 'rights-bgm',
            'kind': 'license',
            'providerTermsRef': null,
            'statement': 'Test BGM',
            'territories': <Object?>[],
            'verified': false,
          },
          'asset': {
            'contentFingerprint': _audioBlobHash,
            'externalLocator': null,
            'id': 'asset-bgm',
            'kind': 'audio',
            'name': 'bgm.wav',
            'originalBlobHash': _audioBlobHash,
            'proxyRefs': <Object?>[],
            'rightsId': 'rights-bgm',
            'status': 'ready',
            'version': '1',
            'streams': [
              {
                'channelLayout': 'stereo',
                'channels': 2,
                'codec': 'pcm_s16le',
                'color': null,
                'duration': _qJson(5),
                'height': null,
                'id': 'stream-bgm',
                'nominalFrameRate': null,
                'pixelFormat': null,
                'profile': null,
                'rotationDeg': 0,
                'sampleRate': 48000,
                'startPTS': '0',
                'timeBase': {'d': 48000, 'n': '1'},
                'type': 'audio',
                'variableFrameRate': false,
                'width': null,
              },
            ],
          },
        },
        covered: coveredA3,
      );
    });

    test('8. Nesting — MakeCompound, UpgradeNest, CommitNestedWriteback (3 capabilities)', () async {
      final base = buildA3Fixture();

      final nested = await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.nest.makeCompound',
        args: {
          'clipIds': ['clip-v1'],
          'newSequenceId': 'seq-child-1',
          'name': '复合片段 1',
        },
        covered: coveredA3,
      );

      final nestedJson = nested.toJson();
      final rootTrackItems = (nestedJson['sequences'][0]['tracks'][0]['items'] as List)
          .cast<Map<String, dynamic>>();
      final nestClip = rootTrackItems.firstWhere(
        (it) =>
            it['source'] is Map &&
            (it['source'] as Map)['kind'] == 'sequence',
      );
      final nestClipId = nestClip['id'] as String;
      final pinnedVersion = (nestClip['source'] as Map)['version'] as String;

      final childSeq = Map<String, dynamic>.from(
        (nestedJson['sequences'] as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((s) => s['id'] == 'seq-child-1'),
      );
      childSeq['name'] = '复合片段 1（已编辑）';
      await verifyA3RoundTrip(
        seed: nested,
        capabilityId: 'timeline.nest.commitWriteback',
        args: {
          'entryPath': [
            {'nestClipId': nestClipId, 'pinnedVersion': pinnedVersion},
          ],
          'editedChildSequence': childSeq,
          'layerPolicies': [
            {'nestClipId': nestClipId},
          ],
        },
        covered: coveredA3,
      );

      final snapRaw = utf8.encode(nested.canonicalJson);
      final snapHash = rawBytesHash(snapRaw);
      final upgradedSeedJson = jsonDecode(jsonEncode(nestedJson)) as Map<String, dynamic>;
      (upgradedSeedJson['blobs'] as List).add({
        'hash': snapHash,
        'bytes': snapRaw.length.toString(),
        'mime': 'application/json',
        'role': 'snapshot',
        'packagePath': 'snapshots/${snapHash.substring(7)}',
      });
      (upgradedSeedJson['retainedSources'] as List).add({
        'kind': 'sequence',
        'id': 'seq-child-1',
        'version': pinnedVersion,
        'definitionBlobHash': snapHash,
        'dependencyBlobHashes': [
          for (final b in upgradedSeedJson['blobs'] as List)
            if ((b as Map)['role'] == 'original') b['hash'] as String,
        ],
      });
      final childInSeed = (upgradedSeedJson['sequences'] as List)
          .cast<Map<String, dynamic>>()
          .singleWhere((s) => s['id'] == 'seq-child-1');
      final nextVer = (BigInt.parse(pinnedVersion) + BigInt.one).toString();
      childInSeed['version'] = nextVer;
      final upgradedSeed = ProjectDocument.fromJson(upgradedSeedJson);

      await verifyA3RoundTrip(
        seed: upgradedSeed,
        capabilityId: 'timeline.nest.upgrade',
        args: {
          'clipIds': [nestClipId],
          'fromVersion': pinnedVersion,
          'toVersion': nextVer,
          'lengthPolicy': 'fit',
        },
        covered: coveredA3,
      );
    });

    test('9. Project & Sequence — RenameProject, SetSequenceBackgroundRgba (2 capabilities)', () async {
      final base = buildA3Fixture();

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.project.rename',
        args: {'title': '剪映对齐工程 v2'},
        covered: coveredA3,
      );

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.project.setBackgroundRgba',
        args: {
          'sequenceId': 'sequence-main',
          'rgba': [0.1, 0.2, 0.3, 1.0],
        },
        covered: coveredA3,
      );
    });

    test('10. Visual Track Mute/Solo — SetVisualTrackMuteSolo (1 capability)', () async {
      final base = buildA3Fixture();

      await verifyA3RoundTrip(
        seed: base,
        capabilityId: 'timeline.track.setVisualMuteSolo',
        args: {
          'trackId': 'track-video-main',
          'muted': true,
        },
        covered: coveredA3,
      );
    });

    test('C2 Completeness Meta-Check: all 53 newly routed A3 capabilities executed dryRun+apply+undo+redo', () {
      const a2Ids = {
        'timeline.clip.split',
        'timeline.clip.trim',
        'timeline.clip.rippleTrim',
        'timeline.clip.move',
        'timeline.clip.moveMany',
        'timeline.clip.delete',
        'timeline.clip.rippleDelete',
        'timeline.clip.slip',
        'timeline.clip.roll',
        'timeline.clip.slide',
        'timeline.track.add',
        'timeline.track.remove',
        'timeline.track.setState',
        'timeline.track.setAudioState',
        'timeline.transition.setDissolve',
        'timeline.transition.removeDissolve',
        'timeline.transition.setWipe',
        'timeline.transition.removeWipe',
        'timeline.clip.setOpacity',
        'timeline.clip.setTransform',
        'timeline.caption.set',
        'timeline.marker.set',
        'timeline.audio.setClipGain',
        'timeline.audio.setMaster',
      };
      final catalog = TimelineCapabilityCatalog.defaults();
      final allA3RoutedIds = {
        for (final d in catalog.allDescriptors)
          if (d.supportStatus == TimelineSupportStatus.routed &&
              d.sideEffect != TimelineSideEffect.readOnly &&
              !a2Ids.contains(d.capabilityId))
            d.capabilityId,
      };
      expect(allA3RoutedIds.length, 53);
      expect(
        coveredA3,
        equals(allA3RoutedIds),
        reason: 'Missing C2 round-trip tests for: ${allA3RoutedIds.difference(coveredA3)}',
      );
    });
  });

  group('A3 Web-Safe Static Closure Guard', () {
    test('all timeline_*.dart files and transitive local imports have zero dart:io/ffi/isolate/html/Flutter imports', () {
      Directory? libDir;
      for (final candidate in const ['lib', 'packages/studio_agent/lib']) {
        final d = Directory(candidate);
        if (d.existsSync()) {
          libDir = d;
          break;
        }
      }
      expect(libDir, isNotNull);

      final timelineFiles = libDir!
          .listSync()
          .whereType<File>()
          .where((f) => f.uri.pathSegments.last.startsWith('timeline_') && f.path.endsWith('.dart'))
          .toList();
      expect(timelineFiles.length, greaterThanOrEqualTo(6));

      final importRegex = RegExp(r'''(?:import|export|part)\s+['"]([^'"]+)['"]''');
      const forbiddenPrefixes = [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/',
      ];

      final visited = <String>{};
      final queue = <File>[...timelineFiles];
      while (queue.isNotEmpty) {
        final file = queue.removeLast();
        final canon = file.absolute.path;
        if (!visited.add(canon)) continue;
        final src = file.readAsStringSync();
        for (final m in importRegex.allMatches(src)) {
          final target = m.group(1)!;
          for (final bad in forbiddenPrefixes) {
            expect(
              target.startsWith(bad),
              isFalse,
              reason: 'Forbidden Web-unsafe import $target in ${file.path}',
            );
          }
          if (!target.startsWith('dart:') && !target.startsWith('package:')) {
            final next = File('${file.parent.path}/$target');
            if (next.existsSync()) queue.add(next);
          }
        }
      }
      expect(visited.length, greaterThanOrEqualTo(6));
    });
  });
}
