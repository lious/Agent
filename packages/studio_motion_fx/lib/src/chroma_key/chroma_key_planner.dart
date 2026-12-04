/// Deterministic FFmpeg chroma-key / despill graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'chroma_key_enums.dart';
import 'chroma_key_json.dart';
import 'chroma_key_plan.dart';
import 'chroma_key_preset.dart';
import 'chroma_key_request.dart';

/// Compiles a [ChromaKeyRequest] into deterministic preview and export
/// FFmpeg `-filter_complex` graphs.
///
/// The export graph uses `chromakey` (YUV) and ends in `yuv420p`. The
/// preview graph uses `colorkey` (RGB) and ends in `rgb24`. Both then
/// apply the same optional alpha choke (`erosion` on the extracted
/// matte) and a despill chain (`despill` + a scaled
/// `colorchannelmixer`). A solid background is generated with
/// `color=c=...`; a second input is read from `[1:v]` and scaled to
/// the output size. Repeated calls with equal input are
/// byte-identical. Web-safe: no `dart:io`.
final class ChromaKeyPlanner {
  /// Creates a stateless planner.
  const ChromaKeyPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview pixel format written at the end of the preview graph.
  static const previewPixelFormat = 'rgb24';

  /// Residual green/blue-channel attenuation applied by
  /// `colorchannelmixer` at full [ChromaKeyPreset.despillStrength].
  static const mixerAttenuationAtFullStrength = 0.25;

  /// Compiles [request] into a deterministic [ChromaKeyPlan].
  ChromaKeyPlan plan(ChromaKeyRequest request) {
    final preset = request.preset;
    final yuvKeyFilter = _keyFilter(
      name: 'chromakey',
      color: preset.screenColor.ffmpegColor,
      similarity: preset.similarity,
      blend: preset.blend,
    );
    final rgbKeyFilter = _keyFilter(
      name: 'colorkey',
      color: preset.screenColor.ffmpegColor,
      similarity: preset.similarity,
      blend: preset.blend,
    );
    final despillFilter = _despillChain(
      type: preset.despillType,
      strength: preset.despillStrength,
    );
    final exportGraph = _compileGraph(
      request: request,
      inputFormat: 'yuva444p',
      keyFilter: yuvKeyFilter,
      outputFormat: exportPixelFormat,
      previewSelect: false,
    );
    final previewGraph = _compileGraph(
      request: request,
      inputFormat: 'rgba',
      keyFilter: rgbKeyFilter,
      outputFormat: previewPixelFormat,
      previewSelect: request.generatePreviewFrame,
    );
    final filterGraph = request.intent == ChromaKeyOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputPixelFormat = request.intent == ChromaKeyOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    return ChromaKeyPlan(
      request: request,
      filterGraph: filterGraph,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: outputPixelFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      yuvKeyFilter: yuvKeyFilter,
      rgbKeyFilter: rgbKeyFilter,
      despillFilter: despillFilter,
      edgeShrinkPixels: preset.edgeShrinkPixels,
      despillType: preset.despillType,
      inputCount: request.background.isSecondInput ? 2 : 1,
      warnings: _warnings(request),
    );
  }

  String _keyFilter({
    required String name,
    required String color,
    required double similarity,
    required double blend,
  }) {
    return '$name=color=$color:similarity=${formatFilterDouble(similarity)}'
        ':blend=${formatFilterDouble(blend)}';
  }

  String _despillChain({
    required ChromaKeyDespillType type,
    required double strength,
  }) {
    if (strength <= 0.0) {
      return '';
    }
    final mix = formatFilterDouble(strength);
    final gain = formatFilterDouble(
      1.0 - mixerAttenuationAtFullStrength * strength,
    );
    final mixer = type == ChromaKeyDespillType.green
        ? 'colorchannelmixer=rr=1.0000:gg=$gain:bb=1.0000'
        : 'colorchannelmixer=rr=1.0000:gg=1.0000:bb=$gain';
    return 'despill=type=${type.id}:mix=$mix:expand=0.0000,$mixer';
  }

  String _compileGraph({
    required ChromaKeyRequest request,
    required String inputFormat,
    required String keyFilter,
    required String outputFormat,
    required bool previewSelect,
  }) {
    final chunks = <String>[];
    chunks.add('[0:v]format=$inputFormat,$keyFilter${_chokeSuffix(request)}');
    final despill = _despillChain(
      type: request.preset.despillType,
      strength: request.preset.despillStrength,
    );
    if (despill.isEmpty) {
      chunks.add('[ck_fg]');
    } else {
      chunks.add(',$despill[ck_fg]');
    }
    chunks.add(';');
    chunks.add(_backgroundSource(request, inputFormat));
    chunks.add(';');
    chunks.add(
      '[ck_bg][ck_fg]overlay=x=0:y=0:eof_action=endall:shortest=1'
      ':format=auto,format=$outputFormat',
    );
    if (previewSelect) {
      chunks.add(",select='eq(n,${request.previewFrameIndex})'");
    }
    chunks.add('[vout]');
    return chunks.join();
  }

  String _chokeSuffix(ChromaKeyRequest request) {
    final pixels = request.preset.edgeShrinkPixels;
    if (pixels <= 0) {
      return '';
    }
    const pass = 'erosion=coordinates=255:threshold0=65535';
    final erosions = List<String>.filled(pixels, pass).join(',');
    return '[ck_key];[ck_key]split=2[ck_rgb][ck_a];[ck_a]alphaextract,'
        '$erosions[ck_matte];[ck_rgb][ck_matte]alphamerge';
  }

  String _backgroundSource(ChromaKeyRequest request, String format) {
    if (request.background.isSecondInput) {
      return '[1:v]scale=${request.width}:${request.height}:flags=bicubic,'
          'format=$format[ck_bg]';
    }
    final color = request.background.solidColor!.ffmpegColor;
    return 'color=c=$color:s=${request.sizeToken}:r='
        '${formatFilterDouble(request.frameRate)},format=$format[ck_bg]';
  }

  List<String> _warnings(ChromaKeyRequest request) {
    final preset = request.preset;
    final warnings = <String>[];
    if (preset.similarity >= 0.45) {
      warnings.add(
        'High similarity may eat saturated foreground colors near the '
        'screen hue.',
      );
    }
    if (preset.despillStrength >= 0.7) {
      warnings.add(
        'Strong despill may shift skin tones away from the screen channel.',
      );
    }
    if (preset.screenKind == ChromaKeyScreenKind.custom &&
        !preset.screenColor.isGreenDominant &&
        !preset.screenColor.isBlueDominant) {
      warnings.add(
        'Custom screen color ${preset.screenColor.ffmpegColor} is not '
        'clearly green or blue; despill type defaults to '
        '${preset.despillType.id}.',
      );
    }
    if (preset.blend == 0.0 && preset.edgeShrinkPixels == 0) {
      warnings.add(
        'Zero blend and zero edge shrink may leave a hard color fringe.',
      );
    }
    return unmodifiableList(warnings);
  }
}
