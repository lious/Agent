/// Compiled chroma-key / despill plan, canonical JSON and Markdown.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'chroma_key_enums.dart';
import 'chroma_key_exceptions.dart';
import 'chroma_key_json.dart';
import 'chroma_key_request.dart';

/// Schema version written into [ChromaKeyPlan] JSON.
const int chromaKeyPlanSchemaVersion = 1;

/// Deterministic chroma-key / despill plan.
///
/// Holds both the preview and export FFmpeg graphs, the selected
/// [filterGraph] for [ChromaKeyRequest.intent], spill / choke
/// metadata, and a byte-stable Markdown summary. Web-safe: no
/// `dart:io`.
final class ChromaKeyPlan {
  /// Creates a plan after validating that graph strings are non-empty
  /// and [inputCount] is 1 or 2.
  factory ChromaKeyPlan({
    required ChromaKeyRequest request,
    required String filterGraph,
    required String exportFilterGraph,
    required String previewFilterGraph,
    required String outputPixelFormat,
    required String exportPixelFormat,
    required String previewPixelFormat,
    required String yuvKeyFilter,
    required String rgbKeyFilter,
    required String despillFilter,
    required int edgeShrinkPixels,
    required ChromaKeyDespillType despillType,
    required int inputCount,
    required List<String> warnings,
  }) {
    _requireGraph(filterGraph, 'filterGraph');
    _requireGraph(exportFilterGraph, 'exportFilterGraph');
    _requireGraph(previewFilterGraph, 'previewFilterGraph');
    final outputFormat = _requireToken(outputPixelFormat, 'outputPixelFormat');
    final exportFormat = _requireToken(exportPixelFormat, 'exportPixelFormat');
    final previewFormat = _requireToken(
      previewPixelFormat,
      'previewPixelFormat',
    );
    final yuvKey = _requireToken(yuvKeyFilter, 'yuvKeyFilter');
    final rgbKey = _requireToken(rgbKeyFilter, 'rgbKeyFilter');
    if (inputCount != 1 && inputCount != 2) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'inputCount must be 1 or 2, got $inputCount',
      );
    }
    requireNonNegativeInt(edgeShrinkPixels, 'edgeShrinkPixels');
    return ChromaKeyPlan._(
      request: request,
      filterGraph: filterGraph,
      exportFilterGraph: exportFilterGraph,
      previewFilterGraph: previewFilterGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportFormat,
      previewPixelFormat: previewFormat,
      yuvKeyFilter: yuvKey,
      rgbKeyFilter: rgbKey,
      despillFilter: despillFilter,
      edgeShrinkPixels: edgeShrinkPixels,
      despillType: despillType,
      inputCount: inputCount,
      warnings: unmodifiableList(warnings),
    );
  }

  const ChromaKeyPlan._({
    required this.request,
    required this.filterGraph,
    required this.exportFilterGraph,
    required this.previewFilterGraph,
    required this.outputPixelFormat,
    required this.exportPixelFormat,
    required this.previewPixelFormat,
    required this.yuvKeyFilter,
    required this.rgbKeyFilter,
    required this.despillFilter,
    required this.edgeShrinkPixels,
    required this.despillType,
    required this.inputCount,
    required this.warnings,
  });

  /// Request that produced this plan.
  final ChromaKeyRequest request;

  /// Filter graph selected for [ChromaKeyRequest.intent]. Ends in `[vout]`.
  final String filterGraph;

  /// Full export graph (`chromakey`, `yuv420p`). Ends in `[vout]`.
  final String exportFilterGraph;

  /// Preview graph (`colorkey`, `rgb24`). Ends in `[vout]`.
  final String previewFilterGraph;

  /// Pixel format of [filterGraph].
  final String outputPixelFormat;

  /// Pixel format of [exportFilterGraph].
  final String exportPixelFormat;

  /// Pixel format of [previewFilterGraph].
  final String previewPixelFormat;

  /// Standalone `chromakey=...` fragment.
  final String yuvKeyFilter;

  /// Standalone `colorkey=...` fragment.
  final String rgbKeyFilter;

  /// `despill=...,colorchannelmixer=...` fragment, or empty when
  /// despill is disabled.
  final String despillFilter;

  /// Integer choke radius in pixels.
  final int edgeShrinkPixels;

  /// Despill color family.
  final ChromaKeyDespillType despillType;

  /// Number of FFmpeg video inputs (1 for solid, 2 for second input).
  final int inputCount;

  /// Stable warning messages, already de-duplicated by the planner.
  final List<String> warnings;

  /// Canonical JSON object with lexicographic keys and `version: 1`.
  Map<String, dynamic> toJson() => {
    'despillFilter': despillFilter,
    'despillType': despillType.id,
    'edgeShrinkPixels': edgeShrinkPixels,
    'exportFilterGraph': exportFilterGraph,
    'exportPixelFormat': exportPixelFormat,
    'filterGraph': filterGraph,
    'inputCount': inputCount,
    'outputPixelFormat': outputPixelFormat,
    'previewFilterGraph': previewFilterGraph,
    'previewPixelFormat': previewPixelFormat,
    'request': request.toJson(),
    'rgbKeyFilter': rgbKeyFilter,
    'version': chromaKeyPlanSchemaVersion,
    'warnings': warnings,
    'yuvKeyFilter': yuvKeyFilter,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a plan from JSON. Unknown [version] values are rejected.
  factory ChromaKeyPlan.fromJson(Object? json, [String name = 'plan']) {
    final object = requireObject(json, name);
    final version = requireInt(requireField(object, 'version'), '$name.version');
    if (version != chromaKeyPlanSchemaVersion) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        'Unsupported chroma-key plan version: $version',
      );
    }
    final rawWarnings = requireList(
      requireField(object, 'warnings'),
      '$name.warnings',
    );
    final warnings = <String>[
      for (var i = 0; i < rawWarnings.length; i++)
        requireString(rawWarnings[i], '$name.warnings[$i]'),
    ];
    return ChromaKeyPlan(
      request: ChromaKeyRequest.fromJson(
        requireField(object, 'request'),
        '$name.request',
      ),
      filterGraph: requireNonEmptyString(
        requireField(object, 'filterGraph'),
        '$name.filterGraph',
      ),
      exportFilterGraph: requireNonEmptyString(
        requireField(object, 'exportFilterGraph'),
        '$name.exportFilterGraph',
      ),
      previewFilterGraph: requireNonEmptyString(
        requireField(object, 'previewFilterGraph'),
        '$name.previewFilterGraph',
      ),
      outputPixelFormat: requireNonEmptyString(
        requireField(object, 'outputPixelFormat'),
        '$name.outputPixelFormat',
      ),
      exportPixelFormat: requireNonEmptyString(
        requireField(object, 'exportPixelFormat'),
        '$name.exportPixelFormat',
      ),
      previewPixelFormat: requireNonEmptyString(
        requireField(object, 'previewPixelFormat'),
        '$name.previewPixelFormat',
      ),
      yuvKeyFilter: requireNonEmptyString(
        requireField(object, 'yuvKeyFilter'),
        '$name.yuvKeyFilter',
      ),
      rgbKeyFilter: requireNonEmptyString(
        requireField(object, 'rgbKeyFilter'),
        '$name.rgbKeyFilter',
      ),
      despillFilter: requireString(
        requireField(object, 'despillFilter'),
        '$name.despillFilter',
      ),
      edgeShrinkPixels: requireInt(
        requireField(object, 'edgeShrinkPixels'),
        '$name.edgeShrinkPixels',
      ),
      despillType: ChromaKeyDespillType.fromId(
        requireNonEmptyString(
          requireField(object, 'despillType'),
          '$name.despillType',
        ),
      ),
      inputCount: requireInt(
        requireField(object, 'inputCount'),
        '$name.inputCount',
      ),
      warnings: warnings,
    );
  }

  /// Byte-deterministic Markdown summary. Repeated calls are identical.
  String toMarkdown() {
    final preset = request.preset;
    final buffer = StringBuffer();
    buffer.writeln('# Chroma-Key / Despill Plan');
    buffer.writeln();
    buffer.writeln('## Input');
    buffer.writeln();
    buffer.writeln('- Preset: ${preset.nameEn} (`${preset.id}`)');
    buffer.writeln('- Screen: ${preset.screenKind.id} `${preset.screenColor.ffmpegColor}`');
    buffer.writeln('- Similarity: ${formatFilterDouble(preset.similarity)}');
    buffer.writeln('- Blend: ${formatFilterDouble(preset.blend)}');
    buffer.writeln(
      '- Edge shrink: ${formatFilterDouble(preset.edgeShrink)} '
      '($edgeShrinkPixels px)',
    );
    buffer.writeln(
      '- Despill: ${formatFilterDouble(preset.despillStrength)} '
      '(type=${despillType.id})',
    );
    if (request.background.isSecondInput) {
      buffer.writeln(
        '- Background: second input `${request.background.secondInputId}`',
      );
    } else {
      buffer.writeln(
        '- Background: solid `${request.background.solidColor!.ffmpegColor}`',
      );
    }
    buffer.writeln(
      '- Output: ${request.sizeToken} @ '
      '${formatFilterDouble(request.frameRate)} fps, $outputPixelFormat',
    );
    buffer.writeln('- Intent: ${request.intent.id}');
    buffer.writeln('- Inputs: $inputCount');
    buffer.writeln();
    buffer.writeln('## Export filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(exportFilterGraph);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## Preview filter graph');
    buffer.writeln();
    buffer.writeln('```');
    buffer.writeln(previewFilterGraph);
    buffer.writeln('```');
    buffer.writeln();
    buffer.writeln('## Warnings');
    buffer.writeln();
    if (warnings.isEmpty) {
      buffer.writeln('- none');
    } else {
      for (final warning in warnings) {
        buffer.writeln('- $warning');
      }
    }
    return buffer.toString();
  }

  static void _requireGraph(String value, String name) {
    if (value.trim().isEmpty || !value.contains('[vout]')) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        '$name must be a non-empty FFmpeg graph ending in [vout]',
      );
    }
  }

  static String _requireToken(String value, String name) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      throw ChromaKeyException(
        ChromaKeyErrorCode.invalidField,
        '$name must be a non-empty string',
      );
    }
    return trimmed;
  }

  @override
  bool operator ==(Object other) =>
      other is ChromaKeyPlan &&
      other.request == request &&
      other.filterGraph == filterGraph &&
      other.exportFilterGraph == exportFilterGraph &&
      other.previewFilterGraph == previewFilterGraph &&
      other.outputPixelFormat == outputPixelFormat &&
      other.exportPixelFormat == exportPixelFormat &&
      other.previewPixelFormat == previewPixelFormat &&
      other.yuvKeyFilter == yuvKeyFilter &&
      other.rgbKeyFilter == rgbKeyFilter &&
      other.despillFilter == despillFilter &&
      other.edgeShrinkPixels == edgeShrinkPixels &&
      other.despillType == despillType &&
      other.inputCount == inputCount &&
      listEquals(other.warnings, warnings);

  @override
  int get hashCode => Object.hash(
    request,
    filterGraph,
    exportFilterGraph,
    previewFilterGraph,
    outputPixelFormat,
    exportPixelFormat,
    previewPixelFormat,
    yuvKeyFilter,
    rgbKeyFilter,
    despillFilter,
    edgeShrinkPixels,
    despillType,
    inputCount,
    Object.hashAll(warnings),
  );
}
