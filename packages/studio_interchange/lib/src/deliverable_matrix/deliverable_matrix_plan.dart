/// Planned deliverable items and the batch matrix report.
/// Web-safe: this library does not import the dart IO library.
library;

import 'deliverable_matrix_json.dart';
import 'deliverable_matrix_spec.dart';
import 'deliverable_matrix_types.dart';
import 'deliverable_matrix_validate.dart';

/// One expanded, estimated, and prioritized deliverable variant.
final class DeliverableVariantItem {
  factory DeliverableVariantItem({
    required String variantKey,
    required String fileName,
    required DeliverableAspectSpec aspect,
    required DeliverableSubtitleVariant subtitle,
    required DeliverableAudioMix audioMix,
    required DeliverableWatermarkMode watermark,
    required int videoBitrateKbps,
    required int audioBitrateKbps,
    required double estimatedSizeMb,
    required double estimatedRenderSeconds,
    required int queuePriority,
    required int priorityRank,
    required bool isBlocked,
    List<String>? issueIds,
  }) {
    final ids = [
      ...?issueIds,
    ].map((id) => requireNonEmptyString(id, 'issueIds')).toList()..sort();
    return DeliverableVariantItem._(
      variantKey: requireNonEmptyString(variantKey, 'variantKey'),
      fileName: requireRawFileName(fileName, 'fileName'),
      aspect: aspect,
      subtitle: subtitle,
      audioMix: audioMix,
      watermark: watermark,
      videoBitrateKbps: requireIntArg(
        videoBitrateKbps,
        'videoBitrateKbps',
        min: 1,
      ),
      audioBitrateKbps: requireIntArg(
        audioBitrateKbps,
        'audioBitrateKbps',
        min: 1,
      ),
      estimatedSizeMb: requireNonNegativeFinite(
        estimatedSizeMb,
        'estimatedSizeMb',
      ),
      estimatedRenderSeconds: requireNonNegativeFinite(
        estimatedRenderSeconds,
        'estimatedRenderSeconds',
      ),
      queuePriority: requireIntArg(queuePriority, 'queuePriority', min: 0),
      priorityRank: requireIntArg(priorityRank, 'priorityRank', min: 1),
      isBlocked: isBlocked,
      issueIds: List.unmodifiable(ids),
    );
  }

  const DeliverableVariantItem._({
    required this.variantKey,
    required this.fileName,
    required this.aspect,
    required this.subtitle,
    required this.audioMix,
    required this.watermark,
    required this.videoBitrateKbps,
    required this.audioBitrateKbps,
    required this.estimatedSizeMb,
    required this.estimatedRenderSeconds,
    required this.queuePriority,
    required this.priorityRank,
    required this.isBlocked,
    required this.issueIds,
  });

  final String variantKey;
  final String fileName;
  final DeliverableAspectSpec aspect;
  final DeliverableSubtitleVariant subtitle;
  final DeliverableAudioMix audioMix;
  final DeliverableWatermarkMode watermark;
  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final double estimatedSizeMb;
  final double estimatedRenderSeconds;

  /// Lower values dispatch first (review / primary aspect / clean master).
  final int queuePriority;

  /// 1-based position in the stably sorted dispatch queue.
  final int priorityRank;

  /// True when at least one related blocker applies to this variant.
  final bool isBlocked;
  final List<String> issueIds;

  factory DeliverableVariantItem.fromJson(
    Object? json, {
    String path = 'variant',
  }) {
    final map = asJsonMap(json, path);
    return DeliverableVariantItem(
      variantKey: requireJsonString(map['variantKey'], '$path.variantKey'),
      fileName: requireJsonString(map['fileName'], '$path.fileName'),
      aspect: DeliverableAspectSpec.fromJson(
        map['aspect'],
        path: '$path.aspect',
      ),
      subtitle: DeliverableSubtitleVariant.fromJson(
        map['subtitle'],
        path: '$path.subtitle',
      ),
      audioMix: DeliverableAudioMix.fromJson(
        map['audioMix'],
        path: '$path.audioMix',
      ),
      watermark: DeliverableWatermarkMode.fromJson(
        map['watermark'],
        path: '$path.watermark',
      ),
      videoBitrateKbps: requireJsonInt(
        map['videoBitrateKbps'],
        '$path.videoBitrateKbps',
        min: 1,
      ),
      audioBitrateKbps: requireJsonInt(
        map['audioBitrateKbps'],
        '$path.audioBitrateKbps',
        min: 1,
      ),
      estimatedSizeMb: requireJsonNonNegativeFinite(
        map['estimatedSizeMb'],
        '$path.estimatedSizeMb',
      ),
      estimatedRenderSeconds: requireJsonNonNegativeFinite(
        map['estimatedRenderSeconds'],
        '$path.estimatedRenderSeconds',
      ),
      queuePriority: requireJsonInt(
        map['queuePriority'],
        '$path.queuePriority',
        min: 0,
      ),
      priorityRank: requireJsonInt(
        map['priorityRank'],
        '$path.priorityRank',
        min: 1,
      ),
      isBlocked: requireJsonBool(map['isBlocked'], '$path.isBlocked'),
      issueIds: [
        for (final item in requireJsonList(map['issueIds'], '$path.issueIds'))
          requireJsonString(item, '$path.issueIds[]'),
      ],
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'aspect': aspect.toCanonicalJson(),
    'audioBitrateKbps': audioBitrateKbps,
    'audioMix': audioMix.id,
    'estimatedRenderSeconds': estimatedRenderSeconds,
    'estimatedSizeMb': estimatedSizeMb,
    'fileName': fileName,
    'isBlocked': isBlocked,
    'issueIds': issueIds,
    'priorityRank': priorityRank,
    'queuePriority': queuePriority,
    'subtitle': subtitle.toCanonicalJson(),
    'variantKey': variantKey,
    'videoBitrateKbps': videoBitrateKbps,
    'watermark': watermark.id,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is DeliverableVariantItem &&
      other.variantKey == variantKey &&
      other.fileName == fileName &&
      other.aspect == aspect &&
      other.subtitle == subtitle &&
      other.audioMix == audioMix &&
      other.watermark == watermark &&
      other.videoBitrateKbps == videoBitrateKbps &&
      other.audioBitrateKbps == audioBitrateKbps &&
      other.estimatedSizeMb == estimatedSizeMb &&
      other.estimatedRenderSeconds == estimatedRenderSeconds &&
      other.queuePriority == queuePriority &&
      other.priorityRank == priorityRank &&
      other.isBlocked == isBlocked &&
      listEquals(other.issueIds, issueIds);

  @override
  int get hashCode => Object.hash(
    variantKey,
    fileName,
    aspect,
    subtitle,
    audioMix,
    watermark,
    videoBitrateKbps,
    audioBitrateKbps,
    estimatedSizeMb,
    estimatedRenderSeconds,
    Object.hash(
      queuePriority,
      priorityRank,
      isBlocked,
      Object.hashAll(issueIds),
    ),
  );
}

/// Deterministic batch plan produced by [DeliverableMatrixPlanner].
final class DeliverableMatrixPlan {
  factory DeliverableMatrixPlan({
    required DeliverableMatrixSpec spec,
    required List<DeliverableVariantItem> variants,
    required List<DeliverableMatrixIssue> issues,
    required int totalVariants,
    required int readyVariants,
    required int blockedVariants,
    required double totalEstimatedSizeMb,
    required double totalEstimatedRenderSeconds,
    required int blockerCount,
    required int warningCount,
    required int infoCount,
    required bool canDispatchBatch,
  }) {
    final items = List<DeliverableVariantItem>.unmodifiable(variants);
    final findings = List<DeliverableMatrixIssue>.unmodifiable(issues);
    final total = requireIntArg(totalVariants, 'totalVariants', min: 0);
    if (items.length != total) {
      throw ArgumentError.value(
        totalVariants,
        'totalVariants',
        'must equal variants.length (${items.length})',
      );
    }
    final ready = requireIntArg(readyVariants, 'readyVariants', min: 0);
    final blocked = requireIntArg(blockedVariants, 'blockedVariants', min: 0);
    if (ready + blocked != total) {
      throw ArgumentError.value(
        readyVariants,
        'readyVariants',
        'readyVariants + blockedVariants must equal totalVariants ($total)',
      );
    }
    final blockers = requireIntArg(blockerCount, 'blockerCount', min: 0);
    final warnings = requireIntArg(warningCount, 'warningCount', min: 0);
    final infos = requireIntArg(infoCount, 'infoCount', min: 0);
    if (blockers + warnings + infos != findings.length) {
      throw ArgumentError.value(
        blockerCount,
        'blockerCount',
        'severity counts must sum to issues.length (${findings.length})',
      );
    }
    if (canDispatchBatch && blockers > 0) {
      throw ArgumentError.value(
        canDispatchBatch,
        'canDispatchBatch',
        'must be false when blockerCount > 0',
      );
    }
    if (!canDispatchBatch && blockers == 0) {
      throw ArgumentError.value(
        canDispatchBatch,
        'canDispatchBatch',
        'must be true when blockerCount == 0',
      );
    }
    return DeliverableMatrixPlan._(
      spec: spec,
      variants: items,
      issues: findings,
      totalVariants: total,
      readyVariants: ready,
      blockedVariants: blocked,
      totalEstimatedSizeMb: requireNonNegativeFinite(
        totalEstimatedSizeMb,
        'totalEstimatedSizeMb',
      ),
      totalEstimatedRenderSeconds: requireNonNegativeFinite(
        totalEstimatedRenderSeconds,
        'totalEstimatedRenderSeconds',
      ),
      blockerCount: blockers,
      warningCount: warnings,
      infoCount: infos,
      canDispatchBatch: canDispatchBatch,
    );
  }

  const DeliverableMatrixPlan._({
    required this.spec,
    required this.variants,
    required this.issues,
    required this.totalVariants,
    required this.readyVariants,
    required this.blockedVariants,
    required this.totalEstimatedSizeMb,
    required this.totalEstimatedRenderSeconds,
    required this.blockerCount,
    required this.warningCount,
    required this.infoCount,
    required this.canDispatchBatch,
  });

  final DeliverableMatrixSpec spec;
  final List<DeliverableVariantItem> variants;
  final List<DeliverableMatrixIssue> issues;
  final int totalVariants;
  final int readyVariants;
  final int blockedVariants;
  final double totalEstimatedSizeMb;
  final double totalEstimatedRenderSeconds;
  final int blockerCount;
  final int warningCount;
  final int infoCount;
  final bool canDispatchBatch;

  factory DeliverableMatrixPlan.fromJson(Object? json, {String path = 'plan'}) {
    final map = asJsonMap(json, path);
    return DeliverableMatrixPlan(
      spec: DeliverableMatrixSpec.fromJson(map['spec'], path: '$path.spec'),
      variants: [
        for (final item in requireJsonList(map['variants'], '$path.variants'))
          DeliverableVariantItem.fromJson(item, path: '$path.variants[]'),
      ],
      issues: [
        for (final item in requireJsonList(map['issues'], '$path.issues'))
          DeliverableMatrixIssue.fromJson(item, path: '$path.issues[]'),
      ],
      totalVariants: requireJsonInt(
        map['totalVariants'],
        '$path.totalVariants',
        min: 0,
      ),
      readyVariants: requireJsonInt(
        map['readyVariants'],
        '$path.readyVariants',
        min: 0,
      ),
      blockedVariants: requireJsonInt(
        map['blockedVariants'],
        '$path.blockedVariants',
        min: 0,
      ),
      totalEstimatedSizeMb: requireJsonNonNegativeFinite(
        map['totalEstimatedSizeMb'],
        '$path.totalEstimatedSizeMb',
      ),
      totalEstimatedRenderSeconds: requireJsonNonNegativeFinite(
        map['totalEstimatedRenderSeconds'],
        '$path.totalEstimatedRenderSeconds',
      ),
      blockerCount: requireJsonInt(
        map['blockerCount'],
        '$path.blockerCount',
        min: 0,
      ),
      warningCount: requireJsonInt(
        map['warningCount'],
        '$path.warningCount',
        min: 0,
      ),
      infoCount: requireJsonInt(map['infoCount'], '$path.infoCount', min: 0),
      canDispatchBatch: requireJsonBool(
        map['canDispatchBatch'],
        '$path.canDispatchBatch',
      ),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'blockedVariants': blockedVariants,
    'blockerCount': blockerCount,
    'canDispatchBatch': canDispatchBatch,
    'infoCount': infoCount,
    'issues': [for (final issue in issues) issue.toCanonicalJson()],
    'readyVariants': readyVariants,
    'spec': spec.toCanonicalJson(),
    'totalEstimatedRenderSeconds': totalEstimatedRenderSeconds,
    'totalEstimatedSizeMb': totalEstimatedSizeMb,
    'totalVariants': totalVariants,
    'variants': [for (final item in variants) item.toCanonicalJson()],
    'warningCount': warningCount,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  /// Deterministic Markdown delivery checklist. Identical input always
  /// yields the same bytes, including a trailing newline.
  String toMarkdown() {
    final buffer = StringBuffer();
    final presetLabel = spec.presetId == null
        ? spec.displayName
        : '${spec.displayName} (`${spec.presetId}`)';
    final dispatch = canDispatchBatch ? 'READY' : 'BLOCKED';
    buffer.writeln('# Deliverable Matrix Plan');
    buffer.writeln();
    buffer.writeln('## Overview');
    buffer.writeln();
    buffer.writeln('- Preset: $presetLabel');
    buffer.writeln(
      '- Project: ${spec.projectName.isEmpty ? '(missing)' : spec.projectName}',
    );
    buffer.writeln(
      '- Delivery date: ${spec.deliveryDate.isEmpty ? '(missing)' : spec.deliveryDate}',
    );
    if (spec.clientName != null) {
      buffer.writeln('- Client: ${spec.clientName}');
    }
    if (spec.versionTag != null) {
      buffer.writeln('- Version: ${spec.versionTag}');
    }
    buffer.writeln(
      '- Duration: ${formatCanonicalDouble(spec.durationSeconds)} s',
    );
    buffer.writeln(
      '- Source: ${spec.sourceWidth}x${spec.sourceHeight} @ '
      '${formatCanonicalDouble(spec.sourceFps)} fps',
    );
    buffer.writeln(
      '- Output extension: ${spec.ext.displayName} (`.${spec.ext.id}`)',
    );
    buffer.writeln('- Naming template: `${spec.namingTemplate}`');
    buffer.writeln(
      '- Variants: $totalVariants (ready $readyVariants, '
      'blocked $blockedVariants)',
    );
    buffer.writeln(
      '- Estimated size: ${formatCanonicalDouble(totalEstimatedSizeMb)} MB',
    );
    buffer.writeln(
      '- Estimated render time: '
      '${formatCanonicalDouble(totalEstimatedRenderSeconds)} s',
    );
    buffer.writeln(
      '- Issues: ${issues.length} (blocker $blockerCount, '
      'warning $warningCount, info $infoCount)',
    );
    buffer.writeln('- Dispatch: **$dispatch**');
    buffer.writeln();
    buffer.writeln('## Deliverables');
    buffer.writeln();
    buffer.writeln(
      '| Rank | Priority | File name | Aspect | Language / Subtitle | '
      'Audio | Watermark | Est. size (MB) | Est. render (s) | Status |',
    );
    buffer.writeln('|---:|---:|---|---|---|---|---|---:|---:|---|');
    if (variants.isEmpty) {
      buffer.writeln('| | | *(no variants)* | | | | | | | |');
    } else {
      for (final item in variants) {
        buffer.writeln(
          '| ${item.priorityRank} | '
          '${item.queuePriority} | '
          '${item.fileName} | '
          '${item.aspect.displayLabel} | '
          '${item.subtitle.displayLabel} | '
          '${item.audioMix.displayName} | '
          '${item.watermark.displayName} | '
          '${formatCanonicalDouble(item.estimatedSizeMb)} | '
          '${formatCanonicalDouble(item.estimatedRenderSeconds)} | '
          '${item.isBlocked ? 'BLOCKED' : 'READY'} |',
        );
      }
    }
    buffer.writeln();
    buffer.writeln('## Diagnostics');
    buffer.writeln();
    if (issues.isEmpty) {
      buffer.writeln('No issues detected.');
    } else {
      for (var i = 0; i < issues.length; i++) {
        final issue = issues[i];
        buffer.writeln(
          '### ${i + 1}. [${issue.severity.label}] '
          '${issue.category.displayName}',
        );
        buffer.writeln();
        buffer.writeln('- Code: `${issue.code}`');
        buffer.writeln('- Issue ID: `${issue.issueId}`');
        buffer.writeln('- ${issue.message}');
        buffer.writeln('- Remediation: ${issue.remediation}');
        if (issue.relatedFileNames.isNotEmpty) {
          buffer.writeln(
            '- File names: ${issue.relatedFileNames.map((name) => '`$name`').join(', ')}',
          );
        }
        if (issue.relatedVariantKeys.isNotEmpty) {
          buffer.writeln(
            '- Variants: ${issue.relatedVariantKeys.map((key) => '`$key`').join(', ')}',
          );
        }
        if (i != issues.length - 1) {
          buffer.writeln();
        }
      }
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is DeliverableMatrixPlan &&
      other.spec == spec &&
      listEquals(other.variants, variants) &&
      listEquals(other.issues, issues) &&
      other.totalVariants == totalVariants &&
      other.readyVariants == readyVariants &&
      other.blockedVariants == blockedVariants &&
      other.totalEstimatedSizeMb == totalEstimatedSizeMb &&
      other.totalEstimatedRenderSeconds == totalEstimatedRenderSeconds &&
      other.blockerCount == blockerCount &&
      other.warningCount == warningCount &&
      other.infoCount == infoCount &&
      other.canDispatchBatch == canDispatchBatch;

  @override
  int get hashCode => Object.hash(
    spec,
    Object.hashAll(variants),
    Object.hashAll(issues),
    totalVariants,
    readyVariants,
    blockedVariants,
    totalEstimatedSizeMb,
    totalEstimatedRenderSeconds,
    Object.hash(blockerCount, warningCount, infoCount, canDispatchBatch),
  );
}
