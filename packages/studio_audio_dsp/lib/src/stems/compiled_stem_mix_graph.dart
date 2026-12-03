/// Compiled FFmpeg 7.1.5 stem-mix filter graph. Web-safe: no dart:io.
library;

import 'audio_stem_role.dart';
import 'stems_units.dart';

/// Kind of graph emitted by [StemMasteringPlanner].
enum CompiledStemMixKind {
  fullMaster('full-master', 'master'),
  musicAndEffects('music-and-effects', 'me'),
  stemExport('stem-export', 'stem');

  const CompiledStemMixKind(this.id, this.outputPad);

  final String id;

  /// Default output pad label (`master`, `me`, or `stem`).
  final String outputPad;

  static CompiledStemMixKind fromId(String id) {
    return CompiledStemMixKind.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'kind',
        'unknown compiled stem-mix kind',
      ),
    );
  }
}

/// Deterministic FFmpeg `-filter_complex` graph for one stem mix.
///
/// [filterGraph] writes the mastered bus to `[outputPad]`. When no
/// active stems remain (every track muted, or an M&E request whose
/// remaining roles are all dialogue), [isEmpty] is true and the graph
/// is a duration-matched silent bus derived from the lowest-index
/// input: `[N:a]volume=0,<master chain>[pad]`. That path stays legal
/// as a dual/multi-input filter complex and does not use `anullsrc`
/// (which would ignore the caller's inputs and need an explicit
/// duration).
final class CompiledStemMixGraph {
  CompiledStemMixGraph({
    required this.kind,
    required this.filterGraph,
    required this.outputPad,
    required this.isEmpty,
    required List<String> includedTrackIds,
    required List<AudioStemRole> includedRoles,
  }) : includedTrackIds = List<String>.unmodifiable(includedTrackIds),
       includedRoles = List<AudioStemRole>.unmodifiable(includedRoles) {
    requireNonEmpty(filterGraph, 'filterGraph');
    requireNonEmpty(outputPad, 'outputPad');
  }

  static const jsonKeys = <String>[
    'kind',
    'filterGraph',
    'outputPad',
    'isEmpty',
    'includedTrackIds',
    'includedRoles',
  ];

  final CompiledStemMixKind kind;
  final String filterGraph;
  final String outputPad;
  final bool isEmpty;
  final List<String> includedTrackIds;
  final List<AudioStemRole> includedRoles;

  Map<String, Object?> toJson() => {
    'kind': kind.id,
    'filterGraph': filterGraph,
    'outputPad': outputPad,
    'isEmpty': isEmpty,
    'includedTrackIds': includedTrackIds,
    'includedRoles': [for (final role in includedRoles) role.id],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static CompiledStemMixGraph fromJson(Map<String, Object?> json) {
    final rawIds = requireJsonListArg(json, 'includedTrackIds');
    final ids = <String>[];
    for (final item in rawIds) {
      if (item is! String) {
        throw ArgumentError.value(
          item,
          'includedTrackIds',
          'each track id must be a string',
        );
      }
      ids.add(item);
    }
    final rawRoles = requireJsonListArg(json, 'includedRoles');
    final roles = <AudioStemRole>[];
    for (final item in rawRoles) {
      if (item is! String) {
        throw ArgumentError.value(
          item,
          'includedRoles',
          'each role must be a string',
        );
      }
      roles.add(AudioStemRole.fromId(item));
    }
    return CompiledStemMixGraph(
      kind: CompiledStemMixKind.fromId(requireJsonStringArg(json, 'kind')),
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      outputPad: requireJsonStringArg(json, 'outputPad'),
      isEmpty: requireJsonBoolArg(json, 'isEmpty'),
      includedTrackIds: ids,
      includedRoles: roles,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CompiledStemMixGraph &&
        other.kind == kind &&
        other.filterGraph == filterGraph &&
        other.outputPad == outputPad &&
        other.isEmpty == isEmpty &&
        listEquals(other.includedTrackIds, includedTrackIds) &&
        listEquals(other.includedRoles, includedRoles);
  }

  @override
  int get hashCode => Object.hash(
    kind,
    filterGraph,
    outputPad,
    isEmpty,
    Object.hashAll(includedTrackIds),
    Object.hashAll(includedRoles),
  );
}
