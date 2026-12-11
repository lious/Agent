import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

/// Web/non-IO stub: native DynamicLibrary path is unavailable.
/// Product Web uses wasm host bindings, not this class.
final class NativeMedia {
  NativeMedia.open(this.libraryPath, this.namespace) {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  final String libraryPath;
  final Namespace namespace;
  final int handle = 0;

  Map<String, dynamic> get capabilities =>
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');

  Map<String, dynamic> render(Map<String, dynamic> recipe) =>
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');

  Future<Map<String, dynamic>> renderAsync(Map<String, dynamic> recipe) async {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  int get cancelEpoch =>
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');

  Future<Map<String, dynamic>> decodeAudioAsync(
    Map<String, dynamic> recipe,
  ) async {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  Future<Map<String, dynamic>> prepareAudioAsync(
    Map<String, dynamic> recipe,
  ) async {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  Future<Map<String, dynamic>> programRgbaToYuv420Async(
    Map<String, dynamic> recipe,
  ) async {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  Future<Map<String, dynamic>> programYuv420PreviewPixelsAsync(
    Map<String, dynamic> recipe,
  ) async {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  ProgramYuv420Pixels convertProgramRgbaToYuv420(ProgramFramePixels rgba) {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  ProgramFramePixels previewProgramYuv420(
    ProgramYuv420Pixels yuv, {
    int maxLongEdge = 0,
  }) {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  Map<String, dynamic> playback(Map<String, dynamic> command) =>
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');

  void cancel() {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'web');
  }

  void close() {}
}
