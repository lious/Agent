import 'dart:convert';
import 'dart:math';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  group('MasterQcProfile builtins', () {
    test('exposes three delivery presets with distinct budgets', () {
      expect(MasterQcProfile.builtInProfiles, [
        MasterQcProfile.youtube4kWeb,
        MasterQcProfile.shortVerticalSocial,
        MasterQcProfile.broadcastEbuR128,
      ]);
      expect(
        MasterQcProfile.byId('youtube_4k_web'),
        MasterQcProfile.youtube4kWeb,
      );
      expect(
        MasterQcProfile.byId('short_vertical_social'),
        MasterQcProfile.shortVerticalSocial,
      );
      expect(
        MasterQcProfile.byId('broadcast_ebu_r128'),
        MasterQcProfile.broadcastEbuR128,
      );

      final youtube = MasterQcProfile.youtube4kWeb;
      expect(youtube.profileId, 'youtube_4k_web');
      expect(youtube.displayName, 'YouTube 4K Web');
      expect(youtube.targetLoudnessLufs, -14.0);
      expect(youtube.loudnessToleranceLu, 1.5);
      expect(youtube.warningLoudnessToleranceLu, 1.0);
      expect(youtube.maxTruePeakDbtp, -1.0);
      expect(youtube.maxAvSyncDriftMs, 45);
      expect(youtube.warningAvSyncDriftMs, 25);
      expect(youtube.maxBlackFrameDurationMs, 2000);
      expect(youtube.warningBlackFrameDurationMs, 1000);
      expect(youtube.maxFreezeFrameDurationMs, 3000);
      expect(youtube.subtitleSafeArea.left, 0.05);
      expect(youtube.subtitleSafeArea.top, 0.05);

      final social = MasterQcProfile.shortVerticalSocial;
      expect(social.targetLoudnessLufs, -14.0);
      expect(social.loudnessToleranceLu, 2.0);
      expect(social.maxTruePeakDbtp, -1.0);
      expect(
        social.maxBlackFrameDurationMs,
        lessThan(youtube.maxBlackFrameDurationMs),
      );
      expect(
        social.maxFreezeFrameDurationMs,
        lessThan(youtube.maxFreezeFrameDurationMs),
      );
      expect(
        social.subtitleSafeArea.top,
        greaterThan(youtube.subtitleSafeArea.top),
      );
      expect(
        social.subtitleSafeArea.bottom,
        greaterThan(youtube.subtitleSafeArea.bottom),
      );

      final broadcast = MasterQcProfile.broadcastEbuR128;
      expect(broadcast.targetLoudnessLufs, -23.0);
      expect(broadcast.loudnessToleranceLu, 1.0);
      expect(broadcast.warningLoudnessToleranceLu, 0.5);
      expect(broadcast.maxTruePeakDbtp, -1.0);
      expect(broadcast.maxAvSyncDriftMs, 25);
      expect(broadcast.maxAvSyncDriftMs, lessThan(youtube.maxAvSyncDriftMs));
      expect(broadcast.subtitleSafeArea.left, 0.10);
      expect(broadcast.subtitleSafeArea.top, 0.10);
    });

    test('byId rejects unknown or blank identifiers', () {
      expect(
        () => MasterQcProfile.byId('netflix_imf'),
        throwsA(isA<ArgumentError>()),
      );
      expect(() => MasterQcProfile.byId('  '), throwsA(isA<ArgumentError>()));
    });

    test('custom profiles reject inverted or illegal thresholds', () {
      expect(
        () => _customProfile(warningBlackFrameDurationMs: 3000),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(warningFreezeFrameDurationMs: 4000),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(warningAvSyncDriftMs: 80),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(warningLoudnessToleranceLu: 3.0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(warningTruePeakDbtp: 0.0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(blackLumaThreshold: 1.5),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(freezeMotionThreshold: -0.1),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(maxBlackFrameDurationMs: -1),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(profileId: ' '),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => MasterQcSubtitleSafeArea(
          left: 0.6,
          right: 0.1,
          top: 0.1,
          bottom: 0.1,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => MasterQcSubtitleSafeArea(
          left: 0.6,
          right: 0.6,
          top: 0.1,
          bottom: 0.1,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => MasterQcSubtitleSafeArea(
          left: 0.1,
          right: 0.1,
          top: 0.1,
          bottom: 0.1,
          overflowTolerance: -0.01,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(targetLoudnessLufs: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customProfile(targetLoudnessLufs: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('folds -0.0 and round-trips canonical JSON with sorted keys', () {
      final profile = _customProfile(warningAvSyncDriftMs: -0.0);
      expect(profile.warningAvSyncDriftMs, 0.0);
      expect(profile.warningAvSyncDriftMs.isNegative, isFalse);
      _expectCanonicalRoundTrip(
        profile.toCanonicalJsonString(),
        MasterQcProfile.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      expect(MasterQcProfile.fromJson(profile.toJson()), profile);
      expect(
        jsonDecode(profile.toCanonicalJsonString()),
        profile.toCanonicalJson(),
      );
      _expectLexicographicKeys(profile.toCanonicalJson());
      for (final builtIn in MasterQcProfile.builtInProfiles) {
        _expectCanonicalRoundTrip(
          builtIn.toCanonicalJsonString(),
          MasterQcProfile.fromJson,
          (value) => value.toCanonicalJsonString(),
        );
        expect(MasterQcProfile.fromJson(builtIn.toJson()), builtIn);
      }
    });
  });

  group('MasterQcAnalyzer detectors', () {
    const analyzer = MasterQcAnalyzer();

    test('passes a clean master and records short head/tail black as info', () {
      final input = _probe(
        lumaSamples: [
          ..._constantLuma(startMs: 0, endMs: 320, luma: 0.0, stepMs: 40),
          ..._constantLuma(startMs: 360, endMs: 9600, luma: 0.4, stepMs: 40),
          ..._constantLuma(startMs: 9640, endMs: 9960, luma: 0.0, stepMs: 40),
        ],
        avSyncSamples: [AvSyncDriftSample(timestampMs: 2000, offsetMs: 8)],
        integratedLoudnessLufs: -14.0,
        audioSegments: [
          AudioLoudnessSegment(startMs: 0, endMs: 10000, truePeakDbtp: -2.0),
        ],
        subtitleCues: [_safeCue()],
      );
      final report = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: input,
      );
      expect(report.verdict, MasterQcVerdict.pass);
      expect(report.blockerCount, 0);
      expect(report.warningCount, 0);
      expect(report.infoCount, 2);
      expect(
        report.issues.every(
          (issue) =>
              issue.category == MasterQcIssueCategory.blackFrame &&
              issue.severity == MasterQcSeverity.info &&
              issue.code == MasterQcIssueCode.blackFrameHeadTail,
        ),
        isTrue,
      );
      expect(report.issues.first.timecode, '00:00:00:00');
    });

    test('grades mid-program black as warning then blocker by duration', () {
      final warningInput = _probe(
        blackSegments: [VideoSegmentProbe(startMs: 2000, endMs: 3400)],
      );
      final warningReport = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: warningInput,
      );
      expect(warningReport.verdict, MasterQcVerdict.warn);
      expect(warningReport.issues, hasLength(1));
      expect(warningReport.issues.single.severity, MasterQcSeverity.warning);
      expect(warningReport.issues.single.measuredValue, 1400);
      expect(warningReport.issues.single.timecode, '00:00:02:00');
      expect(warningReport.issues.single.endTimecode, '00:00:03:10');

      final failInput = _probe(
        lumaSamples: _constantLuma(
          startMs: 2000,
          endMs: 4400,
          luma: 0.01,
          stepMs: 40,
        ),
      );
      final failReport = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: failInput,
      );
      expect(failReport.verdict, MasterQcVerdict.fail);
      final black = failReport.issues.singleWhere(
        (issue) => issue.category == MasterQcIssueCategory.blackFrame,
      );
      expect(black.severity, MasterQcSeverity.blocker);
      expect(black.startMs, 2000);
      expect(black.endMs, 4440);
      expect(black.measuredValue, 2440);
    });

    test('detects freeze segments with accurate timecode', () {
      final input = _probe(
        lumaSamples: [
          ..._motionRun(startMs: 0, endMs: 1960, motion: 0.05, stepMs: 40),
          ..._motionRun(startMs: 2000, endMs: 3960, motion: 0.0004, stepMs: 40),
          ..._motionRun(startMs: 4000, endMs: 9960, motion: 0.08, stepMs: 40),
        ],
      );
      final report = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: input,
      );
      final freeze = report.issues.singleWhere(
        (issue) => issue.category == MasterQcIssueCategory.freezeFrame,
      );
      expect(freeze.severity, MasterQcSeverity.warning);
      expect(freeze.startMs, 2000);
      expect(freeze.endMs, 4000);
      expect(freeze.measuredValue, 2000);
      expect(freeze.timecode, '00:00:02:00');
      expect(freeze.endTimecode, '00:00:04:00');
      expect(report.verdict, MasterQcVerdict.warn);
    });

    test('broadcast A/V sync is stricter than YouTube for the same offset', () {
      final input = _probe(
        avSyncSamples: [
          AvSyncDriftSample(timestampMs: 1500, offsetMs: 30),
          AvSyncDriftSample(timestampMs: 2500, offsetMs: -30),
        ],
      );
      final youtube = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: input,
      );
      final broadcast = analyzer.analyze(
        profile: MasterQcProfile.broadcastEbuR128,
        input: input,
      );
      expect(youtube.verdict, MasterQcVerdict.warn);
      expect(
        youtube.issues.every(
          (issue) =>
              issue.category == MasterQcIssueCategory.avSyncDrift &&
              issue.severity == MasterQcSeverity.warning,
        ),
        isTrue,
      );
      expect(broadcast.verdict, MasterQcVerdict.fail);
      expect(
        broadcast.issues.every(
          (issue) =>
              issue.category == MasterQcIssueCategory.avSyncDrift &&
              issue.severity == MasterQcSeverity.blocker,
        ),
        isTrue,
      );
      expect(youtube.issues.map((issue) => issue.measuredValue), [30.0, -30.0]);
    });

    test('flags true-peak, clipping, and integrated loudness errors', () {
      final peakInput = _probe(
        integratedLoudnessLufs: -14.2,
        audioSegments: [
          AudioLoudnessSegment(startMs: 0, endMs: 4000, truePeakDbtp: -0.2),
        ],
      );
      final peakReport = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: peakInput,
      );
      expect(peakReport.verdict, MasterQcVerdict.fail);
      expect(peakReport.issues.single.code, MasterQcIssueCode.audioTruePeak);
      expect(peakReport.issues.single.unit, 'dBTP');

      final clipInput = _probe(
        integratedLoudnessLufs: -14.0,
        audioSegments: [
          AudioLoudnessSegment(
            startMs: 1200,
            endMs: 1600,
            truePeakDbtp: -3.0,
            clippedSampleCount: 18,
          ),
        ],
      );
      final clipReport = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: clipInput,
      );
      expect(clipReport.issues.single.code, MasterQcIssueCode.audioClipping);
      expect(clipReport.issues.single.severity, MasterQcSeverity.blocker);
      expect(clipReport.issues.single.measuredValue, 18);

      final loudInput = _probe(integratedLoudnessLufs: -11.0);
      final youtubeLoud = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: loudInput,
      );
      expect(youtubeLoud.verdict, MasterQcVerdict.fail);
      expect(
        youtubeLoud.issues.single.code,
        MasterQcIssueCode.audioLoudnessIntegrated,
      );
      expect(youtubeLoud.issues.single.measuredValue, -11.0);

      final mildInput = _probe(integratedLoudnessLufs: -12.8);
      final youtubeMild = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: mildInput,
      );
      expect(youtubeMild.verdict, MasterQcVerdict.warn);
      expect(youtubeMild.issues.single.severity, MasterQcSeverity.warning);
    });

    test('flags subtitle frame overflow, safe-area invasion, and overruns', () {
      final input = _probe(
        subtitleCues: [
          SubtitleCueBounds(
            cueId: 'out-of-frame',
            startMs: 1000,
            endMs: 2000,
            left: -0.05,
            top: 0.10,
            right: 0.40,
            bottom: 0.30,
          ),
          SubtitleCueBounds(
            cueId: 'safe-area',
            startMs: 3000,
            endMs: 4000,
            left: 0.01,
            top: 0.01,
            right: 0.40,
            bottom: 0.20,
          ),
          SubtitleCueBounds(
            cueId: 'too-late',
            startMs: 9000,
            endMs: 12000,
            left: 0.20,
            top: 0.20,
            right: 0.80,
            bottom: 0.40,
          ),
        ],
      );
      final report = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: input,
      );
      expect(report.verdict, MasterQcVerdict.fail);
      final byCode = {for (final issue in report.issues) issue.code: issue};
      expect(
        byCode[MasterQcIssueCode.subtitleOutOfFrame]!.severity,
        MasterQcSeverity.blocker,
      );
      expect(
        byCode[MasterQcIssueCode.subtitleSafeArea]!.severity,
        MasterQcSeverity.warning,
      );
      expect(
        byCode[MasterQcIssueCode.subtitleTimeRange]!.severity,
        MasterQcSeverity.blocker,
      );
      expect(byCode[MasterQcIssueCode.subtitleTimeRange]!.measuredValue, 12000);
    });

    test(
      'vertical social safe area is tighter than YouTube on the same cue',
      () {
        final input = _probe(
          subtitleCues: [
            SubtitleCueBounds(
              cueId: 'lower-third',
              startMs: 1000,
              endMs: 2500,
              left: 0.10,
              top: 0.70,
              right: 0.90,
              bottom: 0.92,
            ),
          ],
        );
        final youtube = analyzer.analyze(
          profile: MasterQcProfile.youtube4kWeb,
          input: input,
        );
        final social = analyzer.analyze(
          profile: MasterQcProfile.shortVerticalSocial,
          input: input,
        );
        expect(youtube.verdict, MasterQcVerdict.pass);
        expect(social.verdict, MasterQcVerdict.warn);
        expect(social.issues.single.code, MasterQcIssueCode.subtitleSafeArea);
      },
    );
  });

  group('MasterQcReport verdicts, summaries, and determinism', () {
    const analyzer = MasterQcAnalyzer();

    test('switches pass / warn / fail and counts categories accurately', () {
      final pass = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: _cleanProbe(),
      );
      expect(pass.verdict, MasterQcVerdict.pass);
      expect(pass.blockerCount, 0);
      expect(pass.warningCount, 0);
      expect(pass.totalIssueCount, 0);
      expect(pass.categorySummaries, hasLength(5));
      expect(pass.categorySummaries.every((summary) => summary.passed), isTrue);

      final warn = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: _probe(
          blackSegments: [VideoSegmentProbe(startMs: 2000, endMs: 3400)],
        ),
      );
      expect(warn.verdict, MasterQcVerdict.warn);
      expect(warn.warningCount, 1);
      final blackSummary = warn.categorySummaries.firstWhere(
        (summary) => summary.category == MasterQcIssueCategory.blackFrame,
      );
      expect(blackSummary.warningCount, 1);
      expect(blackSummary.passed, isFalse);
      expect(
        warn.categorySummaries
            .where(
              (summary) => summary.category != MasterQcIssueCategory.blackFrame,
            )
            .every((summary) => summary.passed),
        isTrue,
      );

      final fail = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: _probe(
          blackSegments: [VideoSegmentProbe(startMs: 2000, endMs: 5000)],
          avSyncSamples: [AvSyncDriftSample(timestampMs: 1000, offsetMs: 30)],
        ),
      );
      expect(fail.verdict, MasterQcVerdict.fail);
      expect(fail.blockerCount, 1);
      expect(fail.warningCount, 1);
      expect(fail.totalIssueCount, 2);
    });

    test('shuffled probe inputs yield identical JSON and Markdown', () {
      final cues = [
        _safeCue(cueId: 'a', startMs: 800, endMs: 1400),
        SubtitleCueBounds(
          cueId: 'safe-area',
          startMs: 2000,
          endMs: 2800,
          left: 0.01,
          top: 0.01,
          right: 0.40,
          bottom: 0.18,
        ),
        SubtitleCueBounds(
          cueId: 'too-late',
          startMs: 9000,
          endMs: 11000,
          left: 0.2,
          top: 0.2,
          right: 0.8,
          bottom: 0.4,
        ),
      ];
      final blacks = [
        VideoSegmentProbe(startMs: 1000, endMs: 1600),
        VideoSegmentProbe(startMs: 4000, endMs: 6500),
      ];
      final freezes = [VideoSegmentProbe(startMs: 2000, endMs: 3800)];
      final sync = [
        AvSyncDriftSample(timestampMs: 500, offsetMs: 12),
        AvSyncDriftSample(timestampMs: 2500, offsetMs: -48),
        AvSyncDriftSample(timestampMs: 7000, offsetMs: 31),
      ];
      final audio = [
        AudioLoudnessSegment(startMs: 0, endMs: 3000, truePeakDbtp: -3.0),
        AudioLoudnessSegment(
          startMs: 3000,
          endMs: 6000,
          truePeakDbtp: -0.4,
          clippedSampleCount: 4,
        ),
      ];
      final luma = [
        ..._constantLuma(startMs: 0, endMs: 9960, luma: 0.4, stepMs: 80),
      ];

      MasterQcProbeInput build(int seed) {
        final random = Random(seed);
        List<T> shuffle<T>(List<T> items) {
          final copy = [...items];
          copy.shuffle(random);
          return copy;
        }

        return _probe(
          lumaSamples: shuffle(luma),
          blackSegments: shuffle(blacks),
          freezeSegments: shuffle(freezes),
          avSyncSamples: shuffle(sync),
          audioSegments: shuffle(audio),
          subtitleCues: shuffle(cues),
          integratedLoudnessLufs: -18.0,
        );
      }

      final first = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: build(3),
      );
      final second = analyzer.analyze(
        profile: MasterQcProfile.youtube4kWeb,
        input: build(11),
      );
      expect(first, second);
      expect(first.toCanonicalJsonString(), second.toCanonicalJsonString());
      expect(first.toMarkdown(), second.toMarkdown());
      expect(first.toCanonicalJsonString(), first.toCanonicalJsonString());
      expect(first.toMarkdown(), first.toMarkdown());
      expect(first.issues, isNotEmpty);
      final starts = first.issues.map((issue) => issue.startMs).toList();
      final ranks = first.issues.map((issue) => issue.severity.rank).toList();
      for (var i = 1; i < first.issues.length; i++) {
        expect(ranks[i] <= ranks[i - 1], isTrue);
        if (ranks[i] == ranks[i - 1]) {
          expect(starts[i] >= starts[i - 1], isTrue);
        }
      }
    });

    test('report JSON is key-sorted, finite, and round-trips', () {
      final report = analyzer.analyze(
        profile: MasterQcProfile.broadcastEbuR128,
        input: _probe(
          blackSegments: [VideoSegmentProbe(startMs: 200, endMs: 1800)],
          avSyncSamples: [AvSyncDriftSample(timestampMs: 900, offsetMs: -21)],
          integratedLoudnessLufs: -23.0,
          subtitleCues: [
            SubtitleCueBounds(
              cueId: 'edge',
              startMs: 400,
              endMs: 900,
              left: 0.02,
              top: 0.02,
              right: 0.5,
              bottom: 0.2,
            ),
          ],
        ),
      );
      _expectCanonicalRoundTrip(
        report.toCanonicalJsonString(),
        MasterQcReport.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      expect(MasterQcReport.fromJson(report.toJson()), report);
      _expectLexicographicKeys(report.toCanonicalJson());
      expect(report.toMarkdown(), contains('# Master QC Report'));
      expect(report.toMarkdown(), contains('**FAIL**'));
      expect(report.toMarkdown(), contains('Black frame'));
      expect(report.toMarkdown().endsWith('\n'), isTrue);
    });

    test('rejects illegal probe metadata and non-finite values', () {
      expect(() => _probe(durationMs: -1), throwsA(isA<ArgumentError>()));
      expect(() => _probe(fps: 0), throwsA(isA<ArgumentError>()));
      expect(() => _probe(fps: double.nan), throwsA(isA<ArgumentError>()));
      expect(() => _probe(fps: double.infinity), throwsA(isA<ArgumentError>()));
      expect(() => _probe(width: 0), throwsA(isA<ArgumentError>()));
      expect(() => _probe(height: -8), throwsA(isA<ArgumentError>()));
      expect(
        () => _probe(integratedLoudnessLufs: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => AvSyncDriftSample(timestampMs: 0, offsetMs: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => VideoSegmentProbe(startMs: 80, endMs: 40),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => SubtitleCueBounds(
          cueId: 'bad',
          startMs: 20,
          endMs: 10,
          left: 0.1,
          top: 0.1,
          right: 0.2,
          bottom: 0.2,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => MasterQcProfile.fromJson({
          'profileId': 'x',
          'displayName': 'X',
          'maxBlackFrameDurationMs': 1000,
          'warningBlackFrameDurationMs': 400,
          'blackLumaThreshold': double.nan,
          'maxFreezeFrameDurationMs': 1000,
          'warningFreezeFrameDurationMs': 400,
          'freezeMotionThreshold': 0.001,
          'maxAvSyncDriftMs': 20,
          'warningAvSyncDriftMs': 10,
          'maxTruePeakDbtp': -1.0,
          'warningTruePeakDbtp': -1.0,
          'targetLoudnessLufs': -23.0,
          'loudnessToleranceLu': 1.0,
          'warningLoudnessToleranceLu': 0.5,
          'subtitleSafeArea': {
            'left': 0.1,
            'right': 0.1,
            'top': 0.1,
            'bottom': 0.1,
            'overflowTolerance': 0.0,
          },
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => MasterQcReport.fromJson({'masterId': 'only'}),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

MasterQcProfile _customProfile({
  String profileId = 'custom',
  String displayName = 'Custom',
  int maxBlackFrameDurationMs = 2000,
  int warningBlackFrameDurationMs = 1000,
  double blackLumaThreshold = 0.02,
  int maxFreezeFrameDurationMs = 2000,
  int warningFreezeFrameDurationMs = 1000,
  double freezeMotionThreshold = 0.002,
  double maxAvSyncDriftMs = 40,
  double warningAvSyncDriftMs = 20,
  double maxTruePeakDbtp = -1.0,
  double warningTruePeakDbtp = -1.0,
  double targetLoudnessLufs = -14.0,
  double loudnessToleranceLu = 1.5,
  double warningLoudnessToleranceLu = 1.0,
}) {
  return MasterQcProfile(
    profileId: profileId,
    displayName: displayName,
    maxBlackFrameDurationMs: maxBlackFrameDurationMs,
    warningBlackFrameDurationMs: warningBlackFrameDurationMs,
    blackLumaThreshold: blackLumaThreshold,
    maxFreezeFrameDurationMs: maxFreezeFrameDurationMs,
    warningFreezeFrameDurationMs: warningFreezeFrameDurationMs,
    freezeMotionThreshold: freezeMotionThreshold,
    maxAvSyncDriftMs: maxAvSyncDriftMs,
    warningAvSyncDriftMs: warningAvSyncDriftMs,
    maxTruePeakDbtp: maxTruePeakDbtp,
    warningTruePeakDbtp: warningTruePeakDbtp,
    targetLoudnessLufs: targetLoudnessLufs,
    loudnessToleranceLu: loudnessToleranceLu,
    warningLoudnessToleranceLu: warningLoudnessToleranceLu,
    subtitleSafeArea: MasterQcSubtitleSafeArea(
      left: 0.05,
      right: 0.05,
      top: 0.05,
      bottom: 0.05,
    ),
  );
}

MasterQcProbeInput _cleanProbe() {
  return _probe(
    lumaSamples: _constantLuma(startMs: 0, endMs: 9960, luma: 0.42, stepMs: 40),
    avSyncSamples: [AvSyncDriftSample(timestampMs: 2000, offsetMs: 4)],
    integratedLoudnessLufs: -14.0,
    audioSegments: [
      AudioLoudnessSegment(startMs: 0, endMs: 10000, truePeakDbtp: -2.5),
    ],
    subtitleCues: [_safeCue()],
  );
}

MasterQcProbeInput _probe({
  String masterId = 'master-001',
  String title = 'Pilot Master',
  int durationMs = 10000,
  double fps = 25,
  int width = 3840,
  int height = 2160,
  List<VideoFrameLumaSample> lumaSamples = const [],
  List<VideoSegmentProbe> blackSegments = const [],
  List<VideoSegmentProbe> freezeSegments = const [],
  List<AvSyncDriftSample> avSyncSamples = const [],
  double? integratedLoudnessLufs,
  List<AudioLoudnessSegment> audioSegments = const [],
  List<SubtitleCueBounds> subtitleCues = const [],
}) {
  return MasterQcProbeInput(
    masterId: masterId,
    title: title,
    durationMs: durationMs,
    fps: fps,
    width: width,
    height: height,
    lumaSamples: lumaSamples,
    blackSegments: blackSegments,
    freezeSegments: freezeSegments,
    avSyncSamples: avSyncSamples,
    integratedLoudnessLufs: integratedLoudnessLufs,
    audioSegments: audioSegments,
    subtitleCues: subtitleCues,
  );
}

SubtitleCueBounds _safeCue({
  String cueId = 'safe',
  int startMs = 1200,
  int endMs = 2400,
}) {
  return SubtitleCueBounds(
    cueId: cueId,
    startMs: startMs,
    endMs: endMs,
    left: 0.20,
    top: 0.20,
    right: 0.80,
    bottom: 0.35,
  );
}

List<VideoFrameLumaSample> _constantLuma({
  required int startMs,
  required int endMs,
  required double luma,
  required int stepMs,
  double motion = 0.05,
}) {
  final samples = <VideoFrameLumaSample>[];
  for (var ts = startMs; ts <= endMs; ts += stepMs) {
    samples.add(
      VideoFrameLumaSample(timestampMs: ts, luma: luma, motion: motion),
    );
  }
  return samples;
}

List<VideoFrameLumaSample> _motionRun({
  required int startMs,
  required int endMs,
  required double motion,
  required int stepMs,
  double luma = 0.4,
}) {
  return _constantLuma(
    startMs: startMs,
    endMs: endMs,
    luma: luma,
    stepMs: stepMs,
    motion: motion,
  );
}

void _expectCanonicalRoundTrip<T>(
  String encoded,
  T Function(Object? json) fromJson,
  String Function(T value) toString,
) {
  final once = fromJson(jsonDecode(encoded));
  expect(toString(once), encoded);
  final twice = fromJson(jsonDecode(toString(once)));
  expect(toString(twice), encoded);
}

void _expectLexicographicKeys(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList();
    final sorted = [...keys]..sort();
    expect(keys, sorted);
    for (final entry in value.values) {
      _expectLexicographicKeys(entry);
    }
  } else if (value is List) {
    for (final item in value) {
      _expectLexicographicKeys(item);
    }
  }
}
