import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/registered_keyframe_rows.dart';
import 'package:studio_editor_ui/workbench_session.dart';

const _maskHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

Widget _host(DesktopWorkbenchSession s, {Size size = const Size(1280, 800)}) =>
    MaterialApp(
      theme: ThemeData.dark(),
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: Scaffold(body: ProTimelineEditor(session: s)),
      ),
    );

doc.Q _sec(int n, [int d = 1]) => doc.Q.of(n, d);

void _apply(DesktopWorkbenchSession s, doc.EditOperation op) {
  final o = s.professional.applyDocumentEditOperation(op);
  expect(o.ok, isTrue, reason: '${op.runtimeType}: ${s.editMessage}');
}

void _writeSixDocFields(DesktopWorkbenchSession s) {
  _apply(s, doc.SetOpacityKeyframe('clip-v1', _sec(1), 0.5));
  _apply(s, doc.SetTransformKeyframe('clip-v1', _sec(1), 'scaleX', 2));
  _apply(s, doc.SetTransformKeyframe('clip-v1', _sec(2), 'rotationDeg', 15));
  _apply(s, doc.SetRasterEffectKeyframe('clip-v1', 'crop', _sec(1), 'left', 0.1));
  _apply(
    s,
    doc.SetRasterEffectKeyframe(
      'clip-v1',
      'colorBasic',
      _sec(1),
      'contrast',
      1.2,
    ),
  );
  _apply(
    s,
    doc.SetClipMask(
      'clip-v1',
      blobHash: _maskHash,
      blob: const {
        'hash': _maskHash,
        'bytes': '256',
        'mime': 'image/png',
        'packagePath': 'assets/mask-a.png',
        'role': 'mask',
      },
    ),
  );
  _apply(
    s,
    doc.SetClipMaskTransformKeyframe(
      'clip-v1',
      _sec(1),
      const [1.2, 0, 0, 1.2, 3, 4],
    ),
  );
  _apply(s, doc.SetGainKeyframe('clip-a1', _sec(1), -3));
}

void _writeCurve(
  DesktopWorkbenchSession s,
  String clipId,
  String prop,
  List<(double, double)> keys,
) {
  s.selectClip(clipId);
  s.professional.selectMotionProperty(prop);
  s.professional.writeMotionCurve(
    motion.KeyframeTrack(
      property: prop,
      keys: [for (final k in keys) motion.BezierKeyframe(time: k.$1, value: k.$2)],
    ),
  );
}

WorkbenchTrack _track(DesktopWorkbenchSession s, String id) =>
    s.tracks.firstWhere((t) => t.id == id);

List<String> _rowFieldIds(DesktopWorkbenchSession s, String trackId) => [
  for (final r in collectRegisteredKeyframeRows(s, _track(s, trackId)).rows)
    r.fieldId,
];

Finder _rows() => find.byWidgetPredicate((w) {
  final k = w.key;
  return k is ValueKey<String> && k.value.startsWith('pro-keyframe-row-') &&
      !k.value.startsWith('pro-keyframe-row-head-');
});

List<String> _renderedRowKeys(WidgetTester tester) => [
  for (final e in _rows().evaluate())
    ((e.widget.key!) as ValueKey<String>).value,
];

Map<String, dynamic> _projectWith(DesktopWorkbenchSession s, Object? professional) {
  final json = jsonDecode(jsonEncode(s.toProjectJson())) as Map<String, dynamic>;
  json['professional'] = professional;
  return json;
}

void main() {
  testWidgets('T1: default collapsed, 48x48 toggle, no undo', (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _writeSixDocFields(s);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(s.keyframesExpanded, isFalse);
    expect(_rows(), findsNothing);
    final toggle = find.byKey(const Key('pro-timeline-keyframes-expand'));
    expect(toggle, findsOneWidget);
    final size = tester.getSize(toggle);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    // Placed right after 标记 M.
    final marker = tester.getTopLeft(find.text('标记 M'));
    final togglePos = tester.getTopLeft(toggle);
    final addV = tester.getTopLeft(find.text('+V 轨'));
    expect(togglePos.dx, greaterThan(marker.dx));
    expect(togglePos.dx, lessThan(addV.dx));
    final undoBefore = s.canUndo;
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(s.keyframesExpanded, isTrue);
    expect(_rows(), findsWidgets);
    expect(s.canUndo, undoBefore);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(s.keyframesExpanded, isFalse);
    expect(_rows(), findsNothing);
    expect(s.canUndo, undoBefore);
  });

  testWidgets('T2: expanded without keyframes shows honest note, no empty rows',
      (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_rows(), findsNothing);
    expect(
      find.byKey(const Key('pro-timeline-keyframes-empty-note')),
      findsOneWidget,
    );
    final r = collectRegisteredKeyframeRows(s, _track(s, 'V1'));
    expect(r.skippedInvalidCount, 0);
    expect(r.skippedUnregisteredCount, 0);
  });

  testWidgets('T3: six document field types, deterministic order, no empty rows',
      (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _writeSixDocFields(s);
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_rowFieldIds(s, 'V1'), [
      'doc:opacity.value',
      'doc:transform2d.scaleX',
      'doc:transform2d.rotationDeg',
      'doc:crop.left',
      'doc:colorBasic.contrast',
      'doc:mask.transform',
    ]);
    expect(_rowFieldIds(s, 'A1'), ['doc:gain.gainDb']);
    expect(_renderedRowKeys(tester), [
      'pro-keyframe-row-V1-doc:opacity.value',
      'pro-keyframe-row-V1-doc:transform2d.scaleX',
      'pro-keyframe-row-V1-doc:transform2d.rotationDeg',
      'pro-keyframe-row-V1-doc:crop.left',
      'pro-keyframe-row-V1-doc:colorBasic.contrast',
      'pro-keyframe-row-V1-doc:mask.transform',
      'pro-keyframe-row-A1-doc:gain.gainDb',
    ]);
    for (final key in _renderedRowKeys(tester)) {
      expect(tester.getSize(find.byKey(ValueKey<String>(key))).height, 48.0);
    }
    final head = find.byKey(
      const Key('pro-keyframe-row-head-V1-doc:opacity.value'),
    );
    expect(tester.getSize(head).height, 48.0);
    expect(find.textContaining('文档 · 不透明度 (opacity.value) · 1'), findsOneWidget);
    expect(
      find.byKey(const Key('pro-timeline-keyframes-empty-note')),
      findsNothing,
    );
    final pt = find.byKey(
      const Key('pro-keyframe-point-V1-doc:opacity.value-0'),
    );
    final ps = tester.getSize(pt);
    expect(ps.width, greaterThanOrEqualTo(48));
    expect(ps.height, greaterThanOrEqualTo(48));
  });

  testWidgets('T4: motion curve buckets and legacy single track; head selects property',
      (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _writeCurve(s, 'clip-v1', 'position.x', [(0.5, 0.2), (1.5, 0.4)]);
    _writeCurve(s, 'clip-a1', 'audio.gainDb', [(0.5, -3)]);
    // Legacy top-level single-track curve on clip-v2.
    final preview = s.professionalPanelPreview;
    final clips = Map<String, dynamic>.from(preview['clips'] as Map);
    clips['clip-v2'] = {
      'curve': {
        'version': 1,
        'property': 'opacity',
        'schema': motion.AnimatedPropertySchema.registered('opacity').toJson(),
        'keys': [
          {
            'time': 0.5,
            'value': 0.5,
            'interpolation': 'linear',
            'preset': 'linear',
          },
        ],
      },
    };
    preview['clips'] = clips;
    _apply(s, doc.SetOpacityKeyframe('clip-v1', _sec(1), 0.5));
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_rowFieldIds(s, 'V1'), [
      'doc:opacity.value',
      'curve:opacity',
      'curve:position.x',
    ]);
    expect(_rowFieldIds(s, 'A1'), ['curve:audio.gainDb']);
    final v1 = collectRegisteredKeyframeRows(s, _track(s, 'V1'));
    final legacy = v1.rows.firstWhere((r) => r.fieldId == 'curve:opacity');
    expect(legacy.points.single.clipId, 'clip-v2');
    expect(legacy.points.single.timelineUs, 5500000);
    expect(legacy.label, startsWith('曲线 · '));
    expect(v1.rows.first.label, startsWith('文档 · '));
    final pos = v1.rows.firstWhere((r) => r.fieldId == 'curve:position.x');
    expect(pos.motionPropertyId, 'position.x');
    expect(pos.points.map((p) => p.timelineUs), [500000, 1500000]);

    s.professional.selectMotionProperty('opacity');
    final head = find.byKey(
      const Key('pro-keyframe-row-head-V1-curve:position.x'),
    );
    await tester.ensureVisible(head);
    await tester.tap(head);
    await tester.pumpAndSettle();
    expect(s.professional.selectedMotionProperty, 'position.x');
    expect(s.clips.firstWhere((c) => c.id == 'clip-v1').selected, isTrue);
  });

  testWidgets('T5: unregistered and damaged data are skipped fail-closed',
      (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _apply(s, doc.SetOpacityKeyframe('clip-v1', _sec(1), 0.5));
    final preview = s.professionalPanelPreview;
    final nle = preview['nleDocument'] as Map<String, dynamic>;
    final effects = nle['effects'] as List;
    effects.add({
      'id': 'fx-unknown',
      'type': 'unknownFx',
      'owner': {'kind': 'clip', 'id': 'clip-v1'},
      'keyframes': [
        {'param': 'x', 'localTime': {'n': '1', 'd': 1}, 'value': 1},
      ],
    });
    final opacity = effects.firstWhere((e) => e['type'] == 'opacity') as Map;
    (opacity['keyframes'] as List).addAll([
      {'param': 'skewX', 'localTime': {'n': '1', 'd': 1}, 'value': 1},
      {'param': 'value', 'localTime': {'n': '99', 'd': 1}, 'value': 0.2},
      {'param': 'value', 'localTime': 'broken', 'value': 0.2},
    ]);
    final seq = (nle['sequences'] as List).first as Map;
    for (final t in seq['tracks'] as List) {
      for (final i in (t as Map)['items'] as List) {
        if ((i as Map)['id'] == 'clip-v1') {
          (i['effectIds'] as List).add('fx-unknown');
        }
      }
    }
    preview['clips'] = {
      'clip-v1': {
        'curve': {
          'custom.blur': {'keys': []},
          'position.y': 'damaged-bucket',
        },
      },
    };
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final r = collectRegisteredKeyframeRows(s, _track(s, 'V1'));
    expect([for (final row in r.rows) row.fieldId], ['doc:opacity.value']);
    expect(r.rows.single.points.length, 1);
    expect(r.skippedUnregisteredCount, greaterThan(0));
    expect(r.skippedInvalidCount, greaterThan(0));
    expect(_renderedRowKeys(tester), ['pro-keyframe-row-V1-doc:opacity.value']);
  });

  testWidgets('T5b: restoreProjectJson with structurally damaged nleDocument',
      (tester) async {
    final base = DesktopWorkbenchSession();
    addTearDown(base.dispose);
    _apply(base, doc.SetOpacityKeyframe('clip-v1', _sec(1), 0.5));
    final good = jsonDecode(jsonEncode(base.professionalPanelPreview))
        as Map<String, dynamic>;

    Map<String, dynamic> mutate(void Function(Map<String, dynamic> nle) f) {
      final p = jsonDecode(jsonEncode(good)) as Map<String, dynamic>;
      f(p['nleDocument'] as Map<String, dynamic>);
      return p;
    }

    final cases = <String, Object?>{
      'nleDocument not map': {'nleDocument': 'broken'},
      'effects not list': mutate((n) => n['effects'] = 'broken'),
      'effect item not map': mutate((n) => (n['effects'] as List).add(7)),
      'keyframes not list': mutate((n) {
        ((n['effects'] as List).first as Map)['keyframes'] = 'broken';
      }),
      'keyframe not map': mutate((n) {
        (((n['effects'] as List).first as Map)['keyframes'] as List).add(3);
      }),
      'sequences not list': mutate((n) => n['sequences'] = 'broken'),
      'tracks not list': mutate((n) {
        ((n['sequences'] as List).first as Map)['tracks'] = 5;
      }),
      'items not list': mutate((n) {
        final t = (((n['sequences'] as List).first as Map)['tracks'] as List);
        (t.first as Map)['items'] = 'broken';
      }),
      'effectIds malformed': mutate((n) {
        final t = (((n['sequences'] as List).first as Map)['tracks'] as List);
        for (final tr in t) {
          for (final i in (tr as Map)['items'] as List) {
            (i as Map)['effectIds'] = 'broken';
          }
        }
      }),
      'clips not map': {...good, 'clips': 'broken'},
      'clip curve not map': {
        ...good,
        'clips': {
          'clip-v1': {'curve': 4},
        },
      },
    };

    for (final entry in cases.entries) {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final ok = s.restoreProjectJson(_projectWith(base, entry.value));
      expect(ok, isTrue, reason: entry.key);
      s.setKeyframesExpanded(true);
      await tester.pumpWidget(_host(s));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: entry.key);
      var invalid = 0;
      for (final t in s.tracks) {
        invalid += collectRegisteredKeyframeRows(s, t).skippedInvalidCount;
      }
      expect(invalid, greaterThan(0), reason: entry.key);
      // Not written back.
      expect(
        jsonEncode(s.professionalPanelPreview),
        jsonEncode(entry.value),
        reason: entry.key,
      );
    }

    // Fresh empty professional map is a normal empty state.
    final fresh = DesktopWorkbenchSession();
    addTearDown(fresh.dispose);
    expect(
      fresh.restoreProjectJson(_projectWith(base, <String, dynamic>{})),
      isTrue,
    );
    for (final t in fresh.tracks) {
      final r = collectRegisteredKeyframeRows(fresh, t);
      expect(r.rows, isEmpty);
      expect(r.skippedInvalidCount, 0);
    }
  });

  testWidgets('T6: point tap scrubs and selects without undo; hidden track; no extra copies',
      (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _apply(s, doc.SetOpacityKeyframe('clip-v2', _sec(1), 0.5));
    _apply(s, doc.SetOpacityKeyframe('clip-v2', _sec(1, 2), 0.7));
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    final undoBefore = s.canUndo;
    final pt = find.byKey(
      const Key('pro-keyframe-point-V1-doc:opacity.value-1'),
    );
    await tester.ensureVisible(pt);
    await tester.tap(pt, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(s.playheadUs, 6000000);
    expect(s.clips.firstWhere((c) => c.id == 'clip-v2').selected, isTrue);
    expect(s.canUndo, undoBefore);

    // Points closer than 48dp: tapping resolves to the nearest point.
    final p0 = find.byKey(
      const Key('pro-keyframe-point-V1-doc:opacity.value-0'),
    );
    await tester.tap(p0, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(s.playheadUs, 5500000);

    final before = s.debugProfessionalJsonRoundTrips;
    for (final t in s.tracks) {
      collectRegisteredKeyframeRows(s, t);
    }
    expect(s.debugProfessionalJsonRoundTrips, before);

    // Rebuild collapsed vs expanded.
    s.setKeyframesExpanded(false);
    await tester.pumpWidget(_host(DesktopWorkbenchSession()));
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    final c0 = s.debugProfessionalJsonRoundTrips;
    s.professional.selectMotionProperty('opacity');
    await tester.pumpAndSettle();
    final collapsedDelta = s.debugProfessionalJsonRoundTrips - c0;

    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(DesktopWorkbenchSession()));
    await tester.pumpWidget(_host(s));
    await tester.pumpAndSettle();
    final e0 = s.debugProfessionalJsonRoundTrips;
    s.professional.selectMotionProperty('position.x');
    await tester.pumpAndSettle();
    final expandedDelta = s.debugProfessionalJsonRoundTrips - e0;
    expect(expandedDelta, lessThanOrEqualTo(collapsedDelta));

    s.setTrack('V1', visible: false);
    await tester.pumpAndSettle();
    expect(_rows(), findsNothing);
    expect(collectRegisteredKeyframeRows(s, _track(s, 'V1')).rows, isEmpty);
  });

  test('T6b: only move preview follows dragTarget', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _apply(s, doc.SetOpacityKeyframe('clip-v2', _sec(1), 0.5));
    _writeCurve(s, 'clip-v2', 'position.x', [(1.0, 0.2)]);
    final v1 = _track(s, 'V1');
    List<int> times({String? active, String side = 'move', int? target}) => [
      for (final r in collectRegisteredKeyframeRows(
        s,
        v1,
        activeClipId: active,
        dragSide: side,
        dragTarget: target,
      ).rows)
        for (final p in r.points) p.timelineUs,
    ];
    expect(times(), [6000000, 6000000]);
    expect(times(active: 'clip-v2', side: 'move', target: 2000000), [
      3000000,
      3000000,
    ]);
    expect(times(active: 'clip-v2', side: 'left', target: 5500000), [
      6000000,
      6000000,
    ]);
    expect(times(active: 'clip-v2', side: 'right', target: 7000000), [
      6000000,
      6000000,
    ]);
    expect(times(active: 'clip-v2', side: 'move', target: null), [
      6000000,
      6000000,
    ]);
    expect(times(active: 'clip-v1', side: 'move', target: 1000000), [
      6000000,
      6000000,
    ]);
  });

  testWidgets('T7: keyframe rows follow undo / redo of existing edits',
      (tester) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s));
    _apply(s, doc.SetOpacityKeyframe('clip-v1', _sec(1), 0.5));
    await tester.pumpAndSettle();
    expect(_renderedRowKeys(tester), ['pro-keyframe-row-V1-doc:opacity.value']);
    s.undo();
    await tester.pumpAndSettle();
    expect(_renderedRowKeys(tester), isEmpty);
    s.redo();
    await tester.pumpAndSettle();
    expect(_renderedRowKeys(tester), ['pro-keyframe-row-V1-doc:opacity.value']);

    _writeCurve(s, 'clip-v1', 'position.x', [(0.5, 0.2)]);
    await tester.pumpAndSettle();
    expect(_renderedRowKeys(tester), [
      'pro-keyframe-row-V1-doc:opacity.value',
      'pro-keyframe-row-V1-curve:position.x',
    ]);
    s.undo();
    await tester.pumpAndSettle();
    expect(_renderedRowKeys(tester), ['pro-keyframe-row-V1-doc:opacity.value']);
    s.redo();
    await tester.pumpAndSettle();
    expect(_renderedRowKeys(tester), [
      'pro-keyframe-row-V1-doc:opacity.value',
      'pro-keyframe-row-V1-curve:position.x',
    ]);
  });

  testWidgets('T8: 844x390 expanded rows no overflow; web-safe imports; view reset',
      (tester) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    _writeSixDocFields(s);
    _writeCurve(s, 'clip-v1', 'position.x', [(0.5, 0.2)]);
    s.setKeyframesExpanded(true);
    await tester.pumpWidget(_host(s, size: const Size(844, 390)));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(_rows(), findsWidgets);

    for (final f in [
      'lib/registered_keyframe_rows.dart',
      'lib/workbench_session.dart',
      'lib/pro_timeline_editor.dart',
    ]) {
      final file = File(f).existsSync()
          ? File(f)
          : File('packages/studio_editor_ui/$f');
      final imports = file
          .readAsLinesSync()
          .where((l) => l.trimLeft().startsWith('import ') ||
              l.trimLeft().startsWith('export '))
          .join('\n');
      expect(imports.contains("dart:io"), isFalse, reason: f);
      expect(
        imports.contains('package:studio_editor_ui/studio_editor_ui.dart'),
        isFalse,
        reason: f,
      );
      expect(imports.contains('package:studio_sdk/studio_sdk.dart'), isFalse,
          reason: f);
    }

    // View switch resets on project switch / non-undo restore, not undoable.
    s.setKeyframesExpanded(true);
    final snap = jsonDecode(jsonEncode(s.toProjectJson())) as Map<String, dynamic>;
    expect(s.restoreProjectJson(snap, undoable: true), isTrue);
    expect(s.keyframesExpanded, isTrue);
    expect(s.restoreProjectJson(snap), isTrue);
    expect(s.keyframesExpanded, isFalse);
    s.setKeyframesExpanded(true);
    s.bindDraft(draftId: 'other-draft');
    expect(s.keyframesExpanded, isFalse);
  });
}
