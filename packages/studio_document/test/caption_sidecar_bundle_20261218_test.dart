import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

var _seq = 1200;

ProjectDocument _baseProject() => src.linked().$1;

ProjectDocument _apply(ProjectDocument d, EditOperation op) => applyEdit(
  d,
  op,
  newId: () => 'id-${_seq++}',
  nextVersion: (_) => '${_seq++}',
);

ProjectDocument _docWithCues(List<CaptionCue> cues) =>
    _apply(_baseProject(), SetCaptions(CaptionStore(cues)));

void main() {
  group('Batch 7: auditAssFontFallbackCoverage & exportCaptionSidecarBundle', () {
    test(
      'T1: ASS font fallback & multi-script coverage audit (CJK + RTL + Emoji)',
      () {
        final cues = [
          CaptionCue(
            'c1',
            TimeRange(Q.of(0, 1), Q.of(2, 1)),
            '你好 مرحبا 🎬',
          ),
        ];
        final doc = _docWithCues(cues);

        // 1) Missing fontPolicy -> non-throwing fail-closed
        final missingPolicy = auditAssFontFallbackCoverage(doc);
        expect(missingPolicy.ready, isFalse);
        expect(missingPolicy.blockingCode, 'ASS_EXPORT_FONT_POLICY_REQUIRED');
        expect(missingPolicy.blockingDescription, isNotEmpty);
        expect(missingPolicy.resolvedFamily, isNull);
        expect(missingPolicy.fallbackUsed, isFalse);
        expect(
          missingPolicy.detectedScripts,
          containsAll(['Han', 'Arab', 'Zsye']),
        );
        expect(
          missingPolicy.missingScripts,
          equals(missingPolicy.detectedScripts),
        );
        expect(missingPolicy.hasRtl, isTrue);
        expect(missingPolicy.hasEmoji, isTrue);

        // 2) Primary unavailable -> safe fallback with Chinese warnings
        final fallbackPolicy = AssFontLayoutPolicy(
          requestedFontFamily: 'MissingBrandFont',
          availableFontFamilies: {'NotoFull'},
          fallbackFontFamilies: ['NotoFull'],
          scriptCoverage: {
            'NotoFull': {'Han', 'Arab', 'Zsye', 'Latn'},
          },
        );
        final fallbackAudit = auditAssFontFallbackCoverage(
          doc,
          fontPolicy: fallbackPolicy,
        );
        expect(fallbackAudit.ready, isTrue);
        expect(fallbackAudit.blockingCode, isNull);
        expect(fallbackAudit.requestedFamily, 'MissingBrandFont');
        expect(fallbackAudit.resolvedFamily, 'NotoFull');
        expect(fallbackAudit.fallbackUsed, isTrue);
        expect(fallbackAudit.missingScripts, isEmpty);
        expect(
          fallbackAudit.warnings,
          contains('ASS_FONT_SUBSTITUTED:MissingBrandFont->NotoFull'),
        );
        expect(fallbackAudit.warningDescriptions, isNotEmpty);
        expect(fallbackAudit.toJson()['schema'], 'studio.assFontAudit.v1');

        // 3) Insufficient script coverage -> non-throwing fail-closed
        final partialPolicy = AssFontLayoutPolicy(
          requestedFontFamily: 'NotoCJKOnly',
          availableFontFamilies: {'NotoCJKOnly'},
          scriptCoverage: {
            'NotoCJKOnly': {'Han', 'Latn'},
          },
        );
        final coverageAudit = auditAssFontFallbackCoverage(
          doc,
          fontPolicy: partialPolicy,
        );
        expect(coverageAudit.ready, isFalse);
        expect(coverageAudit.blockingCode, 'ASS_FONT_COVERAGE_UNAVAILABLE');
        expect(coverageAudit.resolvedFamily, isNull);
        expect(coverageAudit.missingScripts, containsAll(['Arab', 'Zsye']));
        expect(coverageAudit.missingScripts, isNot(contains('Han')));
      },
    );

    test(
      'T2: SRT + WebVTT + ASS full bundle export with deterministic manifest',
      () {
        final cue = CaptionCue(
          'c1',
          TimeRange(Q.of(1001, 30000), Q.of(2, 1)),
          '第一行\n你好 مرحبا 🎬',
        );
        var doc = _docWithCues([cue]);
        doc = _apply(
          doc,
          SetCaptionMotion(
            captionId: 'c1',
            spec: CaptionMotionSpec(
              enter: CaptionMotionEnter(preset: 'bounceIn', durationMs: 300),
            ),
          ),
        );

        final policy = AssFontLayoutPolicy(
          requestedFontFamily: 'NotoFull',
          availableFontFamilies: {'NotoFull'},
          scriptCoverage: {
            'NotoFull': {'Han', 'Arab', 'Zsye', 'Latn'},
          },
        );

        final first = exportCaptionSidecarBundle(
          doc,
          {CaptionFormat.vtt, CaptionFormat.ass, CaptionFormat.srt},
          fontPolicy: policy,
          includeMotion: true,
        );
        final second = exportCaptionSidecarBundle(
          doc,
          {CaptionFormat.srt, CaptionFormat.ass, CaptionFormat.vtt},
          fontPolicy: policy,
          includeMotion: true,
        );

        expect(first.allReady, isTrue);
        expect(first.blockingFormats, isEmpty);
        expect(
          first.requestedFormats,
          [CaptionFormat.ass, CaptionFormat.srt, CaptionFormat.vtt],
        );
        expect(first.assFontAudit, isNotNull);
        expect(first.assFontAudit!.ready, isTrue);
        expect(first.assFontAudit!.fallbackUsed, isFalse);

        for (final fmt in [
          CaptionFormat.ass,
          CaptionFormat.srt,
          CaptionFormat.vtt,
        ]) {
          final entry = first.entries[fmt]!;
          expect(entry.preflight.exportReady, isTrue);
          expect(entry.export, isNotNull);
          expect(entry.export!.text, isNotEmpty);
        }

        expect(
          first.entries[CaptionFormat.srt]!.export!.warnings,
          containsAll([
            'CAPTION_MOTION_DROPPED_FOR_FORMAT:srt:c1',
            'CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:srt',
          ]),
        );
        expect(
          first.entries[CaptionFormat.vtt]!.export!.warnings,
          containsAll([
            'CAPTION_MOTION_DROPPED_FOR_FORMAT:vtt:c1',
            'CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:vtt',
          ]),
        );
        expect(
          first.entries[CaptionFormat.ass]!.export!.text,
          allOf(
            contains('Style: Default,NotoFull'),
            contains(r'第一行\N你好 مرحبا 🎬'),
          ),
        );

        // Deterministic manifest across input set orderings
        expect(jsonEncode(first.toJson()), equals(jsonEncode(second.toJson())));
        expect(
          first.toJson()['schema'],
          'studio.captionSidecarBundle.v1',
        );
      },
    );

    test(
      'T3: partial blocking isolation and fail-closed red lines',
      () {
        final doc = _docWithCues([
          CaptionCue('c1', TimeRange(Q.of(0, 1), Q.of(2, 1)), '你好世界'),
        ]);

        // 1) Empty formats -> fail-closed StudioException
        expect(
          () => exportCaptionSidecarBundle(doc, <CaptionFormat>{}),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'CAPTION_BUNDLE_FORMATS_EMPTY',
            ),
          ),
        );

        // 2) No fontPolicy -> SRT & VTT succeed, ASS blocked and isolated
        final partial = exportCaptionSidecarBundle(
          doc,
          {CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass},
        );
        expect(partial.allReady, isFalse);
        expect(partial.blockingFormats, [CaptionFormat.ass]);
        expect(partial.entries[CaptionFormat.srt]!.export, isNotNull);
        expect(partial.entries[CaptionFormat.vtt]!.export, isNotNull);
        expect(partial.entries[CaptionFormat.ass]!.export, isNull);
        expect(partial.assFontAudit, isNotNull);
        expect(partial.assFontAudit!.ready, isFalse);
        expect(
          partial.assFontAudit!.blockingCode,
          'ASS_EXPORT_FONT_POLICY_REQUIRED',
        );

        // 3) Overlapping captions in raw document -> all formats fail-closed
        final docJson = doc.toJson();
        final capTrackId = ((docJson['captions'] as List).first as Map)['trackId'] as String;
        docJson['captions'] = [
          CaptionCue('ov1', TimeRange(Q.of(0, 1), Q.of(2, 1)), 'First')
              .toProjectJson(capTrackId),
          CaptionCue('ov2', TimeRange(Q.of(1, 1), Q.of(1, 1)), 'Second')
              .toProjectJson(capTrackId),
        ];
        final overlapDoc = ProjectDocument.fromJson(docJson);
        final policy = AssFontLayoutPolicy(
          requestedFontFamily: 'NotoSans',
          availableFontFamilies: {'NotoSans'},
        );
        final blocked = exportCaptionSidecarBundle(
          overlapDoc,
          {CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass},
          fontPolicy: policy,
        );
        expect(blocked.allReady, isFalse);
        expect(
          blocked.blockingFormats,
          [CaptionFormat.ass, CaptionFormat.srt, CaptionFormat.vtt],
        );
        for (final fmt in blocked.requestedFormats) {
          expect(blocked.entries[fmt]!.export, isNull);
          expect(
            blocked.entries[fmt]!.preflight.blockingIssues.map((i) => i.code),
            contains('CAPTION_OVERLAP'),
          );
        }
      },
    );
  });
}
