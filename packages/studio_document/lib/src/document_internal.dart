/// Package-internal helpers for ProjectDocument hot-path caching and
/// deferred CompoundEditOperation batch validation.
///
/// NOT exported from `studio_document.dart`. Callers holding a read-only
/// view MUST NEVER mutate it.
library;

final Expando<Map<String, dynamic>> internalDecodedCache =
    Expando<Map<String, dynamic>>('ProjectDocument.decoded');

final Expando<bool> internalDeferredFlag =
    Expando<bool>('ProjectDocument.deferred');

final Expando<bool> internalLocalWritableVerified =
    Expando<bool>('ProjectDocument.localWritable');

int _compoundBatchDepth = 0;

bool get isInCompoundBatch => _compoundBatchDepth > 0;

T runCompoundBatch<T>(T Function() body) {
  _compoundBatchDepth++;
  try {
    return body();
  } finally {
    _compoundBatchDepth--;
  }
}

dynamic deepCopyJsonValue(dynamic value) {
  if (value is Map<String, dynamic>) {
    return deepCopyJsonMap(value);
  }
  if (value is Map) {
    final out = <String, dynamic>{};
    value.forEach((key, v) {
      out[key as String] = deepCopyJsonValue(v);
    });
    return out;
  }
  if (value is List) {
    return List<dynamic>.generate(
      value.length,
      (i) => deepCopyJsonValue(value[i]),
    );
  }
  return value;
}

Map<String, dynamic> deepCopyJsonMap(Map<String, dynamic> map) {
  final out = <String, dynamic>{};
  map.forEach((key, value) {
    out[key] = deepCopyJsonValue(value);
  });
  return out;
}
