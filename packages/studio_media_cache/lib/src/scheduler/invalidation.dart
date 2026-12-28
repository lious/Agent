/// Change-domain invalidation and stale marking rules for background tasks.
/// Web-safe: this library does not import the dart IO library.
library;

import 'background_job.dart';
import 'task_kind.dart';

/// Semantic project edit domains used to decide which cached task outputs become stale.
enum ChangeDomain {
  /// Source media file / content hash changed.
  sourceMedia,

  /// Clip trim/move/range changed without altering source media content.
  clipRange,

  /// Video effects, filters, masks, transforms, keyframes, or transitions changed.
  videoEffect,

  /// Audio gain or volume keyframes changed (waveform stays valid; drawn at UI time).
  audioGain,

  /// Source audio or upstream stem-split output changed.
  audioSourceOrStem,

  /// Clip mute toggled: skips audio only, never video.
  /// Invalidates audio-bearing prerender and export; preserves video-only prerender, video cache, and raw waveform.
  clipMute,

  /// Audio track mute/solo toggled.
  /// Invalidates audio-bearing prerender and export; preserves video-only prerender, video cache, and raw waveform.
  audioTrackMuteSolo,

  /// Video track mute/solo toggled.
  /// Invalidates video prerender/cache AND audio-bearing prerender/export; preserves raw waveform and highResProxy.
  videoTrackMuteSolo,

  /// Caption track mute/solo toggled.
  /// Invalidates caption overlay preview AND audio-bearing prerender/export; preserves video-only prerender, raw waveform, and highResProxy.
  captionTrackMuteSolo,

  /// Caption text or caption styling changed.
  /// Under zero-burn-in, NEVER invalidates video prerender, proxy, waveform, filmstrip, or video export caches.
  captionTextOrStyle,

  /// Upstream AI output artifact replaced or updated.
  upstreamAiOutput;

  String get wireName => name;
}

/// Description of one project change event for invalidation propagation.
final class ChangeEvent {
  const ChangeEvent({
    required this.domain,
    this.affectedClipIds = const {},
    this.upstreamChangedJobIds = const {},
    this.reason,
  });

  final ChangeDomain domain;

  /// Affected clip identifiers. Empty set means project-wide change.
  final Set<String> affectedClipIds;

  /// Upstream job IDs whose output artifact changed (e.g. AI stem-split / ASR /
  /// matting replacement). Downstream DAG dependents of these jobs are marked
  /// stale even if their clip scope differs.
  final Set<String> upstreamChangedJobIds;
  final String? reason;
}

/// Policy governing how invalidated tasks react across cost tiers.
///
/// Per 4/4 review consensus (aligning with CapCut / 剪映 foreground-editing UX):
/// - Medium tasks default to marking [stale] + one-click rerun ([autoRescheduleMediumOnIdle] = false).
/// - Export tasks NEVER auto-rerun silently.
final class InvalidationPolicy {
  const InvalidationPolicy({
    this.autoRescheduleMediumOnIdle = false,
    this.lightweightAutoCancelAndRequeue = true,
  });

  static const defaults = InvalidationPolicy();

  /// Opt-in flag to allow idle auto-rescheduling of medium tasks (excluding
  /// user-confirmed AI writebacks). Defaults to false (stale + one-click rerun).
  final bool autoRescheduleMediumOnIdle;

  /// Whether lightweight in-flight tasks should be flagged for auto-cancel & requeue.
  final bool lightweightAutoCancelAndRequeue;

  /// Whether a task of [kind] is affected by [domain].
  /// Aligns with R7 4.4 invalidation matrix:
  /// - [ChangeDomain.videoEffect] does NOT invalidate [BackgroundTaskKind.highResProxy].
  /// - [ChangeDomain.clipRange] invalidates clip-range [BackgroundTaskKind.filmstrip], not waveform/highResProxy.
  /// - Mute/solo domains follow exact audio/video/caption scopes.
  static bool doesDomainAffectKind(
    ChangeDomain domain,
    BackgroundTaskKind kind,
  ) {
    return switch (domain) {
      ChangeDomain.captionTextOrStyle =>
        kind == BackgroundTaskKind.captionDelivery,
      ChangeDomain.audioGain =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.clipMute =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.audioTrackMuteSolo =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.videoTrackMuteSolo =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender ||
            kind == BackgroundTaskKind.remotePrerender,
      ChangeDomain.captionTrackMuteSolo =>
        kind == BackgroundTaskKind.captionDelivery ||
            kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.audioSourceOrStem =>
        kind == BackgroundTaskKind.waveform ||
            kind == BackgroundTaskKind.localAsr ||
            kind == BackgroundTaskKind.aiStemSplit ||
            kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.clipRange =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.filmstrip ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.videoEffect =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender ||
            kind == BackgroundTaskKind.remotePrerender,
      ChangeDomain.upstreamAiOutput =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.localAsr ||
            kind == BackgroundTaskKind.exportRender ||
            kind == BackgroundTaskKind.remotePrerender,
      ChangeDomain.sourceMedia => kind != BackgroundTaskKind.captionDelivery,
    };
  }

  /// Fine-grained invalidation check that distinguishes video-only vs audio-bearing
  /// smartPreRender jobs via `metadata['prerenderScope']` (`'videoOnly'` vs `'withAudio'`).
  static bool doesDomainAffectJob(
    ChangeDomain domain,
    BackgroundMediaJob job,
  ) {
    final kind = job.kind;
    if (kind == null) {
      return false;
    }
    if (!doesDomainAffectKind(domain, kind)) {
      return false;
    }
    if (kind == BackgroundTaskKind.smartPreRender &&
        job.metadata['prerenderScope'] == 'videoOnly') {
      if (domain == ChangeDomain.audioGain ||
          domain == ChangeDomain.clipMute ||
          domain == ChangeDomain.audioTrackMuteSolo ||
          domain == ChangeDomain.captionTrackMuteSolo) {
        return false;
      }
    }
    if (kind == BackgroundTaskKind.filmstrip &&
        job.metadata['samplingScope'] == 'source' &&
        domain == ChangeDomain.clipRange) {
      return false;
    }
    return true;
  }
}

/// Summary of one [ChangeEvent] invalidation pass.
final class InvalidationReport {
  InvalidationReport({
    required this.domain,
    required List<String> staleJobIds,
    required List<String> lightweightCancelAndRequeueJobIds,
    required List<String> autoRescheduleJobIds,
    required List<String> exportStaleJobIds,
  }) : staleJobIds = List<String>.unmodifiable(staleJobIds),
       lightweightCancelAndRequeueJobIds =
           List<String>.unmodifiable(lightweightCancelAndRequeueJobIds),
       autoRescheduleJobIds = List<String>.unmodifiable(autoRescheduleJobIds),
       exportStaleJobIds = List<String>.unmodifiable(exportStaleJobIds);

  final ChangeDomain domain;
  final List<String> staleJobIds;
  final List<String> lightweightCancelAndRequeueJobIds;
  final List<String> autoRescheduleJobIds;
  final List<String> exportStaleJobIds;
}
