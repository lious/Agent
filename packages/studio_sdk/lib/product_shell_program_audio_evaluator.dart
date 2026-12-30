/// Native prepareAudio / mix48k + Pulse playback for the product shell.
///
/// Same evaluation Foundation playTimeline / exportVideo use. Not an
/// export-only path. Does not claim product preview↔export already consistent.
library;

import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

/// Resolves an asset id to a local media file path (MediaCacheSource.uri).
typedef ProductShellAssetUriResolver = String? Function(String assetId);

/// Resolves originalBlobHash to a local file (CAS), when the project has blobs.
typedef ProductShellBlobPathResolver = Future<File> Function(String blobHash);

/// `sm_playback` open command — starts audible play from [startSample].
///
/// Scrub/drag uses [productShellProgramAudioSeekCommand], not open.
/// Callers must `stop` first if playback is already open (`PLAYBACK_BUSY`).
Map<String, dynamic> productShellProgramAudioPlaybackCommand({
  required String path,
  required int sampleCount,
  required int startSample,
  String? sink,
}) {
  return {
    'op': 'open',
    'path': path,
    'sampleCount': sampleCount,
    'startSample': startSample,
    'sink': ?sink,
  };
}

/// `sm_playback` seek for playhead drag. Existing fields only: `op` + `sample`.
///
/// Does not start play. Native keeps prior `paused`. If it was playing,
/// pause first (native `pause`), then seek, so seek stays silent.
Map<String, dynamic> productShellProgramAudioSeekCommand({
  required int sample,
}) {
  return {'op': 'seek', 'sample': sample};
}

/// Product-shell evaluator bound to [NativeMedia.prepareAudioAsync] + playback.
final class NativeProductShellProgramAudioEvaluator
    implements ProductShellProgramAudioEvaluator {
  NativeProductShellProgramAudioEvaluator({
    required this.media,
    this.resolveAssetUri,
    this.resolveBlobFile,
    this.snapshotBytes,
  });

  final NativeMedia media;
  final ProductShellAssetUriResolver? resolveAssetUri;
  final ProductShellBlobPathResolver? resolveBlobFile;
  final Map<String, List<int>>? snapshotBytes;

  bool _playbackOpen = false;

  @override
  bool get pulsePlaybackAvailable =>
      media.capabilities['pulseServicePlaybackV1'] == true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    if (media.capabilities['pcm48kStereoV1'] != true) {
      throw const StudioException('AUDIO_ADAPTER_UNAVAILABLE');
    }
    final d = projectDocument;
    final sequences = d['sequences'] as List?;
    if (sequences == null || sequences.isEmpty) {
      throw const StudioException('EMPTY_SEQUENCE');
    }
    final sequence = Map<String, dynamic>.from(sequences.first as Map);
    final effectiveSnapshotBytes = await loadProgramAudioSnapshotBytes(
      projectDocument: d,
      snapshotBytes: snapshotBytes,
      resolveBlobFile: resolveBlobFile,
    );
    final contributions = resolveNestedProgramAudioContributions(
      d,
      includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
      snapshotBytes: effectiveSnapshotBytes,
      allowGainAutomation: true,
    );
    if (contributions.isEmpty) {
      throw StudioException(
        includeEmbeddedAudioInProgramAudio
            ? 'EMBEDDED_AUDIO_REQUIRED'
            : 'PERSISTENT_AUDIO_REQUIRED',
      );
    }

    final rawCurves = d['_clipAudioGainCurvesByClipId'];
    final clipAudioGainCurvesByClipId = <String, Map<String, dynamic>>{};
    if (rawCurves is Map) {
      for (final entry in rawCurves.entries) {
        final key = entry.key;
        if (key is! String) continue;
        try {
          final parsed = parseClipAudioGainCurve(entry.value);
          if (parsed != null) {
            clipAudioGainCurvesByClipId[key] =
                Map<String, dynamic>.from(parsed.toJson());
          }
        } on ClipMotionMaskException catch (e) {
          throw StudioException(e.code, e.detail ?? '');
        }
      }
    }
    final trackOrder = <String>[
      for (final t in (sequence['tracks'] as List? ?? const []))
        if (t is Map && t['id'] is String) t['id'] as String,
    ];
    final assets = {
      for (final a in (d['assets'] as List? ?? const []))
        if (a is Map) a['id'] as String: Map<String, dynamic>.from(a),
    };
    final segments = <Map<String, dynamic>>[];
    for (final contribution in contributions) {
      final rate = contribution.effectiveRate;
      final assetId = contribution.leafAssetId;
      final asset = findProgramAudioLeafAsset(
        contribution: contribution,
        liveAssetsById: assets,
      );
      if (asset == null) {
        throw const StudioException('ASSET_MISSING');
      }
      final file = await _resolveFile(asset);
      final fact = await media.probeAsync(file);
      final start = sampleIndex(
            contribution.rootStart,
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          end = sampleIndex(
            contribution.rootStart + contribution.rootDuration,
            48000,
            Rounding.tiesToEven,
          ).toInt();
      final decodeCount = sampleIndex(
        contribution.leafSourceDuration,
        48000,
        Rounding.tiesToEven,
      ).toInt();
      if (decodeCount < 1 || end <= start) {
        throw const StudioException('AUDIO_SEGMENT_RANGE');
      }
      if (rate <= Q.of(0)) {
        throw const StudioException('TIME_MAP_MISMATCH');
      }
      if (contribution.embeddedFromVideo) {
        final audios = (fact['streams'] as List)
            .where((st) => st['type'] == 'audio')
            .toList();
        if (audios.length > 1) {
          throw const StudioException('AUDIO_STREAM_SELECTION_REQUIRED');
        }
        if (audios.isEmpty) {
          throw const StudioException('EMBEDDED_AUDIO_REQUIRED');
        }
        final raw = audios.single as Map;
        final origin =
            Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
            Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
        segments.add({
          'path': file.absolute.path,
          'streamIndex': raw['index'],
          'destStart': start,
          'sampleCount': end - start,
          'decodeSampleCount': decodeCount,
          'startSample': sampleIndex(
            origin + contribution.leafSourceStart,
            48000,
            Rounding.tiesToEven,
          ).toInt(),
          'trackId': contribution.rootTrackId,
          'busId': contribution.busId,
          if (!contribution.isNested &&
              clipAudioGainCurvesByClipId[contribution.leafClipId] != null)
            'audioGainCurve':
                clipAudioGainCurvesByClipId[contribution.leafClipId],
          ...nestedAudioSegmentFields(d, contribution),
        });
        continue;
      }
      final rawList = (fact['streams'] as List)
          .where((st) => st['type'] == 'audio')
          .toList();
      if (rawList.isEmpty) {
        throw const StudioException('PERSISTENT_AUDIO_REQUIRED');
      }
      final raw = rawList.length == 1
          ? rawList.single as Map
          : rawList.firstWhere(
              (st) =>
                  '$assetId:stream-${st['index']}' ==
                      contribution.leafStreamId ||
                  st['id'] == contribution.leafStreamId,
              orElse: () => rawList.first,
            ) as Map;
      final origin =
          Q(BigInt.parse(raw['startPTS'] as String), BigInt.one) *
          Q.of(raw['timeBase']['n'] as int, raw['timeBase']['d'] as int);
      segments.add({
        'path': file.absolute.path,
        'streamIndex': raw['index'],
        'destStart': start,
        'sampleCount': end - start,
        'decodeSampleCount': decodeCount,
        'startSample': sampleIndex(
          origin + contribution.leafSourceStart,
          48000,
          Rounding.tiesToEven,
        ).toInt(),
        'trackId': contribution.rootTrackId,
        'busId': contribution.busId,
        if (!contribution.isNested &&
            clipAudioGainCurvesByClipId[contribution.leafClipId] != null)
          'audioGainCurve':
              clipAudioGainCurvesByClipId[contribution.leafClipId],
        ...nestedAudioSegmentFields(d, contribution),
      });
    }

    final dir = Directory(directory);
    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }
    final pcm = await media.prepareAudioAsync({
      'directory': dir.path,
      'sampleCount': sampleIndex(
        Q.fromJson(Map<String, dynamic>.from(sequence['duration'] as Map)),
        48000,
        Rounding.tiesToEven,
      ).toInt(),
      'segments': segments,
      'buses': d['audioBuses'],
      'masterId': sequence['masterBusId'],
      'limiterChoice': productShellPrepareAudioLimiterChoice(limiterChoice),
      if (d['_programAudioMixerConfig'] != null)
        'mixerConfig': d['_programAudioMixerConfig'],
      'trackOrder': trackOrder,
    });
    return ProductShellProgramAudioEvaluation(
      path: pcm['path'] as String,
      sampleCount: pcm['sampleCount'] as int,
      appliedLimiter: pcm['appliedLimiter'] == true,
      peak: (pcm['peak'] as num?)?.toDouble() ?? 0,
      appliedTwoPassLufs: pcm['appliedTwoPassLufs'] == true,
      measuredLufs: (pcm['measuredLufs'] as num?)?.toDouble(),
      appliedLufsGainDb: (pcm['appliedLufsGainDb'] as num?)?.toDouble(),
      outputLufs: (pcm['outputLufs'] as num?)?.toDouble(),
      truePeakDbTp: (pcm['truePeakDbTp'] as num?)?.toDouble(),
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {
    if (!pulsePlaybackAvailable) {
      throw const StudioException('AUDIO_SINK_ADAPTER_UNAVAILABLE');
    }
    final safeStart = evaluation.sampleCount <= 0
        ? 0
        : startSample.clamp(0, evaluation.sampleCount - 1);
    // Start play is open, never seek-to-start. Avoid PLAYBACK_BUSY.
    if (_playbackOpen) {
      stopProgramAudio();
    }
    media.playback(
      productShellProgramAudioPlaybackCommand(
        path: evaluation.path,
        sampleCount: evaluation.sampleCount,
        startSample: safeStart,
        sink: sink,
      ),
    );
    _playbackOpen = true;
  }

  @override
  void seekProgramAudio({required int sample}) {
    if (!pulsePlaybackAvailable || !_playbackOpen) return;
    media.playback(productShellProgramAudioSeekCommand(sample: sample));
  }

  @override
  void pauseProgramAudio() {
    if (!pulsePlaybackAvailable || !_playbackOpen) return;
    try {
      media.playback({'op': 'pause'});
    } catch (_) {}
  }

  @override
  void stopProgramAudio() {
    if (!pulsePlaybackAvailable) {
      _playbackOpen = false;
      return;
    }
    try {
      media.playback({'op': 'stop'});
    } catch (_) {}
    _playbackOpen = false;
  }

  @override
  PlaybackAudioStatus readStatus() {
    if (!pulsePlaybackAvailable || !_playbackOpen) {
      return PlaybackAudioStatus.unavailable;
    }
    try {
      final raw = media.playback({'op': 'status'});
      final presented = (raw['presentedSample'] as num?)?.toInt();
      if (presented == null || presented < 0) {
        return PlaybackAudioStatus.unavailable;
      }
      final rawRate = (raw['sampleRate'] as num?)?.toInt();
      final sampleRate = (rawRate != null && rawRate > 0) ? rawRate : 48000;
      final clockSource =
          raw['clockSource'] is String ? raw['clockSource'] as String : '';
      final state = raw['state'] is String ? raw['state'] as String : '';
      final playing = raw['playing'] == true || state == 'playing';
      final paused = raw['paused'] == true || state == 'paused';
      return PlaybackAudioStatus(
        available: true,
        playing: playing,
        paused: paused,
        presentedSample: presented,
        sampleRate: sampleRate,
        clockSource: clockSource,
        physicalPresentationVerified: false,
      );
    } catch (_) {
      return PlaybackAudioStatus.unavailable;
    }
  }

  Future<File> _resolveFile(Map<String, dynamic> asset) async {
    final hash = asset['originalBlobHash'];
    if (hash is String && hash.isNotEmpty && resolveBlobFile != null) {
      return resolveBlobFile!(hash);
    }
    final id = asset['id'] as String;
    final rawId = id.startsWith('asset-') ? id.substring(6) : id;
    final uri = resolveAssetUri?.call(rawId) ?? resolveAssetUri?.call(id);
    if (uri != null && uri.isNotEmpty) {
      final file = File(
        uri.startsWith('file://') ? Uri.parse(uri).toFilePath() : uri,
      );
      if (file.existsSync()) return file;
    }
    final locator = asset['externalLocator'];
    if (locator is String && locator.isNotEmpty) {
      final file = File(locator);
      if (file.existsSync()) return file;
    }
    throw const StudioException('MEDIA_BYTES_UNAVAILABLE');
  }
}

/// Load declared `role == 'snapshot'` blob bytes for historical pin resolution
/// in [NativeProductShellProgramAudioEvaluator]. Returns `null` when no
/// `retainedSources` exist and no explicit [snapshotBytes] were provided.
Future<Map<String, List<int>>?> loadProgramAudioSnapshotBytes({
  required Map<String, dynamic> projectDocument,
  Map<String, List<int>>? snapshotBytes,
  ProductShellBlobPathResolver? resolveBlobFile,
}) async {
  if (snapshotBytes != null) return snapshotBytes;
  if (resolveBlobFile == null) return null;
  final retained = projectDocument['retainedSources'];
  if (retained is! List || retained.isEmpty) return null;
  final loaded = <String, List<int>>{};
  for (final rawBlob in (projectDocument['blobs'] as List? ?? const [])) {
    if (rawBlob is! Map || rawBlob['role'] != 'snapshot') continue;
    final hash = rawBlob['hash'];
    if (hash is! String || hash.isEmpty) continue;
    final file = await resolveBlobFile(hash);
    if (!file.existsSync()) continue;
    loaded[hash] = await file.readAsBytes();
  }
  return loaded;
}

/// Resolve the leaf asset record for [contribution], preferring
/// `contribution.sourceDocumentJson['assets']` when present so historical pins
/// never drift or fail when live assets are deleted or modified.
Map<String, dynamic>? findProgramAudioLeafAsset({
  required ResolvedNestedAudioContribution contribution,
  required Map<String, Map<String, dynamic>> liveAssetsById,
}) {
  final sourceDoc = contribution.sourceDocumentJson;
  if (sourceDoc != null) {
    for (final rawA in (sourceDoc['assets'] as List? ?? const [])) {
      if (rawA is Map && rawA['id'] == contribution.leafAssetId) {
        return Map<String, dynamic>.from(rawA);
      }
    }
    return null;
  }
  return liveAssetsById[contribution.leafAssetId];
}
