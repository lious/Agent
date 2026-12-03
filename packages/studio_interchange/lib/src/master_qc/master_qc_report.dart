/// Deterministic Master QC report with canonical JSON and Markdown export.
/// Web-safe: this library does not import the dart IO library.
library;

import 'master_qc_json.dart';
import 'master_qc_profile.dart';
import 'master_qc_types.dart';
import 'master_qc_validate.dart';

/// Finished Master QC result: overall verdict, category roll-ups, and
/// a stably sorted issue list.
final class MasterQcReport {
  factory MasterQcReport({
    required String masterId,
    required String title,
    required int durationMs,
    required double fps,
    required int width,
    required int height,
    required MasterQcProfile profile,
    required List<MasterQcIssue> issues,
  }) {
    final id = requireNonEmptyString(masterId, 'masterId');
    final name = requireNonEmptyString(title, 'title');
    final duration = requireIntArg(durationMs, 'durationMs');
    final rate = requirePositiveFinite(fps, 'fps');
    final w = requireIntArg(width, 'width', min: 1);
    final h = requireIntArg(height, 'height', min: 1);
    final sorted = [...issues]..sort(MasterQcIssue.compare);
    final seen = <String>{};
    for (final issue in sorted) {
      if (!seen.add(issue.issueId)) {
        throw ArgumentError.value(
          issue.issueId,
          'issues.issueId',
          'duplicate Master QC issue id',
        );
      }
    }
    final summaries = <MasterQcCategorySummary>[];
    var blockerCount = 0;
    var warningCount = 0;
    var infoCount = 0;
    for (final category in MasterQcIssueCategory.values) {
      var blockers = 0;
      var warnings = 0;
      var infos = 0;
      for (final issue in sorted) {
        if (issue.category != category) {
          continue;
        }
        switch (issue.severity) {
          case MasterQcSeverity.blocker:
            blockers += 1;
          case MasterQcSeverity.warning:
            warnings += 1;
          case MasterQcSeverity.info:
            infos += 1;
        }
      }
      summaries.add(
        MasterQcCategorySummary(
          category: category,
          totalCount: blockers + warnings + infos,
          blockerCount: blockers,
          warningCount: warnings,
          infoCount: infos,
        ),
      );
      blockerCount += blockers;
      warningCount += warnings;
      infoCount += infos;
    }
    final verdict = blockerCount > 0
        ? MasterQcVerdict.fail
        : warningCount > 0
        ? MasterQcVerdict.warn
        : MasterQcVerdict.pass;
    return MasterQcReport._(
      masterId: id,
      title: name,
      durationMs: duration,
      fps: rate,
      width: w,
      height: h,
      profile: profile,
      verdict: verdict,
      issues: List<MasterQcIssue>.unmodifiable(sorted),
      categorySummaries: List<MasterQcCategorySummary>.unmodifiable(summaries),
      blockerCount: blockerCount,
      warningCount: warningCount,
      infoCount: infoCount,
    );
  }

  const MasterQcReport._({
    required this.masterId,
    required this.title,
    required this.durationMs,
    required this.fps,
    required this.width,
    required this.height,
    required this.profile,
    required this.verdict,
    required this.issues,
    required this.categorySummaries,
    required this.blockerCount,
    required this.warningCount,
    required this.infoCount,
  });

  final String masterId;
  final String title;
  final int durationMs;
  final double fps;
  final int width;
  final int height;
  final MasterQcProfile profile;
  final MasterQcVerdict verdict;
  final List<MasterQcIssue> issues;
  final List<MasterQcCategorySummary> categorySummaries;
  final int blockerCount;
  final int warningCount;
  final int infoCount;

  int get totalIssueCount => blockerCount + warningCount + infoCount;

  factory MasterQcReport.fromJson(Object? json, {String path = 'report'}) {
    final map = asJsonMap(json, path);
    final issueItems = requireJsonList(map['issues'], '$path.issues');
    return MasterQcReport(
      masterId: requireJsonString(map['masterId'], '$path.masterId'),
      title: requireJsonString(map['title'], '$path.title'),
      durationMs: requireJsonInt(map['durationMs'], '$path.durationMs', min: 0),
      fps: requireJsonPositiveFinite(map['fps'], '$path.fps'),
      width: requireJsonInt(map['width'], '$path.width', min: 1),
      height: requireJsonInt(map['height'], '$path.height', min: 1),
      profile: MasterQcProfile.fromJson(map['profile'], path: '$path.profile'),
      issues: [
        for (var i = 0; i < issueItems.length; i++)
          MasterQcIssue.fromJson(issueItems[i], path: '$path.issues[$i]'),
      ],
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'blockerCount': blockerCount,
    'categorySummaries': [
      for (final summary in categorySummaries) summary.toCanonicalJson(),
    ],
    'durationMs': durationMs,
    'fps': fps,
    'height': height,
    'infoCount': infoCount,
    'issues': [for (final issue in issues) issue.toCanonicalJson()],
    'masterId': masterId,
    'profile': profile.toCanonicalJson(),
    'title': title,
    'totalIssueCount': totalIssueCount,
    'verdict': verdict.name,
    'warningCount': warningCount,
    'width': width,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  /// Deterministic Markdown QC report. Identical input always yields
  /// the same bytes, including trailing newline.
  String toMarkdown() {
    final buffer = StringBuffer();
    final durationTc = formatMasterQcTimecode(durationMs, fps);
    buffer.writeln('# Master QC Report');
    buffer.writeln();
    buffer.writeln('- Master: $title (`$masterId`)');
    buffer.writeln(
      '- Profile: ${profile.displayName} (`${profile.profileId}`)',
    );
    buffer.writeln('- Duration: $durationTc ($durationMs ms)');
    buffer.writeln('- Format: ${width}x$height @ $fps fps');
    buffer.writeln('- Verdict: **${verdict.name.toUpperCase()}**');
    buffer.writeln(
      '- Issues: $totalIssueCount (blocker $blockerCount, '
      'warning $warningCount, info $infoCount)',
    );
    buffer.writeln();
    buffer.writeln('## Category summary');
    buffer.writeln();
    buffer.writeln('| Category | Total | Blocker | Warning | Info | Status |');
    buffer.writeln('|---|---:|---:|---:|---:|---|');
    for (final summary in categorySummaries) {
      final status = summary.passed
          ? 'PASS'
          : (summary.blockerCount > 0 ? 'FAIL' : 'WARN');
      buffer.writeln(
        '| ${_categoryLabel(summary.category)} | ${summary.totalCount} | '
        '${summary.blockerCount} | ${summary.warningCount} | '
        '${summary.infoCount} | $status |',
      );
    }
    buffer.writeln();
    buffer.writeln('## Issues');
    buffer.writeln();
    if (issues.isEmpty) {
      buffer.writeln('No issues detected.');
    } else {
      for (var i = 0; i < issues.length; i++) {
        final issue = issues[i];
        final range = issue.startMs == issue.endMs
            ? issue.timecode
            : '${issue.timecode}–${issue.endTimecode}';
        buffer.writeln(
          '### ${i + 1}. [${issue.severity.name.toUpperCase()}] '
          '${_categoryLabel(issue.category)} — $range',
        );
        buffer.writeln();
        buffer.writeln('- Code: `${issue.code}`');
        buffer.writeln('- Issue ID: `${issue.issueId}`');
        buffer.writeln(
          '- Measured: ${formatCanonicalDouble(issue.measuredValue)} '
          '${issue.unit} (threshold '
          '${formatCanonicalDouble(issue.thresholdValue)} ${issue.unit})',
        );
        buffer.writeln('- ${issue.message}');
        buffer.writeln('- Remediation: ${issue.remediation}');
        if (i != issues.length - 1) {
          buffer.writeln();
        }
      }
    }
    return buffer.toString();
  }

  static String _categoryLabel(MasterQcIssueCategory category) {
    switch (category) {
      case MasterQcIssueCategory.blackFrame:
        return 'Black frame';
      case MasterQcIssueCategory.freezeFrame:
        return 'Freeze frame';
      case MasterQcIssueCategory.avSyncDrift:
        return 'A/V sync drift';
      case MasterQcIssueCategory.audioClippingLoudness:
        return 'Audio clipping / loudness';
      case MasterQcIssueCategory.subtitleBounds:
        return 'Subtitle bounds';
    }
  }

  @override
  bool operator ==(Object other) =>
      other is MasterQcReport &&
      other.masterId == masterId &&
      other.title == title &&
      other.durationMs == durationMs &&
      other.fps == fps &&
      other.width == width &&
      other.height == height &&
      other.profile == profile &&
      other.verdict == verdict &&
      listEquals(other.issues, issues) &&
      listEquals(other.categorySummaries, categorySummaries) &&
      other.blockerCount == blockerCount &&
      other.warningCount == warningCount &&
      other.infoCount == infoCount;

  @override
  int get hashCode => Object.hash(
    masterId,
    title,
    durationMs,
    fps,
    width,
    height,
    profile,
    verdict,
    Object.hashAll(issues),
    Object.hashAll(categorySummaries),
    blockerCount,
    warningCount,
    infoCount,
  );
}
