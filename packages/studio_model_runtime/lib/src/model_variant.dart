/// Official-variant catalog record and validation.
/// Web-safe: this library does not import the dart IO library.
library;

import 'enums.dart';
import 'validation.dart';

/// One official or externally supplied model variant.
///
/// This record is catalog metadata only. It never carries model
/// weights, and a populated [sha256] is a declared digest for a
/// file that must be fetched separately.
final class ModelVariantSpec {
  ModelVariantSpec({
    required this.id,
    required this.family,
    required this.displayName,
    required this.taskKind,
    required List<StudioPlatform> supportedPlatforms,
    required List<ModelBackend> supportedBackends,
    required this.quantization,
    required this.qualityTier,
    required this.sizeBytes,
    required this.sha256,
    required this.license,
    required this.minMemoryMb,
    required this.minDiskMb,
    this.notes = '',
    this.sourceUrl = '',
  })  : supportedPlatforms = _uniqueSortedPlatforms(supportedPlatforms),
        supportedBackends = _uniqueSortedBackends(supportedBackends);

  final String id;
  final String family;
  final String displayName;
  final ModelTaskKind taskKind;
  final List<StudioPlatform> supportedPlatforms;
  final List<ModelBackend> supportedBackends;
  final ModelQuantization quantization;
  final ModelQualityTier qualityTier;
  final int sizeBytes;
  final String sha256;
  final String license;
  final int minMemoryMb;
  final int minDiskMb;
  final String notes;
  final String sourceUrl;

  bool supportsPlatform(StudioPlatform platform) =>
      supportedPlatforms.contains(platform);

  bool supportsBackend(ModelBackend backend) =>
      supportedBackends.contains(backend);

  /// Validate this variant at [pathPrefix], e.g. `/variants/0`.
  List<ManifestValidationIssue> validate({String pathPrefix = ''}) {
    final issues = <ManifestValidationIssue>[];
    void add(
      String code,
      String field,
      String messageZh,
      String messageEn,
    ) {
      issues.add(
        ManifestValidationIssue(
          code: code,
          path: pathPrefix.isEmpty ? '/$field' : '$pathPrefix/$field',
          messageZh: messageZh,
          messageEn: messageEn,
        ),
      );
    }

    if (id.trim().isEmpty) {
      add(
        'MISSING_MODEL_ID',
        'id',
        '模型 ID 不能为空。',
        'Model id must not be empty.',
      );
    }
    if (family.trim().isEmpty) {
      add(
        'MISSING_FAMILY',
        'family',
        '模型族不能为空。',
        'Model family must not be empty.',
      );
    }
    if (displayName.trim().isEmpty) {
      add(
        'MISSING_DISPLAY_NAME',
        'displayName',
        '显示名不能为空。',
        'Display name must not be empty.',
      );
    }
    if (supportedPlatforms.isEmpty) {
      add(
        'EMPTY_PLATFORMS',
        'supportedPlatforms',
        '支持平台列表不能为空。',
        'supportedPlatforms must not be empty.',
      );
    }
    if (supportedBackends.isEmpty) {
      add(
        'EMPTY_BACKENDS',
        'supportedBackends',
        '支持后端列表不能为空。',
        'supportedBackends must not be empty.',
      );
    } else if (supportedBackends.contains(ModelBackend.remotePeerOffload) &&
        supportedBackends.length == 1) {
      add(
        'EMPTY_BACKENDS',
        'supportedBackends',
        '后端列表不能仅声明跨端卸载；必须包含可在本机或同伴上实际执行的后端。',
        'supportedBackends cannot list only remotePeerOffload; a concrete local backend is required.',
      );
    }
    if (sizeBytes <= 0) {
      add(
        'INVALID_SIZE',
        'sizeBytes',
        '模型体积必须为正整数，当前为 $sizeBytes。',
        'sizeBytes must be a positive integer, got $sizeBytes.',
      );
    }
    if (minMemoryMb <= 0) {
      add(
        'INVALID_MEMORY',
        'minMemoryMb',
        '最低内存门槛必须为正整数，当前为 $minMemoryMb。',
        'minMemoryMb must be a positive integer, got $minMemoryMb.',
      );
    }
    if (minDiskMb <= 0) {
      add(
        'INVALID_DISK',
        'minDiskMb',
        '最低磁盘门槛必须为正整数，当前为 $minDiskMb。',
        'minDiskMb must be a positive integer, got $minDiskMb.',
      );
    }
    final digest = sha256.trim();
    if (digest.isEmpty) {
      add(
        'MISSING_SHA256',
        'sha256',
        '缺少 SHA-256 校验值。',
        'SHA-256 digest is missing.',
      );
    } else if (!sha256LowerHex.hasMatch(digest)) {
      add(
        'INVALID_SHA256',
        'sha256',
        'SHA-256 必须是 64 位小写十六进制，当前值非法。',
        'SHA-256 must be a 64-character lowercase hex digest.',
      );
    }
    final licenseId = license.trim();
    if (licenseId.isEmpty) {
      add(
        'MISSING_LICENSE',
        'license',
        '缺少许可证；空白或未知许可证不予通过。',
        'License is missing; blank or unknown licenses are rejected.',
      );
    } else if (!allowedSpdxLicenses.contains(licenseId) ||
        licenseId != license) {
      // Reject unknown SPDX ids and any leading/trailing whitespace
      // so a catalog cannot launder an unspecified grant.
      if (!allowedSpdxLicenses.contains(licenseId)) {
        add(
          'UNKNOWN_LICENSE',
          'license',
          '许可证「$licenseId」不在允许的 SPDX 列表中，拒绝作为开放许可通过。',
          'License "$licenseId" is not in the allowed SPDX list and is rejected.',
        );
      } else {
        add(
          'UNKNOWN_LICENSE',
          'license',
          '许可证两端不得含空白字符。',
          'License must not include leading or trailing whitespace.',
        );
      }
    }
    return issues;
  }

  Map<String, Object?> toJson() => {
        'displayName': displayName,
        'family': family,
        'id': id,
        'license': license,
        'minDiskMb': minDiskMb,
        'minMemoryMb': minMemoryMb,
        'notes': notes,
        'qualityTier': qualityTier.name,
        'quantization': quantization.name,
        'sha256': sha256,
        'sizeBytes': sizeBytes,
        'sourceUrl': sourceUrl,
        'supportedBackends': [
          for (final backend in supportedBackends) backend.name,
        ],
        'supportedPlatforms': [
          for (final platform in supportedPlatforms) platform.name,
        ],
        'taskKind': taskKind.name,
      };

  factory ModelVariantSpec.fromJson(Map<String, Object?> json) {
    return ModelVariantSpec(
      id: _readString(json, 'id'),
      family: _readString(json, 'family'),
      displayName: _readString(json, 'displayName'),
      taskKind: _readEnum(
        json,
        'taskKind',
        ModelTaskKind.values,
        ModelTaskKind.asr,
      ),
      supportedPlatforms: _readEnumList(
        json,
        'supportedPlatforms',
        StudioPlatform.values,
      ),
      supportedBackends: _readEnumList(
        json,
        'supportedBackends',
        ModelBackend.values,
      ),
      quantization: _readEnum(
        json,
        'quantization',
        ModelQuantization.values,
        ModelQuantization.fp16,
      ),
      qualityTier: _readEnum(
        json,
        'qualityTier',
        ModelQualityTier.values,
        ModelQualityTier.standard,
      ),
      sizeBytes: _readInt(json, 'sizeBytes'),
      sha256: _readString(json, 'sha256'),
      license: _readString(json, 'license'),
      minMemoryMb: _readInt(json, 'minMemoryMb'),
      minDiskMb: _readInt(json, 'minDiskMb'),
      notes: _readString(json, 'notes', allowMissing: true),
      sourceUrl: _readString(json, 'sourceUrl', allowMissing: true),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ModelVariantSpec &&
      other.id == id &&
      other.family == family &&
      other.displayName == displayName &&
      other.taskKind == taskKind &&
      _listEquals(other.supportedPlatforms, supportedPlatforms) &&
      _listEquals(other.supportedBackends, supportedBackends) &&
      other.quantization == quantization &&
      other.qualityTier == qualityTier &&
      other.sizeBytes == sizeBytes &&
      other.sha256 == sha256 &&
      other.license == license &&
      other.minMemoryMb == minMemoryMb &&
      other.minDiskMb == minDiskMb &&
      other.notes == notes &&
      other.sourceUrl == sourceUrl;

  @override
  int get hashCode => Object.hash(
        id,
        family,
        displayName,
        taskKind,
        Object.hashAll(supportedPlatforms),
        Object.hashAll(supportedBackends),
        quantization,
        qualityTier,
        sizeBytes,
        sha256,
        license,
        minMemoryMb,
        minDiskMb,
        notes,
        sourceUrl,
      );

  @override
  String toString() => 'ModelVariantSpec($id, $taskKind, $quantization)';
}

List<StudioPlatform> _uniqueSortedPlatforms(List<StudioPlatform> raw) {
  final values = raw.toSet().toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  return List<StudioPlatform>.unmodifiable(values);
}

List<ModelBackend> _uniqueSortedBackends(List<ModelBackend> raw) {
  final values = raw.toSet().toList()
    ..sort((a, b) => a.name.compareTo(b.name));
  return List<ModelBackend>.unmodifiable(values);
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _readString(
  Map<String, Object?> json,
  String key, {
  bool allowMissing = false,
}) {
  if (!json.containsKey(key) || json[key] == null) {
    if (allowMissing) return '';
    return '';
  }
  final value = json[key];
  if (value is! String) {
    throw FormatException('Field "$key" must be a string.');
  }
  return value;
}

int _readInt(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw FormatException('Field "$key" must be an integer.');
}

T _readEnum<T extends Enum>(
  Map<String, Object?> json,
  String key,
  List<T> values,
  T fallback,
) {
  final raw = json[key];
  if (raw == null) return fallback;
  if (raw is! String) {
    throw FormatException('Field "$key" must be a string enum name.');
  }
  for (final value in values) {
    if (value.name == raw) return value;
  }
  throw FormatException('Unknown $key value: $raw');
}

List<T> _readEnumList<T extends Enum>(
  Map<String, Object?> json,
  String key,
  List<T> values,
) {
  final raw = json[key];
  if (raw == null) return const [];
  if (raw is! List) {
    throw FormatException('Field "$key" must be a list.');
  }
  final parsed = <T>[];
  for (final item in raw) {
    if (item is! String) {
      throw FormatException('Field "$key" must contain string enum names.');
    }
    T? match;
    for (final value in values) {
      if (value.name == item) {
        match = value;
        break;
      }
    }
    if (match == null) {
      throw FormatException('Unknown $key value: $item');
    }
    parsed.add(match);
  }
  return parsed;
}
