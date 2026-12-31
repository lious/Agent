/// Shared pure-Dart planner for `audioEqualPower` audio equal-power
/// crossfades (program audio preview, SDK playTimeline and desktop export).
///
/// Web safe: no `dart:io`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// One program-audio contribution as seen by the planner.
final class AudioEqualPowerContribution {
  const AudioEqualPowerContribution({
    required this.leafClipId,
    required this.rootTrackId,
    required this.rootStart,
    required this.rootDuration,
    required this.leafSourceStart,
    required this.leafSourceDuration,
    required this.isNested,
    required this.embeddedFromVideo,
    this.reverse = false,
    this.freeze = false,
  });

  final String leafClipId;
  final String rootTrackId;
  final Q rootStart;
  final Q rootDuration;
  final Q leafSourceStart;
  final Q leafSourceDuration;
  final bool isNested;
  final bool embeddedFromVideo;

  /// `pecAudioRetime == 'reverse'` on the product-shell path; always false on
  /// the SDK paths (which do not carry clip retime).
  final bool reverse;

  /// `pecAudioRetime == 'silence'` (freeze) on the product-shell path.
  final bool freeze;
}

/// One crossfade window on the program timeline, in seconds.
final class AudioEqualPowerWindow {
  const AudioEqualPowerWindow({
    required this.start,
    required this.end,
    required this.role,
  });

  final Q start;
  final Q end;

  /// `'left'` (outgoing leg, cos) or `'right'` (incoming leg, sin).
  final String role;
}

/// Per-contribution plan: timeline extensions and the windows it takes part in.
final class AudioEqualPowerSegmentPlan {
  AudioEqualPowerSegmentPlan({
    required this.headExt,
    required this.tailExt,
    required List<AudioEqualPowerWindow> windows,
  }) : windows = List.unmodifiable(windows);

  final Q headExt;
  final Q tailExt;
  final List<AudioEqualPowerWindow> windows;
}

int _si(Q t) => sampleIndex(t, 48000, Rounding.tiesToEven).toInt();

Q? _q(Object? v) {
  if (v is! Map) return null;
  try {
    return Q.fromJson(Map<String, dynamic>.from(v));
  } catch (_) {
    return null;
  }
}

/// Plan `audioEqualPower` crossfades for [contributions].
///
/// Returns one entry per contribution (same order), `null` when the
/// contribution takes part in no active crossfade. Throws [StudioException]
/// with Fail-Closed codes when a transition is malformed or handles are
/// missing.
List<AudioEqualPowerSegmentPlan?> planAudioEqualPowerTransitions({
  required Map<String, dynamic> document,
  required List<AudioEqualPowerContribution> contributions,
}) {
  final out = List<AudioEqualPowerSegmentPlan?>.filled(
    contributions.length,
    null,
  );
  final transitions = document['transitions'];
  if (transitions is! List) return out;
  final active = <Map>[
    for (final t in transitions)
      if (t is Map && t['enabled'] == true && t['kind'] == 'audioEqualPower') t,
  ];
  if (active.isEmpty) return out;

  final sequences = document['sequences'];
  final rootId = document['rootSequenceId'];
  Object? rootSeqId = rootId;
  if (rootSeqId == null && sequences is List && sequences.isNotEmpty) {
    rootSeqId = (sequences.first as Map)['id'];
  }
  final tracks = <Object?, Map>{};
  final clips = <Object?, Map>{};
  if (sequences is List) {
    for (final s in sequences) {
      if (s is! Map) continue;
      for (final tr in (s['tracks'] as List? ?? const [])) {
        if (tr is! Map) continue;
        tracks[tr['id']] = tr;
        for (final c in (tr['items'] as List? ?? const [])) {
          if (c is Map) clips[c['id']] = c;
        }
      }
    }
  }

  final headExt = List<Q>.filled(contributions.length, Q.of(0));
  final tailExt = List<Q>.filled(contributions.length, Q.of(0));
  final windows = List.generate(
    contributions.length,
    (_) => <AudioEqualPowerWindow>[],
  );

  List<int> findContribs(Object? clipId) => [
    for (var i = 0; i < contributions.length; i++)
      if (contributions[i].leafClipId == clipId) i,
  ];

  Q? streamDuration(Map clip) {
    final src = clip['source'];
    if (src is! Map) return null;
    for (final a in (document['assets'] as List? ?? const [])) {
      if (a is! Map || a['id'] != src['id']) continue;
      for (final st in (a['streams'] as List? ?? const [])) {
        if (st is Map && st['id'] == src['streamId']) {
          return _q(st['duration']);
        }
      }
    }
    return null;
  }

  bool badProfile(Map clip) {
    final tm = clip['timeMap'];
    if (tm is! Map || tm['kind'] != 'linear') return true;
    final rate = _q(tm['rate']);
    if (rate == null || rate != Q.of(1)) return true;
    final src = clip['source'];
    if (src is! Map || src['kind'] != 'asset') return true;
    if (clip['enabled'] != true) return true;
    final id = clip['id'];
    if (id is String && clipHasSpeedCurveEffect(document, id)) return true;
    return false;
  }

  for (final t in active) {
    if (t['curve'] != 'linear' || t['missingHandlePolicy'] != 'reject') {
      throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
    }
    final left = clips[t['leftClipId']];
    final right = clips[t['rightClipId']];
    final track = tracks[t['trackId']];
    if (left == null || right == null || track == null) {
      throw const StudioException('TRANSITION_NOT_ADJACENT');
    }
    final leftRange = left['timelineRange'],
        rightRange = right['timelineRange'];
    final cut = _q(t['cut']);
    if (leftRange is! Map || rightRange is! Map || cut == null) {
      throw const StudioException('TRANSITION_NOT_ADJACENT');
    }
    final ls = _q(leftRange['start']), ld = _q(leftRange['duration']);
    final rs = _q(rightRange['start']), rd = _q(rightRange['duration']);
    if (ls == null || ld == null || rs == null || rd == null) {
      throw const StudioException('TRANSITION_NOT_ADJACENT');
    }
    if (track['kind'] != 'audio' ||
        track['sequenceId'] != t['sequenceId'] ||
        left['trackId'] != t['trackId'] ||
        right['trackId'] != t['trackId'] ||
        ls + ld != cut ||
        rs != cut) {
      throw const StudioException('TRANSITION_NOT_ADJACENT');
    }
    final before = _q(t['before']), after = _q(t['after']);
    if (before == null ||
        after == null ||
        before < Q.of(0) ||
        after < Q.of(0) ||
        before + after <= Q.of(0) ||
        before > ld ||
        after > rd) {
      throw const StudioException('TRANSITION_RANGE');
    }

    final li = findContribs(t['leftClipId']);
    final ri = findContribs(t['rightClipId']);
    // A leg without a contribution (muted track, disabled clip, solo
    // exclusion, clip mute) makes the transition inactive: hard cut.
    if (li.isEmpty || ri.isEmpty) continue;

    final nestedSeq = rootSeqId != null && t['sequenceId'] != rootSeqId;
    for (final i in [...li, ...ri]) {
      final c = contributions[i];
      if (c.isNested || c.embeddedFromVideo || nestedSeq) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'NEST_TRANSITION_UNSUPPORTED',
        );
      }
    }
    if (badProfile(left) || badProfile(right)) {
      throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
    }

    // Runtime handle availability (rate 1).
    void checkHandle(
      Map clip,
      AudioEqualPowerContribution c,
      Q need, {
      required bool tail,
    }) {
      if (c.freeze) return;
      if (need == Q.of(0)) return;
      final src = clip['sourceRange'];
      final ss = src is Map ? _q(src['start']) : null;
      final sd = src is Map ? _q(src['duration']) : null;
      final dur = streamDuration(clip);
      if (ss == null || sd == null || dur == null) {
        throw const StudioException('TRANSITION_HANDLE_MISSING');
      }
      final Q available;
      if (!c.reverse) {
        available = tail ? dur - ss - sd : ss;
      } else {
        // Mirrored: the timeline tail reads earlier source, the timeline
        // head reads later source.
        available = tail ? ss : dur - ss - sd;
      }
      if (available < need) {
        throw const StudioException('TRANSITION_HANDLE_MISSING');
      }
    }

    for (final i in li) {
      checkHandle(left, contributions[i], after, tail: true);
    }
    for (final i in ri) {
      checkHandle(right, contributions[i], before, tail: false);
    }

    final windowStart = cut - before, windowEnd = cut + after;
    if (_si(windowEnd) <= _si(windowStart)) {
      throw const StudioException('TRANSITION_RANGE');
    }
    for (final i in li) {
      tailExt[i] = tailExt[i] + after;
      windows[i].add(
        AudioEqualPowerWindow(start: windowStart, end: windowEnd, role: 'left'),
      );
    }
    for (final i in ri) {
      headExt[i] = headExt[i] + before;
      windows[i].add(
        AudioEqualPowerWindow(
          start: windowStart,
          end: windowEnd,
          role: 'right',
        ),
      );
    }
  }

  for (var i = 0; i < contributions.length; i++) {
    if (windows[i].isEmpty) continue;
    out[i] = AudioEqualPowerSegmentPlan(
      headExt: headExt[i],
      tailExt: tailExt[i],
      windows: windows[i],
    );
  }
  return out;
}

/// Rewrite one prepareAudio [segment] in place for [plan].
///
/// [segment] must already carry the unextended `destStart`, `sampleCount`,
/// `decodeSampleCount` and `startSample`. No-op when [plan] is null.
void applyAudioEqualPowerSegmentPlan(
  Map<String, dynamic> segment, {
  required AudioEqualPowerSegmentPlan? plan,
  required Q rootStart,
  required Q rootDuration,
  required bool reverse,
  required int programSampleCount,
}) {
  if (plan == null) return;
  final origDestStart = segment['destStart'] as int;
  final origSampleCount = segment['sampleCount'] as int;
  final origEnd = origDestStart + origSampleCount;
  final newStart = rootStart - plan.headExt;
  final newEnd = rootStart + rootDuration + plan.tailExt;
  final destStart = _si(newStart);
  final endSample = _si(newEnd);
  final sampleCount = endSample - destStart;
  if (destStart < 0 ||
      sampleCount < 1 ||
      destStart + sampleCount > programSampleCount) {
    throw const StudioException('AUDIO_SEGMENT_RANGE');
  }
  var startSample = segment['startSample'] as int;
  if (reverse) {
    startSample -= endSample - origEnd;
  } else {
    startSample -= origDestStart - destStart;
  }
  segment['destStart'] = destStart;
  segment['sampleCount'] = sampleCount;
  segment['decodeSampleCount'] = sampleCount;
  segment['startSample'] = startSample;
  segment['pecAudioEqualPower'] = {
    'windows': [
      for (final w in plan.windows)
        {'startSample': _si(w.start), 'endSample': _si(w.end), 'role': w.role},
    ],
    'curveOriginSample': origDestStart,
    'curveEndSample': origEnd,
  };
}

/// Plan and rewrite [segments] (one per resolved contribution, same order)
/// for every active `audioEqualPower` transition. Shared by the product-shell
/// evaluator, SDK `playTimeline` and SDK `exportVideo`.
///
/// [pecAudioRetimeByIndex], when given, supplies each contribution's
/// `pecAudioRetime` (`'reverse'`, `'silence'` or null). SDK paths pass null.
/// Returns immediately (segments untouched) when the document has no enabled
/// `audioEqualPower` transition.
void applyAudioEqualPowerToProgramAudioSegments({
  required Map<String, dynamic> document,
  required List<ResolvedNestedAudioContribution> contributions,
  required List<Map<String, dynamic>> segments,
  List<String?>? pecAudioRetimeByIndex,
  required int programSampleCount,
}) {
  final transitions = document['transitions'];
  if (transitions is! List ||
      !transitions.any(
        (t) =>
            t is Map && t['enabled'] == true && t['kind'] == 'audioEqualPower',
      )) {
    return;
  }
  if (segments.length != contributions.length) {
    throw const StudioException('AUDIO_SEGMENT_RANGE');
  }
  final inputs = <AudioEqualPowerContribution>[
    for (var i = 0; i < contributions.length; i++)
      AudioEqualPowerContribution(
        leafClipId: contributions[i].leafClipId,
        rootTrackId: contributions[i].rootTrackId,
        rootStart: contributions[i].rootStart,
        rootDuration: contributions[i].rootDuration,
        leafSourceStart: contributions[i].leafSourceStart,
        leafSourceDuration: contributions[i].leafSourceDuration,
        isNested: contributions[i].isNested,
        embeddedFromVideo: contributions[i].embeddedFromVideo,
        reverse:
            pecAudioRetimeByIndex != null &&
            pecAudioRetimeByIndex[i] == 'reverse',
        freeze:
            pecAudioRetimeByIndex != null &&
            pecAudioRetimeByIndex[i] == 'silence',
      ),
  ];
  final plans = planAudioEqualPowerTransitions(
    document: document,
    contributions: inputs,
  );
  for (var i = 0; i < segments.length; i++) {
    applyAudioEqualPowerSegmentPlan(
      segments[i],
      plan: plans[i],
      rootStart: contributions[i].rootStart,
      rootDuration: contributions[i].rootDuration,
      reverse: inputs[i].reverse,
      programSampleCount: programSampleCount,
    );
  }
}

/// Program sample count for a sequence duration JSON value.
int audioEqualPowerProgramSampleCount(Object? duration) =>
    _si(Q.fromJson(Map<String, dynamic>.from(duration as Map)));
