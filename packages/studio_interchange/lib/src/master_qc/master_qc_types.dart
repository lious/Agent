/// Shared enums, issue records, and category summaries for Master QC.
/// Web-safe: this library does not import the dart IO library.
library;

import 'master_qc_json.dart';
import 'master_qc_validate.dart';

/// Five deterministic Master QC finding categories.
enum MasterQcIssueCategory {
  /// Continuous black / near-black video.
  blackFrame,

  /// Continuous freeze / zero-motion video.
  freezeFrame,

  /// Audio-to-video sync offset beyond the profile budget.
  avSyncDrift,

  /// True-peak exceedance, sample clipping, or integrated loudness error.
  audioClippingLoudness,

  /// Subtitle box or timing outside the frame, safe area, or duration.
  subtitleBounds,
}

/// Finding severity. `blocker` fails the master, `warning` yields a
/// warn verdict, and `info` is recorded without changing the verdict.
enum MasterQcSeverity {
  info(0),
  warning(1),
  blocker(2);

  const MasterQcSeverity(this.rank);

  /// Numeric rank used for descending severity sorts.
  final int rank;
}

/// Overall report verdict derived from the highest issue severity.
enum MasterQcVerdict {
  /// No `blocker` or `warning` findings.
  pass,

  /// At least one `warning` and no `blocker`.
  warn,

  /// At least one `blocker`.
  fail,
}

/// Stable finding codes emitted by [MasterQcAnalyzer].
abstract final class MasterQcIssueCode {
  static const blackFrameDuration = 'BLACK_FRAME_DURATION';
  static const blackFrameHeadTail = 'BLACK_FRAME_HEAD_TAIL';
  static const freezeFrameDuration = 'FREEZE_FRAME_DURATION';
  static const avSyncDrift = 'AV_SYNC_DRIFT';
  static const audioTruePeak = 'AUDIO_TRUE_PEAK';
  static const audioClipping = 'AUDIO_CLIPPING';
  static const audioLoudnessIntegrated = 'AUDIO_LOUDNESS_INTEGRATED';
  static const subtitleOutOfFrame = 'SUBTITLE_OUT_OF_FRAME';
  static const subtitleSafeArea = 'SUBTITLE_SAFE_AREA';
  static const subtitleTimeRange = 'SUBTITLE_TIME_RANGE';
}

/// One deterministic QC finding, including a jump-to timecode and a
/// concrete remediation.
final class MasterQcIssue {
  factory MasterQcIssue({
    required String issueId,
    required String code,
    required MasterQcIssueCategory category,
    required MasterQcSeverity severity,
    required int startMs,
    required int endMs,
    required double fps,
    required double measuredValue,
    required double thresholdValue,
    required String unit,
    required String message,
    required String remediation,
    String? timecode,
    String? endTimecode,
  }) {
    final id = requireNonEmptyString(issueId, 'issueId');
    final issueCode = requireNonEmptyString(code, 'code');
    requireTimeRange(startMs, endMs, 'endMs');
    final rate = requirePositiveFinite(fps, 'fps');
    return MasterQcIssue._(
      issueId: id,
      code: issueCode,
      category: category,
      severity: severity,
      startMs: startMs,
      endMs: endMs,
      timecode: timecode ?? formatMasterQcTimecode(startMs, rate),
      endTimecode: endTimecode ?? formatMasterQcTimecode(endMs, rate),
      measuredValue: canonicalizeFinite(measuredValue, 'measuredValue'),
      thresholdValue: canonicalizeFinite(thresholdValue, 'thresholdValue'),
      unit: requireNonEmptyString(unit, 'unit'),
      message: requireNonEmptyString(message, 'message'),
      remediation: requireNonEmptyString(remediation, 'remediation'),
    );
  }

  const MasterQcIssue._({
    required this.issueId,
    required this.code,
    required this.category,
    required this.severity,
    required this.startMs,
    required this.endMs,
    required this.timecode,
    required this.endTimecode,
    required this.measuredValue,
    required this.thresholdValue,
    required this.unit,
    required this.message,
    required this.remediation,
  });

  final String issueId;
  final String code;
  final MasterQcIssueCategory category;
  final MasterQcSeverity severity;
  final int startMs;
  final int endMs;

  /// Deterministic SMPTE start timecode (`HH:MM:SS:FF`).
  final String timecode;

  /// Deterministic SMPTE end timecode (`HH:MM:SS:FF`).
  final String endTimecode;
  final double measuredValue;
  final double thresholdValue;
  final String unit;
  final String message;
  final String remediation;

  /// Sort: severity desc → startMs asc → category → code → issueId.
  static int compare(MasterQcIssue a, MasterQcIssue b) {
    final bySeverity = b.severity.rank.compareTo(a.severity.rank);
    if (bySeverity != 0) return bySeverity;
    final byStart = a.startMs.compareTo(b.startMs);
    if (byStart != 0) return byStart;
    final byCategory = a.category.index.compareTo(b.category.index);
    if (byCategory != 0) return byCategory;
    final byCode = a.code.compareTo(b.code);
    if (byCode != 0) return byCode;
    return a.issueId.compareTo(b.issueId);
  }

  factory MasterQcIssue.fromJson(Object? json, {String path = 'issue'}) {
    final map = asJsonMap(json, path);
    return MasterQcIssue(
      issueId: requireJsonString(map['issueId'], '$path.issueId'),
      code: requireJsonString(map['code'], '$path.code'),
      category: requireJsonEnum(
        map['category'],
        '$path.category',
        MasterQcIssueCategory.values,
      ),
      severity: requireJsonEnum(
        map['severity'],
        '$path.severity',
        MasterQcSeverity.values,
      ),
      startMs: requireJsonInt(map['startMs'], '$path.startMs'),
      endMs: requireJsonInt(map['endMs'], '$path.endMs'),
      fps: 25,
      timecode: requireJsonString(map['timecode'], '$path.timecode'),
      endTimecode: requireJsonString(map['endTimecode'], '$path.endTimecode'),
      measuredValue: requireJsonFinite(
        map['measuredValue'],
        '$path.measuredValue',
      ),
      thresholdValue: requireJsonFinite(
        map['thresholdValue'],
        '$path.thresholdValue',
      ),
      unit: requireJsonString(map['unit'], '$path.unit'),
      message: requireJsonString(map['message'], '$path.message'),
      remediation: requireJsonString(map['remediation'], '$path.remediation'),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'category': category.name,
    'code': code,
    'endMs': endMs,
    'endTimecode': endTimecode,
    'issueId': issueId,
    'measuredValue': measuredValue,
    'message': message,
    'remediation': remediation,
    'severity': severity.name,
    'startMs': startMs,
    'thresholdValue': thresholdValue,
    'timecode': timecode,
    'unit': unit,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is MasterQcIssue &&
      other.issueId == issueId &&
      other.code == code &&
      other.category == category &&
      other.severity == severity &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.timecode == timecode &&
      other.endTimecode == endTimecode &&
      other.measuredValue == measuredValue &&
      other.thresholdValue == thresholdValue &&
      other.unit == unit &&
      other.message == message &&
      other.remediation == remediation;

  @override
  int get hashCode => Object.hash(
    issueId,
    code,
    category,
    severity,
    startMs,
    endMs,
    timecode,
    endTimecode,
    measuredValue,
    thresholdValue,
    unit,
    message,
    remediation,
  );
}

/// Per-category roll-up used by [MasterQcReport].
final class MasterQcCategorySummary {
  factory MasterQcCategorySummary({
    required MasterQcIssueCategory category,
    required int totalCount,
    required int blockerCount,
    required int warningCount,
    required int infoCount,
  }) {
    requireIntArg(totalCount, 'totalCount');
    requireIntArg(blockerCount, 'blockerCount');
    requireIntArg(warningCount, 'warningCount');
    requireIntArg(infoCount, 'infoCount');
    if (totalCount != blockerCount + warningCount + infoCount) {
      throw ArgumentError(
        'totalCount must equal blockerCount + warningCount + infoCount',
      );
    }
    return MasterQcCategorySummary._(
      category: category,
      totalCount: totalCount,
      blockerCount: blockerCount,
      warningCount: warningCount,
      infoCount: infoCount,
      passed: blockerCount == 0 && warningCount == 0,
    );
  }

  const MasterQcCategorySummary._({
    required this.category,
    required this.totalCount,
    required this.blockerCount,
    required this.warningCount,
    required this.infoCount,
    required this.passed,
  });

  final MasterQcIssueCategory category;
  final int totalCount;
  final int blockerCount;
  final int warningCount;
  final int infoCount;

  /// True when the category has no blocker and no warning findings.
  final bool passed;

  factory MasterQcCategorySummary.fromJson(
    Object? json, {
    String path = 'categorySummary',
  }) {
    final map = asJsonMap(json, path);
    return MasterQcCategorySummary(
      category: requireJsonEnum(
        map['category'],
        '$path.category',
        MasterQcIssueCategory.values,
      ),
      totalCount: requireJsonInt(map['totalCount'], '$path.totalCount', min: 0),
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
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'blockerCount': blockerCount,
    'category': category.name,
    'infoCount': infoCount,
    'passed': passed,
    'totalCount': totalCount,
    'warningCount': warningCount,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is MasterQcCategorySummary &&
      other.category == category &&
      other.totalCount == totalCount &&
      other.blockerCount == blockerCount &&
      other.warningCount == warningCount &&
      other.infoCount == infoCount &&
      other.passed == passed;

  @override
  int get hashCode => Object.hash(
    category,
    totalCount,
    blockerCount,
    warningCount,
    infoCount,
    passed,
  );
}
