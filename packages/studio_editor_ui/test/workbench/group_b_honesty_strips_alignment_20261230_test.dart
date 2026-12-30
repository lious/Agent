import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/caption_bilingual_sidecar_audit_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_import_merge_strip.dart';
import 'package:studio_editor_ui/closed_items_entry_shell.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

doc.BilingualSubtitleTrack _sampleBilingualTrack({
  int startMs = 33,
  int endMs = 1267,
  String primaryText = '你好 Studio 🎬',
}) {
  return doc.BilingualSubtitleTrack(
    primaryLanguage: 'zh-Hans',
    secondaryLanguage: 'ar',
    cues: [
      doc.BilingualSubtitleCue(
        id: 'bi-1',
        startMs: startMs,
        endMs: endMs,
        primaryText: primaryText,
        secondaryText: 'مرحبا بالعالم',
        primaryLanguage: 'zh-Hans',
        secondaryLanguage: 'ar',
      ),
    ],
  );
}

doc.AssFontLayoutPolicy _fullPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'MissingBrand',
    fallbackFontFamilies: ['NotoFull'],
    availableFontFamilies: {'NotoFull'},
    scriptCoverage: {
      'NotoFull': {'Han', 'Arab', 'Latn', 'Zsye'},
    },
  );
}

doc.BilingualLayoutRequest _tightLayout() {
  return const doc.BilingualLayoutRequest(
    playResX: 1280,
    playResY: 720,
    safeAreaInsets: [0.05, 0.40, 0.05, 0.40],
    primaryFontSize: 96,
    secondaryToPrimaryRatio: 0.8,
    lineHeight: 1.2,
    gapPx: 16,
    minGapPx: 4,
    primaryLineCount: 2,
    secondaryLineCount: 2,
    stack: doc.BilingualStack.secondaryBelow,
  );
}

doc.ProjectDocument _buildProject({bool lockedTrack = false}) {
  final raw = jsonDecode(
    jsonEncode(
      doc.ProjectDocument.empty(
        projectId: 'proj-caption-c19',
        namespace: Namespace('studio', 'local', 'test'),
        title: 'C19 字幕合并测试工程',
      ).toJson(),
    ),
  ) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      t['locked'] = lockedTrack;
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-c19';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': lockedTrack,
      'syncLock': false,
      'targeted': false,
      'busId': null,
      'muted': false,
      'solo': false,
      'order': tracks.length,
      'items': <dynamic>[],
    });
  }
  seq['duration'] = doc.Q.of(5).toJson();
  raw['captions'] = <dynamic>[
    doc.CaptionCue(
      'cue-manual-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '用户手改字幕',
      manualFields: const {'text'},
    ).toProjectJson(capTrackId),
    doc.CaptionCue(
      'cue-auto-1',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
      '旧未锁定字幕',
    ).toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

const _sampleSrtWithManualOverlapAndNewCue = '''1
00:00:00,500 --> 00:00:01,500
冲突导入条目

2
00:00:06,000 --> 00:00:08,000
新增无重叠字幕
''';

const _sampleCleanSrt = '''1
00:00:06,000 --> 00:00:08,000
安全新增字幕
''';

const _keyframeText =
    '专业时间线「关键帧行」按已登记字段分行，只显示已有关键帧的字段，不定空行；点击关键帧会跳转到对应时间并选中所属片段。旧时间线仍保留 workbench-keyframes-expand；按 opacity / transform2d / gain 上色。';
const _cutText =
    '本切点区不处理转场冲突，不预选「移除该转场」或「边界冻结」；专业工作台变速遇到转场冲突时默认整组拒绝，只有在专业时间线或检查器「变速曲线」中显式选择移除冲突转场才会继续。';
const _c18Text = '仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。';
const _c19Text = '字幕边车仅写入文档字幕轨，绝不烧录进 MP4 或预览帧；手改字段与锁定字幕轨受 fail-closed 保护。';
const _notice =
    '本条带不执行字幕烧录或源字幕区间裁切。专业工作台「动态字幕」可对源锚定字幕经确认后裁切；非显式路径仍拒绝源锚定字幕的区间编辑（ANCHOR_OUT_OF_RANGE）。导出栏可单独开启字幕烧录（默认关闭，仅桌面端已接通时可选，Web 导出不支持并拒绝：CAPTION_BURN_WEB_EXPORT_UNSUPPORTED）。';
const _audioText =
    '音频轨走 SetAudioTrackState / I-009 关键帧（1 步撤销）；视频/字幕轨静音独奏与轨道头使用同一命令，锁定轨道拒绝修改；本混音面板不改写 syncLock（可在专业时间线轨道头的「同步锁（SL）」切换）；导出默认不启用限幅器。';

const _locks = <String>[
  'captionBurnInEnabled=false',
  'arbitraryAssLosslessRoundtrip=false',
  'asrCanOverwriteManualEdits=false',
  'sourceCaptionCropClosed=true',
  'previewExportConsistent=false',
  'sixPlatformVerified=false',
  'verifiedOnLinuxCpuOnly=true',
];
const _scopeNotes = <String>[
  'captionBurnInEnabled.scope=thisSidecarStrip',
  'sourceCaptionCropClosed.scope=thisSidecarStrip',
  'separateSourceCaptionCrop=professionalSmartCaptionsExplicitConfirmation;nonExplicitSourceCaptionPaths=ANCHOR_OUT_OF_RANGE',
  'separateCaptionBurnIn=exportOptInDefaultOffDesktopWhenWiredWebUnsupported;webCaptionBurnIn=CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
];

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1280, 1600),
  bool scroll = true,
}) async {
  _setSize(tester, size);
  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: scroll ? SingleChildScrollView(child: child) : child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

List<String> _mockClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map<dynamic, dynamic>)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });
  return copied;
}

Finder _buttonsIn(Finder parent) =>
    find.descendant(of: parent, matching: _TopLevelButtonFinder());

class _TopLevelButtonFinder extends MatchFinder {
  _TopLevelButtonFinder() : super(skipOffstage: true);

  @override
  String get description => 'interactive buttons';

  @override
  bool matches(Element candidate) {
    final w = candidate.widget;
    if (!(w is ButtonStyleButton ||
        w is IconButton ||
        w is FloatingActionButton ||
        w is PopupMenuButton)) {
      return false;
    }
    var nested = false;
    candidate.visitAncestorElements((ancestor) {
      final a = ancestor.widget;
      if (a is IconButton || a is ButtonStyleButton) {
        nested = true;
        return false;
      }
      return true;
    });
    return !nested;
  }
}

void _expectKeyframes(WidgetTester tester) {
  final note = find.byKey(const Key('closed-keyframes-honesty'));
  expect(note, findsOneWidget);
  final tile = tester.widget<ListTile>(note);
  expect((tile.title as Text).data, '关键帧');
  expect(tile.dense, isTrue);
  expect((tile.subtitle as Text).data, _keyframeText);
  expect(_keyframeText, contains('workbench-keyframes-expand'));
  expect(_keyframeText, contains('不定空行'));
  expect(find.textContaining('不按已登记字段分行'), findsNothing);
  expect(_buttonsIn(note), findsNothing);
  expect(tile.onTap, isNull);
  expect(tile.trailing, isNull);
}

void _expectSeparate(WidgetTester tester, {required bool bilingual}) {
  expect(find.text(bilingual ? _c18Text : _c19Text), findsOneWidget);
  final note = find.byKey(
    Key(
      bilingual
          ? 'bilingual_caption_separate_features_note'
          : 'caption-merge-separate-features-note',
    ),
  );
  expect(note, findsOneWidget);
  final text = tester.widget<Text>(note);
  expect(text.data, _notice);
  expect(text.maxLines, isNull);
  expect(text.overflow, isNull);
  expect(
    text.style,
    const TextStyle(color: Color(EditingBayTokens.textSecondary), fontSize: 12),
  );
}

void _expectSummary(String summary, String schema) {
  final lines = summary.split('\n');
  expect(lines.first, 'schema=$schema');
  const tail = <String>[..._locks, ..._scopeNotes];
  expect(lines.sublist(lines.length - tail.length), equals(tail));
}

DesktopWorkbenchSession _session() {
  final session = DesktopWorkbenchSession();
  addTearDown(session.dispose);
  session.addTrack('C');
  return session;
}

void _expectAudio(WidgetTester tester) {
  final note = find.byKey(const Key('audio-mixer-honesty-note'));
  expect(note, findsOneWidget);
  final text = tester.widget<Text>(note);
  expect(text.data, _audioText);
  expect(
    text.style,
    const TextStyle(color: Color(EditingBayTokens.textSecondary), fontSize: 12),
  );
  expect(find.textContaining('视频/字幕轨静音独奏诚实拒绝'), findsNothing);
  expect(find.textContaining('syncLock 关闭'), findsNothing);
  expect(text.data, contains('导出默认不启用限幅器'));
  expect(text.data, contains('同步锁（SL）'));
}

void main() {
  testWidgets('T1 keyframe honesty matches delivered timeline behavior', (
    tester,
  ) async {
    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    await _pump(
      tester,
      ClosedItemsEntryShell(controller: c, platform: ClosedItemsPlatform.linux),
      scroll: false,
    );
    final note = find.byKey(const Key('closed-keyframes-honesty'));
    await tester.scrollUntilVisible(
      note,
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('closed-items-entry-shell')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    _expectKeyframes(tester);

    await _pump(tester, const KeyframesHonestyNote());
    _expectKeyframes(tester);
  });

  testWidgets('T2 cut-point panel distinguishes professional Retime handling', (
    tester,
  ) async {
    var closes = 0;
    await _pump(
      tester,
      CutPointTransitionPanel(
        platform: ClosedItemsPlatform.iOS,
        cutId: 'cut-1',
        onClose: () => closes++,
      ),
    );
    final panel = find.byType(CutPointTransitionPanel);
    final note = find.byKey(const Key('closed-cut-no-conflict-note'));
    expect(note, findsOneWidget);
    expect(tester.widget<Text>(note).data, _cutText);
    expect(find.textContaining('本切片不增加冲突处理'), findsNothing);
    expect(_cutText, contains('不预选'));
    expect(_cutText, contains('边界冻结'));
    expect(_buttonsIn(panel), findsOneWidget);
    expect(
      tester.widget(_buttonsIn(panel)).key,
      const Key('closed-cut-transition-close'),
    );
    await _tap(tester, 'closed-cut-transition-close');
    expect(closes, 1);

    final c = ClosedItemsEntryController();
    addTearDown(c.dispose);
    c.openCutTransition('cut-2');
    await _pump(
      tester,
      ClosedItemsEntryShell(controller: c, platform: ClosedItemsPlatform.linux),
      scroll: false,
    );
    await _tap(tester, 'closed-cut-transition-close');
    expect(c.cutTransitionOpen, isFalse);
    expect(find.byType(CutPointTransitionPanel), findsNothing);
  });

  testWidgets(
    'T3 C18 keeps local locks and appends scope to visible and copied text',
    (tester) async {
      expect(CaptionBilingualSidecarAuditStrip.permanentHonestyLocks, _locks);
      expect(CaptionBilingualSidecarAuditStrip.honestyScopeNotes, _scopeNotes);
      expect(CaptionBilingualSidecarAuditStrip.separateFeaturesNotice, _notice);
      final copied = _mockClipboard(tester);
      doc.BilingualCaptionSidecarAuditReport? latest;
      await _pump(
        tester,
        CaptionBilingualSidecarAuditStrip(
          track: _sampleBilingualTrack(),
          fontPolicy: _fullPolicy(),
          layoutRequest: _tightLayout(),
          onReportUpdated: (r) => latest = r,
        ),
      );
      _expectSeparate(tester, bilingual: true);
      for (final action in const [
        'bilingual_caption_format_vtt',
        'bilingual_caption_format_ass',
        'bilingual_caption_format_srt',
        'bilingual_caption_stack_primary_below',
        'bilingual_caption_stack_secondary_below',
        'bilingual_caption_rerun_audit_btn',
      ]) {
        await _tap(tester, action);
        _expectSeparate(tester, bilingual: true);
      }
      expect(latest, isNotNull);
      final first =
          CaptionBilingualSidecarAuditStrip.buildDeterministicBilingualAuditSummaryText(
            latest!,
          );
      final second =
          CaptionBilingualSidecarAuditStrip.buildDeterministicBilingualAuditSummaryText(
            latest!,
          );
      expect(first, second);
      _expectSummary(first, 'studio.bilingualCaptionSidecarAuditSummary.v1');
      await _tap(tester, 'bilingual_caption_copy_summary_btn');
      expect(copied, [first]);
      expect(find.byType(Switch), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.byType(Slider), findsNothing);
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets(
    'T4 C19 shows scope in idle, ready and blocked states without applying',
    (tester) async {
      expect(CaptionSidecarImportMergeStrip.permanentHonestyLocks, _locks);
      expect(CaptionSidecarImportMergeStrip.honestyScopeNotes, _scopeNotes);
      expect(CaptionSidecarImportMergeStrip.separateFeaturesNotice, _notice);
      final project = _buildProject();
      final before = jsonEncode(project.toJson());
      final copied = _mockClipboard(tester);
      var applied = 0;
      await _pump(
        tester,
        CaptionSidecarImportMergeStrip(
          document: project,
          onApplyMergePlan: (_) => applied++,
        ),
      );
      expect(find.textContaining('未生成预案'), findsOneWidget);
      _expectSeparate(tester, bilingual: false);

      final input = find.byKey(const Key('caption-merge-source-input'));
      await tester.enterText(input, _sampleCleanSrt);
      await _tap(tester, 'caption-merge-run-button');
      expect(find.textContaining('预案就绪'), findsOneWidget);
      _expectSeparate(tester, bilingual: false);

      final plan = doc.planCaptionSidecarImportMerge(
        project,
        doc.CaptionFormat.srt,
        _sampleCleanSrt,
      );
      expect(plan.ok, isTrue);
      final first =
          CaptionSidecarImportMergeStrip.buildDeterministicMergePlanSummaryText(
            plan,
          );
      final second =
          CaptionSidecarImportMergeStrip.buildDeterministicMergePlanSummaryText(
            doc.planCaptionSidecarImportMerge(
              project,
              doc.CaptionFormat.srt,
              _sampleCleanSrt,
            ),
          );
      expect(first, second);
      _expectSummary(first, 'studio.captionSidecarImportMergePlanSummary.v1');
      await _tap(tester, 'caption-merge-copy-summary-button');
      expect(copied.length, 1);
      expect(copied.single, first);

      await _tap(tester, 'caption-merge-clear-button');
      expect(find.textContaining('未生成预案'), findsOneWidget);
      expect(tester.widget<TextField>(input).controller!.text, isEmpty);
      _expectSeparate(tester, bilingual: false);

      await tester.enterText(input, _sampleSrtWithManualOverlapAndNewCue);
      await _tap(tester, 'caption-merge-mode-strictNonOverlapping');
      await _tap(tester, 'caption-merge-run-button');
      expect(find.textContaining('预案已阻断'), findsOneWidget);
      _expectSeparate(tester, bilingual: false);

      await _tap(tester, 'caption-merge-clear-button');
      expect(find.textContaining('未生成预案'), findsOneWidget);
      _expectSeparate(tester, bilingual: false);
      expect(applied, 0);
      expect(jsonEncode(project.toJson()), before);
    },
  );

  for (final syncLock in const [false, true]) {
    testWidgets('T5 mixer honesty and video mute preserve syncLock=$syncLock', (
      tester,
    ) async {
      final session = _session();
      session.professional.setTrackSyncLock('V1', syncLock: syncLock);
      final copied = _mockClipboard(tester);
      final before = session.undoDepth;
      await _pump(
        tester,
        AnimatedBuilder(
          animation: session,
          builder: (_, _) =>
              AudioMixerKeyframesStrip(controller: session.professional),
        ),
      );
      expect(session.undoDepth, before);
      _expectAudio(tester);

      expect(AudioMixerKeyframesStrip.permanentHonestyLocks, const <String>[
        'defaultExportUsesLimiter == false',
        'v024OfficialGateFlipped == false',
        'i060Claimed == false',
        'i023Closed == false',
        'physicalPresentationVerified == false',
      ]);

      bool muted() => session.tracks.firstWhere((t) => t.id == 'V1').muted;
      bool lockedSync() =>
          session.tracks.firstWhere((t) => t.id == 'V1').syncLock;
      expect(muted(), isFalse);
      expect(lockedSync(), syncLock);

      final mute = find.byKey(AudioMixerKeyframesStrip.muteKey('V1'));
      await tester.ensureVisible(mute);
      await tester.tap(mute);
      await tester.pumpAndSettle();
      expect(muted(), isTrue);
      expect(lockedSync(), syncLock);
      expect(session.undoDepth, before + 1);

      session.undo();
      await tester.pumpAndSettle();
      expect(muted(), isFalse);
      expect(lockedSync(), syncLock);
      _expectAudio(tester);

      final copy = find.byKey(AudioMixerKeyframesStrip.copySummaryKey);
      await tester.ensureVisible(copy);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, isNotEmpty);
      expect(
        copied.last,
        contains('syncLockUntouched=true; sixPlatformVerified=false'),
      );
    });
  }

  for (final size in const [Size(390, 844), Size(844, 390)]) {
    testWidgets(
      'T6 aligned honesty strips have no overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (tester) async {
        final session = _session();
        final depth = session.undoDepth;
        final cases = <String, Widget>{
          'closed-keyframes-honesty': const KeyframesHonestyNote(),
          'closed-cut-no-conflict-note': CutPointTransitionPanel(
            platform: ClosedItemsPlatform.android,
            cutId: 'cut-1',
            onClose: () {},
          ),
          'bilingual_caption_separate_features_note':
              CaptionBilingualSidecarAuditStrip(
                track: _sampleBilingualTrack(),
                fontPolicy: _fullPolicy(),
                layoutRequest: _tightLayout(),
              ),
          'caption-merge-separate-features-note':
              CaptionSidecarImportMergeStrip(
                document: _buildProject(),
                initialText: _sampleCleanSrt,
              ),
          'audio-mixer-honesty-note': AudioMixerKeyframesStrip(
            controller: session.professional,
          ),
        };
        final errors = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          errors.add(details.exceptionAsString());
          previous?.call(details);
        };
        try {
          for (final entry in cases.entries) {
            await _pump(tester, entry.value, size: size);
            final note = find.byKey(Key(entry.key));
            expect(note, findsOneWidget, reason: entry.key);
            await tester.ensureVisible(note);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: entry.key);
            final rect = tester.getRect(note);
            expect(rect.left, greaterThanOrEqualTo(0), reason: entry.key);
            expect(
              rect.right,
              lessThanOrEqualTo(size.width + 0.01),
              reason: entry.key,
            );
          }
        } finally {
          FlutterError.onError = previous;
        }
        expect(errors, isEmpty);
        expect(session.undoDepth, depth);
      },
    );
  }

  testWidgets(
    'T6 auto-close notices and ordinary move modes remain unchanged',
    (tester) async {
      final selected = <String>[];
      await _pump(
        tester,
        Column(
          children: [
            const AutoCloseHonestyTile(),
            MoveModeHonestyPanel(
              platform: ClosedItemsPlatform.linux,
              selectedMode: 'reject',
              onModeSelected: selected.add,
            ),
          ],
        ),
      );
      for (final type in <Type>[AutoCloseHonestyTile, MoveModeHonestyPanel]) {
        final parent = find.byType(type);
        final tile = find.descendant(
          of: parent,
          matching: find.byKey(const Key('closed-move-mode-auto-close')),
        );
        expect(tile, findsOneWidget);
        expect(tester.widget<ListTile>(tile).enabled, isFalse);
        expect(tester.widget<ListTile>(tile).onTap, isNull);
        expect(
          find.descendant(
            of: parent,
            matching: find.text('AUTO_CLOSE_NOT_INVENTED'),
          ),
          findsOneWidget,
        );
        await tester.tap(tile, warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(selected, isEmpty);
      final panel = find.byType(MoveModeHonestyPanel);
      expect(_buttonsIn(panel), findsNWidgets(3));
      for (final mode in const ['reject', 'overwrite', 'insert']) {
        await _tap(tester, 'closed-move-mode-$mode');
      }
      expect(selected, ['reject', 'overwrite', 'insert']);
      expect(
        find.textContaining('普通移动仍是 reject / overwrite / insert'),
        findsOneWidget,
      );
    },
  );
}
