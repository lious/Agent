/// Deterministic highlight-reel / hook planner: scoring, de-dupe
/// merge, hook pinning, narrative-arc ordering, duration budgeting,
/// and FFmpeg `trim` / `atrim` / `concat` compilation.
/// Web-safe: no dart:io.
library;

import 'highlight_reel_config.dart';
import 'highlight_reel_json.dart';
import 'highlight_reel_models.dart';
import 'highlight_reel_plan.dart';

/// Compiles a validated [HighlightReelConfig] plus scored source
/// candidates into a deterministic [HighlightReelPlan]. The planner
/// never mutates its inputs and never imports dart:io.
final class HighlightReelPlanner {
  const HighlightReelPlanner();

  /// Plan a highlight reel from [candidates] on a source whose total
  /// duration is [sourceTotalDurationMs].
  ///
  /// An empty candidate list returns an empty plan (ratios are `0`,
  /// the filter graph is empty) without dividing by zero. Candidate
  /// identifiers must be unique, and every candidate interval must
  /// lie inside `[0, sourceTotalDurationMs]`.
  HighlightReelPlan plan({
    required List<HighlightCandidateSegment> candidates,
    required HighlightReelConfig config,
    required int sourceTotalDurationMs,
  }) {
    requireNonNegativeInt(sourceTotalDurationMs, 'sourceTotalDurationMs');
    if (sourceTotalDurationMs == 0 && candidates.isNotEmpty) {
      throw ArgumentError.value(
        sourceTotalDurationMs,
        'sourceTotalDurationMs',
        'must be > 0 when candidates are supplied',
      );
    }
    _validateCandidates(candidates, sourceTotalDurationMs);

    if (candidates.isEmpty) {
      return HighlightReelPlan(
        config: config,
        sourceTotalDurationMs: sourceTotalDurationMs,
        segments: const [],
        droppedCandidateCount: 0,
        mergedCandidateCount: 0,
        hasPinnedHook: false,
      );
    }

    final prepared = _mergeAndClamp(
      candidates: candidates,
      config: config,
      sourceTotalDurationMs: sourceTotalDurationMs,
    );
    var absorbed = 0;
    for (final item in prepared) {
      if (item.mergedSourceIds.length > 1) {
        absorbed += item.mergedSourceIds.length - 1;
      }
    }

    final selectedPrepared = _select(
      pool: prepared,
      config: config,
      sourceTotalDurationMs: sourceTotalDurationMs,
    );
    final selectedIds = <String>{};
    for (final item in selectedPrepared) {
      selectedIds.addAll(item.mergedSourceIds);
    }
    final dropped = [
      for (final candidate in candidates)
        if (!selectedIds.contains(candidate.id)) candidate.id,
    ].length;

    final selected = _assignReelTimes(selectedPrepared);
    return HighlightReelPlan(
      config: config,
      sourceTotalDurationMs: sourceTotalDurationMs,
      segments: selected,
      droppedCandidateCount: dropped,
      mergedCandidateCount: absorbed,
      hasPinnedHook:
          config.pinGoldenHookFirst &&
          selected.isNotEmpty &&
          selected.first.role == HighlightNarrativeRole.hook,
    );
  }

  static void _validateCandidates(
    List<HighlightCandidateSegment> candidates,
    int sourceTotalDurationMs,
  ) {
    final seen = <String>{};
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      if (!seen.add(candidate.id)) {
        throw ArgumentError.value(
          candidate.id,
          'candidates[$i].id',
          'duplicate candidate id',
        );
      }
      if (candidate.sourceEndMs > sourceTotalDurationMs) {
        throw ArgumentError.value(
          candidate.sourceEndMs,
          'candidates[$i].sourceEndMs',
          'must be <= sourceTotalDurationMs ($sourceTotalDurationMs)',
        );
      }
    }
  }

  static List<_PreparedSegment> _mergeAndClamp({
    required List<HighlightCandidateSegment> candidates,
    required HighlightReelConfig config,
    required int sourceTotalDurationMs,
  }) {
    final scored = [
      for (final candidate in candidates)
        _PreparedSegment.fromCandidate(candidate, config.weights),
    ];
    var current = _cluster(scored, config.mergeGapMs, config.weights);
    for (var iteration = 0; iteration < candidates.length + 4; iteration++) {
      final clamped = <_PreparedSegment>[];
      for (final item in current) {
        final cropped = _cropToMax(item, config.maxSegmentDurationMs);
        final expanded = _expandOrDrop(
          cropped,
          minDurationMs: config.minSegmentDurationMs,
          sourceTotalDurationMs: sourceTotalDurationMs,
        );
        if (expanded != null) {
          clamped.add(expanded);
        }
      }
      final remelted = _cluster(clamped, config.mergeGapMs, config.weights);
      if (_sameRanges(remelted, current)) {
        // After a remelt the union may again exceed max; crop once
        // more without expanding so the set stays stable.
        return [
          for (final item in remelted)
            _cropToMax(item, config.maxSegmentDurationMs),
        ];
      }
      current = remelted;
    }
    return [
      for (final item in current) _cropToMax(item, config.maxSegmentDurationMs),
    ];
  }

  static bool _sameRanges(List<_PreparedSegment> a, List<_PreparedSegment> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].sourceStartMs != b[i].sourceStartMs ||
          a[i].sourceEndMs != b[i].sourceEndMs ||
          a[i].id != b[i].id) {
        return false;
      }
    }
    return true;
  }

  static List<_PreparedSegment> _cluster(
    List<_PreparedSegment> items,
    int mergeGapMs,
    HighlightSignalWeights weights,
  ) {
    if (items.isEmpty) return const [];
    final ordered = List<_PreparedSegment>.from(items)
      ..sort((a, b) {
        final start = a.sourceStartMs.compareTo(b.sourceStartMs);
        if (start != 0) return start;
        final end = a.sourceEndMs.compareTo(b.sourceEndMs);
        if (end != 0) return end;
        return a.id.compareTo(b.id);
      });
    final clusters = <List<_PreparedSegment>>[];
    var group = <_PreparedSegment>[ordered.first];
    var groupEnd = ordered.first.sourceEndMs;
    for (var i = 1; i < ordered.length; i++) {
      final item = ordered[i];
      if (item.sourceStartMs <= groupEnd + mergeGapMs) {
        group.add(item);
        if (item.sourceEndMs > groupEnd) groupEnd = item.sourceEndMs;
      } else {
        clusters.add(group);
        group = <_PreparedSegment>[item];
        groupEnd = item.sourceEndMs;
      }
    }
    clusters.add(group);
    return [for (final cluster in clusters) _mergeCluster(cluster, weights)];
  }

  static _PreparedSegment _mergeCluster(
    List<_PreparedSegment> cluster,
    HighlightSignalWeights weights,
  ) {
    if (cluster.length == 1) return cluster.first;
    final orderedMembers = List<_PreparedSegment>.from(cluster)
      ..sort((a, b) {
        final start = a.sourceStartMs.compareTo(b.sourceStartMs);
        if (start != 0) return start;
        return a.id.compareTo(b.id);
      });
    var start = orderedMembers.first.sourceStartMs;
    var end = orderedMembers.first.sourceEndMs;
    var audio = 0.0;
    var visual = 0.0;
    var keyword = 0.0;
    var star = 0.0;
    var weight = 0.0;
    final ids = <String>[];
    final keywords = <String>[];
    final seenKeywords = <String>{};
    HighlightNarrativeRole? preferredRole;
    for (final item in orderedMembers) {
      if (item.sourceStartMs < start) start = item.sourceStartMs;
      if (item.sourceEndMs > end) end = item.sourceEndMs;
      final duration = item.sourceDurationMs.toDouble();
      audio += item.audioEnergy * duration;
      visual += item.visualMotion * duration;
      keyword += item.subtitleKeywordScore * duration;
      star += item.manualStarScore * duration;
      weight += duration;
      for (final id in item.mergedSourceIds) {
        if (!ids.contains(id)) ids.add(id);
      }
      for (final word in item.keywords) {
        if (seenKeywords.add(word)) keywords.add(word);
      }
      preferredRole = _mergePreferredRole(preferredRole, item.preferredRole);
    }
    final nucleus = List<_PreparedSegment>.from(cluster)
      ..sort(_comparePrepared);
    final audioEnergy = canonicalDouble(audio / weight, 'audioEnergy');
    final visualMotion = canonicalDouble(visual / weight, 'visualMotion');
    final subtitleKeywordScore = canonicalDouble(
      keyword / weight,
      'subtitleKeywordScore',
    );
    final manualStarScore = canonicalDouble(star / weight, 'manualStarScore');
    return _PreparedSegment(
      id: nucleus.first.id,
      mergedSourceIds: ids,
      sourceStartMs: start,
      sourceEndMs: end,
      audioEnergy: audioEnergy,
      visualMotion: visualMotion,
      subtitleKeywordScore: subtitleKeywordScore,
      manualStarScore: manualStarScore,
      compositeScore: weights.compositeScore(
        audioEnergy: audioEnergy,
        visualMotion: visualMotion,
        subtitleKeywordScore: subtitleKeywordScore,
        manualStarScore: manualStarScore,
      ),
      preferredRole: preferredRole,
      label: nucleus.first.label,
      keywords: keywords,
      nucleusStartMs: nucleus.first.nucleusStartMs,
      nucleusEndMs: nucleus.first.nucleusEndMs,
    );
  }

  static HighlightNarrativeRole? _mergePreferredRole(
    HighlightNarrativeRole? current,
    HighlightNarrativeRole? incoming,
  ) {
    if (incoming == null) return current;
    if (current == null) return incoming;
    if (current == HighlightNarrativeRole.hook ||
        incoming == HighlightNarrativeRole.hook) {
      return HighlightNarrativeRole.hook;
    }
    if (current == HighlightNarrativeRole.cta ||
        incoming == HighlightNarrativeRole.cta) {
      return HighlightNarrativeRole.cta;
    }
    if (current == HighlightNarrativeRole.climax ||
        incoming == HighlightNarrativeRole.climax) {
      return HighlightNarrativeRole.climax;
    }
    return current;
  }

  static _PreparedSegment _cropToMax(
    _PreparedSegment item,
    int maxSegmentDurationMs,
  ) {
    if (item.sourceDurationMs <= maxSegmentDurationMs) return item;
    final range = _windowAroundNucleus(
      startMs: item.sourceStartMs,
      endMs: item.sourceEndMs,
      nucleusStartMs: item.nucleusStartMs,
      nucleusEndMs: item.nucleusEndMs,
      targetDurationMs: maxSegmentDurationMs,
    );
    return item.withRange(range.start, range.end);
  }

  static _PreparedSegment? _expandOrDrop(
    _PreparedSegment item, {
    required int minDurationMs,
    required int sourceTotalDurationMs,
  }) {
    if (item.sourceDurationMs >= minDurationMs) return item;
    if (sourceTotalDurationMs < minDurationMs) return null;
    final need = minDurationMs - item.sourceDurationMs;
    final left = need ~/ 2;
    final right = need - left;
    var start = item.sourceStartMs - left;
    var end = item.sourceEndMs + right;
    if (start < 0) {
      end += -start;
      start = 0;
    }
    if (end > sourceTotalDurationMs) {
      start -= end - sourceTotalDurationMs;
      end = sourceTotalDurationMs;
    }
    if (start < 0) start = 0;
    if (end - start < minDurationMs) return null;
    return item.withRange(start, end);
  }

  /// Crop [startMs, endMs] down to [targetDurationMs] centred on the
  /// highest-scoring nucleus, then clamp the window into the parent
  /// range so the result always sits inside it.
  static ({int start, int end}) _windowAroundNucleus({
    required int startMs,
    required int endMs,
    required int nucleusStartMs,
    required int nucleusEndMs,
    required int targetDurationMs,
  }) {
    final duration = endMs - startMs;
    if (duration <= targetDurationMs) {
      return (start: startMs, end: endMs);
    }
    var nucleusStart = nucleusStartMs;
    var nucleusEnd = nucleusEndMs;
    if (nucleusStart < startMs) nucleusStart = startMs;
    if (nucleusEnd > endMs) nucleusEnd = endMs;
    if (nucleusEnd <= nucleusStart) {
      nucleusStart = startMs;
      nucleusEnd = endMs;
    }
    final nucleusDuration = nucleusEnd - nucleusStart;
    final center = nucleusStart + nucleusDuration ~/ 2;
    var start = center - targetDurationMs ~/ 2;
    var end = start + targetDurationMs;
    if (start < startMs) {
      start = startMs;
      end = startMs + targetDurationMs;
    }
    if (end > endMs) {
      end = endMs;
      start = endMs - targetDurationMs;
    }
    return (start: start, end: end);
  }

  static List<_PreparedSegment> _select({
    required List<_PreparedSegment> pool,
    required HighlightReelConfig config,
    required int sourceTotalDurationMs,
  }) {
    if (pool.isEmpty) return const [];

    final chosen = <_PreparedSegment>[];
    var remaining = config.targetDurationMs;
    var reservedHook = false;

    if (config.pinGoldenHookFirst) {
      final hook = _pickHook(pool);
      if (hook != null) {
        final cap = hook.sourceDurationMs < config.goldenHookMaxDurationMs
            ? hook.sourceDurationMs
            : config.goldenHookMaxDurationMs;
        final hookRange = _windowAroundNucleus(
          startMs: hook.sourceStartMs,
          endMs: hook.sourceEndMs,
          nucleusStartMs: hook.nucleusStartMs,
          nucleusEndMs: hook.nucleusEndMs,
          targetDurationMs: cap,
        );
        final cropped = hook.withRange(hookRange.start, hookRange.end);
        chosen.add(cropped.copyWithRole(HighlightNarrativeRole.hook));
        remaining -= cropped.sourceDurationMs;
        reservedHook = true;
      }
    }

    final used = <String>{for (final item in chosen) ...item.mergedSourceIds};
    final rest = [
      for (final item in pool)
        if (!used.contains(item.id) &&
            item.mergedSourceIds.every((id) => !used.contains(id)))
          item,
    ]..sort(_comparePrepared);

    for (final item in rest) {
      if (remaining <= 0) break;
      final duration = item.sourceDurationMs;
      if (duration <= remaining) {
        chosen.add(item);
        remaining -= duration;
        continue;
      }
      if (remaining >= config.minSegmentDurationMs) {
        final croppedRange = _windowAroundNucleus(
          startMs: item.sourceStartMs,
          endMs: item.sourceEndMs,
          nucleusStartMs: item.nucleusStartMs,
          nucleusEndMs: item.nucleusEndMs,
          targetDurationMs: remaining,
        );
        chosen.add(item.withRange(croppedRange.start, croppedRange.end));
        remaining = 0;
      }
    }

    return _assignRoles(
      chosen,
      sourceTotalDurationMs: sourceTotalDurationMs,
      hookReserved: reservedHook,
    );
  }

  static _PreparedSegment? _pickHook(List<_PreparedSegment> pool) {
    if (pool.isEmpty) return null;
    final explicit = [
      for (final item in pool)
        if (item.preferredRole == HighlightNarrativeRole.hook) item,
    ];
    final candidates = explicit.isNotEmpty ? explicit : pool;
    final ranked = List<_PreparedSegment>.from(candidates)
      ..sort(_comparePrepared);
    return ranked.first;
  }

  static List<_PreparedSegment> _assignRoles(
    List<_PreparedSegment> chosen, {
    required int sourceTotalDurationMs,
    required bool hookReserved,
  }) {
    if (chosen.isEmpty) return const [];

    _PreparedSegment? hook;
    final rest = <_PreparedSegment>[];
    if (hookReserved) {
      hook = chosen.first;
      rest.addAll(chosen.skip(1));
    } else {
      final explicitHooks = [
        for (final item in chosen)
          if (item.preferredRole == HighlightNarrativeRole.hook) item,
      ];
      if (explicitHooks.isNotEmpty) {
        final ranked = List<_PreparedSegment>.from(explicitHooks)
          ..sort(_comparePrepared);
        hook = ranked.first;
        for (final item in chosen) {
          if (item.id != hook.id) rest.add(item);
        }
      } else {
        rest.addAll(chosen);
      }
    }

    _PreparedSegment? cta;
    if (rest.isNotEmpty) {
      final explicitCta = [
        for (final item in rest)
          if (item.preferredRole == HighlightNarrativeRole.cta) item,
      ];
      if (explicitCta.isNotEmpty) {
        final ranked = List<_PreparedSegment>.from(explicitCta)
          ..sort(_comparePrepared);
        cta = ranked.first;
      } else {
        final threshold = (sourceTotalDurationMs * 4) ~/ 5;
        final nearEnd = [
          for (final item in rest)
            if (item.sourceEndMs >= threshold) item,
        ];
        if (nearEnd.isNotEmpty) {
          final ranked = List<_PreparedSegment>.from(nearEnd)
            ..sort(_comparePrepared);
          cta = ranked.first;
        } else if (rest.length >= 3) {
          final ranked = List<_PreparedSegment>.from(rest)
            ..sort((a, b) {
              final end = b.sourceEndMs.compareTo(a.sourceEndMs);
              if (end != 0) return end;
              return _comparePrepared(a, b);
            });
          cta = ranked.first;
        }
      }
    }

    final middle = [
      for (final item in rest)
        if (cta == null || item.id != cta.id) item,
    ];
    _PreparedSegment? climax;
    if (middle.isNotEmpty) {
      final ranked = List<_PreparedSegment>.from(middle)
        ..sort(_comparePrepared);
      climax = ranked.first;
    }
    final builds =
        [
          for (final item in middle)
            if (climax == null || item.id != climax.id) item,
        ]..sort((a, b) {
          final start = a.sourceStartMs.compareTo(b.sourceStartMs);
          if (start != 0) return start;
          return a.id.compareTo(b.id);
        });

    return [
      if (hook != null) hook.copyWithRole(HighlightNarrativeRole.hook),
      for (final item in builds)
        item.copyWithRole(HighlightNarrativeRole.build),
      if (climax != null) climax.copyWithRole(HighlightNarrativeRole.climax),
      if (cta != null) cta.copyWithRole(HighlightNarrativeRole.cta),
    ];
  }

  static List<HighlightSelectedSegment> _assignReelTimes(
    List<_PreparedSegment> ordered,
  ) {
    final segments = <HighlightSelectedSegment>[];
    var cursor = 0;
    for (final item in ordered) {
      final end = cursor + item.sourceDurationMs;
      segments.add(item.toSelected(reelStartMs: cursor, reelEndMs: end));
      cursor = end;
    }
    return segments;
  }

  static int _comparePrepared(_PreparedSegment a, _PreparedSegment b) {
    final score = b.compositeScore.compareTo(a.compositeScore);
    if (score != 0) return score;
    final star = b.manualStarScore.compareTo(a.manualStarScore);
    if (star != 0) return star;
    final start = a.sourceStartMs.compareTo(b.sourceStartMs);
    if (start != 0) return start;
    return a.id.compareTo(b.id);
  }
}

/// Internal scored / merged candidate used while planning.
final class _PreparedSegment {
  _PreparedSegment({
    required this.id,
    required List<String> mergedSourceIds,
    required this.sourceStartMs,
    required this.sourceEndMs,
    required this.audioEnergy,
    required this.visualMotion,
    required this.subtitleKeywordScore,
    required this.manualStarScore,
    required this.compositeScore,
    required this.preferredRole,
    required this.label,
    required List<String> keywords,
    int? nucleusStartMs,
    int? nucleusEndMs,
    this.role,
  }) : mergedSourceIds = unmodifiableList(mergedSourceIds),
       keywords = unmodifiableList(keywords),
       nucleusStartMs = nucleusStartMs ?? sourceStartMs,
       nucleusEndMs = nucleusEndMs ?? sourceEndMs;

  factory _PreparedSegment.fromCandidate(
    HighlightCandidateSegment candidate,
    HighlightSignalWeights weights,
  ) {
    return _PreparedSegment(
      id: candidate.id,
      mergedSourceIds: [candidate.id],
      sourceStartMs: candidate.sourceStartMs,
      sourceEndMs: candidate.sourceEndMs,
      audioEnergy: candidate.audioEnergy,
      visualMotion: candidate.visualMotion,
      subtitleKeywordScore: candidate.subtitleKeywordScore,
      manualStarScore: candidate.manualStarScore,
      compositeScore: weights.compositeScore(
        audioEnergy: candidate.audioEnergy,
        visualMotion: candidate.visualMotion,
        subtitleKeywordScore: candidate.subtitleKeywordScore,
        manualStarScore: candidate.manualStarScore,
      ),
      preferredRole: candidate.preferredRole,
      label: candidate.label,
      keywords: candidate.keywords,
    );
  }

  final String id;
  final List<String> mergedSourceIds;
  final int sourceStartMs;
  final int sourceEndMs;
  final int nucleusStartMs;
  final int nucleusEndMs;
  final double audioEnergy;
  final double visualMotion;
  final double subtitleKeywordScore;
  final double manualStarScore;
  final double compositeScore;
  final HighlightNarrativeRole? preferredRole;
  final String? label;
  final List<String> keywords;
  final HighlightNarrativeRole? role;

  int get sourceDurationMs => sourceEndMs - sourceStartMs;

  _PreparedSegment withRange(int startMs, int endMs) {
    return _PreparedSegment(
      id: id,
      mergedSourceIds: mergedSourceIds,
      sourceStartMs: startMs,
      sourceEndMs: endMs,
      audioEnergy: audioEnergy,
      visualMotion: visualMotion,
      subtitleKeywordScore: subtitleKeywordScore,
      manualStarScore: manualStarScore,
      compositeScore: compositeScore,
      preferredRole: preferredRole,
      label: label,
      keywords: keywords,
      nucleusStartMs: nucleusStartMs,
      nucleusEndMs: nucleusEndMs,
      role: role,
    );
  }

  _PreparedSegment copyWithRole(HighlightNarrativeRole role) {
    return _PreparedSegment(
      id: id,
      mergedSourceIds: mergedSourceIds,
      sourceStartMs: sourceStartMs,
      sourceEndMs: sourceEndMs,
      audioEnergy: audioEnergy,
      visualMotion: visualMotion,
      subtitleKeywordScore: subtitleKeywordScore,
      manualStarScore: manualStarScore,
      compositeScore: compositeScore,
      preferredRole: preferredRole,
      label: label,
      keywords: keywords,
      nucleusStartMs: nucleusStartMs,
      nucleusEndMs: nucleusEndMs,
      role: role,
    );
  }

  HighlightSelectedSegment toSelected({
    required int reelStartMs,
    required int reelEndMs,
  }) {
    final assigned = role ?? HighlightNarrativeRole.build;
    return HighlightSelectedSegment(
      segmentId: id,
      mergedSourceIds: mergedSourceIds,
      role: assigned,
      sourceStartMs: sourceStartMs,
      sourceEndMs: sourceEndMs,
      reelStartMs: reelStartMs,
      reelEndMs: reelEndMs,
      scores: HighlightScoreBreakdown(
        audioEnergy: audioEnergy,
        visualMotion: visualMotion,
        subtitleKeywordScore: subtitleKeywordScore,
        manualStarScore: manualStarScore,
        compositeScore: compositeScore,
      ),
    );
  }
}
