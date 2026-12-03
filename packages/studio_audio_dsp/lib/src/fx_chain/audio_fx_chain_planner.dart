/// Deterministic FFmpeg audio FX-chain compiler. Web-safe: no dart:io.
library;

import 'audio_fx_chain_spec.dart';
import 'audio_fx_preset.dart';
import 'fx_units.dart';

/// Compiled FFmpeg `-af` graph plus the source [AudioFxChainSpec].
///
/// [filterGraph] is a comma-separated filter chain suitable for
/// FFmpeg 7.1.5 `-af`. When every stage is bypassed or the chain is
/// empty, [filterGraph] is `anull` and [bypassed] is true.
final class CompiledAudioFxChain {
  CompiledAudioFxChain({
    required this.filterGraph,
    required this.bypassed,
    required List<String> activeFilters,
    required this.spec,
  }) : activeFilters = List<String>.unmodifiable(activeFilters);

  final String filterGraph;
  final bool bypassed;
  final List<String> activeFilters;
  final AudioFxChainSpec spec;

  static const jsonKeys = <String>[
    'filterGraph',
    'bypassed',
    'activeFilters',
    'spec',
  ];

  Map<String, Object?> toJson() => {
    'filterGraph': filterGraph,
    'bypassed': bypassed,
    'activeFilters': activeFilters,
    'spec': spec.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static CompiledAudioFxChain fromJson(Map<String, Object?> json) {
    final rawFilters = requireJsonListArg(json, 'activeFilters');
    final filters = <String>[];
    for (final item in rawFilters) {
      if (item is! String) {
        throw ArgumentError.value(
          item,
          'activeFilters',
          'each filter must be a string',
        );
      }
      filters.add(item);
    }
    return CompiledAudioFxChain(
      filterGraph: requireJsonStringArg(json, 'filterGraph'),
      bypassed: requireJsonBoolArg(json, 'bypassed'),
      activeFilters: filters,
      spec: AudioFxChainSpec.fromJson(requireJsonMapArg(json, 'spec')),
    );
  }

  @override
  bool operator ==(Object other) {
    if (other is! CompiledAudioFxChain) return false;
    if (other.filterGraph != filterGraph ||
        other.bypassed != bypassed ||
        other.spec != spec ||
        other.activeFilters.length != activeFilters.length) {
      return false;
    }
    for (var i = 0; i < activeFilters.length; i++) {
      if (other.activeFilters[i] != activeFilters[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    filterGraph,
    bypassed,
    Object.hashAll(activeFilters),
    spec,
  );
}

/// Compiles an [AudioFxChainSpec] into a deterministic FFmpeg filter
/// graph. Validation lives on the individual stage constructors; this
/// planner never mutates the input and never imports dart:io.
final class AudioFxChainPlanner {
  const AudioFxChainPlanner();

  /// Compile [spec] in stage order, skipping bypassed stages.
  CompiledAudioFxChain compile(AudioFxChainSpec spec) {
    final active = <String>[];
    for (final stage in spec.stages) {
      final fragment = stage.toFilterFragment();
      if (fragment == null || fragment.isEmpty) continue;
      active.add(fragment);
    }
    final bypassed = active.isEmpty;
    return CompiledAudioFxChain(
      filterGraph: bypassed ? 'anull' : active.join(','),
      bypassed: bypassed,
      activeFilters: active,
      spec: spec,
    );
  }

  /// Compile one of the four catalogued voice / narration presets.
  CompiledAudioFxChain compilePreset(AudioFxPreset preset) {
    return compile(AudioFxChainSpec.preset(preset));
  }

  /// Convenience: look a preset up by its stable kebab-case [id].
  CompiledAudioFxChain compilePresetId(String id) {
    return compilePreset(AudioFxPreset.fromId(id));
  }
}
