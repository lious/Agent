import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Outcome of one explicit source-interval crop of one source-anchored caption.
///
/// [refusal] is set only for the refusals that the agreed design leaves without
/// a rejection code (`notConfirmed`, `notSourceAnchored`, `noSourceIntersection`).
/// Refusals that already have a code throw [StudioException] instead.
enum ExplicitSourceCaptionCropRefusal {
  notConfirmed,
  notSourceAnchored,
  noSourceIntersection,
}

/// What the intersection of the removed source interval and the caption source
/// window did to the caption.
enum ExplicitSourceCaptionCropShape {
  trimmedStart,
  trimmedEnd,
  split,
  croppedEmpty,
}

final class ExplicitSourceCaptionCropResult {
  const ExplicitSourceCaptionCropResult._({
    required this.document,
    required this.applied,
    this.refusal,
    this.shape,
    this.rightCaptionId,
  });

  /// The document after the crop, or the unchanged input when refused.
  final ProjectDocument document;
  final bool applied;
  final ExplicitSourceCaptionCropRefusal? refusal;
  final ExplicitSourceCaptionCropShape? shape;

  /// New id of the right piece after a middle split.
  final String? rightCaptionId;
}

Map<String, dynamic> _detached(ProjectDocument p) =>
    jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;

TimeRange _range(Map r) =>
    TimeRange(Q.fromJson(r['start']), Q.fromJson(r['duration']));

Map<String, Object?> _rangeJson(Q start, Q duration) => {
  'start': start.toJson(),
  'duration': duration.toJson(),
};

/// Explicit source-interval crop, document layer only.
///
/// [removeStart] and [removeDuration] are offsets from the host clip's
/// `sourceRange.start`, the same coordinate system as a source anchor's
/// `anchor.range`. [confirmed] is the explicit confirmation flag: without it
/// nothing is written. This does not call [applyCaptionIntervalEdit]; ordinary
/// interval edits keep refusing source-anchored captions with
/// `ANCHOR_OUT_OF_RANGE`.
ExplicitSourceCaptionCropResult applyExplicitSourceCaptionCrop(
  ProjectDocument document, {
  required String captionId,
  required Q removeStart,
  required Q removeDuration,
  required bool confirmed,
  required String Function() newId,
}) {
  ExplicitSourceCaptionCropResult refused(
    ExplicitSourceCaptionCropRefusal refusal,
  ) => ExplicitSourceCaptionCropResult._(
    document: document,
    applied: false,
    refusal: refusal,
  );

  if (!confirmed) {
    return refused(ExplicitSourceCaptionCropRefusal.notConfirmed);
  }

  final d = _detached(document);
  final captions = (d['captions'] as List).cast<Map>();
  final index = captions.indexWhere((c) => c['id'] == captionId);
  if (index < 0) {
    throw const StudioException('REF_NOT_FOUND', '/captions');
  }
  final cue = captions[index];
  final anchor = cue['anchor'] as Map;
  if (anchor['kind'] != 'source') {
    return refused(ExplicitSourceCaptionCropRefusal.notSourceAnchored);
  }

  final hosts = _sourceCropHosts(d);
  final host = hosts[anchor['clipId']];
  if (host == null) {
    throw const StudioException('REF_NOT_FOUND', '/captions/anchor');
  }
  // Throws TIME_MAP_MISMATCH for a non-linear or non-positive host time map.
  _sourceCropLinearRate(host);
  // G3 speed-curve alignment (same contract as SplitClip/TrimClip/TrimPlanner):
  // refuse source-caption crop on hosts carrying an active studio.fx/speedCurve.
  if (speedCurveMapForClip(d, host) != null) {
    throw const StudioException(speedCurveEditRequiresConstantRate);
  }

  if (removeDuration <= Q.of(0)) {
    throw const StudioException('INVALID_TIME_RANGE');
  }

  final source = _range(anchor['range'] as Map);
  final s = source.start, e = source.end;
  final rStart = removeStart, rEnd = removeStart + removeDuration;
  final iStart = s > rStart ? s : rStart;
  final iEnd = e < rEnd ? e : rEnd;
  if (iStart >= iEnd) {
    return refused(ExplicitSourceCaptionCropRefusal.noSourceIntersection);
  }

  final trackId = cue['trackId'] as String;
  final locked = (d['sequences'][0]['tracks'] as List).any(
    (t) => t['id'] == trackId && t['kind'] == 'caption' && t['locked'] == true,
  );
  if (locked) {
    throw const StudioException('FIELD_LOCKED');
  }

  final keepsStart = iStart > s;
  final keepsEnd = iEnd < e;
  Map<String, dynamic> piece(Q start, Q end) {
    final local = TimeRange(start, end - start);
    // Same linear projection the existing source anchors use.
    final projected = projectSourceCaptionTimeline(host, local);
    final next = jsonDecode(jsonEncode(cue)) as Map<String, dynamic>;
    (next['anchor'] as Map)['range'] = _rangeJson(local.start, local.duration);
    next['timelineRange'] = _rangeJson(projected.start, projected.duration);
    return next;
  }

  final ExplicitSourceCaptionCropShape shape;
  String? rightId;
  if (!keepsStart && !keepsEnd) {
    shape = ExplicitSourceCaptionCropShape.croppedEmpty;
    captions.removeAt(index);
  } else if (keepsStart && keepsEnd) {
    shape = ExplicitSourceCaptionCropShape.split;
    final left = piece(s, iStart);
    final right = piece(iEnd, e);
    rightId = newId();
    if (captions.any((c) => c['id'] == rightId)) {
      throw const StudioException('DUPLICATE_ID');
    }
    right['id'] = rightId;
    right['version'] = '1';
    captions[index] = left;
    captions.insert(index + 1, right);
  } else if (keepsEnd) {
    shape = ExplicitSourceCaptionCropShape.trimmedStart;
    captions[index] = piece(iEnd, e);
  } else {
    shape = ExplicitSourceCaptionCropShape.trimmedEnd;
    captions[index] = piece(s, iStart);
  }

  // Validate the whole result before handing it back; failure leaves the
  // caller's document untouched because we only ever edited the detached copy.
  final after = ProjectDocument.fromJson(d);
  return ExplicitSourceCaptionCropResult._(
    document: after,
    applied: true,
    shape: shape,
    rightCaptionId: rightId,
  );
}

Map<String, Map> _sourceCropHosts(Map d) {
  final clips = <String, Map>{};
  for (final t in (d['sequences'] as List).first['tracks'] as List) {
    for (final c in t['items']) {
      if (c['source'] != null &&
          (t['kind'] == 'video' || t['kind'] == 'audio')) {
        clips[c['id'] as String] = c as Map;
      }
    }
  }
  return clips;
}

Q _sourceCropLinearRate(Map clip) {
  final tm = clip['timeMap'];
  if (tm is! Map || tm['kind'] != 'linear') {
    throw const StudioException('TIME_MAP_MISMATCH');
  }
  final rate = Q.fromJson(tm['rate']);
  if (rate <= Q.of(0)) {
    throw const StudioException('TIME_MAP_MISMATCH');
  }
  return rate;
}
