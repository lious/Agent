/// Change-domain invalidation and stale marking rules for background tasks.
/// Web-safe: this library does not import the dart IO library.
library;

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
      ChangeDomain.audioSourceOrStem =>
        kind == BackgroundTaskKind.waveform ||
            kind == BackgroundTaskKind.localAsr ||
            kind == BackgroundTaskKind.aiStemSplit ||
            kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.clipRange =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.exportRender,
      ChangeDomain.videoEffect =>
        kind == BackgroundTaskKind.smartPreRender ||
            kind == BackgroundTaskKind.highResProxy ||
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
