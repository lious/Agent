import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'program_audio_contributions.dart';
import 'program_compositor_contract.dart';

/// Shared product-shell program-audio plan for the monitor
/// ([RealtimePlaybackOutlet]) and S1 encode ([OfflineRenderOutlet]).
///
/// Both outlets must use the same [includeEmbeddedAudioInProgramAudio] and
/// [limiterChoice]. Export may mux program audio only when the monitor can
/// play that same prepareAudio / mix48k evaluation — never an export-only
/// sound path.
final class ProductShellProgramAudioPlan {
  const ProductShellProgramAudioPlan({
    required this.includeEmbeddedAudioInProgramAudio,
    required this.limiterChoice,
    required this.previewCanPlayProgramAudio,
  });

  final bool includeEmbeddedAudioInProgramAudio;
  final ProgramLimiterChoice limiterChoice;

  /// True only when the product monitor can run prepareAudio / mix48k (gain,
  /// overlap, embedded contributions, optional post-bus limiter) and play it.
  final bool previewCanPlayProgramAudio;

  /// Mux into S1 only when preview can play the same evaluation.
  bool get exportMayIncludeProgramAudio => previewCanPlayProgramAudio;
}

ProductShellProgramAudioPlan planProductShellProgramAudio({
  required bool includeEmbeddedAudioInProgramAudio,
  required ProgramLimiterChoice limiterChoice,
  required bool previewCanPlayProgramAudio,
}) {
  return ProductShellProgramAudioPlan(
    includeEmbeddedAudioInProgramAudio: includeEmbeddedAudioInProgramAudio,
    limiterChoice: limiterChoice,
    previewCanPlayProgramAudio: previewCanPlayProgramAudio,
  );
}

/// Refuse export muxing program audio the product monitor cannot play.
void admitProductShellProgramAudioMux({
  required ProductShellProgramAudioPlan plan,
  required bool exportIncludesProgramAudio,
}) {
  if (exportIncludesProgramAudio && !plan.exportMayIncludeProgramAudio) {
    throw const StudioException(
      'PRODUCT_SHELL_PROGRAM_AUDIO_PREVIEW_UNAVAILABLE',
    );
  }
}

/// Same limiterChoice map shape the shared prepareAudio recipe already uses.
Map<String, dynamic> productShellPrepareAudioLimiterChoice(
  ProgramLimiterChoice limiterChoice,
) =>
    {'enabled': limiterChoice.enabled};

/// Collect program-audio contributions from the snapshot's fixed project
/// document through the same [collectProgramAudioContributions] Foundation uses.
List<ProgramAudioContribution> productShellProgramAudioContributions({
  required NormalizedTimelineSnapshot snapshot,
}) {
  final doc = snapshot.fixedProjectJson;
  if (doc == null) return const [];
  final sequences = doc['sequences'];
  if (sequences is! List || sequences.isEmpty) return const [];
  final first = sequences.first;
  if (first is! Map) return const [];
  return collectProgramAudioContributions(
    sequence: Map<String, dynamic>.from(first),
    includeEmbeddedAudioInProgramAudio:
        snapshot.includeEmbeddedAudioInProgramAudio,
  );
}

/// One prepareAudio / mix48k result shared by monitor playback and S1 mux.
final class ProductShellProgramAudioEvaluation {
  const ProductShellProgramAudioEvaluation({
    required this.path,
    required this.sampleCount,
    required this.appliedLimiter,
    required this.peak,
    this.appliedTwoPassLufs = false,
    this.measuredLufs,
    this.appliedLufsGainDb,
    this.outputLufs,
    this.truePeakDbTp,
  });

  /// Path to interleaved stereo f32 PCM from prepareAudio (mix.f32).
  final String path;
  final int sampleCount;
  final bool appliedLimiter;
  final double peak;
  final bool appliedTwoPassLufs;
  final double? measuredLufs;
  final double? appliedLufsGainDb;
  final double? outputLufs;
  final double? truePeakDbTp;
}

/// Read-only snapshot of native program-audio playback status from existing
/// `media.playback({'op': 'status'})`.
///
/// Only native-confirmed `presentedSample` with
/// `clockSource == "pulse-service-noninterpolated"` is trusted as an audio
/// clock source. Dart never interpolates or fabricates audio timestamps.
final class PlaybackAudioStatus {
  const PlaybackAudioStatus({
    required this.available,
    this.playing = false,
    this.paused = false,
    this.presentedSample = 0,
    this.sampleRate = 48000,
    this.clockSource = '',
    this.physicalPresentationVerified = false,
  });

  static const PlaybackAudioStatus unavailable = PlaybackAudioStatus(
    available: false,
  );

  /// Expected native Pulse non-interpolated clock source identifier.
  static const String expectedPulseClockSource =
      'pulse-service-noninterpolated';

  final bool available;
  final bool playing;
  final bool paused;
  final int presentedSample;
  final int sampleRate;
  final String clockSource;

  /// Honest status flag: remains false without physical speaker verification.
  final bool physicalPresentationVerified;

  /// True only when native reports an active, confirmed non-interpolated
  /// Pulse `presentedSample` clock.
  bool get hasConfirmedAudioClock =>
      available &&
      playing &&
      !paused &&
      presentedSample >= 0 &&
      sampleRate > 0 &&
      clockSource == expectedPulseClockSource;
}

/// Bound prepareAudio + Pulse playback for the product shell.
///
/// Implementations call the same NativeMedia prepareAudioAsync / playback path
/// Foundation uses. Web-safe interface: no dart:io here.
abstract class ProductShellProgramAudioEvaluator {
  /// True when Pulse playback adapter is available (capabilities).
  bool get pulsePlaybackAvailable;

  /// Run shared prepareAudio / mix48k for [projectDocument] with the same
  /// [includeEmbeddedAudioInProgramAudio] and [limiterChoice] both outlets use.
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  });

  /// Start audible play of [evaluation] through Pulse (same PCM S1 may mux).
  ///
  /// Uses native `open` with [startSample] (48 kHz). This is not scrub/seek.
  /// Scrub uses [seekProgramAudio]. Do not use seek to start play.
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  });

  /// Playhead drag / scrub: native `seek` with existing `sample`.
  ///
  /// Moves the playback position only. Does not start play. Native keeps the
  /// prior `paused` flag. If playback was playing before this seek, callers
  /// pause first ([pauseProgramAudio]) and then seek, so the seek stays silent.
  /// No-op when playback is not open.
  void seekProgramAudio({required int sample});

  /// Native `pause`. Keeps playback open and sets `paused`. Not `stop`.
  /// Used before seek when the transport was playing.
  void pauseProgramAudio();

  void stopProgramAudio();

  /// Read-only playback status query via existing native `op: 'status'`.
  ///
  /// Never mutates native playback state or touches `prepare/poll/dispatch`.
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

/// [previewCanPlayProgramAudio] is true only when an evaluator is bound and
/// reports Pulse playback available.
bool previewCanPlayProgramAudioFromEvaluator(
  ProductShellProgramAudioEvaluator? evaluator,
) =>
    evaluator != null && evaluator.pulsePlaybackAvailable;

/// Copy MediaCacheSource URIs onto matching assets as [externalLocator] so the
/// shared prepareAudio evaluator can open files without inventing resolver fields.
/// [uriByAssetId] keys are workbench/media-source asset ids; nle assets use
/// `asset-<id>` as well as the raw id.
void patchProductShellAssetExternalLocators(
  Map<String, dynamic> projectDocument, {
  required Map<String, String> uriByAssetId,
}) {
  if (uriByAssetId.isEmpty) return;
  final assets = projectDocument['assets'];
  if (assets is! List) return;
  for (final raw in assets) {
    if (raw is! Map) continue;
    final id = raw['id'];
    if (id is! String) continue;
    final rawId = id.startsWith('asset-') ? id.substring(6) : id;
    final uri = uriByAssetId[rawId] ?? uriByAssetId[id];
    if (uri == null || uri.isEmpty) continue;
    raw['externalLocator'] = uri.startsWith('file://')
        ? Uri.parse(uri).toFilePath()
        : uri;
  }
}

/// Read pinned/export-clone `clipGainsByClipId` staticDb map.
///
/// Missing or malformed entries are skipped. Only `staticDb` is read — session
/// keyframe channel `gain` is not mapped into an envelope here.
Map<String, double> staticDbByClipIdFromExportCloneTimeline(
  Map<String, dynamic>? timeline,
) {
  if (timeline == null) return const {};
  final raw = timeline['clipGainsByClipId'];
  if (raw is! Map) return const {};
  final out = <String, double>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is! String) continue;
    final value = entry.value;
    if (value is! Map) continue;
    final db = value['staticDb'];
    if (db is! num || !db.isFinite) continue;
    out[key] = db.toDouble();
  }
  return out;
}

/// Apply product session / pinned clip static gains onto a **copy** used for
/// program-audio evaluation so [officialClipGain] / prepareAudio see them.
///
/// Does not mutate a stored editing project by itself — callers pass a copy.
/// Does not write file paths into `externalLocator`.
///
/// Rules (design 3.9; no invented merge):
/// - No gain effect, or gain effect with empty keyframes: write `staticDb`.
/// - Gain effect with a volume-keyframe envelope: leave that envelope alone;
///   do not delete it and do not invent a merge with session/pinned staticDb.
void patchProductShellClipStaticGains(
  Map<String, dynamic> projectDocument, {
  required Map<String, double> staticDbByClipId,
}) {
  if (staticDbByClipId.isEmpty) return;
  final sequences = projectDocument['sequences'];
  if (sequences is! List) return;
  var effects = projectDocument['effects'];
  if (effects is! List) {
    effects = <dynamic>[];
    projectDocument['effects'] = effects;
  }
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is! Map) continue;
        final clipId = item['id'];
        if (clipId is! String) continue;
        if (item['source'] == null) continue;
        final staticDb = staticDbByClipId[clipId];
        if (staticDb == null || !staticDb.isFinite) continue;
        if (staticDb < -96 || staticDb > 12) continue;
        _patchClipStaticGainEffect(
          projectDocument: projectDocument,
          effects: effects,
          clip: item,
          clipId: clipId,
          staticDb: staticDb,
        );
      }
    }
  }
}

void _patchClipStaticGainEffect({
  required Map<String, dynamic> projectDocument,
  required List effects,
  required Map clip,
  required String clipId,
  required double staticDb,
}) {
  final effectIds = clip['effectIds'] is List
      ? List<dynamic>.from(clip['effectIds'] as List)
      : <dynamic>[];
  Map? existing;
  for (final id in effectIds) {
    for (final raw in effects) {
      if (raw is! Map) continue;
      if (raw['id'] != id) continue;
      if (raw['type'] != 'gain') continue;
      existing = raw;
      break;
    }
    if (existing != null) break;
  }
  if (existing != null) {
    final keys = existing['keyframes'];
    if (keys is List && keys.isNotEmpty) {
      // Envelope present: do not invent a merge with product staticDb.
      return;
    }
    existing['enabled'] = true;
    existing['pluginVersion'] = existing['pluginVersion'] ?? '1.0.0';
    existing['owner'] = existing['owner'] ?? {'kind': 'clip', 'id': clipId};
    existing['extensions'] = existing['extensions'] ?? <String, dynamic>{};
    final params = existing['parameters'];
    if (params is Map) {
      params['gainDb'] = staticDb;
    } else {
      existing['parameters'] = {'gainDb': staticDb};
    }
    existing['keyframes'] = existing['keyframes'] ?? <dynamic>[];
    return;
  }
  if (staticDb == 0) return;
  final eid = 'product-shell-gain-$clipId';
  effects.add({
    'id': eid,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'type': 'gain',
    'pluginVersion': '1.0.0',
    'enabled': true,
    'parameters': {'gainDb': staticDb},
    'keyframes': <dynamic>[],
    'extensions': <String, dynamic>{},
  });
  clip['effectIds'] = [...effectIds, eid];
}


/// Mark product session / pinned clip mutes on a **prepare-only** project copy
/// so [collectProgramAudioContributions] can skip them.
///
/// Sets `muted: true` on matching clip items. Does **not** set `enabled` false
/// (that would also skip picture). Does not add `muted` to the persisted Clip
/// schema — callers must not round-trip this copy through
/// [ProjectDocument.fromJson]. Does not write file paths into `externalLocator`.
void patchProductShellClipProgramAudioMutes(
  Map<String, dynamic> projectDocument, {
  required Set<String> mutedClipIds,
}) {
  if (mutedClipIds.isEmpty) return;
  final sequences = projectDocument['sequences'];
  if (sequences is! List) return;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is! Map) continue;
        final clipId = item['id'];
        if (clipId is! String) continue;
        if (!mutedClipIds.contains(clipId)) continue;
        if (item['source'] == null) continue;
        item['muted'] = true;
      }
    }
  }
}

/// Read pinned/export-clone `clips[].muted` ids.
Set<String> mutedClipIdsFromExportCloneTimeline(
  Map<String, dynamic>? timeline,
) {
  if (timeline == null) return const {};
  final clips = timeline['clips'];
  if (clips is! List) return const {};
  final out = <String>{};
  for (final raw in clips) {
    if (raw is! Map) continue;
    if (raw['muted'] != true) continue;
    final id = raw['id'];
    if (id is String && id.isNotEmpty) out.add(id);
  }
  return out;
}


/// Design 3.11 item 8: read pinned/export-clone `trackGainsByTrackId` staticDb.
Map<String, double> gainDbByTrackIdFromExportCloneTimeline(
  Map<String, dynamic>? timeline,
) {
  if (timeline == null) return const {};
  final raw = timeline['trackGainsByTrackId'];
  if (raw is! Map) return const {};
  final out = <String, double>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is! String) continue;
    final value = entry.value;
    if (value is! Map) continue;
    final db = value['staticDb'];
    if (db is! num || !db.isFinite) continue;
    out[key] = db.toDouble();
  }
  return out;
}

/// Combine clip staticDb with session/pinned track gainDb (design 3.11 item 8).
///
/// Walks [projectDocument] tracks so each clip picks up its track's gainDb.
/// Mixer / ducking audition values are not inputs here.
Map<String, double> combinedClipAndTrackStaticDbByClipId({
  required Map<String, dynamic> projectDocument,
  required Map<String, double> staticDbByClipId,
  required Map<String, double> gainDbByTrackId,
}) {
  final out = Map<String, double>.from(staticDbByClipId);
  if (gainDbByTrackId.isEmpty) return out;
  final sequences = projectDocument['sequences'];
  if (sequences is! List) return out;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final trackId = track['id'];
      if (trackId is! String) continue;
      final trackGain = gainDbByTrackId[trackId];
      if (trackGain == null || !trackGain.isFinite || trackGain == 0) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is! Map) continue;
        if (item['source'] == null) continue;
        final clipId = item['id'];
        if (clipId is! String) continue;
        out[clipId] = (out[clipId] ?? 0) + trackGain;
      }
    }
  }
  return out;
}

/// Attach a serialized [ProgramAudioMixerSpec] onto a **prepare-only** project
/// copy under the private key `_programAudioMixerConfig`.
///
/// Not part of the persisted ProjectDocument schema — callers must not
/// round-trip this copy through [ProjectDocument.fromJson].
void patchProductShellProgramAudioMixerConfig(
  Map<String, dynamic> projectDocument, {
  required Map<String, dynamic>? mixerConfig,
}) {
  if (mixerConfig == null) {
    projectDocument.remove('_programAudioMixerConfig');
    return;
  }
  projectDocument['_programAudioMixerConfig'] = Map<String, dynamic>.from(
    jsonDecode(jsonEncode(mixerConfig)) as Map,
  );
}

/// Attach already-extracted, mapped `audio.gainDb` curves onto a
/// **prepare-only** project copy under `_clipAudioGainCurvesByClipId`.
///
/// Does not parse curves or reference `studio_motion_fx`; callers pass
/// already-validated curve JSON maps.
void patchProductShellClipAudioGainCurves(
  Map<String, dynamic> projectDocument, {
  required Map<String, Map<String, dynamic>>? audioGainCurvesByClipId,
}) {
  if (audioGainCurvesByClipId == null || audioGainCurvesByClipId.isEmpty) {
    projectDocument.remove('_clipAudioGainCurvesByClipId');
    return;
  }
  projectDocument['_clipAudioGainCurvesByClipId'] = {
    for (final entry in audioGainCurvesByClipId.entries)
      entry.key: Map<String, dynamic>.from(
        jsonDecode(jsonEncode(entry.value)) as Map,
      ),
  };
}

/// Attach already-extracted per-clip PEC retime configs (`pecReverse` /
/// `pecFreeze`) onto a **prepare-only** project copy under the private key
/// `_clipRetimeByClipId`.
///
/// Not part of the persisted ProjectDocument schema — callers must not
/// round-trip this copy through [ProjectDocument.fromJson]. Does not parse
/// retime specs or reference `studio_motion_fx`.
void patchProductShellClipRetime(
  Map<String, dynamic> projectDocument, {
  required Map<String, Map<String, dynamic>>? clipRetimeByClipId,
}) {
  if (clipRetimeByClipId == null || clipRetimeByClipId.isEmpty) {
    projectDocument.remove('_clipRetimeByClipId');
    return;
  }
  projectDocument['_clipRetimeByClipId'] = {
    for (final entry in clipRetimeByClipId.entries)
      entry.key: Map<String, dynamic>.from(
        jsonDecode(jsonEncode(entry.value)) as Map,
      ),
  };
}
