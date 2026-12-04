/// Deterministic Cartesian expansion, validation, and estimation for
/// a [DeliverableMatrixSpec].
/// Web-safe: this library does not import the dart IO library.
library;

import 'deliverable_matrix_json.dart';
import 'deliverable_matrix_plan.dart';
import 'deliverable_matrix_spec.dart';
import 'deliverable_matrix_types.dart';
import 'deliverable_matrix_validate.dart';

/// Expands a [DeliverableMatrixSpec] into a stably ordered
/// [DeliverableMatrixPlan]. Shuffling the input dimension lists never
/// changes the plan's variants, issues, JSON, or Markdown.
final class DeliverableMatrixPlanner {
  /// Creates a planner. The type is stateless; instances are interchangeable.
  const DeliverableMatrixPlanner();

  /// Expand, validate, estimate, and prioritize [spec].
  DeliverableMatrixPlan plan(DeliverableMatrixSpec spec) {
    final dropped = <_Combination>[];
    final kept = <_Combination>[];
    for (final aspect in spec.aspects) {
      for (final subtitle in spec.subtitleVariants) {
        for (final mix in spec.audioMixes) {
          for (final watermark in spec.watermarkModes) {
            final combination = _Combination(
              aspect: aspect,
              subtitle: subtitle,
              audioMix: mix,
              watermark: watermark,
            );
            if (_isRejected(spec.filterRules, combination)) {
              dropped.add(combination);
            } else {
              kept.add(combination);
            }
          }
        }
      }
    }

    final issues = <DeliverableMatrixIssue>[];
    _collectSpecMetadataIssues(spec, issues);
    if (dropped.isNotEmpty) {
      issues.add(
        DeliverableMatrixIssue(
          issueId: 'filtered_combinations:${dropped.length}',
          code: DeliverableMatrixIssueCode.filteredCombinations,
          category: DeliverableMatrixIssueCategory.matrix,
          severity: DeliverableMatrixIssueSeverity.info,
          message:
              'Filter rules removed ${dropped.length} combination'
              '${dropped.length == 1 ? '' : 's'} from the Cartesian product.',
          remediation:
              'Review filterRules if a required deliverable was dropped.',
        ),
      );
    }

    if (kept.isEmpty) {
      issues.add(
        DeliverableMatrixIssue(
          issueId: 'empty_matrix',
          code: DeliverableMatrixIssueCode.emptyMatrix,
          category: DeliverableMatrixIssueCategory.matrix,
          severity: DeliverableMatrixIssueSeverity.blocker,
          message:
              'The matrix is empty after applying combination filters; '
              'no deliverable can be dispatched.',
          remediation:
              'Add at least one unfiltered aspect, subtitle, audio-mix, '
              'and watermark combination.',
        ),
      );
      issues.sort(compareDeliverableMatrixIssues);
      return _assemblePlan(
        spec: spec,
        drafts: const <_Draft>[],
        issues: issues,
      );
    }

    final drafts = <_Draft>[
      for (final combination in kept) _buildDraft(spec, combination),
    ];

    _collectFilenameCollisions(drafts, issues);
    for (final draft in drafts) {
      _collectPathIssues(draft, issues);
      _collectVariantMetadataIssues(spec, draft, issues);
      _collectSafeZoneIssues(spec, draft, issues);
    }

    issues.sort(compareDeliverableMatrixIssues);
    return _assemblePlan(spec: spec, drafts: drafts, issues: issues);
  }
}

class _Combination {
  const _Combination({
    required this.aspect,
    required this.subtitle,
    required this.audioMix,
    required this.watermark,
  });

  final DeliverableAspectSpec aspect;
  final DeliverableSubtitleVariant subtitle;
  final DeliverableAudioMix audioMix;
  final DeliverableWatermarkMode watermark;
}

class _Draft {
  _Draft({
    required this.combination,
    required this.variantKey,
    required this.fileName,
    required this.videoBitrateKbps,
    required this.audioBitrateKbps,
    required this.estimatedSizeMb,
    required this.estimatedRenderSeconds,
    required this.queuePriority,
  });

  final _Combination combination;
  final String variantKey;
  final String fileName;
  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final double estimatedSizeMb;
  final double estimatedRenderSeconds;
  final int queuePriority;
}

bool _isRejected(List<DeliverableFilterRule> rules, _Combination combination) {
  for (final rule in rules) {
    if (rule.rejects(
      subtitleMode: combination.subtitle.mode,
      audioMix: combination.audioMix,
      watermark: combination.watermark,
    )) {
      return true;
    }
  }
  return false;
}

_Draft _buildDraft(DeliverableMatrixSpec spec, _Combination combination) {
  final aspect = combination.aspect;
  final videoKbps = aspect.videoBitrateKbps;
  final audioKbps = aspect.audioBitrateKbps;
  final mediaBytes =
      (videoKbps + audioKbps) * (1000.0 / 8.0) * spec.durationSeconds;
  final totalBytes = mediaBytes * (1.0 + spec.ext.muxingOverheadRatio);
  final estimatedSizeMb = canonicalizeFinite(
    totalBytes / (1024.0 * 1024.0),
    'estimatedSizeMb',
  );
  final overlay =
      1.0 +
      (combination.subtitle.mode.isBurnedIn ? kBurnedInRenderOverhead : 0.0) +
      (combination.watermark.isReview ? kWatermarkRenderOverhead : 0.0) +
      (combination.subtitle.mode == DeliverableSubtitleMode.softSidecar
          ? kSoftSidecarRenderOverhead
          : 0.0);
  final pixelFactor = aspect.pixelCount / kDeliverableReferencePixels;
  final fpsFactor = aspect.frameRate / kDeliverableReferenceFps;
  final estimatedRenderSeconds = canonicalizeFinite(
    spec.durationSeconds * pixelFactor * fpsFactor * overlay,
    'estimatedRenderSeconds',
  );
  return _Draft(
    combination: combination,
    variantKey: _variantKey(combination),
    fileName: _renderFileName(spec, combination),
    videoBitrateKbps: videoKbps,
    audioBitrateKbps: audioKbps,
    estimatedSizeMb: estimatedSizeMb,
    estimatedRenderSeconds: estimatedRenderSeconds,
    queuePriority: _queuePriority(combination),
  );
}

String _variantKey(_Combination combination) {
  final aspect = combination.aspect;
  return '${aspect.aspectRatio.id}|'
      '${aspect.resolutionLabel}|'
      '${formatCanonicalDouble(aspect.frameRate)}|'
      '${combination.subtitle.locale}|'
      '${combination.subtitle.mode.id}|'
      '${combination.audioMix.id}|'
      '${combination.watermark.id}';
}

String _renderFileName(DeliverableMatrixSpec spec, _Combination combination) {
  final replacements = <String, String>{
    'project': spec.projectName,
    'aspect': combination.aspect.fileToken,
    'locale': combination.subtitle.locale,
    'mix': combination.audioMix.id,
    'date': spec.deliveryDate,
    'ext': spec.ext.id,
    'subtitle': combination.subtitle.mode.id,
    'watermark': combination.watermark.id,
    'version': spec.versionTag ?? '',
    'client': spec.clientName ?? '',
    'width': '${combination.aspect.width}',
    'height': '${combination.aspect.height}',
    'fps': formatCanonicalDouble(combination.aspect.frameRate),
  };
  final buffer = StringBuffer();
  final template = spec.namingTemplate;
  var index = 0;
  while (index < template.length) {
    final start = template.indexOf('{', index);
    if (start < 0) {
      buffer.write(template.substring(index));
      break;
    }
    buffer.write(template.substring(index, start));
    final end = template.indexOf('}', start + 1);
    if (end < 0) {
      buffer.write(template.substring(start));
      break;
    }
    final token = template.substring(start + 1, end);
    buffer.write(replacements[token] ?? '{$token}');
    index = end + 1;
  }
  final rendered = buffer.toString();
  return rendered.isEmpty ? '(empty)' : rendered;
}

int _queuePriority(_Combination combination) {
  final aspectIndex = combination.aspect.aspectRatio.index;
  final roleIndex = combination.watermark.isReview
      ? 0
      : (combination.subtitle.mode.isCleanFeed &&
                !combination.watermark.isReview
            ? 1
            : 2);
  final mixIndex = combination.audioMix.index;
  return aspectIndex * 100 + roleIndex * 10 + mixIndex;
}

int _compareDrafts(_Draft a, _Draft b) {
  final priority = a.queuePriority.compareTo(b.queuePriority);
  if (priority != 0) {
    return priority;
  }
  return a.variantKey.compareTo(b.variantKey);
}

void _collectSpecMetadataIssues(
  DeliverableMatrixSpec spec,
  List<DeliverableMatrixIssue> issues,
) {
  if (spec.projectName.isEmpty) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'metadata:project_name',
        code: DeliverableMatrixIssueCode.missingProjectName,
        category: DeliverableMatrixIssueCategory.metadata,
        severity: DeliverableMatrixIssueSeverity.blocker,
        message:
            'Project name is missing; deliverable file names are incomplete.',
        remediation: 'Set projectName to a non-empty, path-safe identifier.',
      ),
    );
  }
  if (spec.deliveryDate.isEmpty) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'metadata:delivery_date',
        code: DeliverableMatrixIssueCode.missingDeliveryDate,
        category: DeliverableMatrixIssueCategory.metadata,
        severity: DeliverableMatrixIssueSeverity.blocker,
        message:
            'Delivery date is missing; deliverable file names are incomplete.',
        remediation:
            'Set deliveryDate to a path-safe value such as YYYY-MM-DD.',
      ),
    );
  }
  if (spec.namingTemplate.contains('{version}') && spec.versionTag == null) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'metadata:version_tag',
        code: DeliverableMatrixIssueCode.missingVersionTag,
        category: DeliverableMatrixIssueCategory.metadata,
        severity: DeliverableMatrixIssueSeverity.warning,
        message:
            'Naming template includes {version} but versionTag is missing.',
        remediation:
            'Provide a versionTag or remove {version} from the template.',
      ),
    );
  }
  if (spec.namingTemplate.contains('{client}') && spec.clientName == null) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'metadata:client_name',
        code: DeliverableMatrixIssueCode.missingClientName,
        category: DeliverableMatrixIssueCategory.metadata,
        severity: DeliverableMatrixIssueSeverity.warning,
        message: 'Naming template includes {client} but clientName is missing.',
        remediation:
            'Provide a clientName or remove {client} from the template.',
      ),
    );
  }
  if (spec.projectName.isNotEmpty) {
    final projectIssue = _describeIllegalPath(spec.projectName);
    if (projectIssue != null) {
      issues.add(
        DeliverableMatrixIssue(
          issueId: 'illegal_path:project_name',
          code: projectIssue.code,
          category: DeliverableMatrixIssueCategory.illegalPath,
          severity: DeliverableMatrixIssueSeverity.blocker,
          message:
              'Project name "${spec.projectName}" is not a legal path token: '
              '${projectIssue.reason}.',
          remediation:
              'Remove reserved device names, control characters, ".." and '
              'characters / \\ : * ? " < > | from projectName.',
        ),
      );
    }
  }
}

void _collectFilenameCollisions(
  List<_Draft> drafts,
  List<DeliverableMatrixIssue> issues,
) {
  final groups = <String, List<_Draft>>{};
  for (final draft in drafts) {
    final key = draft.fileName.toLowerCase();
    groups.putIfAbsent(key, () => <_Draft>[]).add(draft);
  }
  final collisionKeys = groups.keys.toList()..sort();
  for (final key in collisionKeys) {
    final group = groups[key]!;
    if (group.length < 2) {
      continue;
    }
    final keys = [for (final draft in group) draft.variantKey]..sort();
    final names = {for (final draft in group) draft.fileName}.toList()..sort();
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'filename_collision:$key',
        code: DeliverableMatrixIssueCode.filenameCollision,
        category: DeliverableMatrixIssueCategory.filenameCollision,
        severity: DeliverableMatrixIssueSeverity.blocker,
        message:
            'File name "${names.first}" is shared by ${group.length} '
            'deliverables; the naming template does not distinguish every '
            'dimension.',
        remediation:
            'Add distinguishing placeholders such as {aspect}, {locale}, '
            '{subtitle}, {mix}, or {watermark} to the naming template.',
        relatedVariantKeys: keys,
        relatedFileNames: names,
      ),
    );
  }
}

void _collectPathIssues(_Draft draft, List<DeliverableMatrixIssue> issues) {
  final fileIssue = _describeIllegalPath(draft.fileName, isFileName: true);
  if (fileIssue != null) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'illegal_path:file:${draft.variantKey}',
        code: fileIssue.code,
        category: DeliverableMatrixIssueCategory.illegalPath,
        severity: DeliverableMatrixIssueSeverity.blocker,
        message:
            'Rendered file name "${draft.fileName}" is not path-safe: '
            '${fileIssue.reason}.',
        remediation:
            'Sanitize project, date, locale, and template tokens so the '
            'rendered file name contains no illegal path characters.',
        relatedVariantKeys: [draft.variantKey],
        relatedFileNames: [draft.fileName],
      ),
    );
  }
}

void _collectVariantMetadataIssues(
  DeliverableMatrixSpec spec,
  _Draft draft,
  List<DeliverableMatrixIssue> issues,
) {
  final subtitle = draft.combination.subtitle;
  final locales = spec.availableLocales;
  if (locales != null && subtitle.mode.carriesSubtitles) {
    final allowed = <String>{
      for (final locale in locales) locale.toLowerCase(),
    };
    if (!allowed.contains(subtitle.locale.toLowerCase())) {
      issues.add(
        DeliverableMatrixIssue(
          issueId: 'metadata:locale:${subtitle.locale}:${draft.variantKey}',
          code: DeliverableMatrixIssueCode.unknownLocale,
          category: DeliverableMatrixIssueCategory.metadata,
          severity: DeliverableMatrixIssueSeverity.blocker,
          message:
              'Requested subtitle locale "${subtitle.locale}" is not in the '
              'available locale inventory (${locales.join(', ')}).',
          remediation:
              'Add a matching subtitle track for ${subtitle.locale} or remove '
              'that language from the matrix.',
          relatedVariantKeys: [draft.variantKey],
          relatedFileNames: [draft.fileName],
        ),
      );
    }
  }

  if (subtitle.mode.isCleanFeed && draft.combination.watermark.isReview) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'metadata:clean_feed_watermark:${draft.variantKey}',
        code: DeliverableMatrixIssueCode.cleanFeedWithWatermark,
        category: DeliverableMatrixIssueCategory.metadata,
        severity: DeliverableMatrixIssueSeverity.blocker,
        message:
            'Clean-feed variant "${draft.fileName}" is paired with a review '
            'watermark, which is not a valid master delivery.',
        remediation:
            'Apply exclude_clean_feed_with_watermark or drop the review '
            'watermark from clean_feed variants.',
        relatedVariantKeys: [draft.variantKey],
        relatedFileNames: [draft.fileName],
      ),
    );
  }
}

void _collectSafeZoneIssues(
  DeliverableMatrixSpec spec,
  _Draft draft,
  List<DeliverableMatrixIssue> issues,
) {
  final aspect = draft.combination.aspect;
  if (_requiresCrop(spec, aspect) && !spec.hasSafeZoneVerified) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'safe_zone:crop:${draft.variantKey}',
        code: DeliverableMatrixIssueCode.safeZoneUnverified,
        category: DeliverableMatrixIssueCategory.safeZone,
        severity: DeliverableMatrixIssueSeverity.warning,
        message:
            'Source ${spec.sourceWidth}x${spec.sourceHeight} must be cropped '
            'to ${aspect.displayLabel}; the output safe zone has not been verified.',
        remediation:
            'Reframe titles and faces into the ${aspect.aspectRatio.id} safe '
            'zone, then set hasSafeZoneVerified to true.',
        relatedVariantKeys: [draft.variantKey],
        relatedFileNames: [draft.fileName],
      ),
    );
  }
  if (draft.combination.subtitle.mode.isBurnedIn &&
      aspect.aspectRatio.isVerticalSocial) {
    issues.add(
      DeliverableMatrixIssue(
        issueId: 'safe_zone:hud:${draft.variantKey}',
        code: DeliverableMatrixIssueCode.burnedSubtitleVerticalHud,
        category: DeliverableMatrixIssueCategory.safeZone,
        severity: DeliverableMatrixIssueSeverity.warning,
        message:
            'Burned-in subtitles on ${aspect.aspectRatio.id} may collide with '
            'platform HUD / caption chrome in the top and bottom safe margins.',
        remediation:
            'Keep burned-in captions inside the vertical safe zone '
            '(top ${formatCanonicalDouble(aspect.safeZone.top)}, bottom '
            '${formatCanonicalDouble(aspect.safeZone.bottom)}) or switch to a '
            'soft sidecar / clean feed.',
        relatedVariantKeys: [draft.variantKey],
        relatedFileNames: [draft.fileName],
      ),
    );
  }
}

bool _requiresCrop(DeliverableMatrixSpec spec, DeliverableAspectSpec aspect) {
  if (spec.sourceHeight <= 0) {
    return false;
  }
  final sourceRatio = spec.sourceWidth / spec.sourceHeight;
  final targetRatio = aspect.aspectRatio.numericRatio;
  final delta = (sourceRatio - targetRatio).abs();
  return delta > 0.02;
}

class _PathProblem {
  const _PathProblem(this.code, this.reason);

  final String code;
  final String reason;
}

_PathProblem? _describeIllegalPath(String value, {bool isFileName = false}) {
  if (value.isEmpty || value == '(empty)') {
    return const _PathProblem(
      DeliverableMatrixIssueCode.illegalPathCharacter,
      'the name is empty',
    );
  }
  if (value != value.trim()) {
    return const _PathProblem(
      DeliverableMatrixIssueCode.illegalPathCharacter,
      'leading or trailing whitespace is not allowed',
    );
  }
  if (value.contains('..')) {
    return const _PathProblem(
      DeliverableMatrixIssueCode.illegalPathCharacter,
      'the name contains ".."',
    );
  }
  for (final unit in value.codeUnits) {
    if (unit < 0x20 || unit == 0x7f) {
      return const _PathProblem(
        DeliverableMatrixIssueCode.illegalPathCharacter,
        'the name contains a control character',
      );
    }
  }
  const illegal = r'\/:*?"<>|';
  for (final rune in value.runes) {
    if (illegal.contains(String.fromCharCode(rune))) {
      return _PathProblem(
        DeliverableMatrixIssueCode.illegalPathCharacter,
        'the name contains illegal character "${String.fromCharCode(rune)}"',
      );
    }
  }
  if (_isReservedDeviceName(value, isFileName: isFileName)) {
    return const _PathProblem(
      DeliverableMatrixIssueCode.reservedDeviceName,
      'the name uses a reserved Windows device name',
    );
  }
  return null;
}

bool _isReservedDeviceName(String value, {required bool isFileName}) {
  const reserved = {
    'CON',
    'PRN',
    'AUX',
    'NUL',
    'COM1',
    'COM2',
    'COM3',
    'COM4',
    'COM5',
    'COM6',
    'COM7',
    'COM8',
    'COM9',
    'LPT1',
    'LPT2',
    'LPT3',
    'LPT4',
    'LPT5',
    'LPT6',
    'LPT7',
    'LPT8',
    'LPT9',
  };
  if (!isFileName) {
    return reserved.contains(value.toUpperCase());
  }
  final trimmed = value;
  final dot = trimmed.lastIndexOf('.');
  final stem = dot <= 0 ? trimmed : trimmed.substring(0, dot);
  return reserved.contains(stem.toUpperCase());
}

DeliverableMatrixPlan _assemblePlan({
  required DeliverableMatrixSpec spec,
  required List<_Draft> drafts,
  required List<DeliverableMatrixIssue> issues,
}) {
  final sortedDrafts = [...drafts]..sort(_compareDrafts);
  final globalBlockers = <DeliverableMatrixIssue>[
    for (final issue in issues)
      if (issue.severity == DeliverableMatrixIssueSeverity.blocker &&
          issue.relatedVariantKeys.isEmpty)
        issue,
  ];
  final variants = <DeliverableVariantItem>[];
  for (var index = 0; index < sortedDrafts.length; index++) {
    final draft = sortedDrafts[index];
    final related = <DeliverableMatrixIssue>[
      for (final issue in issues)
        if (issue.relatedVariantKeys.contains(draft.variantKey) ||
            (issue.severity == DeliverableMatrixIssueSeverity.blocker &&
                issue.relatedVariantKeys.isEmpty))
          issue,
    ];
    final blocked =
        globalBlockers.isNotEmpty ||
        related.any(
          (issue) => issue.severity == DeliverableMatrixIssueSeverity.blocker,
        );
    variants.add(
      DeliverableVariantItem(
        variantKey: draft.variantKey,
        fileName: draft.fileName,
        aspect: draft.combination.aspect,
        subtitle: draft.combination.subtitle,
        audioMix: draft.combination.audioMix,
        watermark: draft.combination.watermark,
        videoBitrateKbps: draft.videoBitrateKbps,
        audioBitrateKbps: draft.audioBitrateKbps,
        estimatedSizeMb: draft.estimatedSizeMb,
        estimatedRenderSeconds: draft.estimatedRenderSeconds,
        queuePriority: draft.queuePriority,
        priorityRank: index + 1,
        isBlocked: blocked,
        issueIds: [for (final issue in related) issue.issueId],
      ),
    );
  }

  var totalSize = 0.0;
  var totalRender = 0.0;
  var ready = 0;
  var blocked = 0;
  for (final item in variants) {
    totalSize += item.estimatedSizeMb;
    totalRender += item.estimatedRenderSeconds;
    if (item.isBlocked) {
      blocked += 1;
    } else {
      ready += 1;
    }
  }
  var blockers = 0;
  var warnings = 0;
  var infos = 0;
  for (final issue in issues) {
    switch (issue.severity) {
      case DeliverableMatrixIssueSeverity.blocker:
        blockers += 1;
      case DeliverableMatrixIssueSeverity.warning:
        warnings += 1;
      case DeliverableMatrixIssueSeverity.info:
        infos += 1;
    }
  }

  // Deduplicate illegal_path:project_name if it was added once per variant.
  final deduped = _dedupeIssues(issues);
  blockers = 0;
  warnings = 0;
  infos = 0;
  for (final issue in deduped) {
    switch (issue.severity) {
      case DeliverableMatrixIssueSeverity.blocker:
        blockers += 1;
      case DeliverableMatrixIssueSeverity.warning:
        warnings += 1;
      case DeliverableMatrixIssueSeverity.info:
        infos += 1;
    }
  }

  return DeliverableMatrixPlan(
    spec: spec,
    variants: variants,
    issues: deduped,
    totalVariants: variants.length,
    readyVariants: ready,
    blockedVariants: blocked,
    totalEstimatedSizeMb: canonicalizeFinite(totalSize, 'totalEstimatedSizeMb'),
    totalEstimatedRenderSeconds: canonicalizeFinite(
      totalRender,
      'totalEstimatedRenderSeconds',
    ),
    blockerCount: blockers,
    warningCount: warnings,
    infoCount: infos,
    canDispatchBatch: blockers == 0,
  );
}

List<DeliverableMatrixIssue> _dedupeIssues(
  List<DeliverableMatrixIssue> issues,
) {
  final seen = <String>{};
  final unique = <DeliverableMatrixIssue>[];
  for (final issue in issues) {
    if (seen.add(issue.issueId)) {
      unique.add(issue);
    }
  }
  // Merge related keys/names for project-name path issues that were
  // emitted once per variant under the same issue id.
  final merged = <DeliverableMatrixIssue>[];
  for (final issue in unique) {
    if (issue.issueId == 'illegal_path:project_name' ||
        issue.issueId == 'metadata:project_name' ||
        issue.issueId == 'metadata:delivery_date') {
      final keys = <String>{
        for (final candidate in issues)
          if (candidate.issueId == issue.issueId)
            ...candidate.relatedVariantKeys,
      }.toList()..sort();
      final names = <String>{
        for (final candidate in issues)
          if (candidate.issueId == issue.issueId) ...candidate.relatedFileNames,
      }.toList()..sort();
      merged.add(
        DeliverableMatrixIssue(
          issueId: issue.issueId,
          code: issue.code,
          category: issue.category,
          severity: issue.severity,
          message: issue.message,
          remediation: issue.remediation,
          relatedVariantKeys: keys,
          relatedFileNames: names,
        ),
      );
    } else {
      merged.add(issue);
    }
  }
  merged.sort(compareDeliverableMatrixIssues);
  return List.unmodifiable(merged);
}
