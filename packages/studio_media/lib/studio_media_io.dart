import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';

part 'audio_pipeline.dart';

typedef _CallNative = Pointer<Utf8> Function(
  Uint64,
  Pointer<Utf8>,
  Pointer<Utf8>,
);
typedef _CallDart = Pointer<Utf8> Function(int, Pointer<Utf8>, Pointer<Utf8>);

/// Explicit Linux software FFmpeg adapter. It never invokes an ffmpeg process.
/// The only process CLI usage in this repository is fixture generation/inspection.
final class NativeMedia {
  NativeMedia.open(this.libraryPath, this.namespace)
    : _lib = DynamicLibrary.open(libraryPath),
      _owns = true {
    final ns = namespace.key.toNativeUtf8();
    try {
      handle = _lib
          .lookupFunction<
            Uint64 Function(Pointer<Utf8>),
            int Function(Pointer<Utf8>)
          >('sm_create')(ns);
    } finally {
      malloc.free(ns);
    }
    if (handle == 0) throw const StudioException('NATIVE_ENGINE_CREATE');
    if (_lib.lookupFunction<Uint32 Function(), int Function()>(
          'sm_abi_version',
        )() !=
        1) {
      throw const StudioException('NATIVE_ABI_MISMATCH');
    }
  }
  NativeMedia._attach(this.libraryPath, this.namespace, this.handle)
    : _lib = DynamicLibrary.open(libraryPath),
      _owns = false;
  final String libraryPath;
  final Namespace namespace;
  final DynamicLibrary _lib;
  final bool _owns;
  late final int handle;
  bool _closed = false;
  Map<String, dynamic> _consume(Pointer<Utf8> pointer) {
    if (pointer == nullptr) {
      throw const StudioException('NATIVE_ALLOCATION_FAILED');
    }
    try {
      final result = jsonDecode(pointer.toDartString()) as Map<String, dynamic>;
      if (result['ok'] != true) {
        throw StudioException(result['code'] as String? ?? 'NATIVE_ERROR');
      }
      return result['value'] as Map<String, dynamic>;
    } finally {
      _lib.lookupFunction<
        Void Function(Pointer<Utf8>),
        void Function(Pointer<Utf8>)
      >('sm_string_free')(pointer);
    }
  }

  Map<String, dynamic> _call(String symbol, String argument) {
    if (_closed) throw const StudioException('NATIVE_ENGINE_CLOSED');
    final ns = namespace.key.toNativeUtf8(), arg = argument.toNativeUtf8();
    try {
      return _consume(
        _lib.lookupFunction<_CallNative, _CallDart>(symbol)(handle, ns, arg),
      );
    } finally {
      malloc.free(ns);
      malloc.free(arg);
    }
  }

  Map<String, dynamic> get capabilities => _consume(
    _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
      'sm_capabilities',
    )(),
  );
  Map<String, dynamic> probe(File file) =>
      _call('sm_probe', file.absolute.path);
  Future<Map<String, dynamic>> probeAsync(File file) {
    final path = libraryPath,
        ns = namespace,
        h = handle,
        source = file.absolute.path;
    return Isolate.run(
      () => NativeMedia._attach(path, ns, h).probe(File(source)),
    );
  }

  Future<Map<String, dynamic>> previewAsync(
    File file,
    Q time, {
    bool indexed = true,
    int? opacityQ16,
    Map<String, double>? transform2d,
    Map<String, Map<String, double>>? rasterEffects,
    Map<String, dynamic>? secondary,
    int mixQ16 = 0,
    Map<String, dynamic>? lumaWipe,
    Map<String, dynamic>? push,
    Map<String, dynamic>? slide,
    Map<String, dynamic>? wipe,
    Map<String, dynamic>? dipToColor,
    Map<String, dynamic>? irisWipe,
    Map<String, dynamic>? clockWipe,
    Map<String, dynamic>? zoom,
  }) {
    if (capabilities['sourcePreview128'] != true) {
      throw const StudioException('PREVIEW_ADAPTER_UNAVAILABLE');
    }
    final transitionCount = [
      if (lumaWipe != null) 1,
      if (push != null) 1,
      if (slide != null) 1,
      if (wipe != null) 1,
      if (dipToColor != null) 1,
      if (irisWipe != null) 1,
      if (clockWipe != null) 1,
      if (zoom != null) 1,
    ].length;
    if (transitionCount > 1) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (irisWipe != null) {
      if (secondary == null ||
          capabilities['irisWipeTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    if (zoom != null) {
      if (secondary == null ||
          capabilities['zoomTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    }
    if (clockWipe != null) {
      if (secondary == null ||
          capabilities['clockWipeTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    } else if (dipToColor != null) {
      if (secondary == null ||
          capabilities['dipToColorTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    } else if (wipe != null) {
      if (secondary == null || capabilities['wipeTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    } else if (slide != null) {
      if (secondary == null || capabilities['slideTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    } else if (push != null) {
      if (secondary == null || capabilities['pushTransitionCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    } else if (lumaWipe != null) {
      if (secondary == null || capabilities['lumaWipeCpuV1'] != true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
    } else if (secondary != null && capabilities['linearDissolveV1'] != true) {
      throw const StudioException('DISSOLVE_ADAPTER_UNAVAILABLE');
    }
    if (rasterEffects != null && capabilities['staticRasterV1'] != true) {
      throw const StudioException('RASTER_ADAPTER_UNAVAILABLE');
    }
    if (transform2d != null && capabilities['staticTransform2dV1'] != true) {
      throw const StudioException('TRANSFORM_ADAPTER_UNAVAILABLE');
    }
    if (opacityQ16 != null &&
        (capabilities['linearOpacityV1'] != true ||
            opacityQ16 < 0 ||
            opacityQ16 > 65536)) {
      throw const StudioException('OPACITY_ADAPTER_UNAVAILABLE');
    }
    final path = libraryPath, ns = namespace, h = handle;
    final recipe = jsonEncode({
      'path': file.absolute.path,
      'time': time.toJson(),
      'indexed': indexed,
      'opacityQ16': ?opacityQ16,
      'transform2d': ?transform2d,
      'rasterEffects': ?rasterEffects,
      'secondary': ?secondary,
      if (secondary != null &&
          lumaWipe == null &&
          push == null &&
          slide == null &&
          wipe == null &&
          dipToColor == null &&
          irisWipe == null &&
          clockWipe == null &&
          zoom == null)
        'mixQ16': mixQ16,
      'lumaWipe': ?lumaWipe,
      'push': ?push,
      'slide': ?slide,
      'wipe': ?wipe,
      'dipToColor': ?dipToColor,
      'irisWipe': ?irisWipe,
      'clockWipe': ?clockWipe,
      'zoom': ?zoom,
    });
    return Isolate.run(
      () => NativeMedia._attach(path, ns, h)._call('sm_preview', recipe),
    );
  }

  Map<String, dynamic> render(Map<String, dynamic> recipe) =>
      _call('sm_export', jsonEncode(recipe));
  Future<Map<String, dynamic>> renderAsync(Map<String, dynamic> recipe) {
    final path = libraryPath,
        ns = namespace,
        h = handle,
        json = jsonEncode(recipe);
    return Isolate.run(
      () => NativeMedia._attach(path, ns, h)._call('sm_export', json),
    );
  }

  int get cancelEpoch {
    final ns = namespace.key.toNativeUtf8();
    try {
      return _lib.lookupFunction<
        Uint64 Function(Uint64, Pointer<Utf8>),
        int Function(int, Pointer<Utf8>)
      >('sm_cancel_epoch')(handle, ns);
    } finally {
      malloc.free(ns);
    }
  }

  Future<Map<String, dynamic>> decodeAudioAsync(Map<String, dynamic> recipe) {
    if (capabilities['pcm48kStereoV1'] != true) {
      throw const StudioException('AUDIO_ADAPTER_UNAVAILABLE');
    }
    final p = libraryPath,
        ns = namespace,
        h = handle,
        json = jsonEncode(recipe);
    return Isolate.run(
      () => NativeMedia._attach(p, ns, h)._call('sm_decode_audio', json),
    );
  }

  Future<Map<String, dynamic>> prepareAudioAsync(Map<String, dynamic> recipe) {
    if (capabilities['pcm48kStereoV1'] != true ||
        capabilities['aacMux48kV1'] != true) {
      throw const StudioException('AUDIO_ADAPTER_UNAVAILABLE');
    }
    final p = libraryPath,
        ns = namespace,
        h = handle,
        json = jsonEncode(recipe),
        epoch = cancelEpoch;
    return Isolate.run(
      () => _prepareAudio(
        NativeMedia._attach(p, ns, h),
        jsonDecode(json) as Map<String, dynamic>,
        epoch,
      ),
    );
  }

  /// RGBA full → YUV420 BT.709 limited (no scale). Odd size → PROGRAM_FRAME_ODD_DIMENSION.
  Future<Map<String, dynamic>> programRgbaToYuv420Async(
    Map<String, dynamic> recipe,
  ) {
    if (capabilities['programYuv420ConvertV1'] != true) {
      throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
    }
    final p = libraryPath,
        ns = namespace,
        h = handle,
        json = jsonEncode(recipe);
    return Isolate.run(
      () => NativeMedia._attach(p, ns, h)._call('sm_program_rgba_to_yuv420', json),
    );
  }

  /// Final program YUV420 → display RGBA via native preview_pixels.
  Future<Map<String, dynamic>> programYuv420PreviewPixelsAsync(
    Map<String, dynamic> recipe,
  ) {
    if (capabilities['programYuv420ConvertV1'] != true) {
      throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
    }
    final p = libraryPath,
        ns = namespace,
        h = handle,
        json = jsonEncode(recipe);
    return Isolate.run(
      () => NativeMedia._attach(
        p,
        ns,
        h,
      )._call('sm_program_yuv420_preview_pixels', json),
    );
  }

  /// Sync convert for compositor injection (writes temp RGBA, reads Y/U/V).
  ProgramYuv420Pixels convertProgramRgbaToYuv420(ProgramFramePixels rgba) {
    if (capabilities['programYuv420ConvertV1'] != true) {
      throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
    }
    if ((rgba.width & 1) != 0 || (rgba.height & 1) != 0) {
      throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
    }
    final dir = Directory.systemTemp.createTempSync('prog-yuv420-');
    try {
      final rgbaPath = File('${dir.path}/in.rgba')
        ..writeAsBytesSync(rgba.rgba, flush: true);
      final yPath = '${dir.path}/y.bin';
      final uPath = '${dir.path}/u.bin';
      final vPath = '${dir.path}/v.bin';
      final result = _call(
        'sm_program_rgba_to_yuv420',
        jsonEncode({
          'width': rgba.width,
          'height': rgba.height,
          'rgbaPath': rgbaPath.path,
          'yPath': yPath,
          'uPath': uPath,
          'vPath': vPath,
        }),
      );
      return ProgramYuv420Pixels(
        frame: rgba.frame,
        width: result['width'] as int,
        height: result['height'] as int,
        y: File(yPath).readAsBytesSync(),
        u: File(uPath).readAsBytesSync(),
        v: File(vPath).readAsBytesSync(),
      );
    } finally {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  /// Display convert: native preview_pixels with [maxLongEdge] (0 = no shrink).
  ProgramFramePixels previewProgramYuv420(
    ProgramYuv420Pixels yuv, {
    int maxLongEdge = 0,
  }) {
    if (capabilities['programYuv420ConvertV1'] != true) {
      throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
    }
    final dir = Directory.systemTemp.createTempSync('prog-yuv420-prev-');
    try {
      final yPath = File('${dir.path}/y.bin')..writeAsBytesSync(yuv.y, flush: true);
      final uPath = File('${dir.path}/u.bin')..writeAsBytesSync(yuv.u, flush: true);
      final vPath = File('${dir.path}/v.bin')..writeAsBytesSync(yuv.v, flush: true);
      final result = _call(
        'sm_program_yuv420_preview_pixels',
        jsonEncode({
          'width': yuv.width,
          'height': yuv.height,
          'yPath': yPath.path,
          'uPath': uPath.path,
          'vPath': vPath.path,
          'maxLongEdge': maxLongEdge,
        }),
      );
      final rgbaList = result['rgba'] as List;
      return ProgramFramePixels(
        frame: yuv.frame,
        width: result['width'] as int,
        height: result['height'] as int,
        rgba: Uint8List.fromList(rgbaList.cast<int>()),
      );
    } finally {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  /// PEC G12: Straight BT.709 RGB + 8-bit geometric coverage alpha C for
  /// multi-video track stacking. Never accepts opacityQ16 (opacity is applied
  /// once during stack composition).
  Future<Map<String, dynamic>> previewLayerCoverageAsync(
    File file,
    Q time, {
    bool indexed = true,
    Map<String, double>? transform2d,
    Map<String, Map<String, double>>? rasterEffects,
    Map<String, dynamic>? secondary,
    int mixQ16 = 0,
    Map<String, dynamic>? lumaWipe,
    Map<String, dynamic>? push,
    Map<String, dynamic>? slide,
    Map<String, dynamic>? wipe,
    Map<String, dynamic>? dipToColor,
    Map<String, dynamic>? irisWipe,
    Map<String, dynamic>? clockWipe,
    Map<String, dynamic>? zoom,
  }) {
    if (capabilities['videoTrackLayerCoverageV1'] != true) {
      throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
    }
    final transitionCount = [
      if (lumaWipe != null) 1,
      if (push != null) 1,
      if (slide != null) 1,
      if (wipe != null) 1,
      if (dipToColor != null) 1,
      if (irisWipe != null) 1,
      if (clockWipe != null) 1,
      if (zoom != null) 1,
    ].length;
    if (transitionCount > 1) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (irisWipe != null &&
        (secondary == null ||
            capabilities['irisWipeTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (zoom != null &&
        (secondary == null || capabilities['zoomTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    }
    if (clockWipe != null &&
        (secondary == null ||
            capabilities['clockWipeTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    } else if (dipToColor != null &&
        (secondary == null ||
            capabilities['dipToColorTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    } else if (wipe != null &&
        (secondary == null || capabilities['wipeTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    } else if (slide != null &&
        (secondary == null || capabilities['slideTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    } else if (push != null &&
        (secondary == null || capabilities['pushTransitionCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    } else if (lumaWipe != null &&
        (secondary == null || capabilities['lumaWipeCpuV1'] != true)) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
    } else if (secondary != null &&
        lumaWipe == null &&
        push == null &&
        slide == null &&
        wipe == null &&
        dipToColor == null &&
        irisWipe == null &&
        clockWipe == null &&
        zoom == null &&
        capabilities['linearDissolveV1'] != true) {
      throw const StudioException('DISSOLVE_ADAPTER_UNAVAILABLE');
    }
    if (rasterEffects != null && capabilities['staticRasterV1'] != true) {
      throw const StudioException('RASTER_ADAPTER_UNAVAILABLE');
    }
    if (transform2d != null && capabilities['staticTransform2dV1'] != true) {
      throw const StudioException('TRANSFORM_ADAPTER_UNAVAILABLE');
    }
    final path = libraryPath, ns = namespace, h = handle;
    final recipe = jsonEncode({
      'path': file.absolute.path,
      'time': time.toJson(),
      'indexed': indexed,
      'transform2d': ?transform2d,
      'rasterEffects': ?rasterEffects,
      'secondary': ?secondary,
      if (secondary != null &&
          lumaWipe == null &&
          push == null &&
          slide == null &&
          wipe == null &&
          dipToColor == null &&
          irisWipe == null &&
          clockWipe == null &&
          zoom == null)
        'mixQ16': mixQ16,
      'lumaWipe': ?lumaWipe,
      'push': ?push,
      'slide': ?slide,
      'wipe': ?wipe,
      'dipToColor': ?dipToColor,
      'irisWipe': ?irisWipe,
      'clockWipe': ?clockWipe,
      'zoom': ?zoom,
    });
    return Isolate.run(
      () => NativeMedia._attach(path, ns, h)._call(
        'sm_preview_layer_coverage',
        recipe,
      ),
    );
  }

  /// Raw recipe entry for testing native sm_preview_layer_coverage contract
  /// (e.g. verifying opacityQ16 refusal with RECIPE_TYPE).
  Future<Map<String, dynamic>> previewLayerCoverageRecipeAsync(
    Map<String, dynamic> recipe,
  ) {
    if (capabilities['videoTrackLayerCoverageV1'] != true) {
      throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
    }
    final path = libraryPath, ns = namespace, h = handle;
    final encoded = jsonEncode(recipe);
    return Isolate.run(
      () => NativeMedia._attach(path, ns, h)._call(
        'sm_preview_layer_coverage',
        encoded,
      ),
    );
  }

  /// PEC G12: CPU FP32 linear-light premultiplied source-over stack.
  Future<Uint8List> composeVideoTrackStackAsync({
    required int width,
    required int height,
    required List<({Uint8List rgba, int opacityQ16})> layers,
  }) async {
    if (capabilities['videoTrackStackLinearSourceOverV1'] != true) {
      throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
    }
    final dir = Directory.systemTemp.createTempSync('track-stack-');
    try {
      final layerRecipes = <Map<String, dynamic>>[];
      for (var i = 0; i < layers.length; i++) {
        final f = File('${dir.path}/layer_$i.rgba')
          ..writeAsBytesSync(layers[i].rgba, flush: true);
        layerRecipes.add({
          'rgbaPath': f.path,
          'opacityQ16': layers[i].opacityQ16,
        });
      }
      final path = libraryPath, ns = namespace, h = handle;
      final recipe = jsonEncode({
        'width': width,
        'height': height,
        'layers': layerRecipes,
      });
      final result = await Isolate.run(
        () => NativeMedia._attach(path, ns, h)._call(
          'sm_compose_video_track_stack',
          recipe,
        ),
      );
      return Uint8List.fromList((result['rgba'] as List).cast<int>());
    } finally {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  /// Actual local PulseAudio service, not a submitted-sample or wall clock.
  Map<String, dynamic> playback(Map<String, dynamic> command) {
    if (capabilities['pulseServicePlaybackV1'] != true) {
      throw const StudioException('AUDIO_SINK_ADAPTER_UNAVAILABLE');
    }
    return _call('sm_playback', jsonEncode(command));
  }

  void cancel() {
    _control('sm_cancel');
  }

  void _control(String function) {
    if (_closed) throw const StudioException('NATIVE_ENGINE_CLOSED');
    final ns = namespace.key.toNativeUtf8();
    try {
      if (_lib.lookupFunction<
            Int32 Function(Uint64, Pointer<Utf8>),
            int Function(int, Pointer<Utf8>)
          >(function)(handle, ns) !=
          0) {
        throw const StudioException('NATIVE_HANDLE_REJECTED');
      }
    } finally {
      malloc.free(ns);
    }
  }

  void close() {
    if (!_closed) {
      if (_owns) _control('sm_close');
      _closed = true;
    }
  }
}
