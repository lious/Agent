import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

var _seq = 2400;

ProjectDocument _baseProject() => src.linked().$1;

ProjectDocument _apply(ProjectDocument d, EditOperation op) => applyEdit(
  d,
  op,
  newId: () => 'id-${_seq++}',
  nextVersion: (_) => '${_seq++}',
);

ProjectDocument _docWithCues(List<CaptionCue> cues) =>
    _apply(_baseProject(), SetCaptions(CaptionStore(cues)));

AssFontLayoutPolicy _fullCoveragePolicy({
  String requested = 'DejaVu Sans',
  List<String> fallbacks = const <String>[],
  Set<String>? available,
}) {
  const allScripts = <String>{'Latn', 'Han', 'Arab', 'Hebr', 'Zsye'};
  final avail = available ?? <String>{requested, ...fallbacks};
  return AssFontLayoutPolicy(
    requestedFontFamily: requested,
    fallbackFontFamilies: fallbacks,
    availableFontFamilies: avail,
    scriptCoverage: <String, Set<String>>{
      for (final f in avail) f: allScripts,
    },
  );
}

void main() {
  group('Batch 8: caption sidecar roundtrip fidelity audit', () {
    test(
      'T1: integer-ms SRT/VTT clean cues roundtrip lossless vs 29.97fps non-integer frame drift',
      () {
        final cleanDoc = _docWithCues([
          CaptionCue(
            'cue-clean-1',
            TimeRange(Q.of(1, 2), Q.of(3, 2)), // 0.500s -> 2.000s
            'Hello 🌍\nمرحبا שלום',
          ),
        ]);

        for (final format in [CaptionFormat.srt, CaptionFormat.vtt]) {
          final report = auditCaptionSidecarRoundtrip(cleanDoc, format);
          expect(report.ready, isTrue);
          expect(report.blockingIssues, isEmpty);
          expect(report.sourceCueCount, 1);
          expect(report.roundtrippedCueCount, 1);
          expect(report.exactTextMatch, isTrue);
          expect(report.exactTimingMatch, isTrue);
          expect(report.lossless, isTrue);
          expect(report.maxStartDriftMs, 0.0);
          expect(report.maxEndDriftMs, 0.0);
          expect(report.quantizedCueIds, isEmpty);
          expect(report.exportWarnings, isEmpty);
          expect(report.importWarnings, isEmpty);
          expect(report.cueDiffs, hasLength(1));
          expect(report.cueDiffs.single.cueId, 'cue-clean-1');
          expect(report.cueDiffs.single.textExact, isTrue);
          expect(report.cueDiffs.single.timingExact, isTrue);
        }

        // 29.97fps: 1 frame = 1001/30000 s (~33.3666...ms), 37 frames = 37037/30000 s
        final ntscStart = Q.of(1001, 30000);
        final ntscDuration = Q.of(37 * 1001, 30000);
        final ntscDoc = _docWithCues([
          CaptionCue(
            'cue-ntsc-1',
            TimeRange(ntscStart, ntscDuration),
            'Frame 29.97 🎬\nשלום עולם',
          ),
        ]);

        for (final format in [CaptionFormat.srt, CaptionFormat.vtt]) {
          final report = auditCaptionSidecarRoundtrip(ntscDoc, format);
          expect(report.ready, isTrue);
          expect(report.exactTextMatch, isTrue);
          expect(report.exactTimingMatch, isFalse);
          expect(report.lossless, isFalse);
          expect(report.quantizedCueIds, ['cue-ntsc-1']);
          expect(report.maxStartDriftMs, greaterThan(0.0));
          expect(report.maxStartDriftMs, lessThanOrEqualTo(1.0));
          expect(report.maxEndDriftMs, lessThanOrEqualTo(1.0));
        }

        final assReport = auditCaptionSidecarRoundtrip(
          ntscDoc,
          CaptionFormat.ass,
          fontPolicy: _fullCoveragePolicy(),
        );
        expect(assReport.ready, isTrue);
        expect(assReport.exactTextMatch, isTrue);
        expect(assReport.exactTimingMatch, isFalse);
        expect(assReport.lossless, isFalse);
        expect(assReport.quantizedCueIds, ['cue-ntsc-1']);
        expect(assReport.maxStartDriftMs, greaterThan(0.0));
        expect(assReport.maxStartDriftMs, lessThanOrEqualTo(10.0));
        expect(assReport.maxEndDriftMs, lessThanOrEqualTo(10.0));
      },
    );

    test(
      'T2: styled/animated ASS & SRT/VTT disclose lossy warnings honestly with deterministic toJson()',
      () {
        var doc = _docWithCues([
          CaptionCue(
            'cue-motion-1',
            TimeRange(Q.of(1), Q.of(2)),
            r'Keep {braces} & \slash' '\nLine 2',
          ),
        ]);
        doc = _apply(
          doc,
          SetCaptionMotion(
            captionId: 'cue-motion-1',
            spec: CaptionMotionSpec(
              enter: CaptionMotionEnter(preset: 'bounceIn', durationMs: 300),
            ),
          ),
        );

        final fallbackPolicy = _fullCoveragePolicy(
          requested: 'MissingPrimary',
          fallbacks: const ['DejaVu Sans'],
          available: const {'DejaVu Sans'},
        );

        final assReport = auditCaptionSidecarRoundtrip(
          doc,
          CaptionFormat.ass,
          fontPolicy: fallbackPolicy,
        );
        expect(assReport.ready, isTrue);
        expect(assReport.exactTextMatch, isTrue);
        expect(assReport.lossless, isFalse);
        expect(
          assReport.exportWarnings.any(
            (w) => w.startsWith('ASS_FONT_SUBSTITUTED:'),
          ),
          isTrue,
        );
        expect(assReport.importWarnings, isNotEmpty);
        expect(assReport.warningDescriptions, isNotEmpty);

        final srtReport = auditCaptionSidecarRoundtrip(
          doc,
          CaptionFormat.srt,
          fontPolicy: fallbackPolicy,
        );
        expect(srtReport.ready, isTrue);
        expect(srtReport.exactTextMatch, isTrue);
        expect(srtReport.exactTimingMatch, isTrue);
        expect(srtReport.lossless, isFalse);
        expect(
          srtReport.exportWarnings.any(
            (w) => w.startsWith('CAPTION_MOTION_DROPPED_FOR_FORMAT:'),
          ),
          isTrue,
        );
        expect(srtReport.warningDescriptions, isNotEmpty);

        final assReport2 = auditCaptionSidecarRoundtrip(
          doc,
          CaptionFormat.ass,
          fontPolicy: fallbackPolicy,
        );
        expect(jsonEncode(assReport.toJson()), jsonEncode(assReport2.toJson()));
        expect(assReport.toJson()['schema'], 'studio.captionRoundtripAudit.v1');
      },
    );

    test(
      'T3: fail-closed blocking passthrough for missing AssFontLayoutPolicy and CAPTION_OVERLAP',
      () {
        final cleanDoc = _docWithCues([
          CaptionCue('cue-1', TimeRange(Q.of(0), Q.of(1)), 'Hello'),
        ]);

        final missingPolicyReport = auditCaptionSidecarRoundtrip(
          cleanDoc,
          CaptionFormat.ass,
        );
        expect(missingPolicyReport.ready, isFalse);
        expect(missingPolicyReport.lossless, isFalse);
        expect(
          missingPolicyReport.blockingIssues.any(
            (i) => i.code == 'ASS_EXPORT_FONT_POLICY_REQUIRED',
          ),
          isTrue,
        );
        expect(missingPolicyReport.roundtrippedCueCount, 0);
        expect(missingPolicyReport.cueDiffs, isEmpty);

        final docJson = cleanDoc.toJson();
        final capTrackId =
            ((docJson['captions'] as List).first as Map)['trackId'] as String;
        docJson['captions'] = [
          CaptionCue('ov-a', TimeRange(Q.of(0), Q.of(2)), 'First')
              .toProjectJson(capTrackId),
          CaptionCue('ov-b', TimeRange(Q.of(1), Q.of(2)), 'Overlap')
              .toProjectJson(capTrackId),
        ];
        final overlapDoc = ProjectDocument.fromJson(docJson);
        for (final format in CaptionFormat.values) {
          final report = auditCaptionSidecarRoundtrip(
            overlapDoc,
            format,
            fontPolicy: _fullCoveragePolicy(),
          );
          expect(report.ready, isFalse);
          expect(report.lossless, isFalse);
          expect(
            report.blockingIssues.any((i) => i.code == 'CAPTION_OVERLAP'),
            isTrue,
          );
        }
      },
    );
  });
}
