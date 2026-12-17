import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:web/web.dart' as web;

import 'export_media_snapshot_web.dart';

/// Web media-bin probe (design 3.11 item 6): fetch import bytes, register them
/// into [webExportByteSnapshotStore], return a MediaBinEntry whose uri is the
/// same handle used for registration so enqueue snapshots can copy those bytes.
Future<MediaBinEntry> webMediaProbe(String uri) async {
  final bytes = await _fetchBytes(uri);
  if (bytes.isEmpty) {
    throw const MediaCacheException('MEDIA_OFFLINE');
  }
  webExportByteSnapshotStore.registerMediaBytes(uri, bytes);
  final hash = sha256.convert(bytes).toString();
  final name = uri.contains('/') ? uri.split('/').last : uri;
  final lower = name.toLowerCase();
  final isAudio = lower.endsWith('.wav') ||
      lower.endsWith('.mp3') ||
      lower.endsWith('.m4a') ||
      lower.endsWith('.aac');
  // Browser probe cannot ffprobe duration; use a positive placeholder so the
  // bin accepts the entry. Native duration stays Linux/demo only.
  return MediaBinEntry(
    source: MediaCacheSource(
      assetId: hash.substring(0, 24),
      sourceHash: hash,
      uri: uri,
      durationUs: 1_000_000,
    ),
    name: name.isEmpty ? 'media' : name,
    type: isAudio ? MediaBinType.audio : MediaBinType.video,
  );
}

Future<Uint8List> _fetchBytes(String uri) async {
  final response = await web.window.fetch(uri.toJS).toDart;
  if (!(response.ok)) {
    throw const MediaCacheException('MEDIA_OFFLINE');
  }
  final buffer = await response.arrayBuffer().toDart;
  final dartBuf = buffer.toDart;
  return Uint8List.view(
    dartBuf,
    0,
    dartBuf.lengthInBytes,
  );
}

/// Register caption font bytes under [fontRef] for export snapshot require.
void registerWebCaptionFont(String fontRef, Uint8List bytes) {
  webExportByteSnapshotStore.registerFontBytes(fontRef, bytes);
}

/// Decode a data: URL or UTF-8 text into bytes for tests / fixtures.
Uint8List bytesFromUtf8(String text) => Uint8List.fromList(utf8.encode(text));

/// Ensure media-bin URIs that bypass [webMediaProbe] (seeded / restored) still
/// have bytes in [webExportByteSnapshotStore] before a sync enqueue snapshot.
/// Fetch failures leave the URI unregistered so enqueue honest-fails.
Future<void> registerWebExportMediaUris(Iterable<String> uris) async {
  for (final uri in uris) {
    if (uri.isEmpty) continue;
    if (webExportByteSnapshotStore.hasMediaBytes(uri)) continue;
    try {
      final bytes = await _fetchBytes(uri);
      if (bytes.isEmpty) continue;
      webExportByteSnapshotStore.registerMediaBytes(uri, bytes);
    } catch (_) {
      // Leave unregistered; requireExportMediaSnapshot refuses at enqueue.
    }
  }
}

