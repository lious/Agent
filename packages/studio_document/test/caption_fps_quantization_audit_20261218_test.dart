import 'dart:convert';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  group('CaptionFpsQuantizationAudit (Batch 12 TDD)', () {
    test(
      'T1: 29.97fps and 23.976fps quantization audit across SRT/VTT/ASS computes exact microsecond drift, format isolation, and deterministic JSON',
      () {
        // Frame boundaries at 29.97fps (30000/1001):
        // frame 1 = 33367 us, frame 31 = 1034367 us, frame 60 = 2002000 us
        const cues = [
          CaptionTimingCueInput(
            cueId: 'c1',
            startUs: 33367,
            endUs: 1034367,
          ),
          CaptionTimingCueInput(
            cueId: 'c2',
            startUs: 1067733,
            endUs: 2002000,
          ),
        ];

        final looseReport1 = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps2997,
          cues: cues,
          formats: const [
            CaptionFormat.ass,
            CaptionFormat.srt,
            CaptionFormat.vtt,
          ],
          maxAllowedDriftUs: 5000,
        );
        final looseReport2 = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps2997,
          cues: cues,
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          maxAllowedDriftUs: 5000,
        );

        expect(looseReport1.schema, 'studio.captionFpsQuantizationAudit.v1');
        expect(looseReport1.isNonIntegerFrameRate, isTrue);
        expect(looseReport1.neverBurnsInCaptions, isTrue);
        expect(looseReport1.arbitraryAssLosslessClaimed, isFalse);
        expect(looseReport1.verifiedOnLinuxOnly, isTrue);
        expect(
          jsonEncode(looseReport1.toJson()),
          equals(jsonEncode(looseReport2.toJson())),
        );
        expect(
          looseReport1.formats.map((f) => f.format).toList(),
          equals([CaptionFormat.srt, CaptionFormat.vtt, CaptionFormat.ass]),
        );

        final srtLoose = looseReport1.formats[0];
        final vttLoose = looseReport1.formats[1];
        final assLoose = looseReport1.formats[2];
        expect(srtLoose.quantumUs, 1000);
        expect(vttLoose.quantumUs, 1000);
        expect(assLoose.quantumUs, 10000);
        expect(srtLoose.ready, isTrue);
        expect(vttLoose.ready, isTrue);
        expect(assLoose.ready, isTrue);
        expect(srtLoose.maxStartDriftUs, lessThanOrEqualTo(500));
        expect(assLoose.maxStartDriftUs, lessThanOrEqualTo(5000));
        expect(srtLoose.zeroDriftExact, isFalse);
        expect(assLoose.zeroDriftExact, isFalse);

        // Tighten budget to 1000us: only ASS exceeds budget; SRT/VTT stay ready
        final tightReport = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps23976,
          cues: cues,
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          maxAllowedDriftUs: 1000,
        );
        expect(tightReport.formats[0].ready, isTrue);
        expect(tightReport.formats[1].ready, isTrue);
        final assTight = tightReport.formats[2];
        expect(assTight.ready, isFalse);
        expect(assTight.budgetExceededCueIds, contains('c1'));
        expect(
          assTight.blockingIssues,
          contains('CAPTION_QUANTIZATION_DRIFT_BUDGET_EXCEEDED:c1'),
        );
      },
    );

    test(
      'T2: detects collapsed short cues and ASS centisecond quantization-induced overlaps fail-closed while SRT/VTT stay ready',
      () {
        const cues = [
          // 4ms cue: rounds to [10000, 10000] in ASS (10ms) -> collapsed!
          CaptionTimingCueInput(
            cueId: 'tiny',
            startUs: 8000,
            endUs: 12000,
          ),
          // Adjacent non-overlapping cues in us:
          // prev ends at 1006000 -> ASS rounds up to 1010000
          // next starts at 1006000 -> ASS rounds up to 1010000 (ok),
          // whereas prev ends at 1007000 -> 1010000 and next starts at 1004000?
          // Wait: non-overlapping means prev.endUs <= next.startUs:
          // If prev ends at 1006000 (rounds to 1010000) and next starts at 1006000 (rounds to 1010000),
          // use custom pair where truncation vs rounding or half-up creates overlap?
          // Even simpler: with round-half-away-from-zero, quantization is monotonic, EXCEPT
          // if input has prev.endUs == 1005000 (rounds to 1010000) and next.startUs == 1005000 (rounds to 1010000),
          // they touch without overlap; to test induced overlap when a cue collapses or when
          // ASS uses floor for start and ceil/round for end, wait: let's test BOTH collapsed cue
          // and explicit non-overlapping cues where prev=[1000000, 1006000] and next=[1006000, 1014000]
          // vs a cue whose start/end round into overlap under asymmetric/nearest quantization:
          // Specifically, in ASS standard centisecond formatting (floor(us/10000) for start or nearest),
          // if prev=[2000000, 2006000] (rounded end 2010000) and next=[2006000, 2020000] (floored start 2000000) -> overlap!
          CaptionTimingCueInput(
            cueId: 'a',
            startUs: 2000000,
            endUs: 2006000,
          ),
          CaptionTimingCueInput(
            cueId: 'b',
            startUs: 2006000,
            endUs: 2020000,
          ),
        ];

        final report = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps2997,
          cues: cues,
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          maxAllowedDriftUs: 10000,
        );

        final srt = report.formats[0];
        final vtt = report.formats[1];
        final ass = report.formats[2];

        expect(srt.ready, isTrue);
        expect(vtt.ready, isTrue);
        expect(ass.ready, isFalse);
        expect(ass.collapsedCueIds, contains('tiny'));
        expect(
          ass.blockingIssues,
          contains('CAPTION_QUANTIZATION_COLLAPSED_CUE:tiny'),
        );
        final overlapReport = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps2997,
          cues: const [
            CaptionTimingCueInput(cueId: 'a', startUs: 2000000, endUs: 2006000),
            CaptionTimingCueInput(cueId: 'b', startUs: 2006000, endUs: 2020000),
          ],
          formats: const [
            CaptionFormat.srt,
            CaptionFormat.vtt,
            CaptionFormat.ass,
          ],
          maxAllowedDriftUs: 10000,
          mode: CaptionQuantizationMode.floorStartCeilEnd,
        );
        expect(overlapReport.formats[0].ready, isTrue);
        expect(overlapReport.formats[1].ready, isTrue);
        final assOverlap = overlapReport.formats[2];
        expect(assOverlap.ready, isFalse);
        expect(assOverlap.inducedOverlapPairs, contains('a->b'));
        expect(
          assOverlap.blockingIssues,
          contains('CAPTION_QUANTIZATION_INDUCED_OVERLAP:a->b'),
        );
      },
    );

    test(
      'T3: fail-closed parameter validation matrix rejects invalid frame rates, empty formats, negative budget, duplicate/blank cueIds, and bad ranges',
      () {
        expect(
          () => CaptionRationalFrameRate(numerator: 0, denominator: 1001),
          throwsArgumentError,
        );
        expect(
          () => CaptionRationalFrameRate(numerator: 30000, denominator: 0),
          throwsArgumentError,
        );
        expect(
          () => auditCaptionFpsQuantization(
            frameRate: CaptionRationalFrameRate.fps2997,
            cues: const [],
            formats: const [],
          ),
          throwsArgumentError,
        );
        expect(
          () => auditCaptionFpsQuantization(
            frameRate: CaptionRationalFrameRate.fps2997,
            cues: const [],
            formats: const [CaptionFormat.srt],
            maxAllowedDriftUs: -1,
          ),
          throwsArgumentError,
        );
        expect(
          () => auditCaptionFpsQuantization(
            frameRate: CaptionRationalFrameRate.fps2997,
            cues: const [
              CaptionTimingCueInput(cueId: '   ', startUs: 0, endUs: 100000),
            ],
            formats: const [CaptionFormat.srt],
          ),
          throwsArgumentError,
        );
        expect(
          () => auditCaptionFpsQuantization(
            frameRate: CaptionRationalFrameRate.fps2997,
            cues: const [
              CaptionTimingCueInput(cueId: 'dup', startUs: 0, endUs: 100000),
              CaptionTimingCueInput(
                cueId: 'dup',
                startUs: 100000,
                endUs: 200000,
              ),
            ],
            formats: const [CaptionFormat.srt],
          ),
          throwsArgumentError,
        );
        expect(
          () => auditCaptionFpsQuantization(
            frameRate: CaptionRationalFrameRate.fps2997,
            cues: const [
              CaptionTimingCueInput(cueId: 'bad', startUs: 50000, endUs: 50000),
            ],
            formats: const [CaptionFormat.srt],
          ),
          throwsArgumentError,
        );

        // Exact integer-aligned cues at 24fps have zeroDriftExact == true
        final exactReport = auditCaptionFpsQuantization(
          frameRate: CaptionRationalFrameRate.fps24,
          cues: const [
            CaptionTimingCueInput(cueId: 'ok', startUs: 0, endUs: 1000000),
          ],
          formats: const [CaptionFormat.ass],
          maxAllowedDriftUs: 0,
        );
        expect(exactReport.isNonIntegerFrameRate, isFalse);
        expect(exactReport.neverBurnsInCaptions, isTrue);
        expect(exactReport.arbitraryAssLosslessClaimed, isFalse);
        expect(exactReport.verifiedOnLinuxOnly, isTrue);
        expect(exactReport.formats.single.ready, isTrue);
        expect(exactReport.formats.single.zeroDriftExact, isTrue);
      },
    );
  });
}
