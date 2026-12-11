import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart'
    show S1NativeCpuFrameSource, SourcePreviewFrame;
import 'package:studio_web_media/studio_web_media.dart';

import 'export_media_snapshot_web.dart';

final _wasmNamespace = Namespace('studio_web', 'local', 'wasm');

/// Wait until index.html finished `bootstrapStudioMediaWasmHost`.
Future<bool> ensureStudioMediaWasmHostReady() async {
  final ready = globalContext.getProperty('__studioMediaWasmReady'.toJS);
  if (ready != null) {
    try {
      await (ready as JSPromise).toDart;
    } catch (_) {
      /* fall through */
    }
  }
  return WasmStudioMedia.isHostInstalled;
}

/// Resolve workbench media-bin URI for an asset id (with/without `asset-` prefix).
typedef PreviewAssetUriResolver = String? Function(String assetId);

/// Build S1 compositor whose native frames come from the SAME wasm
/// `studio_media.cpp` (`sm_preview`), not WebCodecs / ffmpeg.wasm.
S1ProgramCompositor? tryCreateWasmProgramCompositor({
  required int canvasWidth,
  required int canvasHeight,
  required ProjectDocument Function() liveDocument,
  required PreviewAssetUriResolver resolveAssetUri,
  Namespace? namespace,
}) {
  if (!WasmStudioMedia.isHostInstalled) return null;
  final ns = namespace ?? _wasmNamespace;
  return S1ProgramCompositor(
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    nativeFrameSource: (input) {
      final source = S1NativeCpuFrameSource(
        liveDocument: liveDocument,
        previewDocumentAt: (document, time) => wasmPreviewDocumentAt(
          document: document,
          time: time,
          resolveAssetUri: resolveAssetUri,
          namespace: ns,
        ),
      );
      return source(input);
    },
  );
}

/// Timeline sample → MEMFS mount → `WasmStudioMedia.preview` (sm_preview).
Future<SourcePreviewFrame> wasmPreviewDocumentAt({
  required ProjectDocument document,
  required Q time,
  required PreviewAssetUriResolver resolveAssetUri,
  required Namespace namespace,
}) async {
  final json = Map<String, dynamic>.from(document.toJson());
  final hadCaptions = (json['captions'] as List?)?.isNotEmpty ?? false;
  final graph = TimelineVideoGraph(
    document,
    allowSourceCanvasMismatch: true,
    ignoreCaptionsForSampling: hadCaptions,
  );
  final point = graph.sampleFrame(time);
  if (point.isGap) {
    final rgba = Uint8List(graph.previewWidth * graph.previewHeight * 4);
    for (var i = 3; i < rgba.length; i += 4) {
      rgba[i] = 255;
    }
    return SourcePreviewFrame({
      'width': graph.previewWidth,
      'height': graph.previewHeight,
      'rgba': rgba,
      'pts': '0',
      'startPts': '0',
      'timeBase': Q.of(1).toJson(),
      'packetsRead': 0,
    });
  }
  final assetId = point.assetId!;
  final uri = resolveAssetUri(assetId);
  if (uri == null || uri.isEmpty) {
    throw const StudioException('WEB_WASM_MEDIA_URI_MISSING');
  }
  final bytes = webExportByteSnapshotStore.mediaBytes(uri);
  if (bytes == null) {
    throw const StudioException('WEB_WASM_MEDIA_BYTES_MISSING');
  }
  final virt = _virtualPathForUri(uri);
  WasmStudioMedia.mountBytes(virt, bytes);
  Map<String, dynamic>? secondaryRecipe;
  final secondary = point.secondary;
  if (secondary != null && !secondary.isGap) {
    final otherId = secondary.assetId!;
    final otherUri = resolveAssetUri(otherId);
    if (otherUri == null) {
      throw const StudioException('WEB_WASM_MEDIA_URI_MISSING');
    }
    final otherBytes = webExportByteSnapshotStore.mediaBytes(otherUri);
    if (otherBytes == null) {
      throw const StudioException('WEB_WASM_MEDIA_BYTES_MISSING');
    }
    final otherVirt = _virtualPathForUri(otherUri);
    WasmStudioMedia.mountBytes(otherVirt, otherBytes);
    secondaryRecipe = {
      'path': otherVirt,
      'time': secondary.sourceTime.toJson(),
      'indexed': true,
      'opacityQ16': secondary.opacityQ16,
      if (secondary.transform2d != null) 'transform2d': secondary.transform2d,
    };
  }
  final media = WasmStudioMedia.create(namespace);
  try {
    final recipe = <String, dynamic>{
      'path': virt,
      'time': point.sourceTime.toJson(),
      'indexed': true,
      if (point.opacityQ16 != 65536) 'opacityQ16': point.opacityQ16,
      if (point.transform2d != null) 'transform2d': point.transform2d,
      if (point.rasterEffects != null) 'rasterEffects': point.rasterEffects,
      if (secondaryRecipe != null) 'secondary': secondaryRecipe,
      if (secondaryRecipe != null && point.lumaWipe == null)
        'mixQ16': point.mixQ16,
      'lumaWipe': ?point.lumaWipe?.toRecipe(),
    };
    final value = media.preview(recipe);
    return SourcePreviewFrame(value);
  } finally {
    media.close();
  }
}

/// Register wasm `sm_export` encode path for Web (replaces IO stub refusal).
void registerWasmEncodeS1Override({
  required PreviewAssetUriResolver resolveAssetUri,
  Namespace? namespace,
}) {
  final ns = namespace ?? _wasmNamespace;
  encodeS1ProgramFrameSequenceOverride =
      ({
        required S1ProgramCompositor compositor,
        required NormalizedTimelineSnapshot snapshot,
        required int frameCount,
        required String outputPath,
        required int fpsNum,
        required int fpsDen,
        ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(
          enabled: false,
        ),
        ProductShellProgramAudioPlan? programAudioPlan,
        String? programAudioPcmPath,
        int? programAudioSampleCount,
        ExportOutputSelection outputSelection =
            const ExportOutputSelection.raw(),
        ExportPreset preset = ExportPreset.h264,
        bool includeProgramFramesForCompare = false,
        List<int> captureFrames = const [],
      }) async {
    if (!WasmStudioMedia.isHostInstalled) {
      throw const StudioException('S1_OFFLINE_ENCODE_REQUIRES_IO');
    }
    if (compositor.nativeFrameSource == null) {
      throw const StudioException('S1_NATIVE_COMPOSE_REQUIRED');
    }
    final fixed = snapshot.fixedProjectJson;
    if (fixed == null) {
      throw const StudioException('EXPORT_CLONE_REQUIRED');
    }
    final doc = ProjectDocument.fromJson(Map<String, dynamic>.from(fixed));
    final json = Map<String, dynamic>.from(doc.toJson());
    final tracks = videoTracksSortedByOrder(json);
    if (tracks.isEmpty) {
      throw const StudioException('S1_NO_VIDEO_TRACK');
    }
    if (tracks.length != 1) {
      throw const StudioException('S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED');
    }
    final items = (tracks.first['items'] as List?) ?? const [];
    if (items.isEmpty) {
      throw const StudioException('S1_EMPTY_TRACK');
    }
    final clip = Map<String, dynamic>.from(items.first as Map);
    final assetId = clip['assetId'] as String? ?? '';
    final uri =
        resolveAssetUri(assetId) ?? snapshot.mediaBinUriByAssetId?[assetId];
    if (uri == null) {
      throw const StudioException('WEB_WASM_MEDIA_URI_MISSING');
    }
    final bytes = webExportByteSnapshotStore.mediaBytes(uri);
    if (bytes == null) {
      throw const StudioException('WEB_WASM_MEDIA_BYTES_MISSING');
    }
    final virtIn = _virtualPathForUri(uri);
    WasmStudioMedia.mountBytes(virtIn, bytes);
    const virtOut = '/export/out.mp4';
    WasmStudioMedia.unmountPath(virtOut);
    final media = WasmStudioMedia.create(ns);
    try {
      var ew = outputSelection.customWidth ?? compositor.canvasWidth;
      var eh = outputSelection.customHeight ?? compositor.canvasHeight;
      if (ew.isOdd) ew += 1;
      if (eh.isOdd) eh += 1;
      final recipe = {
        'outputPath': virtOut,
        'width': ew,
        'height': eh,
        'fps': {'n': fpsNum, 'd': fpsDen},
        'frameCount': frameCount,
        if (captureFrames.isNotEmpty)
          'captureFrames': captureFrames.take(4).toList(),
        'segments': [
          {
            'path': virtIn,
            'startFrame': 0,
            'frameCount': frameCount,
            'sourceStart': {'n': '0', 'd': 1},
            'streamIndex': 0,
          },
        ],
      };
      final value = media.exportProgram(recipe);
      final mp4 = _readMemfsFile(virtOut);
      final stashKey = outputPath.startsWith('blob:') ||
              outputPath.startsWith('web-export:')
          ? outputPath
          : 'web-export:$outputPath';
      webExportByteSnapshotStore.registerMediaBytes(stashKey, mp4);
      final samples = (value['preEncoderSamples'] as List?) ?? const [];
      return {
        'width': ew,
        'height': eh,
        'frameCount': value['frames'] ?? frameCount,
        'outputPath': outputPath,
        'container': value['container'] ?? 'mp4',
        'encoder': value['encoder'] ?? 'libx264',
        'videoReencodedAfterCompose': false,
        'stage': 'wasm-sm_export',
        'preEncoderSampleCount': samples.length,
        'wasmMemfsOutputBytes': mp4.length,
      };
    } finally {
      media.close();
    }
  };
}

String _virtualPathForUri(String uri) {
  final digest = sha256.convert(utf8.encode(uri)).toString().substring(0, 16);
  return '/media/$digest.bin';
}

Uint8List _readMemfsFile(String absPath) {
  final host = globalContext['studioMediaWasmHost'];
  if (host == null) {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
  }
  final result = (host as JSObject).callMethod<JSAny?>(
    'readBytes'.toJS,
    absPath.toJS,
  );
  if (result == null) {
    throw const StudioException('WASM_MEMFS_READ_FAILED');
  }
  return Uint8List.fromList((result as JSUint8Array).toDart);
}
