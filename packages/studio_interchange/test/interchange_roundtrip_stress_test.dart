import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('InterchangeRoundtripProfile', () {
    test(
      'exposes FCPXML, OTIO, and EDL capability matrices with a 1-frame budget',
      () {
        final otio = InterchangeRoundtripProfile.otio();
        final fcpxml = InterchangeRoundtripProfile.fcpxml();
        final edl = InterchangeRoundtripProfile.edl();

        expect(otio.maxFrameDriftFrames, 1);
        expect(fcpxml.maxFrameDriftFrames, 1);
        expect(edl.maxFrameDriftFrames, 1);
        expect(
          InterchangeRoundtripProfile.forFormat(
            InterchangeRoundtripFormat.otio,
          ),
          otio,
        );
        expect(
          InterchangeRoundtripProfile.forFormat(
            InterchangeRoundtripFormat.fcpxml,
          ),
          fcpxml,
        );
        expect(
          InterchangeRoundtripProfile.forFormat(InterchangeRoundtripFormat.edl),
          edl,
        );

        expect(otio.isSupported(RoundtripFeature.multiTrackClips), isTrue);
        expect(otio.isSupported(RoundtripFeature.markers), isTrue);
        expect(otio.isSupported(RoundtripFeature.subtitles), isTrue);
        expect(otio.isSupported(RoundtripFeature.constantSpeed), isTrue);
        expect(otio.isUnsupported(RoundtripFeature.speedRamps), isTrue);
        expect(otio.isSupported(RoundtripFeature.nestedReferences), isTrue);
        expect(otio.isSupported(RoundtripFeature.nonIntegerFrameRate), isTrue);
        expect(otio.isSupported(RoundtripFeature.overlappingTracks), isTrue);

        expect(fcpxml.isSupported(RoundtripFeature.multiTrackClips), isTrue);
        expect(fcpxml.isSupported(RoundtripFeature.markers), isTrue);
        expect(fcpxml.isSupported(RoundtripFeature.subtitles), isTrue);
        expect(fcpxml.isSupported(RoundtripFeature.constantSpeed), isTrue);
        expect(fcpxml.isDegraded(RoundtripFeature.speedRamps), isTrue);
        expect(fcpxml.isDegraded(RoundtripFeature.nestedReferences), isTrue);
        expect(
          fcpxml.isSupported(RoundtripFeature.nonIntegerFrameRate),
          isTrue,
        );

        expect(edl.isDegraded(RoundtripFeature.multiTrackClips), isTrue);
        expect(edl.isSupported(RoundtripFeature.markers), isTrue);
        expect(edl.isUnsupported(RoundtripFeature.subtitles), isTrue);
        expect(edl.isUnsupported(RoundtripFeature.constantSpeed), isTrue);
        expect(edl.isUnsupported(RoundtripFeature.speedRamps), isTrue);
        expect(edl.isUnsupported(RoundtripFeature.nestedReferences), isTrue);
        expect(edl.isDegraded(RoundtripFeature.nonIntegerFrameRate), isTrue);
        expect(edl.isUnsupported(RoundtripFeature.overlappingTracks), isTrue);
        expect(
          edl.featuresWith(RoundtripCapability.unsupported),
          containsAll([
            RoundtripFeature.subtitles,
            RoundtripFeature.constantSpeed,
            RoundtripFeature.nestedReferences,
            RoundtripFeature.overlappingTracks,
          ]),
        );
      },
    );

    test('accepts a custom drift budget', () {
      final profile = InterchangeRoundtripProfile.edl(maxFrameDriftFrames: 3);
      expect(profile.maxFrameDriftFrames, 3);
      expect(profile.format, InterchangeRoundtripFormat.edl);
      expect(
        profile.capabilityFor(RoundtripFeature.markers),
        RoundtripCapability.supported,
      );
    });

    test('canonical JSON round-trips and is byte-stable', () {
      final profile = InterchangeRoundtripProfile.fcpxml(
        maxFrameDriftFrames: 2,
      );
      final encoded = profile.toCanonicalJson();
      final decoded = InterchangeRoundtripProfile.fromJson(
        Map<String, Object?>.from(jsonDecode(encoded) as Map),
      );
      expect(decoded, profile);
      expect(decoded.toCanonicalJson(), encoded);
      expect(encoded.contains('\n'), isTrue);
    });

    test('rejects a negative drift budget and unknown JSON fields', () {
      expect(
        () => InterchangeRoundtripProfile.otio(maxFrameDriftFrames: -1),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => InterchangeRoundtripProfile.fromJson(const {'format': 'avid'}),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => InterchangeRoundtripProfile.fromJson(const {
          'format': 'otio',
          'capabilities': {'notAFeature': 'supported'},
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => InterchangeRoundtripProfile.fromJson(const {
          'format': 'otio',
          'capabilities': {'markers': 'maybe'},
        }),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => InterchangeRoundtripProfile.fromJson(const {
          'format': 'otio',
          'maxFrameDriftFrames': '1',
        }),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('RoundtripDiffAuditor', () {
    const auditor = RoundtripDiffAuditor();

    test('zero drift and a 1-frame drift stay within the default budget', () {
      final before = _compactSnapshot();
      final zero = auditor.audit(
        before: before,
        after: before,
        profile: InterchangeRoundtripProfile.otio(),
      );
      expect(zero.passed, isTrue);
      expect(zero.frameDrift.withinDriftBudget, isTrue);
      expect(zero.frameDrift.maxDriftFrames, 0);
      expect(zero.frameDrift.overBudgetCount, 0);
      expect(zero.frameDrift.averageDriftFrames, '0.000');
      expect(zero.missingItems, isEmpty);
      expect(zero.degradedItems, isEmpty);

      final shifted = _withClipStartDelta(before, 'v-c1', 1);
      final oneFrame = auditor.audit(
        before: before,
        after: shifted,
        profile: InterchangeRoundtripProfile.otio(),
      );
      expect(oneFrame.passed, isTrue);
      expect(oneFrame.frameDrift.withinDriftBudget, isTrue);
      expect(oneFrame.frameDrift.maxDriftFrames, 1);
      expect(oneFrame.frameDrift.overBudgetCount, 0);
      expect(
        oneFrame.warnings.any(
          (warning) => warning.code == RoundtripWarningCode.driftOverBudget,
        ),
        isFalse,
      );
    });

    test('drift above 1 frame fails and emits an over-budget error', () {
      final before = _compactSnapshot();
      final shifted = _withClipStartDelta(before, 'v-c1', 2);
      final report = auditor.audit(
        before: before,
        after: shifted,
        profile: InterchangeRoundtripProfile.fcpxml(),
      );
      expect(report.passed, isFalse);
      expect(report.frameDrift.withinDriftBudget, isFalse);
      expect(report.frameDrift.maxDriftFrames, 2);
      expect(report.frameDrift.overBudgetCount, greaterThan(0));
      final warning = report.warnings.firstWhere(
        (item) => item.code == RoundtripWarningCode.driftOverBudget,
      );
      expect(warning.severity, WarningSeverity.error);
      expect(warning.messageZh, isNotEmpty);
      expect(warning.messageEn, isNotEmpty);
      expect(warning.messageZh, contains('2'));
      expect(warning.messageEn.toLowerCase(), contains('exceeding'));
    });

    test('records deterministically sorted missing and degraded items with bilingual warnings', () {
      final before = _compactSnapshot();
      final after = RoundtripTimelineSnapshot(
        id: before.id,
        name: before.name,
        frameRate: before.frameRate,
        tracks: [
          RoundtripTrackSnapshot(
            id: 'v1',
            name: 'V1',
            kind: TrackKind.video,
            clips: [
              RoundtripClipSnapshot(
                id: 'v-c1',
                name: 'Head',
                trackId: 'v1',
                timelineStart: InterchangeTime.fromFrames(0, before.frameRate),
                duration: InterchangeTime.fromFrames(24, before.frameRate),
                sourceIn: InterchangeTime.fromFrames(0, before.frameRate),
                sourceOut: InterchangeTime.fromFrames(24, before.frameRate),
                // Speed flattened from 2x to 1x, nested ref dropped.
                speed: InterchangeTime.rational(1, 1),
              ),
            ],
          ),
          // Overlapping V2 and captions / markers dropped.
        ],
        markers: const [],
        subtitles: const [],
        nestedReferences: const [],
      );

      final report = auditor.audit(
        before: before,
        after: after,
        profile: InterchangeRoundtripProfile.edl(),
      );

      expect(report.missingItems, isNotEmpty);
      expect(report.degradedItems, isNotEmpty);
      _expectSorted(report.missingItems);
      _expectSorted(report.degradedItems);

      expect(
        report.missingItems.map((item) => item.itemKind).toList(),
        containsAll([
          RoundtripItemKind.clip,
          RoundtripItemKind.marker,
          RoundtripItemKind.subtitle,
          RoundtripItemKind.track,
        ]),
      );
      expect(
        report.degradedItems.map((item) => item.code),
        containsAll([
          RoundtripWarningCode.degradedSpeedFlattened,
          RoundtripWarningCode.degradedNestedFlattened,
        ]),
      );

      for (final item in [...report.missingItems, ...report.degradedItems]) {
        expect(item.messageZh, isNotEmpty);
        expect(item.messageEn, isNotEmpty);
      }
      for (final warning in report.warnings) {
        expect(warning.messageZh, isNotEmpty);
        expect(warning.messageEn, isNotEmpty);
      }
      expect(
        report.warnings.map((warning) => warning.code),
        containsAll([
          RoundtripWarningCode.unsupportedSubtitles,
          RoundtripWarningCode.unsupportedSpeed,
          RoundtripWarningCode.unsupportedNestedReference,
          RoundtripWarningCode.missingSubtitle,
        ]),
      );
      // Missing subtitles are expected on EDL (unsupported), so they must
      // not be treated as a fatal surprise by themselves. The report still
      // lists them honestly.
      expect(
        report.missingItems.any(
          (item) => item.code == RoundtripWarningCode.missingSubtitle,
        ),
        isTrue,
      );
    });

    test('audits a real FCPXML export/import round-trip', () {
      final timeline = _richRoundtripTimeline(FrameRate.film23976);
      final report = auditor.auditCodecRoundtrip(
        timeline: timeline,
        format: InterchangeRoundtripFormat.fcpxml,
      );
      expect(report.format, InterchangeRoundtripFormat.fcpxml);
      expect(report.frameDrift.withinDriftBudget, isTrue);
      expect(report.frameDrift.maxDriftFrames, lessThanOrEqualTo(1));
      expect(report.missingItems, isEmpty);
      expect(report.passed, isTrue);
      expect(
        clipOf(
          const FcpxmlCodec()
              .import(const FcpxmlCodec().export(timeline).document)
              .timeline!,
          'speed-1',
        )!.speed,
        InterchangeTime.rational(2, 1),
      );
    });

    test('audits a real OTIO export/import round-trip', () {
      final timeline = _richRoundtripTimeline(FrameRate.ntsc2997Drop);
      final report = auditor.auditCodecRoundtrip(
        timeline: timeline,
        format: InterchangeRoundtripFormat.otio,
      );
      expect(report.format, InterchangeRoundtripFormat.otio);
      expect(report.passed, isTrue);
      expect(report.frameDrift.maxDriftFrames, 0);
      expect(report.missingItems, isEmpty);
      expect(report.degradedItems, isEmpty);
    });

    test(
      'audits a real EDL export/import and reports expected losses honestly',
      () {
        final timeline = _richRoundtripTimeline(FrameRate.film24);
        final report = auditor.auditCodecRoundtrip(
          timeline: timeline,
          format: InterchangeRoundtripFormat.edl,
        );
        expect(report.format, InterchangeRoundtripFormat.edl);
        expect(report.frameDrift.withinDriftBudget, isTrue);
        expect(
          report.missingItems.map((item) => item.itemKind),
          containsAll([RoundtripItemKind.clip, RoundtripItemKind.subtitle]),
        );
        expect(
          report.degradedItems.map((item) => item.code),
          containsAll([
            RoundtripWarningCode.degradedSpeedFlattened,
            RoundtripWarningCode.degradedNestedFlattened,
          ]),
        );
        expect(
          report.warnings.any(
            (warning) =>
                warning.code == RoundtripWarningCode.unsupportedSubtitles &&
                warning.messageZh.isNotEmpty &&
                warning.messageEn.isNotEmpty,
          ),
          isTrue,
        );
        // First video track times and markers should survive at 24 fps.
        expect(report.missingItems.any((item) => item.id == 'v-c1'), isFalse);
      },
    );
  });

  group('RoundtripStressRunner', () {
    const runner = RoundtripStressRunner();

    test('120-clip 23.976 multi-track suite is deterministic and audits all formats', () {
      final config = RoundtripStressConfig(
        frameRate: FrameRate.film23976,
        clipCount: 120,
        seed: 42,
      );
      expect(config.clipCount, 120);
      final first = runner.runSuite(config);
      final second = runner.runSuite(config);
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      expect(first.reports.map((report) => report.format).toList(), [
        InterchangeRoundtripFormat.fcpxml,
        InterchangeRoundtripFormat.otio,
        InterchangeRoundtripFormat.edl,
      ]);

      final fcpxml = first.reports[0];
      final otio = first.reports[1];
      final edl = first.reports[2];
      expect(fcpxml.passed, isTrue);
      expect(otio.passed, isTrue);
      expect(fcpxml.frameDrift.maxDriftFrames, lessThanOrEqualTo(1));
      expect(otio.frameDrift.maxDriftFrames, lessThanOrEqualTo(1));
      expect(fcpxml.metrics.sourceClipCount, 120);
      expect(otio.metrics.sourceSubtitleCount, 30);
      expect(otio.metrics.sourceNestedCount, 8);
      expect(otio.metrics.sourceSpeedClipCount, greaterThan(0));

      // EDL must honestly report captions, overlapping video, speed, and nested refs.
      expect(edl.metrics.sourceClipCount, 120);
      expect(edl.missingItems, isNotEmpty);
      expect(
        edl.missingItems.any(
          (item) => item.itemKind == RoundtripItemKind.subtitle,
        ),
        isTrue,
      );
      expect(
        edl.degradedItems.any(
          (item) =>
              item.code == RoundtripWarningCode.degradedSpeedFlattened ||
              item.code == RoundtripWarningCode.degradedSpeedRampFlattened,
        ),
        isTrue,
      );
      expect(
        edl.degradedItems.any(
              (item) =>
                  item.code == RoundtripWarningCode.degradedNestedFlattened,
            ) ||
            edl.missingItems.any(
              (item) => item.itemKind == RoundtripItemKind.nestedReference,
            ),
        isTrue,
      );
    });

    test('29.97 drop-frame suite is byte-identical across two runs', () {
      final config = RoundtripStressConfig(
        frameRate: FrameRate.ntsc2997Drop,
        clipCount: 120,
        seed: 7,
      );
      final first = runner.runSuite(config);
      final second = runner.runSuite(config);
      expect(first.toCanonicalJson(), second.toCanonicalJson());
      final fcpxml = first.reports.firstWhere(
        (report) => report.format == InterchangeRoundtripFormat.fcpxml,
      );
      final otio = first.reports.firstWhere(
        (report) => report.format == InterchangeRoundtripFormat.otio,
      );
      final edl = first.reports.firstWhere(
        (report) => report.format == InterchangeRoundtripFormat.edl,
      );
      expect(fcpxml.passed, isTrue);
      expect(otio.passed, isTrue);
      expect(fcpxml.frameDrift.withinDriftBudget, isTrue);
      expect(otio.frameDrift.withinDriftBudget, isTrue);
      // 29.97 DF is the one non-integer rate CMX3600 can recover from FCM.
      expect(edl.frameDrift.withinDriftBudget, isTrue);
      expect(edl.missingItems, isNotEmpty);
    });

    test(
      '59.94 suite JSON is deterministic and FCPXML/OTIO stay in budget',
      () {
        final config = RoundtripStressConfig(
          frameRate: FrameRate.ntsc5994Drop,
          clipCount: 120,
          seed: 99,
        );
        final first = runner.runSuite(config);
        final second = runner.runSuite(config);
        expect(first.toCanonicalJson(), second.toCanonicalJson());
        for (final format in [
          InterchangeRoundtripFormat.fcpxml,
          InterchangeRoundtripFormat.otio,
        ]) {
          final report = first.reports.firstWhere(
            (candidate) => candidate.format == format,
          );
          expect(report.passed, isTrue, reason: format.name);
          expect(report.frameDrift.maxDriftFrames, lessThanOrEqualTo(1));
        }
        final edl = first.reports.firstWhere(
          (report) => report.format == InterchangeRoundtripFormat.edl,
        );
        // The existing CMX3600 importer assumes 29.97 DF whenever FCM is
        // drop-frame, so a 59.94 document cannot be recovered faithfully.
        expect(edl.passed, isFalse);
        expect(
          edl.warnings.any(
            (warning) =>
                warning.code == RoundtripWarningCode.importFailed ||
                warning.code == RoundtripWarningCode.driftOverBudget ||
                warning.code == RoundtripWarningCode.frameRateChanged,
          ),
          isTrue,
        );
        expect(edl.missingItems, isNotEmpty);
        expect(
          edl.warnings.any(
            (warning) =>
                warning.messageZh.isNotEmpty && warning.messageEn.isNotEmpty,
          ),
          isTrue,
        );
      },
    );

    test('audit and suite reports survive canonical JSON round-trip', () {
      final config = RoundtripStressConfig(
        frameRate: FrameRate.film23976,
        clipCount: 120,
        seed: 13,
        formats: const [
          InterchangeRoundtripFormat.otio,
          InterchangeRoundtripFormat.edl,
        ],
      );
      final suite = runner.runSuite(config);
      final encoded = suite.toCanonicalJson();
      final decoded = RoundtripStressSuiteReport.fromJson(
        Map<String, Object?>.from(jsonDecode(encoded) as Map),
      );
      expect(decoded.toCanonicalJson(), encoded);
      expect(decoded.passedCount, suite.passedCount);
      expect(decoded.failedCount, suite.failedCount);
      expect(decoded.reports.length, 2);

      final report = suite.reports.first;
      final reportEncoded = report.toCanonicalJson();
      final reportDecoded = RoundtripAuditReport.fromJson(
        Map<String, Object?>.from(jsonDecode(reportEncoded) as Map),
      );
      expect(reportDecoded.toCanonicalJson(), reportEncoded);
      expect(reportDecoded.passed, report.passed);
      expect(
        reportDecoded.metrics.sourceClipCount,
        report.metrics.sourceClipCount,
      );
      expect(
        reportDecoded.frameDrift.averageDriftFrames,
        report.frameDrift.averageDriftFrames,
      );

      expect(
        () => RoundtripStressConfig(clipCount: 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => RoundtripStressConfig(formats: const []),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => RoundtripStressConfig(speedClipPermille: 1001),
        throwsA(isA<ArgumentError>()),
      );
    });
  });
}

RoundtripTimelineSnapshot _compactSnapshot({
  FrameRate rate = FrameRate.film24,
}) {
  InterchangeTime f(int frames) => InterchangeTime.fromFrames(frames, rate);
  final head = RoundtripClipSnapshot(
    id: 'v-c1',
    name: 'Head',
    trackId: 'v1',
    timelineStart: f(0),
    duration: f(24),
    sourceIn: f(10),
    sourceOut: f(58),
    speed: InterchangeTime.rational(2, 1),
    nestedSequenceId: 'seq-main',
    nestedSequenceName: 'Main Sequence',
    mediaId: 'asset-a',
    mediaName: 'HEAD',
  );
  final overlay = RoundtripClipSnapshot(
    id: 'v-c2',
    name: 'Overlay',
    trackId: 'v2',
    timelineStart: f(6),
    duration: f(18),
    sourceIn: f(0),
    sourceOut: f(18),
    mediaId: 'asset-b',
    mediaName: 'OVERLAY',
  );
  return RoundtripTimelineSnapshot(
    id: 'tl-compact',
    name: 'Compact',
    frameRate: rate,
    width: 1920,
    height: 1080,
    startTimecode: InterchangeTime.zero,
    tracks: [
      RoundtripTrackSnapshot(
        id: 'v1',
        name: 'V1',
        kind: TrackKind.video,
        clips: [head],
      ),
      RoundtripTrackSnapshot(
        id: 'v2',
        name: 'V2',
        kind: TrackKind.video,
        clips: [overlay],
      ),
      RoundtripTrackSnapshot(
        id: 'cc1',
        name: 'Captions',
        kind: TrackKind.caption,
        clips: [
          RoundtripClipSnapshot(
            id: 'sub-1',
            name: 'Hello',
            trackId: 'cc1',
            timelineStart: f(0),
            duration: f(12),
            sourceIn: InterchangeTime.zero,
            sourceOut: f(12),
            metadata: const {
              RoundtripMetadataKey.subtitleText: 'Hello',
              RoundtripMetadataKey.subtitleStyle: 'default',
            },
          ),
        ],
      ),
    ],
    markers: [
      RoundtripMarkerSnapshot(
        id: 'mk-1',
        time: f(8),
        name: 'Beat',
        duration: f(1),
        color: 'RED',
        comment: 'Hit',
        trackId: 'v1',
      ),
    ],
    subtitles: [
      RoundtripSubtitleSnapshot(
        id: 'sub-1',
        trackId: 'cc1',
        text: 'Hello',
        timelineStart: f(0),
        duration: f(12),
        style: 'default',
      ),
    ],
    nestedReferences: [
      RoundtripNestedRef(
        id: 'nest-v-c1',
        clipId: 'v-c1',
        trackId: 'v1',
        sequenceId: 'seq-main',
        sequenceName: 'Main Sequence',
      ),
    ],
  );
}

RoundtripTimelineSnapshot _withClipStartDelta(
  RoundtripTimelineSnapshot source,
  String clipId,
  int deltaFrames,
) {
  final tracks = <RoundtripTrackSnapshot>[];
  for (final track in source.tracks) {
    final clips = <RoundtripClipSnapshot>[];
    for (final clip in track.clips) {
      if (clip.id != clipId) {
        clips.add(clip);
        continue;
      }
      final start =
          clip.timelineStart +
          InterchangeTime.fromFrames(deltaFrames, source.frameRate);
      clips.add(
        RoundtripClipSnapshot(
          id: clip.id,
          name: clip.name,
          trackId: clip.trackId,
          timelineStart: start,
          duration: clip.duration,
          sourceIn: clip.sourceIn,
          sourceOut: clip.sourceOut,
          speed: clip.speed,
          speedRamp: clip.speedRamp,
          nestedSequenceId: clip.nestedSequenceId,
          nestedSequenceName: clip.nestedSequenceName,
          mediaId: clip.mediaId,
          mediaName: clip.mediaName,
          metadata: clip.metadata,
        ),
      );
    }
    tracks.add(
      RoundtripTrackSnapshot(
        id: track.id,
        name: track.name,
        kind: track.kind,
        enabled: track.enabled,
        clips: clips,
      ),
    );
  }
  return RoundtripTimelineSnapshot(
    id: source.id,
    name: source.name,
    frameRate: source.frameRate,
    tracks: tracks,
    markers: source.markers,
    subtitles: source.subtitles,
    nestedReferences: source.nestedReferences,
    startTimecode: source.startTimecode,
    duration: source.duration,
    width: source.width,
    height: source.height,
  );
}

InterchangeTimeline _richRoundtripTimeline(FrameRate rate) {
  final base = richTimeline(frameRate: rate);
  final video = base.tracks.first;
  final first = video.clips.first;
  final sped = InterchangeClip(
    id: 'speed-1',
    name: 'Sped',
    timelineStart: first.timelineEnd,
    duration: InterchangeTime.fromFrames(12, rate),
    sourceIn: InterchangeTime.fromFrames(0, rate),
    sourceOut: InterchangeTime.fromFrames(24, rate),
    speed: InterchangeTime.rational(2, 1),
    media: const MediaReference(mediaId: 'asset-s', name: 'SPED'),
    metadata: const {
      RoundtripMetadataKey.nestedSequenceId: 'seq-comp',
      RoundtripMetadataKey.nestedSequenceName: 'Compound',
    },
  );
  final tracks = <InterchangeTrack>[
    InterchangeTrack(
      id: video.id,
      name: video.name,
      kind: video.kind,
      items: [...video.items, sped],
    ),
    for (final track in base.tracks.skip(1)) track,
  ];
  return InterchangeTimeline(
    id: base.id,
    name: base.name,
    frameRate: rate,
    tracks: tracks,
    markers: base.markers,
    metadata: base.metadata,
    startTimecode: base.startTimecode,
    duration: base.duration,
    width: base.width,
    height: base.height,
  );
}

void _expectSorted(List<RoundtripDiffItem> items) {
  for (var i = 1; i < items.length; i++) {
    expect(
      items[i - 1].compareTo(items[i]),
      lessThanOrEqualTo(0),
      reason: 'items must be sorted by kind, id, track, and time',
    );
  }
}
