/// Download chunk model and deterministic JSON.
/// Web-safe: this library does not import the dart IO library.
library;

/// Lifecycle of one planned byte range.
enum ModelDownloadChunkStatus { pending, downloading, completed, failed }

extension ModelDownloadChunkStatusWire on ModelDownloadChunkStatus {
  String get wireCode => name;

  static ModelDownloadChunkStatus fromWire(String code) {
    for (final value in ModelDownloadChunkStatus.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown ModelDownloadChunkStatus: $code');
  }
}

/// One contiguous byte range in a model download plan.
final class ModelDownloadChunk {
  const ModelDownloadChunk({
    required this.index,
    required this.offsetBytes,
    required this.lengthBytes,
    this.status = ModelDownloadChunkStatus.pending,
    this.receivedBytes = 0,
    this.checksum,
    this.etag,
    this.retryCount = 0,
  });

  final int index;
  final int offsetBytes;
  final int lengthBytes;
  final ModelDownloadChunkStatus status;
  final int receivedBytes;
  final String? checksum;
  final String? etag;
  final int retryCount;

  /// Exclusive end offset (`offsetBytes + lengthBytes`).
  int get endExclusiveBytes => offsetBytes + lengthBytes;

  /// A chunk is legally complete only when it is marked [completed]
  /// and every planned byte has been received.
  bool get isLegallyComplete =>
      status == ModelDownloadChunkStatus.completed &&
      receivedBytes == lengthBytes &&
      lengthBytes > 0;

  ModelDownloadChunk copyWith({
    int? index,
    int? offsetBytes,
    int? lengthBytes,
    ModelDownloadChunkStatus? status,
    int? receivedBytes,
    String? checksum,
    String? etag,
    int? retryCount,
    bool clearChecksum = false,
    bool clearEtag = false,
  }) {
    return ModelDownloadChunk(
      index: index ?? this.index,
      offsetBytes: offsetBytes ?? this.offsetBytes,
      lengthBytes: lengthBytes ?? this.lengthBytes,
      status: status ?? this.status,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      checksum: clearChecksum ? null : (checksum ?? this.checksum),
      etag: clearEtag ? null : (etag ?? this.etag),
      retryCount: retryCount ?? this.retryCount,
    );
  }

  Map<String, Object?> toJson() => {
    'checksum': checksum,
    'endExclusiveBytes': endExclusiveBytes,
    'etag': etag,
    'index': index,
    'lengthBytes': lengthBytes,
    'offsetBytes': offsetBytes,
    'receivedBytes': receivedBytes,
    'retryCount': retryCount,
    'status': status.wireCode,
  };

  factory ModelDownloadChunk.fromJson(Map<String, Object?> json) {
    final index = _readInt(json, 'index');
    final offset = _readInt(json, 'offsetBytes');
    final length = _readInt(json, 'lengthBytes');
    final received = _readInt(json, 'receivedBytes', defaultValue: 0);
    final retry = _readInt(json, 'retryCount', defaultValue: 0);
    if (index < 0 || offset < 0 || length <= 0 || received < 0 || retry < 0) {
      throw const FormatException(
        'Chunk index/offset must be non-negative, length must be positive, '
        'and receivedBytes/retryCount must be non-negative.',
      );
    }
    if (received > length) {
      throw const FormatException(
        'Chunk receivedBytes must not exceed lengthBytes.',
      );
    }
    final end = json['endExclusiveBytes'];
    if (end != null) {
      final endValue = end is int ? end : (end is num ? end.toInt() : null);
      if (endValue == null) {
        throw const FormatException(
          'Field "endExclusiveBytes" must be an integer.',
        );
      }
      if (endValue != offset + length) {
        throw FormatException(
          'Chunk endExclusiveBytes $endValue does not match offset+length '
          '${offset + length}.',
        );
      }
    }
    return ModelDownloadChunk(
      index: index,
      offsetBytes: offset,
      lengthBytes: length,
      status: ModelDownloadChunkStatusWire.fromWire(
        _readString(json, 'status', defaultValue: 'pending'),
      ),
      receivedBytes: received,
      checksum: _readOptionalString(json, 'checksum'),
      etag: _readOptionalString(json, 'etag'),
      retryCount: retry,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ModelDownloadChunk &&
      other.index == index &&
      other.offsetBytes == offsetBytes &&
      other.lengthBytes == lengthBytes &&
      other.status == status &&
      other.receivedBytes == receivedBytes &&
      other.checksum == checksum &&
      other.etag == etag &&
      other.retryCount == retryCount;

  @override
  int get hashCode => Object.hash(
    index,
    offsetBytes,
    lengthBytes,
    status,
    receivedBytes,
    checksum,
    etag,
    retryCount,
  );

  @override
  String toString() =>
      'ModelDownloadChunk(#$index, $offsetBytes+$lengthBytes, $status)';
}

int _readInt(Map<String, Object?> json, String key, {int? defaultValue}) {
  final value = json[key];
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw FormatException('Field "$key" must be an integer.');
}

String _readString(
  Map<String, Object?> json,
  String key, {
  String? defaultValue,
}) {
  final value = json[key];
  if (value == null) {
    if (defaultValue != null) return defaultValue;
    throw FormatException('Field "$key" is required.');
  }
  if (value is! String) {
    throw FormatException('Field "$key" must be a string.');
  }
  return value;
}

String? _readOptionalString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Field "$key" must be a string or null.');
  }
  return value;
}
