/// Pure-Dart Web-safe Slice A2 high-frequency timeline edit capabilities.
///
/// Covers all 24 high-frequency editing operations from approved R1 Section 4.2
/// aligned with CapCut (剪映) timeline interaction semantics.
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'timeline_capability_catalog.dart';
import 'timeline_route_types.dart';

Q _readQ(Object? raw) => Q.fromJson(Map<String, dynamic>.from(raw! as Map));

List<String>? _readOptionalStringList(Object? raw) {
  if (raw == null) return null;
  return (raw as List).cast<String>();
}

double _readDouble(Object? raw) => (raw! as num).toDouble();

void registerA2TimelineCapabilities(TimelineCapabilityCatalog catalog) {
  // =========================================================================
  // 1. Clip Editing (10 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.split',
      domain: TimelineCapabilityDomain.clip,
      title: '分割片段',
      summary: '在指定时间点将时间线片段一分为二（对齐剪映分割操作），返回新右侧片段 ID 供后续步骤引用',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['splitClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'at': TimelineParamSchema.time(nonNegative: true),
          'rightClipId': TimelineParamSchema.id(),
        },
        required: const ['clipId', 'at'],
      ),
      compiler: (ctx) {
        final clipId = ctx.args['clipId'] as String;
        final at = _readQ(ctx.args['at']);
        final rightId =
            (ctx.args['rightClipId'] as String?) ?? ctx.allocateId();
        return TimelineCompiledStep(
          operation: SplitClip(clipId, at, rightId),
          outputs: {
            'leftClipId': clipId,
            'rightId': rightId,
            'rightClipId': rightId,
          },
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.trim',
      domain: TimelineCapabilityDomain.clip,
      title: '修剪片段入/出点',
      summary: '调整片段入点或出点时长（支持可选波纹）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['trimClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'edge': TimelineParamSchema.enumValue(const ['in', 'out']),
          'delta': TimelineParamSchema.time(nonNegative: false),
          'ripple': TimelineParamSchema.boolean(),
        },
        required: const ['clipId', 'edge', 'delta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: TrimClip(
          ctx.args['clipId'] as String,
          ctx.args['edge'] as String,
          _readQ(ctx.args['delta']),
          ripple: ctx.args['ripple'] as bool? ?? false,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.rippleTrim',
      domain: TimelineCapabilityDomain.clip,
      title: '波纹修剪片段',
      summary: '波纹修剪片段入/出点并自动吸附后续内容（对齐剪映主轨磁吸修剪）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['rippleTrimClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'edge': TimelineParamSchema.enumValue(const ['in', 'out']),
          'delta': TimelineParamSchema.time(nonNegative: false),
          'rippleTrackIds': TimelineParamSchema.array(TimelineParamSchema.id()),
        },
        required: const ['clipId', 'edge', 'delta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RippleTrimClip(
          ctx.args['clipId'] as String,
          ctx.args['edge'] as String,
          _readQ(ctx.args['delta']),
          rippleTrackIds: _readOptionalStringList(ctx.args['rippleTrackIds']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.move',
      domain: TimelineCapabilityDomain.clip,
      title: '移动单个片段',
      summary: '沿时间线平移单个片段位置',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['moveClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'delta': TimelineParamSchema.time(nonNegative: false),
        },
        required: const ['clipId', 'delta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: MoveClip(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['delta']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.moveMany',
      domain: TimelineCapabilityDomain.clip,
      title: '批量移动多个片段',
      summary: '按碰撞策略（reject/overwrite/insert）批量移动多个片段及联动物件',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['moveClips'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
            minItems: 1,
          ),
          'delta': TimelineParamSchema.time(nonNegative: false),
          'mode': TimelineParamSchema.enumValue(
            const ['reject', 'overwrite', 'insert'],
          ),
          'includeLinks': TimelineParamSchema.boolean(),
          'rippleTrackIds': TimelineParamSchema.array(TimelineParamSchema.id()),
        },
        required: const ['clipIds', 'delta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: MoveClips(
          (ctx.args['clipIds'] as List).cast<String>(),
          _readQ(ctx.args['delta']),
          mode: ctx.args['mode'] as String? ?? 'reject',
          includeLinks: ctx.args['includeLinks'] as bool? ?? true,
          rippleTrackIds: _readOptionalStringList(ctx.args['rippleTrackIds']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.delete',
      domain: TimelineCapabilityDomain.clip,
      title: '删除片段',
      summary: '删除指定时间线片段（可选波纹），破坏性操作需审批凭据',
      sideEffect: TimelineSideEffect.destructiveEdit,
      editOperationKinds: const ['deleteClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'ripple': TimelineParamSchema.boolean(),
        },
        required: const ['clipId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: DeleteClip(
          ctx.args['clipId'] as String,
          ripple: ctx.args['ripple'] as bool? ?? false,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.rippleDelete',
      domain: TimelineCapabilityDomain.clip,
      title: '波纹删除片段或空隙',
      summary: '波纹删除选中片段或指定时间区间并左移后续内容，需审批凭据',
      sideEffect: TimelineSideEffect.destructiveEdit,
      editOperationKinds: const ['rippleDeleteClips'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipIds': TimelineParamSchema.array(TimelineParamSchema.id()),
          'range': TimelineParamSchema.object(
            properties: {
              'start': TimelineParamSchema.time(nonNegative: true),
              'duration': TimelineParamSchema.time(nonNegative: true),
            },
            required: const ['start', 'duration'],
          ),
          'rippleTrackIds': TimelineParamSchema.array(TimelineParamSchema.id()),
        },
      ),
      compiler: (ctx) {
        final ids =
            _readOptionalStringList(ctx.args['clipIds']) ?? const <String>[];
        TimeRange? range;
        final rawRange = ctx.args['range'];
        if (rawRange != null) {
          final rm = Map<String, dynamic>.from(rawRange as Map);
          range = TimeRange(_readQ(rm['start']), _readQ(rm['duration']));
        }
        return TimelineCompiledStep(
          operation: RippleDeleteClips(
            ids,
            range: range,
            rippleTrackIds: _readOptionalStringList(ctx.args['rippleTrackIds']),
          ),
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.slip',
      domain: TimelineCapabilityDomain.clip,
      title: '滑移片段素材窗口（Slip）',
      summary: '保持片段在时间线上的位置与时长不变，平移其源素材取样窗口',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['slipClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'sourceDelta': TimelineParamSchema.time(nonNegative: false),
        },
        required: const ['clipId', 'sourceDelta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SlipClip(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['sourceDelta']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.roll',
      domain: TimelineCapabilityDomain.clip,
      title: '滚动剪辑切点（Roll）',
      summary: '同步移动相邻两片段之间的切点而不改变总时长',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['rollCut'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'delta': TimelineParamSchema.time(nonNegative: false),
        },
        required: const ['leftClipId', 'rightClipId', 'delta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RollCut(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['delta']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.slide',
      domain: TimelineCapabilityDomain.clip,
      title: '滑动中间片段（Slide）',
      summary: '在左右相邻片段之间滑动中间片段并自动调整左右切点',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['slideClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'clipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'delta': TimelineParamSchema.time(nonNegative: false),
        },
        required: const ['leftClipId', 'clipId', 'rightClipId', 'delta'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SlideClip(
          ctx.args['leftClipId'] as String,
          ctx.args['clipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['delta']),
        ),
      ),
    ),
  );

  // =========================================================================
  // 2. Track Editing (4 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.track.add',
      domain: TimelineCapabilityDomain.track,
      title: '新增轨道',
      summary: '在根序列新增空的视频（画中画）或音频轨道，返回新建 trackId',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['addTrack'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'kind': TimelineParamSchema.enumValue(const ['video', 'audio']),
          'trackId': TimelineParamSchema.id(),
          'name': TimelineParamSchema.string(minLength: 1, maxLength: 120),
          'order': TimelineParamSchema.integer(min: 0),
          'busId': TimelineParamSchema.id(),
        },
        required: const ['kind'],
      ),
      compiler: (ctx) {
        final docJson = ctx.document.toJson();
        final seq = (docJson['sequences'] as List).first as Map;
        final tracks = (seq['tracks'] as List).cast<Map>();
        final kind = ctx.args['kind'] as String;
        final trackId = (ctx.args['trackId'] as String?) ?? ctx.allocateId();
        final maxOrder = tracks.isEmpty
            ? -1
            : tracks
                  .map((t) => t['order'] as int)
                  .reduce((a, b) => a > b ? a : b);
        final order = (ctx.args['order'] as int?) ?? (maxOrder + 1);
        final name =
            (ctx.args['name'] as String?) ??
            (kind == 'audio' ? '音频轨' : '画中画轨道');
        final busId = kind == 'audio'
            ? ((ctx.args['busId'] as String?) ?? seq['masterBusId'] as String)
            : null;
        final track = <String, dynamic>{
          'id': trackId,
          'sequenceId': seq['id'] as String,
          'name': name,
          'kind': kind,
          'order': order,
          'locked': false,
          'muted': false,
          'solo': false,
          'syncLock': false,
          'targeted': false,
          'busId': busId,
          'items': <Object?>[],
        };
        return TimelineCompiledStep(
          operation: AddTrack(track),
          outputs: {'trackId': trackId, 'order': order},
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.track.remove',
      domain: TimelineCapabilityDomain.track,
      title: '删除轨道',
      summary: '删除非主视频轨或音频轨（支持 rejectIfNotEmpty / removeContents），需审批凭据',
      sideEffect: TimelineSideEffect.destructiveEdit,
      editOperationKinds: const ['removeTrack'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'trackId': TimelineParamSchema.id(),
          'contentPolicy': TimelineParamSchema.enumValue(
            const ['rejectIfNotEmpty', 'removeContents'],
          ),
        },
        required: const ['trackId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveTrack(
          ctx.args['trackId'] as String,
          contentPolicy:
              ctx.args['contentPolicy'] as String? ?? 'rejectIfNotEmpty',
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.track.setState',
      domain: TimelineCapabilityDomain.track,
      title: '设置轨道锁定状态',
      summary: '切换轨道 locked 或 syncLock 标志（不会擅自开启 syncLock）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setTrackState'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'trackId': TimelineParamSchema.id(),
          'locked': TimelineParamSchema.boolean(),
          'syncLock': TimelineParamSchema.boolean(),
        },
        required: const ['trackId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetTrackState(
          ctx.args['trackId'] as String,
          locked: ctx.args['locked'] as bool?,
          syncLock: ctx.args['syncLock'] as bool?,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.track.setAudioState',
      domain: TimelineCapabilityDomain.track,
      title: '设置音频轨静音/独奏',
      summary: '通过官方 SetAudioTrackState 设置音频轨 muted 与 solo 状态',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setAudioTrackState'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'trackId': TimelineParamSchema.id(),
          'muted': TimelineParamSchema.boolean(),
          'solo': TimelineParamSchema.boolean(),
        },
        required: const ['trackId', 'muted', 'solo'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetAudioTrackState(
          ctx.args['trackId'] as String,
          muted: ctx.args['muted'] as bool,
          solo: ctx.args['solo'] as bool,
        ),
      ),
    ),
  );

  // =========================================================================
  // 3. Transitions (4 capabilities: dissolve & wipe set/remove)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setDissolve',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新叠化转场',
      summary: '在相邻两片段切点设置叠化（Dissolve）转场及前后交叠时长',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setDissolve'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
        },
        required: const ['leftClipId', 'rightClipId', 'before', 'after'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetDissolve(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeDissolve',
      domain: TimelineCapabilityDomain.transition,
      title: '移除叠化转场',
      summary: '按 transitionId 移除叠化转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeDissolve'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'transitionId': TimelineParamSchema.id()},
        required: const ['transitionId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveDissolve(ctx.args['transitionId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新擦除转场（Wipe）',
      summary: '在相邻两片段切点设置方向性擦除（Wipe）转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setWipeTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
          'direction': TimelineParamSchema.enumValue(
            const ['left', 'right', 'up', 'down'],
          ),
        },
        required: const ['leftClipId', 'rightClipId', 'before', 'after'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetWipeTransition(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          direction:
              ctx.args['direction'] as String? ?? wipeTransitionDefaultDirection,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '移除擦除转场（Wipe）',
      summary: '按 effectId 移除擦除转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeWipeTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveWipeTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  // =========================================================================
  // 4. Visual Opacity & Transform (2 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.setOpacity',
      domain: TimelineCapabilityDomain.effect,
      title: '设置片段不透明度',
      summary: '设置片段全局不透明度（0.0 ~ 1.0）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipOpacity'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'value': TimelineParamSchema.number(min: 0.0, max: 1.0),
        },
        required: const ['clipId', 'value'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetClipOpacity(
          ctx.args['clipId'] as String,
          _readDouble(ctx.args['value']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.setTransform',
      domain: TimelineCapabilityDomain.effect,
      title: '设置片段二维变换（位置/缩放/旋转/锚点）',
      summary: '设置片段 2D 变换参数，未传入字段自动保留当前值或默认恒等变换（对齐剪映画面变换面板）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipTransform'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'translateX': TimelineParamSchema.number(),
          'translateY': TimelineParamSchema.number(),
          'scaleX': TimelineParamSchema.number(),
          'scaleY': TimelineParamSchema.number(),
          'rotationDeg': TimelineParamSchema.number(),
          'anchorX': TimelineParamSchema.number(),
          'anchorY': TimelineParamSchema.number(),
        },
        required: const ['clipId'],
      ),
      compiler: (ctx) {
        final clipId = ctx.args['clipId'] as String;
        final merged = Map<String, double>.from(identityTransform2d);
        final docJson = ctx.document.toJson();
        for (final raw in (docJson['effects'] as List).cast<Map>()) {
          final owner = raw['owner'] as Map?;
          if (raw['type'] == 'transform2d' &&
              owner != null &&
              owner['kind'] == 'clip' &&
              owner['id'] == clipId) {
            final params = raw['parameters'] as Map?;
            if (params != null) {
              for (final key in identityTransform2d.keys) {
                final v = params[key];
                if (v is num) merged[key] = v.toDouble();
              }
            }
            break;
          }
        }
        for (final key in identityTransform2d.keys) {
          final v = ctx.args[key];
          if (v is num) merged[key] = v.toDouble();
        }
        return TimelineCompiledStep(
          operation: SetClipTransform(clipId, merged),
        );
      },
    ),
  );

  // =========================================================================
  // 5. Captions & Markers (2 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.caption.set',
      domain: TimelineCapabilityDomain.caption,
      title: '设置字幕列表',
      summary: '写入工程字幕数据（不烧录进 MP4/预览）；默认开启 automatic=true 保护用户手改字段（MANUAL_FIELD_LOCKED）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setCaptions'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'automatic': TimelineParamSchema.boolean(),
          'cues': TimelineParamSchema.array(
            TimelineParamSchema.object(
              properties: {
                'id': TimelineParamSchema.id(),
                'start': TimelineParamSchema.time(nonNegative: true),
                'duration': TimelineParamSchema.time(nonNegative: true),
                'text': TimelineParamSchema.string(maxLength: 4096),
                'language': TimelineParamSchema.string(
                  minLength: 2,
                  maxLength: 32,
                ),
                'manualFields': TimelineParamSchema.array(
                  TimelineParamSchema.enumValue(
                    const ['text', 'timing', 'style', 'speaker'],
                  ),
                ),
                'anchorKind': TimelineParamSchema.enumValue(
                  const ['absolute', 'clipLocal', 'source'],
                ),
                'anchorClipId': TimelineParamSchema.id(),
                'anchorRange': TimelineParamSchema.object(
                  properties: {
                    'start': TimelineParamSchema.time(nonNegative: true),
                    'duration': TimelineParamSchema.time(nonNegative: true),
                  },
                  required: const ['start', 'duration'],
                ),
              },
              required: const ['start', 'duration', 'text'],
            ),
          ),
        },
        required: const ['cues'],
      ),
      compiler: (ctx) {
        // Default automatic: true preserves manual-field protection
        // (MANUAL_FIELD_LOCKED) unless explicitly forced via automatic: false.
        final automatic = ctx.args['automatic'] as bool? ?? true;
        final rawCues = (ctx.args['cues'] as List).cast<Map>();
        final cues = <CaptionCue>[];
        final cueIds = <String>[];
        for (final raw in rawCues) {
          final id = (raw['id'] as String?) ?? ctx.allocateId();
          cueIds.add(id);
          TimeRange? anchorRange;
          if (raw['anchorRange'] != null) {
            final ar = Map<String, dynamic>.from(raw['anchorRange'] as Map);
            anchorRange = TimeRange(_readQ(ar['start']), _readQ(ar['duration']));
          }
          cues.add(
            CaptionCue(
              id,
              TimeRange(_readQ(raw['start']), _readQ(raw['duration'])),
              raw['text'] as String,
              language: raw['language'] as String? ?? 'und',
              manualFields:
                  (_readOptionalStringList(raw['manualFields']) ?? const [])
                      .toSet(),
              anchorKind: raw['anchorKind'] as String? ?? 'absolute',
              anchorClipId: raw['anchorClipId'] as String?,
              anchorRange: anchorRange,
            ),
          );
        }
        return TimelineCompiledStep(
          operation: SetCaptions(CaptionStore(cues), automatic: automatic),
          outputs: {'cueIds': cueIds},
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.marker.set',
      domain: TimelineCapabilityDomain.marker,
      title: '设置时间线标记',
      summary: '写入工程时间线标记元数据（不烧录进预览或导出视频）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setMarkers'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'markers': TimelineParamSchema.array(
            TimelineParamSchema.object(
              properties: {
                'id': TimelineParamSchema.id(),
                'sequenceId': TimelineParamSchema.id(),
                'label': TimelineParamSchema.string(maxLength: 1024),
                'time': TimelineParamSchema.time(nonNegative: true),
                'duration': TimelineParamSchema.time(nonNegative: true),
                'ripple': TimelineParamSchema.boolean(),
                'anchorKind': TimelineParamSchema.enumValue(
                  const ['absolute', 'clipLocal'],
                ),
                'anchorClipId': TimelineParamSchema.id(),
                'anchor': TimelineParamSchema.object(
                  properties: {
                    'kind': TimelineParamSchema.enumValue(
                      const ['absolute', 'clipLocal'],
                    ),
                    'clipId': TimelineParamSchema.id(),
                  },
                  required: const ['kind'],
                ),
                'colorRGBA': TimelineParamSchema.array(
                  TimelineParamSchema.number(min: 0.0, max: 1.0),
                  minItems: 4,
                  maxItems: 4,
                ),
              },
              required: const ['label', 'time'],
            ),
          ),
        },
        required: const ['markers'],
      ),
      compiler: (ctx) {
        final seqId =
            ((ctx.document.toJson()['sequences'] as List).first as Map)['id']
                as String;
        final rawMarkers = (ctx.args['markers'] as List).cast<Map>();
        final markers = <TimelineMarker>[];
        final markerIds = <String>[];
        for (final raw in rawMarkers) {
          final id = (raw['id'] as String?) ?? ctx.allocateId();
          markerIds.add(id);
          final color = raw['colorRGBA'] != null
              ? (raw['colorRGBA'] as List).cast<num>()
              : const <num>[1, 0.8, 0.2, 1];
          final flatKind = raw['anchorKind'] as String?;
          final flatClipId = raw['anchorClipId'] as String?;
          final hasFlatAnchor = flatKind != null || flatClipId != null;
          final nestedAnchor = raw['anchor'] as Map?;
          final nestedKind = nestedAnchor?['kind'] as String?;
          final nestedClipId = nestedAnchor?['clipId'] as String?;
          if (hasFlatAnchor && nestedAnchor != null) {
            final effectiveFlatKind =
                flatKind ?? (flatClipId != null ? 'clipLocal' : 'absolute');
            final effectiveNestedKind = nestedKind ?? 'absolute';
            if (effectiveFlatKind != effectiveNestedKind ||
                flatClipId != nestedClipId) {
              throw const StudioException('MARKER_ANCHOR_CONFLICT', 'anchor');
            }
          }
          final String resolvedAnchorKind;
          final String? resolvedAnchorClipId;
          if (hasFlatAnchor) {
            resolvedAnchorKind = flatKind ?? 'absolute';
            resolvedAnchorClipId = flatClipId;
          } else if (nestedAnchor != null) {
            resolvedAnchorKind = nestedKind ?? 'absolute';
            resolvedAnchorClipId = nestedClipId;
          } else {
            resolvedAnchorKind = 'absolute';
            resolvedAnchorClipId = null;
          }
          markers.add(
            TimelineMarker(
              id,
              sequenceId: (raw['sequenceId'] as String?) ?? seqId,
              label: raw['label'] as String,
              time: _readQ(raw['time']),
              duration: raw['duration'] != null
                  ? _readQ(raw['duration'])
                  : Q.of(0),
              ripple: raw['ripple'] as bool? ?? false,
              anchorKind: resolvedAnchorKind,
              anchorClipId: resolvedAnchorClipId,
              colorRGBA: color,
            ),
          );
        }
        return TimelineCompiledStep(
          operation: SetMarkers(MarkerStore(markers)),
          outputs: {'markerIds': markerIds},
        );
      },
    ),
  );

  // =========================================================================
  // 6. Audio Clip Gain & Master Bus (2 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.setClipGain',
      domain: TimelineCapabilityDomain.audio,
      title: '设置音频片段增益',
      summary: '设置单个音频片段的静态增益（dB）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipGain'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'gainDb': TimelineParamSchema.number(),
        },
        required: const ['clipId', 'gainDb'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetClipGain(
          ctx.args['clipId'] as String,
          _readDouble(ctx.args['gainDb']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.setMaster',
      domain: TimelineCapabilityDomain.audio,
      title: '设置主总线音频参数',
      summary: '设置主音频总线（Master）增益、声像、静音与独奏状态，未传入字段保留当前值',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setMasterAudio'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'gainDb': TimelineParamSchema.number(),
          'pan': TimelineParamSchema.number(min: -1.0, max: 1.0),
          'muted': TimelineParamSchema.boolean(),
          'solo': TimelineParamSchema.boolean(),
        },
      ),
      compiler: (ctx) {
        final docJson = ctx.document.toJson();
        final seq = (docJson['sequences'] as List).first as Map;
        final masterId = seq['masterBusId'] as String;
        final buses = (docJson['audioBuses'] as List).cast<Map>();
        final master = buses.firstWhere(
          (b) => b['id'] == masterId,
          orElse: () => const <String, Object?>{},
        );
        final curGain = (master['gainDb'] as num?)?.toDouble() ?? 0.0;
        final curPan = (master['pan'] as num?)?.toDouble() ?? 0.0;
        final curMuted = master['muted'] as bool? ?? false;
        final curSolo = master['solo'] as bool? ?? false;
        return TimelineCompiledStep(
          operation: SetMasterAudio(
            gainDb: ctx.args['gainDb'] != null
                ? _readDouble(ctx.args['gainDb'])
                : curGain,
            pan: ctx.args['pan'] != null ? _readDouble(ctx.args['pan']) : curPan,
            muted: ctx.args['muted'] as bool? ?? curMuted,
            solo: ctx.args['solo'] as bool? ?? curSolo,
          ),
        );
      },
    ),
  );
}
