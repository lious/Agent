/// Compiled room-tone / ambience heal plan. Web-safe: no dart:io.
library;

import 'room_tone_filter.dart';
import 'room_tone_gap_plan.dart';
import 'room_tone_input.dart';
import 'room_tone_preset.dart';
import 'room_tone_preset_id.dart';
import 'room_tone_units.dart';
import 'room_tone_warning.dart';

/// Input, delivery preset, per-gap fill decisions, warnings, and the
/// deterministic FFmpeg `-filter_complex` graph produced by
/// [RoomTonePlanner].
final class RoomTonePlan {
  RoomTonePlan({
    required this.preset,
    required this.input,
    required List<RoomToneGapPlan> fills,
    required List<RoomToneWarning> warnings,
    required this.filter,
  }) : fills = List<RoomToneGapPlan>.unmodifiable(fills),
       warnings = List<RoomToneWarning>.unmodifiable(warnings) {
    if (this.fills.isEmpty) {
      throw ArgumentError.value(fills, 'fills', 'must not be empty');
    }
  }

  static const jsonKeys = <String>[
    'presetId',
    'preset',
    'input',
    'canFill',
    'fills',
    'warnings',
    'filter',
  ];

  final RoomTonePreset preset;
  final RoomToneInput input;
  final List<RoomToneGapPlan> fills;
  final List<RoomToneWarning> warnings;
  final RoomToneFilterSpec filter;

  RoomTonePresetId get presetId => preset.id;

  /// True when at least one gap will be filled.
  bool get canFill => fills.any((fill) => fill.filled);

  /// Complete `-filter_complex` script, or an empty string when
  /// nothing could be filled.
  String get filterGraph => filter.filterGraph;

  /// Output pad to pass to `ffmpeg -map`.
  String get outputLabel => filter.outputLabel;

  Map<String, Object?> toJson() => {
    'presetId': preset.id.id,
    'preset': preset.toJson(),
    'input': input.toJson(),
    'canFill': canFill,
    'fills': [for (final fill in fills) fill.toJson()],
    'warnings': [for (final warning in warnings) warning.toJson()],
    'filter': filter.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static RoomTonePlan fromJson(Map<String, Object?> json) {
    final preset = RoomTonePreset.fromJson(requireJsonMapArg(json, 'preset'));
    final presetId = requireJsonStringArg(json, 'presetId');
    if (presetId != preset.id.id) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    final plan = RoomTonePlan(
      preset: preset,
      input: RoomToneInput.fromJson(requireJsonMapArg(json, 'input')),
      fills: _mapList(json, 'fills', RoomToneGapPlan.fromJson),
      warnings: _mapList(json, 'warnings', RoomToneWarning.fromJson),
      filter: RoomToneFilterSpec.fromJson(requireJsonMapArg(json, 'filter')),
    );
    final canFill = requireJsonBoolArg(json, 'canFill');
    if (canFill != plan.canFill) {
      throw ArgumentError.value(
        canFill,
        'canFill',
        'must match computed value ${plan.canFill}',
      );
    }
    return plan;
  }

  static List<T> _mapList<T>(
    Map<String, Object?> json,
    String key,
    T Function(Map<String, Object?> json) decode,
  ) {
    final raw = requireJsonListArg(json, key);
    final values = <T>[];
    for (final item in raw) {
      if (item is Map<String, Object?>) {
        values.add(decode(item));
        continue;
      }
      if (item is Map) {
        values.add(
          decode({
            for (final entry in item.entries) entry.key.toString(): entry.value,
          }),
        );
        continue;
      }
      throw ArgumentError.value(item, key, 'each entry must be an object');
    }
    return values;
  }

  @override
  bool operator ==(Object other) {
    if (other is! RoomTonePlan) return false;
    if (other.preset != preset ||
        other.input != input ||
        other.filter != filter ||
        other.fills.length != fills.length ||
        other.warnings.length != warnings.length) {
      return false;
    }
    for (var i = 0; i < fills.length; i++) {
      if (other.fills[i] != fills[i]) return false;
    }
    for (var i = 0; i < warnings.length; i++) {
      if (other.warnings[i] != warnings[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    preset,
    input,
    Object.hashAll(fills),
    Object.hashAll(warnings),
    filter,
  );
}
