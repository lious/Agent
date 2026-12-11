import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Job-owned media/font byte snapshots for Web enqueue (design 3.11 item 6).
///
/// Bytes must already be registered in this in-origin store (import path or
/// host). The enqueue copier is synchronous; IndexedDB writes happen after
/// registration. Missing bytes cause the copier to throw so the controller
/// can honest-fail with EXPORT_MEDIA_SNAPSHOT_FAILED /
/// EXPORT_FONT_SNAPSHOT_FAILED instead of pinning a live URI that can be
/// rewritten later. No dart:io.
final class WebExportByteSnapshotStore {
  WebExportByteSnapshotStore();

  final Map<String, Uint8List> _bytesByUri = {};
  final Map<String, Uint8List> _bytesByFontRef = {};
  int _jobSeq = 0;

  bool hasMediaBytes(String uri) {
    final bytes = _bytesByUri[uri];
    return bytes != null && bytes.isNotEmpty;
  }

  /// Bytes previously registered for [uri], or null. Used by wasm MEMFS mount.
  Uint8List? mediaBytes(String uri) {
    final bytes = _bytesByUri[uri];
    if (bytes == null || bytes.isEmpty) return null;
    return Uint8List.fromList(bytes);
  }

  bool hasFontBytes(String fontRef) {
    final bytes = _bytesByFontRef[fontRef];
    return bytes != null && bytes.isNotEmpty;
  }

    void registerMediaBytes(String uri, Uint8List bytes) {
    if (uri.isEmpty || bytes.isEmpty) {
      throw StateError('WEB_EXPORT_SNAPSHOT_EMPTY_MEDIA');
    }
    _bytesByUri[uri] = Uint8List.fromList(bytes);
  }

  void registerFontBytes(String fontRef, Uint8List bytes) {
    if (fontRef.isEmpty || bytes.isEmpty) {
      throw StateError('WEB_EXPORT_SNAPSHOT_EMPTY_FONT');
    }
    _bytesByFontRef[fontRef] = Uint8List.fromList(bytes);
  }

  /// Copies registered media bytes into new blob: URLs owned by this job.
  Map<String, String> snapshotMedia(Map<String, String> uriByAssetId) {
    final jobId = 'job-${++_jobSeq}';
    final out = <String, String>{};
    for (final e in uriByAssetId.entries) {
      final bytes = _bytesByUri[e.value];
      if (bytes == null || bytes.isEmpty) {
        throw StateError('WEB_EXPORT_MEDIA_BYTES_MISSING:${e.key}');
      }
      out[e.key] = _blobUri(bytes, label: '$jobId-${e.key}');
    }
    return out;
  }

  /// Copies registered font bytes into new blob: URLs owned by this job.
  Map<String, String> snapshotFonts(List<String> fontRefs) {
    final jobId = 'font-job-${_jobSeq + 1}';
    final out = <String, String>{};
    for (final ref in fontRefs) {
      final bytes = _bytesByFontRef[ref];
      if (bytes == null || bytes.isEmpty) {
        throw StateError('WEB_EXPORT_FONT_BYTES_MISSING:$ref');
      }
      out[ref] = _blobUri(bytes, label: '$jobId-$ref');
    }
    return out;
  }

  String _blobUri(Uint8List bytes, {required String label}) {
    // Uint8List.toJS → JSUint8Array part; same pattern as metadata download.
    final blob = web.Blob([bytes.toJS].toJS);
    // label is for diagnostics only; blob URL is the snapshot handle.
    assert(label.isNotEmpty);
    return web.URL.createObjectURL(blob);
  }
}

/// Process-wide store the web shell binds into the workbench session.
final webExportByteSnapshotStore = WebExportByteSnapshotStore();
