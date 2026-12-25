import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const zeroFingerprint =
    'sha256:0000000000000000000000000000000000000000000000000000000000000000';
const mediaHash =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Map<String, dynamic> _root(ProjectDocument doc) {
  final raw = doc.toJson();
  return (raw['sequences'] as List).firstWhere(
    (s) => s['id'] == raw['rootSequenceId'],
  ) as Map<String, dynamic>;
}

List<Map<String, dynamic>> _allItems(ProjectDocument doc) => [
  for (final t in _root(doc)['tracks'] as List)
    for (final i in t['items'] as List) Map<String, dynamic>.from(i as Map),
];

Map<String, dynamic> _item(ProjectDocument doc, String id) =>
    _allItems(doc).firstWhere((i) => i['id'] == id);

String _hash(ProjectDocument doc) {
  final json = doc.toJson()..['revision'] = '0';
  return ProjectDocument.fromJson(json).canonicalJson;
}

({
  DesktopWorkbenchSession session,
  WorkbenchTimelineEditPort port,
  TimelineCapabilityRouter router,
})
_host() {
  final session = DesktopWorkbenchSession();
  final port = WorkbenchTimelineEditPort(session);
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  return (session: session, port: port, router: router);
}

TimelineEditPlan _plan(
  WorkbenchTimelineEditPort port,
  String id,
  String capabilityId,
  Map<String, Object?> args,
) => TimelineEditPlan(
  planId: id,
  expectedRevision: port.revision,
  mode: TimelinePlanMode.dryRun,
  steps: [
    TimelinePlanStep(stepId: '$id-s1', capabilityId: capabilityId, args: args),
  ],
);

Future<void> _closedLoop(
  ({
    DesktopWorkbenchSession session,
    WorkbenchTimelineEditPort port,
    TimelineCapabilityRouter router,
  })
  h,
  String id,
  String capabilityId,
  Map<String, Object?> args,
) async {
  final before = _hash(h.port.current);
  final plan = _plan(h.port, id, capabilityId, args);
  final dry = await h.router.execute(plan);
  expect(dry.ok, isTrue, reason: '$capabilityId dryRun: ${dry.error?.code}');
  expect(
    _hash(h.port.current),
    before,
    reason: '$capabilityId dryRun writes nothing',
  );

  final applied = await h.router.execute(
    TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: h.port.revision,
      mode: TimelinePlanMode.apply,
      steps: plan.steps,
      approvalToken: h.router.approvalTokenFor(plan),
    ),
  );
  expect(
    applied.ok,
    isTrue,
    reason: '$capabilityId apply: ${applied.error?.code}',
  );
  final after = _hash(h.port.current);
  expect(
    after,
    isNot(before),
    reason: '$capabilityId apply changes the document',
  );

  await h.port.undo(expectedRevision: h.port.revision);
  expect(
    _hash(h.port.current),
    before,
    reason: '$capabilityId 1-step undo restores',
  );

  await h.port.redo(expectedRevision: h.port.revision);
  expect(_hash(h.port.current), after, reason: '$capabilityId redo reapplies');
}

void main() {
  testWidgets(
    'T1: default no-projectPort workbench projects honest missing placeholders',
    (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final doc = s.professional.nleDocument;
      final roundTrip = ProjectDocument.fromJson(doc.toJson());
      final raw = roundTrip.toJson();
      final assets = (raw['assets'] as List).cast<Map<String, dynamic>>();
      final rights = (raw['rightsRecords'] as List)
          .cast<Map<String, dynamic>>();
      for (final id in ['clip-v1', 'clip-v2', 'clip-a1']) {
        final item = _item(roundTrip, id);
        expect(item['source'], isNotNull, reason: id);
        final sourceId = item['source']['id'] as String;
        expect(sourceId, startsWith('asset-placeholder-'), reason: id);
        final asset = assets.firstWhere((a) => a['id'] == sourceId);
        expect(asset['status'], 'missing');
        expect(asset['originalBlobHash'], isNull);
        expect(asset['externalLocator'], isNull);
        expect(asset['proxyRefs'], isEmpty);
        expect(asset['contentFingerprint'], zeroFingerprint);
        final right = rights.firstWhere((r) => r['id'] == asset['rightsId']);
        expect(right['verified'], isFalse);
        expect(item['sourceRange'], isNotNull);
        expect(item['timeMap'], isNotNull);
      }
      expect(assets.any((a) => a['status'] == 'ready'), isFalse);
      final gaps = _allItems(roundTrip)
          .where((i) => (i['id'] as String).startsWith('pro-gap-'));
      expect(gaps, isNotEmpty);
      for (final g in gaps) {
        expect(g['source'], isNull, reason: g['id'] as String);
      }
    },
  );

  testWidgets(
    'T2: Agent dryRun/approve/apply/undo/redo closed loop on placeholder clips',
    (tester) async {
      final cases = <(String, String, Map<String, Object?>)>[
        (
          'split',
          'timeline.clip.split',
          {'clipId': 'clip-v1', 'at': Q.of(2).toJson()},
        ),
        ('delete', 'timeline.clip.delete', {'clipId': 'clip-v2'}),
        (
          'ripple',
          'timeline.clip.rippleDelete',
          {
            'clipIds': ['clip-v2'],
          },
        ),
        (
          'trim',
          'timeline.clip.trim',
          {
            'clipId': 'clip-v1',
            'edge': 'out',
            'delta': Q.of(-1).toJson(),
            'ripple': false,
          },
        ),
        (
          'gain',
          'timeline.audio.setClipGain',
          {'clipId': 'clip-a1', 'gainDb': -6},
        ),
      ];
      for (final (id, capabilityId, args) in cases) {
        final h = _host();
        addTearDown(h.session.dispose);
        await _closedLoop(h, 'ag2-$id', capabilityId, args);
      }

      final h = _host();
      addTearDown(h.session.dispose);
      final gap = _allItems(h.port.current)
          .firstWhere((i) => (i['id'] as String).startsWith('pro-gap-'));
      final before = _hash(h.port.current);
      final gapPlan = _plan(h.port, 'ag2-gap', 'timeline.clip.split', {
        'clipId': gap['id'],
        'at': Q.of(9, 2).toJson(),
      });
      final gapDry = await h.router.execute(gapPlan);
      expect(gapDry.ok, isFalse);
      expect(gapDry.error?.code, 'REF_NOT_FOUND');
      expect(_hash(h.port.current), before);
    },
  );

  testWidgets(
    'T3: binding real media upgrades placeholder source to asset-<assetId>',
    (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final before = _item(s.professional.nleDocument, 'clip-v1');
      expect(before['source']['id'], startsWith('asset-placeholder-'));
      // Persist the placeholder projection so the stored item carries the
      // placeholder source when real media is bound afterwards.
      s.professional.bindNleDocument(s.professional.nleDocument);
      s.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'clip-v1',
            sourceHash: mediaHash,
            uri: 'fixture.mp4',
            durationUs: 10000000,
          ),
          name: 'Fixture',
          type: MediaBinType.video,
        ),
      );
      final clip = s.clips.firstWhere((c) => c.id == 'clip-v1');
      expect(s.professional.sourceFor(clip), isNotNull);
      final after = _item(s.professional.nleDocument, 'clip-v1');
      expect(after['source']['id'], 'asset-clip-v1');
      final raw = s.professional.nleDocument.toJson();
      final asset = (raw['assets'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((a) => a['id'] == 'asset-clip-v1');
      expect(asset['contentFingerprint'], 'sha256:$mediaHash');
    },
  );

  testWidgets('T4: unbound media keeps sourceFor null and readPixels honest', (
    tester,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.selectClip('clip-v1');
    final clip = s.clips.firstWhere((c) => c.id == 'clip-v1');
    expect(s.professional.sourceFor(clip), isNull);
    await s.professional.readPixels();
    expect(s.editMessage, contains('无真实帧缓存'));
  });

  test('T5: static Web-safe and honesty guard', () {
    for (final path in [
      'lib/professional_nle_adapter.dart',
      '../studio_document/lib/local_admission.dart',
    ]) {
      final src = File(path).readAsStringSync();
      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'Platform.',
        'Process.',
      ]) {
        expect(
          src.contains(forbidden),
          isFalse,
          reason: '$path contains $forbidden',
        );
      }
    }
    final adapter = File('lib/professional_nle_adapter.dart')
        .readAsStringSync();
    expect(adapter.contains('asset-placeholder-'), isTrue);
    expect(
      RegExp(r"asset-placeholder-[\s\S]{0,4000}?'status':\s*'ready'")
          .hasMatch(adapter),
      isFalse,
    );
  });
}
