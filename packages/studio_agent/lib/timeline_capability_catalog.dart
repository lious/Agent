/// Pure-Dart Web-safe capability catalog and A1 read-only query handlers.
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'agent_codes.dart';
import 'timeline_a2_capabilities.dart';
import 'timeline_a3_capabilities.dart';
import 'timeline_route_types.dart';
import 'tool_registry.dart';

final class TimelineStepCompileContext {
  const TimelineStepCompileContext({
    required this.document,
    required this.args,
    required this.planId,
    required this.stepId,
    required this.allocateId,
  });

  final ProjectDocument document;
  final Map<String, Object?> args;
  final String planId;
  final String stepId;
  final String Function() allocateId;
}

final class TimelineCompiledStep {
  const TimelineCompiledStep({
    required this.operation,
    this.outputs = const {},
  });

  final EditOperation operation;
  final Map<String, Object?> outputs;
}

final class TimelineQueryContext {
  const TimelineQueryContext({
    required this.document,
    required this.args,
    required this.catalog,
    this.viewState,
  });

  final ProjectDocument document;
  final Map<String, Object?> args;
  final TimelineCapabilityCatalog catalog;
  final TimelineViewState? viewState;
}

typedef TimelineStepCompiler = TimelineCompiledStep Function(
  TimelineStepCompileContext ctx,
);

typedef TimelineQueryHandler = Map<String, Object?> Function(
  TimelineQueryContext ctx,
);

final class TimelineCapabilityDescriptor {
  TimelineCapabilityDescriptor({
    required this.capabilityId,
    required this.domain,
    required this.title,
    required this.summary,
    required this.sideEffect,
    required this.supportStatus,
    required this.paramsSchema,
    List<String> editOperationKinds = const [],
    this.exemptCode,
    this.exemptReason,
    this.since = '1.0.0',
    this.deprecated = false,
    this.readHandler,
    this.compiler,
  }) : editOperationKinds = List.unmodifiable(editOperationKinds) {
    requireId(capabilityId.replaceAll('.', '-'));
  }

  final String capabilityId;
  final TimelineCapabilityDomain domain;
  final String title;
  final String summary;
  final TimelineSideEffect sideEffect;
  final TimelineSupportStatus supportStatus;
  final TimelineParamSchema paramsSchema;
  final List<String> editOperationKinds;
  final String? exemptCode;
  final String? exemptReason;
  final String since;
  final bool deprecated;
  final TimelineQueryHandler? readHandler;
  final TimelineStepCompiler? compiler;

  bool get requiresApproval =>
      sideEffect == TimelineSideEffect.destructiveEdit ||
      sideEffect == TimelineSideEffect.requiresApproval;

  Map<String, Object?> toJson() => {
    'capabilityId': capabilityId,
    'domain': domain.name,
    'title': title,
    'summary': summary,
    'sideEffect': sideEffect.name,
    'supportStatus': supportStatus.name,
    'editOperationKinds': editOperationKinds,
    if (exemptCode != null) 'exemptCode': exemptCode,
    if (exemptReason != null) 'exemptReason': exemptReason,
    'since': since,
    'deprecated': deprecated,
    'paramsSchema': paramsSchema.toJson(),
  };
}

/// Computes CapCut (剪映) aligned track role for a track in a sequence.
/// Lowest-order video track is mainVideo (主轨道), upper video tracks are
/// pipVideo (画中画轨道), audio is audio (音频轨), caption is caption (字幕轨).
String capCutTrackRole(
  Map<String, dynamic> track,
  List<Map<String, dynamic>> allTracks,
) {
  final kind = track['kind'] as String? ?? 'video';
  if (kind == 'audio') return 'audio';
  if (kind == 'caption') return 'caption';
  final videoOrders = [
    for (final t in allTracks)
      if (t['kind'] == 'video') t['order'] as int,
  ]..sort();
  final lowestVideoOrder = videoOrders.isEmpty ? 0 : videoOrders.first;
  return (track['order'] as int) == lowestVideoOrder ? 'mainVideo' : 'pipVideo';
}

final class TimelineCapabilityCatalog {
  TimelineCapabilityCatalog();

  /// EditOperation kinds reserved as internal transaction containers (not
  /// directly callable as standalone Agent capabilities).
  static const Set<String> transactionContainerKinds = {'compoundEdit'};

  final Map<String, TimelineCapabilityDescriptor> _entries = {};

  void register(TimelineCapabilityDescriptor descriptor) {
    final id = descriptor.capabilityId;
    if (ToolRegistry.forbiddenNames.contains(id) ||
        id.startsWith('shell.') ||
        id.startsWith('net.') ||
        id.startsWith('payments.')) {
      throw StudioException(toolNotAllowed, id);
    }
    _entries[id] = descriptor;
  }

  TimelineCapabilityDescriptor? lookup(String capabilityId) =>
      _entries[capabilityId];

  List<TimelineCapabilityDescriptor> get allDescriptors {
    final keys = _entries.keys.toList()..sort();
    return [for (final k in keys) _entries[k]!];
  }

  List<Map<String, Object?>> describe({
    TimelineCapabilityDomain? domain,
    bool includeUnsupported = false,
  }) {
    final result = <Map<String, Object?>>[];
    for (final d in allDescriptors) {
      if (domain != null && d.domain != domain) continue;
      if (!includeUnsupported && d.supportStatus != TimelineSupportStatus.routed) {
        continue;
      }
      result.add(d.toJson());
    }
    return result;
  }

  /// Order-independent canonical hash of the entire catalog for approval
  /// binding and FormatRepair catalog drift detection.
  String get hash => contentHash([for (final d in allDescriptors) d.toJson()]);

  /// Suggests up to [max] similar capability IDs in the same domain/prefix.
  List<String> suggestSimilar(String unknownId, {int max = 5}) {
    final parts = unknownId.split('.');
    final prefix = parts.length >= 2 ? '${parts[0]}.${parts[1]}.' : '';
    final samePrefix = <String>[];
    final others = <String>[];
    for (final d in allDescriptors) {
      if (d.supportStatus != TimelineSupportStatus.routed) continue;
      if (prefix.isNotEmpty && d.capabilityId.startsWith(prefix)) {
        samePrefix.add(d.capabilityId);
      } else {
        others.add(d.capabilityId);
      }
    }
    return [...samePrefix, ...others].take(max).toList();
  }

  /// Slice A1 default catalog: read-only timeline queries plus honest
  /// pendingU3 and exempt registrations from approved R1.
  factory TimelineCapabilityCatalog.defaults() {
    final catalog = TimelineCapabilityCatalog();

    // --- A1 Read-only queries ---
    catalog.register(
      TimelineCapabilityDescriptor(
        capabilityId: 'timeline.query.inspect',
        domain: TimelineCapabilityDomain.query,
        title: '观测时间线全貌',
        summary: '读取当前工程真实轨道（主轨道/画中画/音频轨/字幕轨）、片段、转场、标记、字幕与版本号',
        sideEffect: TimelineSideEffect.readOnly,
        supportStatus: TimelineSupportStatus.routed,
        paramsSchema: TimelineParamSchema.object(
          properties: {
            'sequenceId': TimelineParamSchema.id(),
            'trackIds': TimelineParamSchema.array(TimelineParamSchema.id()),
            'range': TimelineParamSchema.object(
              properties: {
                'start': TimelineParamSchema.time(nonNegative: true),
                'duration': TimelineParamSchema.time(nonNegative: true),
              },
              required: const ['start', 'duration'],
            ),
            'detail': TimelineParamSchema.enumValue(const ['summary', 'full']),
            'limit': TimelineParamSchema.integer(min: 1, max: 200),
            'cursor': TimelineParamSchema.string(minLength: 1, maxLength: 64),
          },
        ),
        readHandler: _handleInspect,
      ),
    );

    catalog.register(
      TimelineCapabilityDescriptor(
        capabilityId: 'timeline.query.clip',
        domain: TimelineCapabilityDomain.query,
        title: '查询单个片段详情',
        summary: '读取指定时间线片段的完整属性、效果、关键帧与相邻转场',
        sideEffect: TimelineSideEffect.readOnly,
        supportStatus: TimelineSupportStatus.routed,
        paramsSchema: TimelineParamSchema.object(
          properties: {'clipId': TimelineParamSchema.id()},
          required: const ['clipId'],
        ),
        readHandler: _handleQueryClip,
      ),
    );

    catalog.register(
      TimelineCapabilityDescriptor(
        capabilityId: 'timeline.query.capabilities',
        domain: TimelineCapabilityDomain.query,
        title: '发现时间线能力目录',
        summary: '返回当前路由器已注册的时间线能力、参数 Schema、支持状态与目录哈希',
        sideEffect: TimelineSideEffect.readOnly,
        supportStatus: TimelineSupportStatus.routed,
        paramsSchema: TimelineParamSchema.object(
          properties: {
            'domain': TimelineParamSchema.enumValue([
              for (final d in TimelineCapabilityDomain.values) d.name,
            ]),
            'includeUnsupported': TimelineParamSchema.boolean(),
          },
        ),
        readHandler: _handleQueryCapabilities,
      ),
    );

    // --- A2 High-frequency edit capabilities (24 routed EditOperations) ---
    registerA2TimelineCapabilities(catalog);

    // --- A3 Full EditOperation coverage (52 routed EditOperations, incl. U3 promoted) ---
    registerA3TimelineCapabilities(catalog);

    // --- Visual / caption track mute & solo (R7 2.1 / Step 4A routed) ---
    catalog.register(
      TimelineCapabilityDescriptor(
        capabilityId: 'timeline.track.setVisualMuteSolo',
        domain: TimelineCapabilityDomain.track,
        title: '视频/字幕轨静音独奏',
        summary: '设置视频轨或字幕轨的静音（muted）与独奏（solo），两者至少提供一项',
        sideEffect: TimelineSideEffect.reversibleEdit,
        editOperationKinds: const ['setVisualTrackMuteSolo'],
        supportStatus: TimelineSupportStatus.routed,
        paramsSchema: TimelineParamSchema.object(
          properties: {
            'trackId': TimelineParamSchema.id(),
            'muted': TimelineParamSchema.boolean(),
            'solo': TimelineParamSchema.boolean(),
          },
          required: const ['trackId'],
        ),
        compiler: (ctx) {
          final trackId = ctx.args['trackId'] as String;
          final muted = ctx.args['muted'] as bool?;
          final solo = ctx.args['solo'] as bool?;
          if (muted == null && solo == null) {
            throw const StudioException(toolSchemaInvalid, 'args');
          }
          final docJson = ctx.document.toJson();
          final sequences = (docJson['sequences'] as List).cast<Map<String, dynamic>>();
          final rootSeq = sequences.first;
          final tracks = (rootSeq['tracks'] as List).cast<Map<String, dynamic>>();
          final matches = tracks.where((t) => t['id'] == trackId).toList();
          if (matches.length != 1) {
            throw const StudioException('TRACK_NOT_FOUND', 'trackId');
          }
          final track = matches.single;
          final kind = track['kind'];
          if (kind != 'video' && kind != 'caption') {
            throw const StudioException('VISUAL_TRACK_REQUIRED', 'trackId');
          }
          if (track['locked'] == true) {
            throw const StudioException('FIELD_LOCKED', 'trackId');
          }
          final nextMuted = muted ?? (track['muted'] == true);
          final nextSolo = solo ?? (track['solo'] == true);
          return TimelineCompiledStep(
            operation: SetVisualTrackMuteSolo(
              trackId,
              muted: nextMuted,
              solo: nextSolo,
            ),
            outputs: {
              'trackId': trackId,
              'muted': nextMuted,
              'solo': nextSolo,
            },
          );
        },
      ),
    );

    // --- Explicit exempt entries (preserve existing admission refusals) ---

    for (final entry in const [
      (
        'timeline.asset.appendVideo',
        'appendVideoAsset',
        '追加视频素材（受控导入豁免）',
      ),
      (
        'timeline.asset.attachPreviewProxies',
        'attachPreviewProxies',
        '绑定预览代理（受控导入豁免）',
      ),
      (
        'timeline.asset.discardPreviewProxies',
        'discardPreviewProxies',
        '丢弃预览代理（受控导入豁免）',
      ),
    ]) {
      catalog.register(
        TimelineCapabilityDescriptor(
          capabilityId: entry.$1,
          domain: TimelineCapabilityDomain.project,
          title: entry.$3,
          summary: '必须通过受控导入流程执行，直接路由原样返回 CONTROLLED_IMPORT_REQUIRED',
          sideEffect: TimelineSideEffect.reversibleEdit,
          editOperationKinds: [entry.$2],
          supportStatus: TimelineSupportStatus.exempt,
          exemptCode: 'CONTROLLED_IMPORT_REQUIRED',
          exemptReason: 'Must use controlled media import instead of direct edit.',
          paramsSchema: TimelineParamSchema.object(properties: const {}),
        ),
      );
    }

    return catalog;
  }
}

Map<String, Object?> _handleInspect(TimelineQueryContext ctx) {
  final docJson = ctx.document.toJson();
  final sequences = (docJson['sequences'] as List).cast<Map<String, dynamic>>();
  final seqId =
      ctx.args['sequenceId'] as String? ?? docJson['rootSequenceId'] as String;
  final seq = sequences.where((s) => s['id'] == seqId).firstOrNull;
  if (seq == null) {
    throw StudioException(refNotFound, 'sequenceId');
  }

  final detail = ctx.args['detail'] as String? ?? 'summary';
  final isFull = detail == 'full';
  final limit = ctx.args['limit'] as int? ?? 50;
  final cursorRaw = ctx.args['cursor'] as String?;
  var offset = 0;
  if (cursorRaw != null) {
    final parsed = int.tryParse(cursorRaw);
    if (parsed == null || parsed < 0) {
      throw const StudioException(toolSchemaInvalid, 'cursor');
    }
    offset = parsed;
  }

  TimeRange? filterRange;
  final rangeArg = ctx.args['range'];
  if (rangeArg is Map) {
    final start = Q.fromJson(Map<String, dynamic>.from(rangeArg['start'] as Map));
    final dur = Q.fromJson(
      Map<String, dynamic>.from(rangeArg['duration'] as Map),
    );
    if (dur <= Q.of(0)) {
      throw const StudioException(timeOutOfRange, 'range/duration');
    }
    filterRange = TimeRange(start, dur);
  }

  final allTracks = (seq['tracks'] as List).cast<Map<String, dynamic>>()
    ..sort((a, b) => (a['order'] as int).compareTo(b['order'] as int));

  final trackIdFilter = ctx.args['trackIds'] is List
      ? Set<String>.from((ctx.args['trackIds'] as List).cast<String>())
      : null;
  if (trackIdFilter != null) {
    final validTrackIds = {for (final t in allTracks) t['id'] as String};
    for (final tid in trackIdFilter) {
      if (!validTrackIds.contains(tid)) {
        throw StudioException(refNotFound, 'trackIds/$tid');
      }
    }
  }

  final effectsById = <String, Map<String, dynamic>>{
    for (final e in (docJson['effects'] as List).cast<Map<String, dynamic>>())
      e['id'] as String: e,
  };

  // Flatten eligible clips in deterministic track-order + timeline-order for pagination.
  final eligibleClipsByTrack = <String, List<Map<String, Object?>>>{};
  var totalClips = 0;
  var emittedClips = 0;
  var seenClips = 0;

  for (final t in allTracks) {
    final tid = t['id'] as String;
    if (trackIdFilter != null && !trackIdFilter.contains(tid)) continue;
    final clipsOut = <Map<String, Object?>>[];
    for (final item in (t['items'] as List).cast<Map<String, dynamic>>()) {
      // Skip Gap items (only Clip items have 'source').
      if (!item.containsKey('source')) continue;
      final tr = item['timelineRange'] as Map<String, dynamic>;
      final start = Q.fromJson(Map<String, dynamic>.from(tr['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(tr['duration'] as Map));
      final end = start + dur;
      if (filterRange != null &&
          !(start < filterRange.end && filterRange.start < end)) {
        continue;
      }
      totalClips++;
      if (seenClips < offset) {
        seenClips++;
        continue;
      }
      seenClips++;
      if (emittedClips >= limit) {
        continue;
      }
      emittedClips++;

      final sr = item['sourceRange'] as Map<String, dynamic>;
      final srcStart = Q.fromJson(Map<String, dynamic>.from(sr['start'] as Map));
      final srcDur = Q.fromJson(
        Map<String, dynamic>.from(sr['duration'] as Map),
      );
      final source = item['source'] as Map<String, dynamic>;
      final effectIds = (item['effectIds'] as List).cast<String>();
      var kfCount = 0;
      final effectsOut = <Map<String, Object?>>[];
      for (final eid in effectIds) {
        final fx = effectsById[eid];
        if (fx == null) continue;
        final kfs = (fx['keyframes'] as List).cast<Map<String, dynamic>>();
        kfCount += kfs.length;
        effectsOut.add({
          'effectId': eid,
          'type': fx['type'],
          'enabled': fx['enabled'],
          'keyframeCount': kfs.length,
          if (isFull) 'parameters': fx['parameters'],
          if (isFull) 'keyframes': kfs,
        });
      }

      clipsOut.add({
        'clipId': item['id'],
        'name': item['name'],
        'start': start.toJson(),
        'end': end.toJson(),
        'duration': dur.toJson(),
        'sourceIn': srcStart.toJson(),
        'sourceOut': (srcStart + srcDur).toJson(),
        'sourceKind': source['kind'],
        'assetId': source['kind'] == 'asset' ? source['id'] : null,
        'enabled': item['enabled'],
        'effects': effectsOut,
        'keyframeCount': kfCount,
      });
    }
    eligibleClipsByTrack[tid] = clipsOut;
  }

  final nextCursor = (offset + emittedClips) < totalClips
      ? '${offset + emittedClips}'
      : null;

  final tracksOut = <Map<String, Object?>>[];
  for (var i = 0; i < allTracks.length; i++) {
    final t = allTracks[i];
    final tid = t['id'] as String;
    if (trackIdFilter != null && !trackIdFilter.contains(tid)) continue;
    tracksOut.add({
      'trackId': tid,
      'name': t['name'],
      'kind': t['kind'],
      'role': capCutTrackRole(t, allTracks),
      'order': t['order'],
      'index': i,
      'locked': t['locked'],
      'syncLock': t['syncLock'],
      'muted': t['muted'],
      'solo': t['solo'],
      'clips': eligibleClipsByTrack[tid] ?? const [],
    });
  }

  final transitions = (docJson['transitions'] as List)
      .cast<Map<String, dynamic>>()
      .where((tr) {
        if (tr['sequenceId'] != seqId) return false;
        if (trackIdFilter != null && !trackIdFilter.contains(tr['trackId'])) {
          return false;
        }
        return true;
      })
      .map(
        (tr) => <String, Object?>{
          'id': tr['id'],
          'trackId': tr['trackId'],
          'leftClipId': tr['leftClipId'],
          'rightClipId': tr['rightClipId'],
          'cut': tr['cut'],
          'before': tr['before'],
          'after': tr['after'],
          'kind': tr['kind'],
          'enabled': tr['enabled'],
        },
      )
      .toList();

  final markers = (docJson['markers'] as List)
      .cast<Map<String, dynamic>>()
      .where((m) => m['sequenceId'] == seqId)
      .map(
        (m) => <String, Object?>{
          'id': m['id'],
          'label': m['label'],
          'time': m['time'],
          'duration': m['duration'],
          'ripple': m['ripple'],
        },
      )
      .toList();

  final seqTrackIds = {for (final t in allTracks) t['id'] as String};
  final captions = (docJson['captions'] as List)
      .cast<Map<String, dynamic>>()
      .where((c) => seqTrackIds.contains(c['trackId']))
      .toList();

  final result = <String, Object?>{
    'revision': ctx.document.revision.toString(),
    'projectId': docJson['projectId'],
    'title': docJson['title'],
    'sequenceId': seqId,
    'sequenceName': seq['name'],
    'duration': seq['duration'],
    'frameRate': seq['frameRate'],
    'canvas': seq['canvas'],
    'tracks': tracksOut,
    'transitions': transitions,
    'markers': markers,
    'captions': {
      'count': captions.length,
      if (isFull)
        'items': [
          for (final c in captions)
            {
              'id': c['id'],
              'trackId': c['trackId'],
              'timelineRange': c['timelineRange'],
              'text': c['text'],
              'language': c['language'],
              'manualFields': c['manualFields'],
            },
        ],
    },
    'totalClips': totalClips,
    'nextCursor': nextCursor,
  };

  final view = ctx.viewState;
  if (view != null) {
    if (view.playhead != null) {
      result['playhead'] = view.playhead!.toJson();
    }
    result['selection'] = {
      'clipIds': view.selectedClipIds,
      'trackIds': view.selectedTrackIds,
    };
  }

  return result;
}

Map<String, Object?> _handleQueryClip(TimelineQueryContext ctx) {
  final clipId = ctx.args['clipId'] as String;
  final docJson = ctx.document.toJson();
  final sequences = (docJson['sequences'] as List).cast<Map<String, dynamic>>();
  final effectsById = <String, Map<String, dynamic>>{
    for (final e in (docJson['effects'] as List).cast<Map<String, dynamic>>())
      e['id'] as String: e,
  };

  for (final seq in sequences) {
    final allTracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
    for (final track in allTracks) {
      for (final item in (track['items'] as List).cast<Map<String, dynamic>>()) {
        if (!item.containsKey('source')) continue;
        if (item['id'] != clipId) continue;

        final tr = item['timelineRange'] as Map<String, dynamic>;
        final start = Q.fromJson(Map<String, dynamic>.from(tr['start'] as Map));
        final dur = Q.fromJson(Map<String, dynamic>.from(tr['duration'] as Map));
        final sr = item['sourceRange'] as Map<String, dynamic>;
        final srcStart = Q.fromJson(
          Map<String, dynamic>.from(sr['start'] as Map),
        );
        final srcDur = Q.fromJson(
          Map<String, dynamic>.from(sr['duration'] as Map),
        );
        final effectIds = (item['effectIds'] as List).cast<String>();
        final effects = [
          for (final eid in effectIds)
            if (effectsById.containsKey(eid)) effectsById[eid],
        ];
        final transitions = (docJson['transitions'] as List)
            .cast<Map<String, dynamic>>()
            .where(
              (t) => t['leftClipId'] == clipId || t['rightClipId'] == clipId,
            )
            .toList();

        return {
          'revision': ctx.document.revision.toString(),
          'sequenceId': seq['id'],
          'trackId': track['id'],
          'trackKind': track['kind'],
          'trackRole': capCutTrackRole(track, allTracks),
          'clipId': clipId,
          'name': item['name'],
          'start': start.toJson(),
          'end': (start + dur).toJson(),
          'duration': dur.toJson(),
          'sourceIn': srcStart.toJson(),
          'sourceOut': (srcStart + srcDur).toJson(),
          'source': item['source'],
          'timeMap': item['timeMap'],
          'enabled': item['enabled'],
          'lockedFields': item['lockedFields'],
          'linkGroupId': item['linkGroupId'],
          'selectionGroupId': item['selectionGroupId'],
          'effects': effects,
          'transitions': transitions,
        };
      }
    }
  }
  throw const StudioException(refNotFound, 'clipId');
}

Map<String, Object?> _handleQueryCapabilities(TimelineQueryContext ctx) {
  final domainStr = ctx.args['domain'] as String?;
  TimelineCapabilityDomain? domain;
  if (domainStr != null) {
    domain = TimelineCapabilityDomain.values.byName(domainStr);
  }
  final includeUnsupported = ctx.args['includeUnsupported'] as bool? ?? false;
  final list = ctx.catalog.describe(
    domain: domain,
    includeUnsupported: includeUnsupported,
  );
  return {
    'catalogHash': ctx.catalog.hash,
    'count': list.length,
    'capabilities': list,
    'transactionContainerKinds':
        TimelineCapabilityCatalog.transactionContainerKinds.toList()..sort(),
  };
}
