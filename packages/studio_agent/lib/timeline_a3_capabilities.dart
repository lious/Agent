/// Pure-Dart Web-safe Slice A3 timeline edit capabilities.
///
/// Completes full EditOperation routing coverage (remaining 52 EditOperations,
/// including U3 mask, caption style, and general effect toggle operations
/// promoted from pendingU3 to routed), aligned with CapCut (剪映) interaction
/// semantics.
library;

import 'package:studio_document/studio_document.dart';

import 'timeline_capability_catalog.dart';
import 'timeline_route_types.dart';

Q _readQ(Object? raw) => Q.fromJson(Map<String, dynamic>.from(raw as Map));

double _readDouble(Object? raw) => (raw as num).toDouble();

List<String> _readStringList(Object? raw) =>
    raw == null ? const [] : (raw as List).cast<String>();

Map<String, dynamic> _readJsonMap(Object? raw) =>
    Map<String, dynamic>.from(raw as Map);

Map<String, Object?> _readObjectMap(Object? raw) =>
    Map<String, Object?>.from(raw as Map);

Map<String, String> _readStringMap(Object? raw) => raw == null
    ? const {}
    : {
        for (final e in (raw as Map).entries)
          e.key as String: e.value as String,
      };

/// Registers all 52 Slice A3 timeline edit capabilities into [catalog].
void registerA3TimelineCapabilities(TimelineCapabilityCatalog catalog) {
  // =========================================================================
  // 1. Clipboard & Grouping (4 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.group',
      domain: TimelineCapabilityDomain.clip,
      title: '编组片段',
      summary: '将两个及以上片段编为同一选择组（对齐剪映组合片段）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['groupClips'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
            minItems: 2,
          ),
        },
        required: const ['clipIds'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: GroupClips(_readStringList(ctx.args['clipIds'])),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.ungroup',
      domain: TimelineCapabilityDomain.clip,
      title: '取消片段编组',
      summary: '解除一个或多个选择组的编组关系',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['ungroupClips'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'groupIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
            minItems: 1,
          ),
        },
        required: const ['groupIds'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: UngroupClips(_readStringList(ctx.args['groupIds'])),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.lift',
      domain: TimelineCapabilityDomain.clip,
      title: '提取删除片段（留空隙）',
      summary: '原地移除所选片段并保留时间线空隙（非波纹删除），需审批凭据',
      sideEffect: TimelineSideEffect.destructiveEdit,
      editOperationKinds: const ['liftClips'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
            minItems: 1,
          ),
        },
        required: const ['clipIds'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: LiftClips(_readStringList(ctx.args['clipIds'])),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.clip.paste',
      domain: TimelineCapabilityDomain.clip,
      title: '粘贴剪贴板片段',
      summary: '按指定时间点、轨道映射与碰撞策略（reject/overwrite/ripple）粘贴片段载荷',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['pasteClips'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'payload': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'at': TimelineParamSchema.time(nonNegative: true),
          'targetTrackMap': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'mode': TimelineParamSchema.enumValue(
            const ['reject', 'overwrite', 'ripple'],
          ),
          'rippleTrackIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
          ),
        },
        required: const ['payload', 'at'],
      ),
      compiler: (ctx) {
        final payload = ClipboardPayload.fromJson(
          _readJsonMap(ctx.args['payload']),
        );
        final rippleRaw = ctx.args['rippleTrackIds'];
        return TimelineCompiledStep(
          operation: PasteClips(
            payload,
            at: _readQ(ctx.args['at']),
            targetTrackMap: _readStringMap(ctx.args['targetTrackMap']),
            mode: ctx.args['mode'] as String? ?? 'reject',
            rippleTrackIds:
                rippleRaw == null ? null : _readStringList(rippleRaw),
          ),
        );
      },
    ),
  );

  // =========================================================================
  // 2. Remaining 7 Transitions — Set & Remove (14 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setLumaWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新亮度擦除转场（Luma Wipe）',
      summary: '在相邻两片段切点设置亮度擦除（Luma Wipe）转场及柔化/反转参数',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setLumaWipe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
          'softness': TimelineParamSchema.number(min: 0.0, max: 1.0),
          'invert': TimelineParamSchema.boolean(),
        },
        required: const [
          'leftClipId',
          'rightClipId',
          'before',
          'after',
          'softness',
        ],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetLumaWipe(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          softness: _readDouble(ctx.args['softness']),
          invert: ctx.args['invert'] as bool? ?? false,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeLumaWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '移除亮度擦除转场（Luma Wipe）',
      summary: '按 effectId 移除亮度擦除转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeLumaWipe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveLumaWipe(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setPush',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新推入转场（Push）',
      summary: '在相邻两片段切点设置方向性推入（Push）转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setPushTransition'],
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
        operation: SetPushTransition(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          direction:
              ctx.args['direction'] as String? ?? pushTransitionDefaultDirection,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removePush',
      domain: TimelineCapabilityDomain.transition,
      title: '移除推入转场（Push）',
      summary: '按 effectId 移除推入转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removePushTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemovePushTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setSlide',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新滑动转场（Slide）',
      summary: '在相邻两片段切点设置方向性滑动（Slide）转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setSlideTransition'],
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
        operation: SetSlideTransition(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          direction:
              ctx.args['direction'] as String? ??
              slideTransitionDefaultDirection,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeSlide',
      domain: TimelineCapabilityDomain.transition,
      title: '移除滑动转场（Slide）',
      summary: '按 effectId 移除滑动转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeSlideTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveSlideTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setDipToColor',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新闪黑/闪白转场（Dip to Color）',
      summary: '在相邻两片段切点设置渐隐至纯色（默认黑色）转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setDipToColorTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
          'colorRgb': TimelineParamSchema.array(
            TimelineParamSchema.integer(min: 0, max: 255),
            minItems: 3,
            maxItems: 3,
          ),
        },
        required: const ['leftClipId', 'rightClipId', 'before', 'after'],
      ),
      compiler: (ctx) {
        final rawRgb = ctx.args['colorRgb'];
        final rgb = rawRgb == null
            ? dipToColorDefaultRgb
            : (rawRgb as List).cast<int>();
        return TimelineCompiledStep(
          operation: SetDipToColorTransition(
            ctx.args['leftClipId'] as String,
            ctx.args['rightClipId'] as String,
            _readQ(ctx.args['before']),
            _readQ(ctx.args['after']),
            colorRgb: rgb,
          ),
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeDipToColor',
      domain: TimelineCapabilityDomain.transition,
      title: '移除纯色淡入淡出转场（Dip to Color）',
      summary: '按 effectId 移除纯色转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeDipToColorTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveDipToColorTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setIrisWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新光圈擦除转场（Iris Wipe）',
      summary: '在相邻两片段切点设置圆形光圈开/合转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setIrisWipeTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
          'mode': TimelineParamSchema.enumValue(const ['open', 'close']),
        },
        required: const ['leftClipId', 'rightClipId', 'before', 'after'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetIrisWipeTransition(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          mode:
              ctx.args['mode'] as String? ?? irisWipeTransitionDefaultMode,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeIrisWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '移除光圈擦除转场（Iris Wipe）',
      summary: '按 effectId 移除光圈擦除转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeIrisWipeTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveIrisWipeTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setClockWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新时钟擦除转场（Clock Wipe）',
      summary: '在相邻两片段切点设置顺/逆时针扫描转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClockWipeTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
          'direction': TimelineParamSchema.enumValue(
            const ['clockwise', 'counterClockwise'],
          ),
        },
        required: const ['leftClipId', 'rightClipId', 'before', 'after'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetClockWipeTransition(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          direction:
              ctx.args['direction'] as String? ??
              clockWipeTransitionDefaultDirection,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeClockWipe',
      domain: TimelineCapabilityDomain.transition,
      title: '移除时钟擦除转场（Clock Wipe）',
      summary: '按 effectId 移除时钟擦除转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeClockWipeTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveClockWipeTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.setZoom',
      domain: TimelineCapabilityDomain.transition,
      title: '添加或更新缩放转场（Zoom）',
      summary: '在相邻两片段切点设置推进/拉远缩放转场',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setZoomTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'leftClipId': TimelineParamSchema.id(),
          'rightClipId': TimelineParamSchema.id(),
          'before': TimelineParamSchema.time(nonNegative: true),
          'after': TimelineParamSchema.time(nonNegative: true),
          'mode': TimelineParamSchema.enumValue(const ['zoomIn', 'zoomOut']),
        },
        required: const ['leftClipId', 'rightClipId', 'before', 'after'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetZoomTransition(
          ctx.args['leftClipId'] as String,
          ctx.args['rightClipId'] as String,
          _readQ(ctx.args['before']),
          _readQ(ctx.args['after']),
          mode: ctx.args['mode'] as String? ?? zoomTransitionDefaultMode,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.transition.removeZoom',
      domain: TimelineCapabilityDomain.transition,
      title: '移除缩放转场（Zoom）',
      summary: '按 effectId 移除缩放转场效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeZoomTransition'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveZoomTransition(ctx.args['effectId'] as String),
      ),
    ),
  );

  // =========================================================================
  // 3. Keyframes (8 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.setOpacity',
      domain: TimelineCapabilityDomain.keyframe,
      title: '设置不透明度关键帧',
      summary: '在片段局部时间点打不透明度关键帧（0.0–1.0，支持 linear/hold 插值）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setOpacityKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'value': TimelineParamSchema.number(min: 0.0, max: 1.0),
          'interpolation': TimelineParamSchema.enumValue(
            const ['linear', 'hold'],
          ),
        },
        required: const ['clipId', 'localTime', 'value'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetOpacityKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
          _readDouble(ctx.args['value']),
          interpolation: ctx.args['interpolation'] as String? ?? 'linear',
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.removeOpacity',
      domain: TimelineCapabilityDomain.keyframe,
      title: '移除不透明度关键帧',
      summary: '删除片段在指定局部时间点的不透明度关键帧',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeOpacityKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
        },
        required: const ['clipId', 'localTime'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveOpacityKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.setTransform',
      domain: TimelineCapabilityDomain.keyframe,
      title: '设置二维变换关键帧',
      summary: '在片段局部时间点打位置/缩放/旋转/锚点关键帧（对齐剪映关键帧打点）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setTransformKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'param': TimelineParamSchema.enumValue(
            identityTransform2d.keys.toList(),
          ),
          'value': TimelineParamSchema.number(),
          'interpolation': TimelineParamSchema.enumValue(
            const ['linear', 'hold'],
          ),
        },
        required: const ['clipId', 'localTime', 'param', 'value'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetTransformKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
          ctx.args['param'] as String,
          _readDouble(ctx.args['value']),
          interpolation: ctx.args['interpolation'] as String? ?? 'linear',
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.removeTransform',
      domain: TimelineCapabilityDomain.keyframe,
      title: '移除二维变换关键帧',
      summary: '删除片段在指定局部时间点的指定变换通道关键帧',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeTransformKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'param': TimelineParamSchema.enumValue(
            identityTransform2d.keys.toList(),
          ),
        },
        required: const ['clipId', 'localTime', 'param'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveTransformKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
          ctx.args['param'] as String,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.setRasterEffect',
      domain: TimelineCapabilityDomain.keyframe,
      title: '设置裁剪/基础调色关键帧',
      summary: '在片段局部时间点打 crop 或 colorBasic 效果参数关键帧',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setRasterEffectKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'effectType': TimelineParamSchema.enumValue(
            const ['crop', 'colorBasic'],
          ),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'param': TimelineParamSchema.enumValue([
            ...identityCrop.keys,
            ...identityColorBasic.keys,
          ]),
          'value': TimelineParamSchema.number(),
          'interpolation': TimelineParamSchema.enumValue(
            const ['linear', 'hold'],
          ),
        },
        required: const ['clipId', 'effectType', 'localTime', 'param', 'value'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetRasterEffectKeyframe(
          ctx.args['clipId'] as String,
          ctx.args['effectType'] as String,
          _readQ(ctx.args['localTime']),
          ctx.args['param'] as String,
          _readDouble(ctx.args['value']),
          interpolation: ctx.args['interpolation'] as String? ?? 'linear',
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.removeRasterEffect',
      domain: TimelineCapabilityDomain.keyframe,
      title: '移除裁剪/基础调色关键帧',
      summary: '删除片段在指定局部时间点的 crop 或 colorBasic 参数关键帧',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeRasterEffectKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'effectType': TimelineParamSchema.enumValue(
            const ['crop', 'colorBasic'],
          ),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'param': TimelineParamSchema.enumValue([
            ...identityCrop.keys,
            ...identityColorBasic.keys,
          ]),
        },
        required: const ['clipId', 'effectType', 'localTime', 'param'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveRasterEffectKeyframe(
          ctx.args['clipId'] as String,
          ctx.args['effectType'] as String,
          _readQ(ctx.args['localTime']),
          ctx.args['param'] as String,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.setGain',
      domain: TimelineCapabilityDomain.keyframe,
      title: '设置音频增益关键帧',
      summary: '在音频/视频片段局部时间点打音量增益（dB）关键帧（对齐剪映音量包络）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setGainKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'gainDb': TimelineParamSchema.number(),
          'interpolation': TimelineParamSchema.enumValue(
            const ['linear', 'hold'],
          ),
        },
        required: const ['clipId', 'localTime', 'gainDb'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetGainKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
          _readDouble(ctx.args['gainDb']),
          interpolation: ctx.args['interpolation'] as String? ?? 'linear',
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.keyframe.removeGain',
      domain: TimelineCapabilityDomain.keyframe,
      title: '移除音频增益关键帧',
      summary: '删除片段在指定局部时间点的音量增益关键帧',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeGainKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
        },
        required: const ['clipId', 'localTime'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveGainKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
        ),
      ),
    ),
  );

  // =========================================================================
  // 4. Effects, Crop, Color, Speed Curve, File LUT & Toggle (7 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.setCrop',
      domain: TimelineCapabilityDomain.effect,
      title: '设置片段画面裁剪',
      summary: '设置片段归一化裁剪边界（left/top/right/bottom），未传入字段保留当前值（对齐剪映裁剪面板）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipCrop'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'left': TimelineParamSchema.number(min: 0.0, max: 1.0),
          'top': TimelineParamSchema.number(min: 0.0, max: 1.0),
          'right': TimelineParamSchema.number(min: 0.0, max: 1.0),
          'bottom': TimelineParamSchema.number(min: 0.0, max: 1.0),
        },
        required: const ['clipId'],
      ),
      compiler: (ctx) {
        final clipId = ctx.args['clipId'] as String;
        final merged = _mergeClipEffectParams(
          ctx.document,
          clipId,
          'crop',
          identityCrop,
          ctx.args,
        );
        return TimelineCompiledStep(operation: SetClipCrop(clipId, merged));
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.setColorBasic',
      domain: TimelineCapabilityDomain.effect,
      title: '设置片段基础调色',
      summary: '设置片段曝光/对比度/饱和度，未传入字段保留当前值（对齐剪映调节面板）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipColorBasic'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'exposureStops': TimelineParamSchema.number(),
          'contrast': TimelineParamSchema.number(),
          'saturation': TimelineParamSchema.number(),
        },
        required: const ['clipId'],
      ),
      compiler: (ctx) {
        final clipId = ctx.args['clipId'] as String;
        final merged = _mergeClipEffectParams(
          ctx.document,
          clipId,
          'colorBasic',
          identityColorBasic,
          ctx.args,
        );
        return TimelineCompiledStep(
          operation: SetClipColorBasic(clipId, merged),
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.setSpeedCurve',
      domain: TimelineCapabilityDomain.effect,
      title: '设置片段曲线变速',
      summary: '为片段设置多点曲线变速控制点（对齐剪映曲线变速）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setSpeedCurve'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'points': TimelineParamSchema.array(
            TimelineParamSchema.object(
              properties: {
                'u': TimelineParamSchema.time(nonNegative: true),
                'rate': TimelineParamSchema.time(nonNegative: true),
              },
              required: const ['u', 'rate'],
            ),
            minItems: 2,
            maxItems: speedCurveMaxPoints,
          ),
        },
        required: const ['clipId', 'points'],
      ),
      compiler: (ctx) {
        final rawPoints = (ctx.args['points'] as List).cast<Map>();
        final points = [
          for (final p in rawPoints)
            SpeedCurvePoint(_readQ(p['u']), _readQ(p['rate'])),
        ];
        return TimelineCompiledStep(
          operation: SetSpeedCurve(ctx.args['clipId'] as String, points),
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.removeSpeedCurve',
      domain: TimelineCapabilityDomain.effect,
      title: '移除片段曲线变速',
      summary: '按 effectId 移除片段曲线变速效果并恢复匀速',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeSpeedCurve'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
        required: const ['effectId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveSpeedCurve(ctx.args['effectId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.setFileLut',
      domain: TimelineCapabilityDomain.effect,
      title: '设置序列 LUT 滤镜（.cube）',
      summary: '以内联 .cube 文本为当前主序列应用文件 LUT 调色效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setFileLut'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'cubeText': TimelineParamSchema.string(
            minLength: 1,
            maxLength: 262144,
          ),
        },
        required: const ['cubeText'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetFileLut(ctx.args['cubeText'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.removeFileLut',
      domain: TimelineCapabilityDomain.effect,
      title: '移除序列 LUT 滤镜',
      summary: '移除指定 effectId 或当前主序列的文件 LUT 效果',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeFileLut'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'effectId': TimelineParamSchema.id()},
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveFileLut(ctx.args['effectId'] as String?),
      ),
    ),
  );

  // Promoted from pendingU3 -> routed (Undo R1 U3 landed SetEffectEnabled)
  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.effect.setEnabled',
      domain: TimelineCapabilityDomain.effect,
      title: '开关片段/序列效果',
      summary: '按 effectId 启用或旁路任意已挂接效果（U3 已就绪，对齐剪映效果开关）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setEffectEnabled'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'effectId': TimelineParamSchema.id(),
          'enabled': TimelineParamSchema.boolean(),
        },
        required: const ['effectId', 'enabled'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetEffectEnabled(
          effectId: ctx.args['effectId'] as String,
          enabled: ctx.args['enabled'] as bool,
        ),
      ),
    ),
  );

  // =========================================================================
  // 5. Masks — U3 Promoted (5 capabilities)
  // =========================================================================

  // Promoted from pendingU3 -> routed (Undo R1 U3 landed SetClipMask)
  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.mask.set',
      domain: TimelineCapabilityDomain.mask,
      title: '设置片段蒙版',
      summary: '为视频片段挂接或更新遮罩蒙版（blobHash/反转/开关，U3 已就绪，对齐剪映蒙版）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipMask'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'blobHash': TimelineParamSchema.string(minLength: 1, maxLength: 128),
          'blob': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'invert': TimelineParamSchema.boolean(),
          'enabled': TimelineParamSchema.boolean(),
        },
        required: const ['clipId', 'blobHash'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetClipMask(
          ctx.args['clipId'] as String,
          blobHash: ctx.args['blobHash'] as String,
          blob: ctx.args['blob'] == null
              ? null
              : _readObjectMap(ctx.args['blob']),
          invert: ctx.args['invert'] as bool? ?? false,
          enabled: ctx.args['enabled'] as bool? ?? true,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.mask.remove',
      domain: TimelineCapabilityDomain.mask,
      title: '移除片段蒙版',
      summary: '移除视频片段的遮罩蒙版效果并清理孤立蒙版 blob 引用',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeClipMask'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'clipId': TimelineParamSchema.id()},
        required: const ['clipId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveClipMask(ctx.args['clipId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.mask.setTransform',
      domain: TimelineCapabilityDomain.mask,
      title: '设置片段蒙版变换矩阵',
      summary: '设置片段蒙版的 6 元二维仿射变换矩阵 [a, b, c, d, tx, ty]',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipMaskTransform'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'transform': TimelineParamSchema.array(
            TimelineParamSchema.number(),
            minItems: 6,
            maxItems: 6,
          ),
        },
        required: const ['clipId', 'transform'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetClipMaskTransform(
          ctx.args['clipId'] as String,
          [for (final v in ctx.args['transform'] as List) _readDouble(v)],
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.mask.setTransformKeyframe',
      domain: TimelineCapabilityDomain.mask,
      title: '设置片段蒙版变换关键帧',
      summary: '在片段局部时间点打蒙版 6 元仿射变换关键帧（对齐剪映蒙版跟踪关键帧）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setClipMaskTransformKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
          'transform': TimelineParamSchema.array(
            TimelineParamSchema.number(),
            minItems: 6,
            maxItems: 6,
          ),
          'interpolation': TimelineParamSchema.enumValue(
            const ['linear', 'hold'],
          ),
        },
        required: const ['clipId', 'localTime', 'transform'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetClipMaskTransformKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
          [for (final v in ctx.args['transform'] as List) _readDouble(v)],
          interpolation: ctx.args['interpolation'] as String? ?? 'linear',
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.mask.removeTransformKeyframe',
      domain: TimelineCapabilityDomain.mask,
      title: '移除片段蒙版变换关键帧',
      summary: '删除片段在指定局部时间点的蒙版变换关键帧',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeClipMaskTransformKeyframe'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipId': TimelineParamSchema.id(),
          'localTime': TimelineParamSchema.time(nonNegative: true),
        },
        required: const ['clipId', 'localTime'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveClipMaskTransformKeyframe(
          ctx.args['clipId'] as String,
          _readQ(ctx.args['localTime']),
        ),
      ),
    ),
  );

  // =========================================================================
  // 6. Captions — U3 Style + Motion + Explicit Source Crop (4 capabilities)
  // =========================================================================

  // Promoted from pendingU3 -> routed (Undo R1 U3 landed SetCaptionStyle)
  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.caption.setStyle',
      domain: TimelineCapabilityDomain.caption,
      title: '设置字幕样式',
      summary: '修改字幕文本样式（写入 studio.caption_style.v1，零烧录进 MP4/预览，U3 已就绪）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setCaptionStyle'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'captionId': TimelineParamSchema.id(),
          'parameters': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'enabled': TimelineParamSchema.boolean(),
        },
        required: const ['captionId', 'parameters'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetCaptionStyle(
          captionId: ctx.args['captionId'] as String,
          parameters: _readObjectMap(ctx.args['parameters']),
          enabled: ctx.args['enabled'] as bool? ?? true,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.caption.removeStyle',
      domain: TimelineCapabilityDomain.caption,
      title: '移除字幕样式',
      summary: '清除指定字幕的独立样式扩展，恢复默认样式',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['removeCaptionStyle'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'captionId': TimelineParamSchema.id()},
        required: const ['captionId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RemoveCaptionStyle(
          captionId: ctx.args['captionId'] as String,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.caption.setMotion',
      domain: TimelineCapabilityDomain.caption,
      title: '设置或清除字幕动效',
      summary: '为字幕条设置入场/出场/循环/逐字高亮动效（不传 spec 则清除动效，零烧录）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setCaptionMotion'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'captionId': TimelineParamSchema.id(),
          'spec': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
        },
        required: const ['captionId'],
      ),
      compiler: (ctx) {
        final rawSpec = ctx.args['spec'];
        return TimelineCompiledStep(
          operation: SetCaptionMotion(
            captionId: ctx.args['captionId'] as String,
            spec: rawSpec == null
                ? null
                : CaptionMotionSpec.fromJson(_readJsonMap(rawSpec)),
          ),
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.caption.explicitSourceCrop',
      domain: TimelineCapabilityDomain.caption,
      title: '显式裁切源锚定字幕区间',
      summary: '经显式确认裁切源锚定字幕区间并生成新片段与字幕，需审批凭据与 confirmed=true',
      sideEffect: TimelineSideEffect.requiresApproval,
      editOperationKinds: const ['explicitSourceCaptionCrop'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'captionId': TimelineParamSchema.id(),
          'removeStart': TimelineParamSchema.time(nonNegative: true),
          'removeDuration': TimelineParamSchema.time(nonNegative: true),
          'confirmed': TimelineParamSchema.boolean(),
        },
        required: const [
          'captionId',
          'removeStart',
          'removeDuration',
          'confirmed',
        ],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: ExplicitSourceCaptionCrop(
          captionId: ctx.args['captionId'] as String,
          removeStart: _readQ(ctx.args['removeStart']),
          removeDuration: _readQ(ctx.args['removeDuration']),
          confirmed: ctx.args['confirmed'] as bool,
        ),
      ),
    ),
  );

  // =========================================================================
  // 7. Audio Routing, Extraction, Linking & Append Asset (5 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.setBusRoutes',
      domain: TimelineCapabilityDomain.audio,
      title: '设置音频母线路由图',
      summary: '更新工程音频母线拓扑与音频轨目标母线映射（校验无环且可达 master）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setAudioBusRoutes'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'masterId': TimelineParamSchema.id(),
          'buses': TimelineParamSchema.array(
            TimelineParamSchema.object(
              properties: const {},
              additionalProperties: true,
            ),
            minItems: 1,
          ),
          'trackBusIds': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
        },
        required: const ['masterId', 'buses'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: SetAudioBusRoutes(
          masterId: ctx.args['masterId'] as String,
          buses: [
            for (final b in ctx.args['buses'] as List) _readJsonMap(b),
          ],
          trackBusIds: _readStringMap(ctx.args['trackBusIds']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.extract',
      domain: TimelineCapabilityDomain.audio,
      title: '从视频片段提取音频',
      summary: '将视频片段中的指定音轨提取到独立音频轨道并自动建立音画链接（对齐剪映提取音乐）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['extractAudioClip'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'videoClipId': TimelineParamSchema.id(),
          'audioStreamId': TimelineParamSchema.id(),
        },
        required: const ['videoClipId', 'audioStreamId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: ExtractAudioClip(
          ctx.args['videoClipId'] as String,
          ctx.args['audioStreamId'] as String,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.link',
      domain: TimelineCapabilityDomain.audio,
      title: '链接视频与音频片段',
      summary: '将视频片段与音频片段绑定为同一音画联动组',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['linkAudioVideo'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'videoClipId': TimelineParamSchema.id(),
          'audioClipId': TimelineParamSchema.id(),
        },
        required: const ['videoClipId', 'audioClipId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: LinkAudioVideo(
          ctx.args['videoClipId'] as String,
          ctx.args['audioClipId'] as String,
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.unlink',
      domain: TimelineCapabilityDomain.audio,
      title: '解除音画链接',
      summary: '按 linkGroupId 解除音画片段的同步联动关系',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['unlinkAudioVideo'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {'groupId': TimelineParamSchema.id()},
        required: const ['groupId'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: UnlinkAudioVideo(ctx.args['groupId'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.audio.appendAsset',
      domain: TimelineCapabilityDomain.audio,
      title: '追加音频素材到音轨',
      summary: '将完整音频资产（asset/blob/rights）追加到目标音频轨末尾',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['appendAudioAsset'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'asset': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'blob': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'rights': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'targetTrackId': TimelineParamSchema.id(),
          'newClipId': TimelineParamSchema.id(),
        },
        required: const ['asset', 'blob', 'rights', 'targetTrackId'],
      ),
      compiler: (ctx) {
        final newClipId =
            (ctx.args['newClipId'] as String?) ?? ctx.allocateId();
        return TimelineCompiledStep(
          operation: AppendAudioAsset(
            asset: _readJsonMap(ctx.args['asset']),
            blob: _readJsonMap(ctx.args['blob']),
            rights: _readJsonMap(ctx.args['rights']),
            clipId: newClipId,
            targetTrackId: ctx.args['targetTrackId'] as String,
          ),
          outputs: {'clipId': newClipId},
        );
      },
    ),
  );

  // =========================================================================
  // 8. Nesting / Compound Clips (3 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.nest.makeCompound',
      domain: TimelineCapabilityDomain.nest,
      title: '新建复合片段（嵌套序列）',
      summary: '将所选片段打包为新的嵌套子序列并用复合片段替换（对齐剪映新建复合片段）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['makeCompound'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
            minItems: 1,
          ),
          'newSequenceId': TimelineParamSchema.id(),
          'name': TimelineParamSchema.string(minLength: 1, maxLength: 256),
        },
        required: const ['clipIds', 'name'],
      ),
      compiler: (ctx) {
        final newSeqId =
            (ctx.args['newSequenceId'] as String?) ?? ctx.allocateId();
        return TimelineCompiledStep(
          operation: MakeCompound(
            _readStringList(ctx.args['clipIds']),
            newSeqId,
            ctx.args['name'] as String,
          ),
          outputs: {'newSequenceId': newSeqId},
        );
      },
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.nest.upgrade',
      domain: TimelineCapabilityDomain.nest,
      title: '升级复合片段子序列版本',
      summary: '按 fit/trim/ripple 策略将主序列中的复合片段升级到新子序列版本',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['upgradeNest'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'clipIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
            minItems: 1,
          ),
          'fromVersion': TimelineParamSchema.string(
            minLength: 1,
            maxLength: 32,
          ),
          'toVersion': TimelineParamSchema.string(minLength: 1, maxLength: 32),
          'lengthPolicy': TimelineParamSchema.enumValue(
            const ['fit', 'trim', 'ripple'],
          ),
          'rippleTrackIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
          ),
        },
        required: const [
          'clipIds',
          'fromVersion',
          'toVersion',
          'lengthPolicy',
        ],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: UpgradeNest(
          _readStringList(ctx.args['clipIds']),
          ctx.args['fromVersion'] as String,
          ctx.args['toVersion'] as String,
          lengthPolicy: ctx.args['lengthPolicy'] as String,
          rippleTrackIds: _readStringList(ctx.args['rippleTrackIds']),
        ),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.nest.commitWriteback',
      domain: TimelineCapabilityDomain.nest,
      title: '提交嵌套子序列写回',
      summary: '将嵌套子序列内编辑沿进入路径原子写回父序列并按各层策略同步时长',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['commitNestedWriteback'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'entryPath': TimelineParamSchema.array(
            TimelineParamSchema.object(
              properties: {
                'nestClipId': TimelineParamSchema.id(),
                'pinnedVersion': TimelineParamSchema.string(
                  minLength: 1,
                  maxLength: 32,
                ),
              },
              required: const ['nestClipId', 'pinnedVersion'],
            ),
            minItems: 1,
          ),
          'editedChildSequence': TimelineParamSchema.object(
            properties: const {},
            additionalProperties: true,
          ),
          'layerPolicies': TimelineParamSchema.array(
            TimelineParamSchema.object(
              properties: {
                'nestClipId': TimelineParamSchema.id(),
                'lengthPolicy': TimelineParamSchema.enumValue(
                  const ['fit', 'trim', 'ripple'],
                ),
              },
              required: const ['nestClipId'],
            ),
          ),
          'rippleTrackIds': TimelineParamSchema.array(
            TimelineParamSchema.id(),
          ),
        },
        required: const [
          'entryPath',
          'editedChildSequence',
          'layerPolicies',
        ],
      ),
      compiler: (ctx) {
        final entryPath = [
          for (final raw in (ctx.args['entryPath'] as List).cast<Map>())
            NestPathStep(
              nestClipId: raw['nestClipId'] as String,
              pinnedVersion: raw['pinnedVersion'] as String,
            ),
        ];
        final layerPolicies = [
          for (final raw in (ctx.args['layerPolicies'] as List).cast<Map>())
            NestLayerPolicy(
              nestClipId: raw['nestClipId'] as String,
              lengthPolicy: raw['lengthPolicy'] as String?,
            ),
        ];
        return TimelineCompiledStep(
          operation: CommitNestedWriteback(
            entryPath: entryPath,
            editedChildSequence: _readJsonMap(ctx.args['editedChildSequence']),
            layerPolicies: layerPolicies,
            rippleTrackIds: _readStringList(ctx.args['rippleTrackIds']),
          ),
        );
      },
    ),
  );

  // =========================================================================
  // 9. Project & Sequence (2 capabilities)
  // =========================================================================

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.project.rename',
      domain: TimelineCapabilityDomain.project,
      title: '重命名工程',
      summary: '修改当前工程标题（不更改工程 ID 或 revision 守卫规则）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['renameProject'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'title': TimelineParamSchema.string(minLength: 1, maxLength: 256),
        },
        required: const ['title'],
      ),
      compiler: (ctx) => TimelineCompiledStep(
        operation: RenameProject(ctx.args['title'] as String),
      ),
    ),
  );

  catalog.register(
    TimelineCapabilityDescriptor(
      capabilityId: 'timeline.project.setBackgroundRgba',
      domain: TimelineCapabilityDomain.project,
      title: '设置序列画布背景色（RGBA）',
      summary: '设置指定序列的 RGBA 背景色（4 元列表，默认主序列；对齐剪映画布背景）',
      sideEffect: TimelineSideEffect.reversibleEdit,
      editOperationKinds: const ['setSequenceBackgroundRgba'],
      supportStatus: TimelineSupportStatus.routed,
      paramsSchema: TimelineParamSchema.object(
        properties: {
          'sequenceId': TimelineParamSchema.id(),
          'rgba': TimelineParamSchema.array(
            TimelineParamSchema.number(min: 0, max: 255),
            minItems: 4,
            maxItems: 4,
          ),
        },
        required: const ['rgba'],
      ),
      compiler: (ctx) {
        final seqId =
            (ctx.args['sequenceId'] as String?) ??
            ctx.document.toJson()['rootSequenceId'] as String;
        final rgba = [
          for (final v in ctx.args['rgba'] as List) v as num,
        ];
        return TimelineCompiledStep(
          operation: SetSequenceBackgroundRgba(seqId, rgba),
        );
      },
    ),
  );
}

Map<String, double> _mergeClipEffectParams(
  ProjectDocument doc,
  String clipId,
  String effectType,
  Map<String, double> defaults,
  Map<String, Object?> args,
) {
  final merged = Map<String, double>.from(defaults);
  final docJson = doc.toJson();
  for (final raw in (docJson['effects'] as List).cast<Map>()) {
    final owner = raw['owner'] as Map?;
    if (raw['type'] == effectType &&
        owner != null &&
        owner['kind'] == 'clip' &&
        owner['id'] == clipId) {
      final params = raw['parameters'] as Map?;
      if (params != null) {
        for (final key in defaults.keys) {
          final v = params[key];
          if (v is num) merged[key] = v.toDouble();
        }
      }
      break;
    }
  }
  for (final key in defaults.keys) {
    final v = args[key];
    if (v is num) merged[key] = v.toDouble();
  }
  return merged;
}
