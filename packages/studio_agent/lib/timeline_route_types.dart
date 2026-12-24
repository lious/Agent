/// Pure-Dart Web-safe types for Agent timeline capability routing (Slice A1).
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'agent_codes.dart';

enum TimelineCapabilityDomain {
  query,
  clip,
  track,
  transition,
  effect,
  keyframe,
  mask,
  caption,
  audio,
  marker,
  nest,
  project,
}

enum TimelineSideEffect {
  readOnly,
  reversibleEdit,
  destructiveEdit,
  requiresApproval,
}

enum TimelineSupportStatus { routed, pendingU3, exempt }

enum TimelinePlanMode { dryRun, apply }

/// Optional host-provided view state (playhead & selection). Never fabricated
/// when absent.
final class TimelineViewState {
  const TimelineViewState({
    this.playhead,
    this.selectedClipIds = const [],
    this.selectedTrackIds = const [],
  });

  final Q? playhead;
  final List<String> selectedClipIds;
  final List<String> selectedTrackIds;
}

typedef TimelineViewStateProvider = TimelineViewState? Function();

final class TimelineRouteError {
  const TimelineRouteError({
    required this.code,
    required this.path,
    required this.message,
    required this.recoverable,
    this.stepId,
    this.hint,
    this.currentRevision,
  });

  final String code;
  final String? stepId;
  final String path;
  final String message;
  final String? hint;
  final bool recoverable;
  final String? currentRevision;

  Map<String, Object?> toJson() => {
    'code': code,
    if (stepId != null) 'stepId': stepId,
    'path': path,
    'message': message,
    if (hint != null) 'hint': hint,
    'recoverable': recoverable,
    if (currentRevision != null) 'currentRevision': currentRevision,
  };
}

/// Structured parameter schema for timeline capabilities.
/// Supports id, free-text string, integer, number, boolean, rational time (Q),
/// enum, array, and closed object (additionalProperties: false by default).
final class TimelineParamSchema {
  const TimelineParamSchema._({
    required this.kind,
    this.minLength,
    this.maxLength,
    this.minInt,
    this.maxInt,
    this.minNum,
    this.maxNum,
    this.nonNegative = false,
    this.allowedValues,
    this.itemSchema,
    this.minItems,
    this.maxItems,
    this.properties,
    this.requiredFields = const [],
    this.additionalProperties = false,
  });

  factory TimelineParamSchema.id({int maxLength = 128}) =>
      TimelineParamSchema._(kind: 'id', maxLength: maxLength);

  factory TimelineParamSchema.string({
    int minLength = 0,
    int maxLength = 4096,
  }) => TimelineParamSchema._(
    kind: 'string',
    minLength: minLength,
    maxLength: maxLength,
  );

  factory TimelineParamSchema.integer({int? min, int? max}) =>
      TimelineParamSchema._(kind: 'integer', minInt: min, maxInt: max);

  factory TimelineParamSchema.number({double? min, double? max}) =>
      TimelineParamSchema._(kind: 'number', minNum: min, maxNum: max);

  factory TimelineParamSchema.boolean() =>
      const TimelineParamSchema._(kind: 'boolean');

  factory TimelineParamSchema.time({bool nonNegative = true}) =>
      TimelineParamSchema._(kind: 'time', nonNegative: nonNegative);

  factory TimelineParamSchema.enumValue(List<String> values) =>
      TimelineParamSchema._(
        kind: 'enum',
        allowedValues: List.unmodifiable(values),
      );

  factory TimelineParamSchema.array(
    TimelineParamSchema itemSchema, {
    int? minItems,
    int? maxItems,
  }) => TimelineParamSchema._(
    kind: 'array',
    itemSchema: itemSchema,
    minItems: minItems,
    maxItems: maxItems,
  );

  factory TimelineParamSchema.object({
    required Map<String, TimelineParamSchema> properties,
    List<String> required = const [],
    bool additionalProperties = false,
  }) => TimelineParamSchema._(
    kind: 'object',
    properties: Map.unmodifiable(properties),
    requiredFields: List.unmodifiable(required),
    additionalProperties: additionalProperties,
  );

  final String kind;
  final int? minLength;
  final int? maxLength;
  final int? minInt;
  final int? maxInt;
  final double? minNum;
  final double? maxNum;
  final bool nonNegative;
  final List<String>? allowedValues;
  final TimelineParamSchema? itemSchema;
  final int? minItems;
  final int? maxItems;
  final Map<String, TimelineParamSchema>? properties;
  final List<String> requiredFields;
  final bool additionalProperties;

  /// Validates [value] and returns null on success or a [TimelineRouteError].
  TimelineRouteError? validate(
    Object? value, {
    required String path,
    String? stepId,
  }) {
    switch (kind) {
      case 'id':
        if (value is! String) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected id string.',
            recoverable: true,
          );
        }
        if (maxLength != null && value.length > maxLength!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Id exceeds max length $maxLength.',
            recoverable: true,
          );
        }
        try {
          requireId(value);
        } on StudioException {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Invalid id format: $value',
            hint: r'IDs must match ^[A-Za-z0-9][A-Za-z0-9._:@-]{0,127}$.',
            recoverable: true,
          );
        }
        return null;

      case 'string':
        if (value is! String) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected string.',
            recoverable: true,
          );
        }
        if (value.contains('\u0000')) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'String must not contain NUL characters.',
            recoverable: true,
          );
        }
        if (minLength != null && value.length < minLength!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'String shorter than minLength $minLength.',
            recoverable: true,
          );
        }
        if (maxLength != null && value.length > maxLength!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'String exceeds maxLength $maxLength.',
            recoverable: true,
          );
        }
        return null;

      case 'integer':
        if (value is! int) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected integer.',
            recoverable: true,
          );
        }
        if (minInt != null && value < minInt!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Integer $value below minimum $minInt.',
            recoverable: true,
          );
        }
        if (maxInt != null && value > maxInt!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Integer $value above maximum $maxInt.',
            recoverable: true,
          );
        }
        return null;

      case 'number':
        if (value is! num || !value.isFinite) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected finite number.',
            recoverable: true,
          );
        }
        if (minNum != null && value < minNum!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Number $value below minimum $minNum.',
            recoverable: true,
          );
        }
        if (maxNum != null && value > maxNum!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Number $value above maximum $maxNum.',
            recoverable: true,
          );
        }
        return null;

      case 'boolean':
        if (value is! bool) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected boolean.',
            recoverable: true,
          );
        }
        return null;

      case 'time':
        if (value is! Map) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected rational time object {n: String, d: int}.',
            recoverable: true,
          );
        }
        final map = Map<String, dynamic>.from(value);
        if (map.length != 2 || !map.containsKey('n') || !map.containsKey('d')) {
          return TimelineRouteError(
            code: 'TIME_ENCODING',
            stepId: stepId,
            path: path,
            message: 'Rational time must have exact keys n and d.',
            recoverable: true,
          );
        }
        try {
          final q = Q.fromJson(map);
          if (nonNegative && q < Q.of(0)) {
            return TimelineRouteError(
              code: timeOutOfRange,
              stepId: stepId,
              path: path,
              message: 'Time $q must be non-negative.',
              recoverable: true,
            );
          }
        } on StudioException catch (e) {
          return TimelineRouteError(
            code: e.code,
            stepId: stepId,
            path: path,
            message: 'Invalid rational time: ${e.code}.',
            recoverable: true,
          );
        }
        return null;

      case 'enum':
        if (value is! String || !(allowedValues?.contains(value) ?? false)) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected one of ${allowedValues?.join(', ')}.',
            hint: 'Allowed values: ${allowedValues?.join(', ')}',
            recoverable: true,
          );
        }
        return null;

      case 'array':
        if (value is! List) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected array.',
            recoverable: true,
          );
        }
        if (minItems != null && value.length < minItems!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Array length below minItems $minItems.',
            recoverable: true,
          );
        }
        if (maxItems != null && value.length > maxItems!) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Array length exceeds maxItems $maxItems.',
            recoverable: true,
          );
        }
        for (var i = 0; i < value.length; i++) {
          final err = itemSchema?.validate(
            value[i],
            path: '$path[$i]',
            stepId: stepId,
          );
          if (err != null) return err;
        }
        return null;

      case 'object':
        if (value is! Map) {
          return TimelineRouteError(
            code: toolSchemaInvalid,
            stepId: stepId,
            path: path,
            message: 'Expected object.',
            recoverable: true,
          );
        }
        final props = properties ?? const {};
        for (final req in requiredFields) {
          if (!value.containsKey(req) || value[req] == null) {
            return TimelineRouteError(
              code: toolSchemaInvalid,
              stepId: stepId,
              path: '$path/$req',
              message: 'Missing required field $req.',
              recoverable: true,
            );
          }
        }
        for (final entry in value.entries) {
          final k = entry.key;
          if (k is! String) {
            return TimelineRouteError(
              code: toolSchemaInvalid,
              stepId: stepId,
              path: path,
              message: 'Object keys must be strings.',
              recoverable: true,
            );
          }
          final propSchema = props[k];
          if (propSchema == null) {
            if (!additionalProperties) {
              return TimelineRouteError(
                code: toolSchemaInvalid,
                stepId: stepId,
                path: '$path/$k',
                message: 'Unknown field $k.',
                hint: props.isEmpty
                    ? 'No parameters accepted.'
                    : 'Allowed fields: ${(props.keys.toList()..sort()).join(', ')}',
                recoverable: true,
              );
            }
            continue;
          }
          if (entry.value == null) continue;
          final err = propSchema.validate(
            entry.value,
            path: '$path/$k',
            stepId: stepId,
          );
          if (err != null) return err;
        }
        return null;

      default:
        return TimelineRouteError(
          code: toolSchemaInvalid,
          stepId: stepId,
          path: path,
          message: 'Unsupported schema kind $kind.',
          recoverable: false,
        );
    }
  }

  Map<String, Object?> toJson() {
    final sortedPropKeys = properties == null
        ? null
        : (properties!.keys.toList()..sort());
    return {
      'kind': kind,
      if (minLength != null) 'minLength': minLength,
      if (maxLength != null) 'maxLength': maxLength,
      if (minInt != null) 'min': minInt,
      if (maxInt != null) 'max': maxInt,
      if (minNum != null) 'min': minNum,
      if (maxNum != null) 'max': maxNum,
      if (kind == 'time') 'nonNegative': nonNegative,
      if (allowedValues != null) 'enum': allowedValues,
      if (itemSchema != null) 'items': itemSchema!.toJson(),
      if (minItems != null) 'minItems': minItems,
      if (maxItems != null) 'maxItems': maxItems,
      if (sortedPropKeys != null)
        'properties': {
          for (final k in sortedPropKeys) k: properties![k]!.toJson(),
        },
      if (requiredFields.isNotEmpty) 'required': requiredFields,
      if (kind == 'object') 'additionalProperties': additionalProperties,
    };
  }
}

final class TimelinePlanStep {
  const TimelinePlanStep({
    required this.stepId,
    required this.capabilityId,
    required this.args,
  });

  final String stepId;
  final String capabilityId;
  final Map<String, Object?> args;

  Map<String, Object?> toJson() => {
    'stepId': stepId,
    'capabilityId': capabilityId,
    'args': args,
  };
}

final class TimelineEditPlan {
  TimelineEditPlan({
    required this.planId,
    required this.expectedRevision,
    required this.mode,
    required List<TimelinePlanStep> steps,
    this.label,
    this.approvalToken,
  }) : steps = List.unmodifiable(steps) {
    _validateStructure();
  }

  static const int maxSteps = 64;

  static const _allowedTopLevelKeys = {
    'planId',
    'expectedRevision',
    'mode',
    'label',
    'steps',
    'approvalToken',
  };

  static const _allowedStepKeys = {'stepId', 'capabilityId', 'args'};

  final String planId;
  final BigInt expectedRevision;
  final TimelinePlanMode mode;
  final String? label;
  final List<TimelinePlanStep> steps;
  final String? approvalToken;

  void _validateStructure() {
    try {
      requireId(planId);
    } on StudioException {
      throw const StudioException(planInvalid, 'planId');
    }
    if (expectedRevision.isNegative) {
      throw const StudioException(planInvalid, 'expectedRevision');
    }
    if (steps.isEmpty || steps.length > maxSteps) {
      throw const StudioException(planInvalid, 'steps');
    }
    final seen = <String>{};
    for (final step in steps) {
      try {
        requireId(step.stepId);
      } on StudioException {
        throw StudioException(planInvalid, 'steps/${step.stepId}');
      }
      if (!seen.add(step.stepId)) {
        throw StudioException(planInvalid, 'steps/${step.stepId}');
      }
      if (step.capabilityId.isEmpty) {
        throw StudioException(planInvalid, 'steps/${step.stepId}/capabilityId');
      }
    }
  }

  factory TimelineEditPlan.fromJson(Map<String, Object?> json) {
    for (final key in json.keys) {
      if (!_allowedTopLevelKeys.contains(key)) {
        throw StudioException(planInvalid, key);
      }
    }
    final planId = json['planId'];
    final revRaw = json['expectedRevision'];
    final modeRaw = json['mode'];
    final label = json['label'];
    final approvalToken = json['approvalToken'];
    final stepsRaw = json['steps'];
    if (planId is! String ||
        revRaw is! String ||
        modeRaw is! String ||
        stepsRaw is! List) {
      throw const StudioException(planInvalid, 'top-level');
    }
    if (label != null && label is! String) {
      throw const StudioException(planInvalid, 'label');
    }
    if (approvalToken != null && approvalToken is! String) {
      throw const StudioException(planInvalid, 'approvalToken');
    }
    final expectedRevision = BigInt.tryParse(revRaw);
    if (expectedRevision == null || expectedRevision.isNegative) {
      throw const StudioException(planInvalid, 'expectedRevision');
    }
    final mode = switch (modeRaw) {
      'dryRun' => TimelinePlanMode.dryRun,
      'apply' => TimelinePlanMode.apply,
      _ => throw const StudioException(planInvalid, 'mode'),
    };
    final steps = <TimelinePlanStep>[];
    for (var i = 0; i < stepsRaw.length; i++) {
      final raw = stepsRaw[i];
      if (raw is! Map) {
        throw StudioException(planInvalid, 'steps[$i]');
      }
      final stepMap = Map<String, Object?>.from(raw);
      for (final k in stepMap.keys) {
        if (!_allowedStepKeys.contains(k)) {
          throw StudioException(planInvalid, 'steps[$i]/$k');
        }
      }
      final stepId = stepMap['stepId'];
      final capId = stepMap['capabilityId'];
      final args = stepMap['args'];
      if (stepId is! String || capId is! String || args is! Map) {
        throw StudioException(planInvalid, 'steps[$i]');
      }
      steps.add(
        TimelinePlanStep(
          stepId: stepId,
          capabilityId: capId,
          args: Map<String, Object?>.from(args),
        ),
      );
    }
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: expectedRevision,
      mode: mode,
      label: label as String?,
      approvalToken: approvalToken as String?,
      steps: steps,
    );
  }

  TimelineEditPlan withApprovalToken(String token) => TimelineEditPlan(
    planId: planId,
    expectedRevision: expectedRevision,
    mode: mode,
    label: label,
    steps: steps,
    approvalToken: token,
  );

  Map<String, Object?> canonicalPayloadForApproval() => {
    'planId': planId,
    'expectedRevision': expectedRevision.toString(),
    if (label != null) 'label': label,
    'steps': [for (final s in steps) s.toJson()],
  };

  Map<String, Object?> toJson() => {
    'planId': planId,
    'expectedRevision': expectedRevision.toString(),
    'mode': mode.name,
    if (label != null) 'label': label,
    'steps': [for (final s in steps) s.toJson()],
    if (approvalToken != null) 'approvalToken': approvalToken,
  };
}

final class TimelineTimeSpan {
  const TimelineTimeSpan({required this.start, required this.end});

  final Q start;
  final Q end;

  Map<String, Object?> toJson() => {
    'start': start.toJson(),
    'end': end.toJson(),
  };
}

final class TimelineEntityDiff {
  const TimelineEntityDiff({
    required this.entityType,
    required this.entityId,
    this.trackId,
    this.before,
    this.after,
  });

  final String entityType;
  final String entityId;
  final String? trackId;
  final Map<String, Object?>? before;
  final Map<String, Object?>? after;

  Map<String, Object?> toJson() => {
    'entityType': entityType,
    'entityId': entityId,
    if (trackId != null) 'trackId': trackId,
    if (before != null) 'before': before,
    if (after != null) 'after': after,
  };
}

final class TimelinePlanDiff {
  const TimelinePlanDiff({
    required this.summary,
    required this.affectedTrackIds,
    required this.affectedRange,
    required this.added,
    required this.removed,
    required this.modified,
    required this.durationBefore,
    required this.durationAfter,
    required this.durationDelta,
    required this.noDocumentChange,
  });

  final String summary;
  final List<String> affectedTrackIds;
  final TimelineTimeSpan? affectedRange;
  final List<TimelineEntityDiff> added;
  final List<TimelineEntityDiff> removed;
  final List<TimelineEntityDiff> modified;
  final Q durationBefore;
  final Q durationAfter;
  final Q durationDelta;
  final bool noDocumentChange;

  Map<String, Object?> toJson() => {
    'summary': summary,
    'affectedTrackIds': affectedTrackIds,
    if (affectedRange != null) 'affectedRange': affectedRange!.toJson(),
    'added': [for (final e in added) e.toJson()],
    'removed': [for (final e in removed) e.toJson()],
    'modified': [for (final e in modified) e.toJson()],
    'durationBefore': durationBefore.toJson(),
    'durationAfter': durationAfter.toJson(),
    'durationDelta': durationDelta.toJson(),
    'noDocumentChange': noDocumentChange,
  };
}

final class TimelineStepResult {
  const TimelineStepResult({
    required this.stepId,
    required this.capabilityId,
    required this.ok,
    this.code,
    this.data,
    this.outputs = const {},
    this.diff,
  });

  final String stepId;
  final String capabilityId;
  final bool ok;
  final String? code;
  final Map<String, Object?>? data;
  final Map<String, Object?> outputs;
  final TimelinePlanDiff? diff;

  Map<String, Object?> toJson() => {
    'stepId': stepId,
    'capabilityId': capabilityId,
    'ok': ok,
    if (code != null) 'code': code,
    if (data != null) 'data': data,
    if (outputs.isNotEmpty) 'outputs': outputs,
    if (diff != null) 'diff': diff!.toJson(),
  };
}

final class TimelinePlanResult {
  const TimelinePlanResult({
    required this.ok,
    required this.baseRevision,
    required this.predictedRevision,
    required this.steps,
    this.diff,
    this.approvalRequired = false,
    this.noDocumentChange = false,
    this.error,
  });

  final bool ok;
  final BigInt baseRevision;
  final BigInt predictedRevision;
  final List<TimelineStepResult> steps;
  final TimelinePlanDiff? diff;
  final bool approvalRequired;
  final bool noDocumentChange;
  final TimelineRouteError? error;

  Map<String, Object?> toJson() => {
    'ok': ok,
    'baseRevision': baseRevision.toString(),
    'predictedRevision': predictedRevision.toString(),
    'steps': [for (final s in steps) s.toJson()],
    if (diff != null) 'diff': diff!.toJson(),
    'approvalRequired': approvalRequired,
    'noDocumentChange': noDocumentChange,
    if (error != null) 'error': error!.toJson(),
  };
}
