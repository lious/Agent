/// Inline Agent timeline plan approval diff & structured error card (Slice M1).
///
/// Aligns with CapCut/剪映 inline editing-bay aesthetics:
/// - Exclusively uses [EditingBayTokens] (zero hardcoded colors).
/// - All interactive controls meet >= 48x48dp touch targets.
/// - Zero modal dialogs; all previews, approval
///   diffs, structured errors, and `REVISION_CONFLICT` recovery stay inline.
/// - Pure Flutter/Dart Web-safe (`package:material_ui/material_ui.dart` only).
library;

import 'package:material_ui/material_ui.dart';
import 'agent_approval_diff_card_i18n.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'professional_nle_adapter.dart';
import 'workbench_session.dart';
import 'workbench_editing_bay_theme.dart';

/// Deterministic `MM:SS.cc` formatter for non-negative rational seconds [Q].
String formatRationalTimecode(Q value) {
  final absNum = value.n.abs();
  final den = value.d;
  final totalCentiseconds =
      ((absNum * BigInt.from(100) + (den ~/ BigInt.two)) ~/ den).toInt();
  final minutes = totalCentiseconds ~/ 6000;
  final seconds = (totalCentiseconds % 6000) ~/ 100;
  final centis = totalCentiseconds % 100;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  final cc = centis.toString().padLeft(2, '0');
  return '$mm:$ss.$cc';
}

/// Signed duration delta formatter (`+MM:SS.cc`, `-MM:SS.cc`, or `00:00.00`).
String formatRationalDelta(Q delta) {
  if (delta.n == BigInt.zero) return '00:00.00';
  final sign = delta.n.isNegative ? '-' : '+';
  return '$sign${formatRationalTimecode(delta)}';
}

/// Four-state capability classification shown by `timeline.query.capabilities`.
enum AgentCapabilityDisplayState {
  conversationWired('已接对话'),
  catalogOnly('仅目录注册'),
  exempt('豁免'),
  closed('关闭');

  const AgentCapabilityDisplayState(this.label);
  final String label;
}

const Set<String> _agentClosedCapabilityIds = {
  'timeline.caption.explicitSourceCrop',
};

const Set<String> _agentCatalogOnlyCapabilityIds = <String>{};

/// Fixed inline user rights attestation statement for `timeline.audio.appendAsset`.
const String agentAudioAppendRightsAttestationStatement =
    '我确认有权在本工程中编辑并导出该音频';

/// Web media probe placeholder duration (1 second) that must never be written
/// into project documents as a verified audio duration.
const int agentWebPlaceholderDurationUs = 1000000;


/// Detects supported audio MIME and codec strictly from file magic bytes.
/// Never relies on filename extensions; returns null when unrecognized.
({String mime, String codec})? detectAgentAudioSignature(Uint8List bytes) {
  if (bytes.length >= 12 &&
      bytes[0] == 0x52 &&
      bytes[1] == 0x49 &&
      bytes[2] == 0x46 &&
      bytes[3] == 0x46 &&
      bytes[8] == 0x57 &&
      bytes[9] == 0x41 &&
      bytes[10] == 0x56 &&
      bytes[11] == 0x45) {
    return (mime: 'audio/wav', codec: 'pcm_s16le');
  }
  if (bytes.length >= 3 &&
      bytes[0] == 0x49 &&
      bytes[1] == 0x44 &&
      bytes[2] == 0x33) {
    return (mime: 'audio/mpeg', codec: 'mp3');
  }
  if (bytes.length >= 2 &&
      bytes[0] == 0xFF &&
      (bytes[1] & 0xE0) == 0xE0 &&
      (bytes[1] & 0x06) != 0x00) {
    return (mime: 'audio/mpeg', codec: 'mp3');
  }
  if (bytes.length >= 12 &&
      bytes[4] == 0x66 &&
      bytes[5] == 0x74 &&
      bytes[6] == 0x79 &&
      bytes[7] == 0x70) {
    final boxSize = (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
    final limit = boxSize >= 12 && boxSize <= bytes.length ? boxSize : bytes.length;
    bool isM4aAt(int off) =>
        off + 4 <= limit &&
        bytes[off] == 0x4D &&
        bytes[off + 1] == 0x34 &&
        bytes[off + 2] == 0x41 &&
        bytes[off + 3] == 0x20;
    if (isM4aAt(8)) {
      return (mime: 'audio/mp4', codec: 'aac');
    }
    for (var off = 16; off + 4 <= limit; off += 4) {
      if (isM4aAt(off)) {
        return (mime: 'audio/mp4', codec: 'aac');
      }
    }
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x4F &&
      bytes[1] == 0x67 &&
      bytes[2] == 0x67 &&
      bytes[3] == 0x53) {
    final header = agentLatin1Decode(bytes.sublist(0, bytes.length < 64 ? bytes.length : 64));
    if (header.contains('OpusHead')) {
      return (mime: 'audio/ogg', codec: 'opus');
    }
    if (header.contains('vorbis')) {
      return (mime: 'audio/ogg', codec: 'vorbis');
    }
    return (mime: 'audio/ogg', codec: 'vorbis');
  }
  if (bytes.length >= 4 &&
      bytes[0] == 0x66 &&
      bytes[1] == 0x4C &&
      bytes[2] == 0x61 &&
      bytes[3] == 0x43) {
    return (mime: 'audio/flac', codec: 'flac');
  }
  return null;
}

/// Read-only snapshot of a single layer in `nestedEntryStack` (Step 4C).
final class AgentNestedLayerSnapshot {
  const AgentNestedLayerSnapshot({
    required this.nestClipId,
    required this.pinnedVersion,
    required this.sequenceId,
    this.lengthPolicy,
  });

  final String nestClipId;
  final String pinnedVersion;
  final String sequenceId;
  final String? lengthPolicy;
}

/// Read-only snapshot of the real `nestedEntryStack` and child working copy.
final class AgentNestedHostState {
  AgentNestedHostState({
    required this.draftId,
    required List<AgentNestedLayerSnapshot> layers,
    required this.durationChanged,
    required Map<String, dynamic> editedChildSequence,
    required this.contentHash,
  }) : layers = List.unmodifiable(layers),
       editedChildSequence = Map.unmodifiable(
         agentJsonDecode(agentJsonEncode(editedChildSequence)) as Map<String, dynamic>,
       );

  final String? draftId;
  final List<AgentNestedLayerSnapshot> layers;
  final bool durationChanged;
  final Map<String, dynamic> editedChildSequence;
  final String contentHash;
}

/// Builds a read-only [AgentNestedHostState] ONLY from the real
/// `session.professional.nestedEntryStack` and `nestedChildWorkingCopy`.
/// Never falls back to the first compound clip.
AgentNestedHostState? buildAgentNestedHostState(
  DesktopWorkbenchSession session,
) {
  final stack = session.professional.nestedEntryStack;
  final child = session.professional.nestedChildWorkingCopy;
  if (stack.isEmpty || child == null) return null;
  final changed =
      '${child['duration']}' != session.professional.nestedChildOriginalDuration;
  final deepCopy =
      agentJsonDecode(agentJsonEncode(child)) as Map<String, dynamic>;
  return AgentNestedHostState(
    draftId: session.boundDraftId,
    layers: [
      for (final f in stack)
        AgentNestedLayerSnapshot(
          nestClipId: f.nestClipId,
          pinnedVersion: f.pinnedVersion,
          sequenceId: f.sequenceId,
          lengthPolicy: f.defaultLengthPolicy,
        ),
    ],
    durationChanged: changed,
    editedChildSequence: deepCopy,
    contentHash: contentHash(deepCopy),
  );
}

/// Read-only host context supplied by the workbench shell (never constructed
/// from prompt text).
final class AgentWorkbenchHostContext {
  const AgentWorkbenchHostContext({
    required this.draftId,
    required this.usesWorkbenchPort,
    this.clipboard,
    this.nestedState,
    this.projectGeneration = 0,
    this.mediaBinEntries = const [],
    this.mediaBytesByBinId = const {},
    this.originalMediaByteReader,
    this.audioRightsAttested = false,
    this.isWebOrigin = false,
    this.hasActivePanelSession = false,
  });

  final String? draftId;
  final bool usesWorkbenchPort;
  final WorkbenchSessionClipboard? clipboard;
  final AgentNestedHostState? nestedState;
  final int projectGeneration;
  final List<MediaBinEntry> mediaBinEntries;
  final Map<String, Uint8List> mediaBytesByBinId;
  final AgentOriginalMediaByteReader? originalMediaByteReader;
  final bool audioRightsAttested;
  final bool isWebOrigin;
  final bool hasActivePanelSession;

  AgentWorkbenchHostContext copyWith({
    Map<String, Uint8List>? mediaBytesByBinId,
    bool? audioRightsAttested,
  }) => AgentWorkbenchHostContext(
    draftId: draftId,
    usesWorkbenchPort: usesWorkbenchPort,
    clipboard: clipboard,
    nestedState: nestedState,
    projectGeneration: projectGeneration,
    mediaBinEntries: mediaBinEntries,
    mediaBytesByBinId: mediaBytesByBinId ?? this.mediaBytesByBinId,
    originalMediaByteReader: originalMediaByteReader,
    audioRightsAttested: audioRightsAttested ?? this.audioRightsAttested,
    isWebOrigin: isWebOrigin,
    hasActivePanelSession: hasActivePanelSession,
  );
}

/// Approval-binding snapshot captured at preview time for
/// `timeline.audio.appendAsset`.
final class AgentAudioAppendApprovalBinding {
  const AgentAudioAppendApprovalBinding({
    required this.draftId,
    required this.projectGeneration,
    required this.mediaBinId,
    required this.sourceHash,
    required this.byteLength,
    required this.mime,
    required this.targetTrackId,
    required this.appendStart,
    required this.rightsAttested,
    required this.expectedRevision,
  });

  final String? draftId;
  final int projectGeneration;
  final String mediaBinId;
  final String sourceHash;
  final int byteLength;
  final String mime;
  final String targetTrackId;
  final Q appendStart;
  final bool rightsAttested;
  final BigInt expectedRevision;
}

/// Approval-binding snapshot captured at preview time for `timeline.clip.paste`.
final class AgentPasteApprovalBinding {
  const AgentPasteApprovalBinding({
    required this.draftId,
    required this.copySequence,
    required this.clipboardHash,
    required this.mode,
  });

  final String? draftId;
  final int copySequence;
  final String clipboardHash;
  final String mode;
}

/// Approval-binding snapshot captured at preview time for
/// `timeline.nest.commitWriteback`.
final class AgentNestedApprovalBinding {
  AgentNestedApprovalBinding({
    required this.draftId,
    required List<({String nestClipId, String pinnedVersion})> entryPath,
    required this.contentHash,
    this.lengthPolicy,
    List<String?>? layerLengthPolicies,
    this.durationChanged,
  }) : entryPath = List.unmodifiable(entryPath),
       layerLengthPolicies = layerLengthPolicies == null
           ? null
           : List.unmodifiable(layerLengthPolicies);

  factory AgentNestedApprovalBinding.fromState(AgentNestedHostState state) =>
      AgentNestedApprovalBinding(
        draftId: state.draftId,
        entryPath: [
          for (final l in state.layers)
            (nestClipId: l.nestClipId, pinnedVersion: l.pinnedVersion),
        ],
        contentHash: state.contentHash,
        lengthPolicy: state.layers.isNotEmpty
            ? state.layers.last.lengthPolicy
            : null,
        layerLengthPolicies: [for (final l in state.layers) l.lengthPolicy],
        durationChanged: state.durationChanged,
      );

  final String? draftId;
  final List<({String nestClipId, String pinnedVersion})> entryPath;
  final String contentHash;
  final String? lengthPolicy;
  final List<String?>? layerLengthPolicies;
  final bool? durationChanged;
}

/// True when [plan] is a single-step nested writeback whose active workbench
/// frame selected the adapter-only `extend` length policy with changed duration.
bool isNestedExtendWritebackPlan(
  TimelineEditPlan plan,
  AgentWorkbenchHostContext? hostContext,
) {
  if (plan.steps.length != 1 ||
      plan.steps.single.capabilityId != 'timeline.nest.commitWriteback') {
    return false;
  }
  final nested = hostContext?.nestedState;
  return nested != null &&
      nested.durationChanged &&
      nested.layers.isNotEmpty &&
      nested.layers.last.lengthPolicy == 'extend';
}

/// Verifies host-side approval preconditions right before calling
/// `harness.applyTimelinePlan`. Returns null when valid, or an error string
/// (prefixed with a stable error code) when rejected.
String? verifyAgentPlanHostApproval({
  required TimelineEditPlan plan,
  required AgentWorkbenchHostContext? hostContext,
  AgentPasteApprovalBinding? pasteBinding,
  AgentNestedApprovalBinding? nestedBinding,
  AgentAudioAppendApprovalBinding? audioAppendBinding,
}) {
  final pasteSteps = plan.steps
      .where((s) => s.capabilityId == 'timeline.clip.paste')
      .toList();
  if (pasteSteps.isNotEmpty) {
    if (hostContext == null || !hostContext.usesWorkbenchPort) {
      return 'WORKBENCH_PORT_REQUIRED: 外部端口不支持会话剪贴板粘贴';
    }
    final clip = hostContext.clipboard;
    if (clip == null || clip.draftId != hostContext.draftId) {
      return 'CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程';
    }
    if (pasteBinding != null) {
      if (hostContext.draftId != pasteBinding.draftId ||
          clip.copySequence != pasteBinding.copySequence ||
          clip.payload.hash != pasteBinding.clipboardHash) {
        return 'CLIPBOARD_DRIFT: 审批前剪贴板内容、序号或所属工程已变化，请重新预览';
      }
    }
    for (final step in pasteSteps) {
      final rawPayload = step.args['payload'];
      if (rawPayload is! Map || rawPayload['hash'] != clip.payload.hash) {
        return 'CLIPBOARD_DRIFT: 粘贴载荷与当前会话剪贴板不一致';
      }
    }
  }

  final nestSteps = plan.steps
      .where((s) => s.capabilityId == 'timeline.nest.commitWriteback')
      .toList();
  if (nestSteps.isNotEmpty) {
    if (hostContext == null || !hostContext.usesWorkbenchPort) {
      return 'WORKBENCH_PORT_REQUIRED: 外部端口不支持嵌套写回';
    }
    final nested = hostContext.nestedState;
    if (nested == null ||
        nested.layers.isEmpty ||
        nested.draftId != hostContext.draftId) {
      return 'NOT_IN_NESTED_SEQUENCE: 当前未进入嵌套子序列';
    }
    if (nestedBinding == null) {
      return 'NESTED_STATE_DRIFT: 缺少嵌套写回预览绑定快照，请重新预览';
    }
    {
      if (hostContext.draftId != nestedBinding.draftId ||
          nested.contentHash != nestedBinding.contentHash ||
          nested.layers.length != nestedBinding.entryPath.length) {
        return 'NESTED_STATE_DRIFT: 审批前嵌套子序列状态或工作副本已变化，请重新预览';
      }
      if (nestedBinding.durationChanged != null &&
          nested.durationChanged != nestedBinding.durationChanged) {
        return 'NESTED_STATE_DRIFT: 审批前嵌套子序列时长变化状态已改变，请重新预览';
      }
      if (nested.layers.last.lengthPolicy != nestedBinding.lengthPolicy) {
        return 'NESTED_STATE_DRIFT: 审批前嵌套时长策略已变化，请重新预览';
      }
      final boundLayerPolicies = nestedBinding.layerLengthPolicies;
      if (boundLayerPolicies != null) {
        if (boundLayerPolicies.length != nested.layers.length) {
          return 'NESTED_STATE_DRIFT: 审批前嵌套各层时长策略已变化，请重新预览';
        }
        for (var i = 0; i < nested.layers.length; i++) {
          if (nested.layers[i].lengthPolicy != boundLayerPolicies[i]) {
            return 'NESTED_STATE_DRIFT: 审批前嵌套各层时长策略已变化，请重新预览';
          }
        }
      }
      for (var i = 0; i < nested.layers.length; i++) {
        final cur = nested.layers[i];
        final bound = nestedBinding.entryPath[i];
        if (cur.nestClipId != bound.nestClipId ||
            cur.pinnedVersion != bound.pinnedVersion) {
          return 'NESTED_STATE_DRIFT: 审批前嵌套路径或 pinnedVersion 已变化，请重新预览';
        }
      }
    }
  }

  final audioSteps = plan.steps
      .where((s) => s.capabilityId == 'timeline.audio.appendAsset')
      .toList();
  if (audioSteps.isNotEmpty) {
    if (hostContext == null || !hostContext.usesWorkbenchPort) {
      return 'WORKBENCH_PORT_REQUIRED: 外部端口不支持追加素材箱音频资产';
    }
    if (hostContext.hasActivePanelSession) {
      return 'PANEL_SESSION_ACTIVE: 工作台面板会话正在编辑中，请先应用或取消面板';
    }
    if (hostContext.nestedState != null &&
        hostContext.nestedState!.layers.isNotEmpty) {
      return 'NESTED_SEQUENCE_ACTIVE: 当前处于嵌套子序列编辑中，不能追加音频资产';
    }
    if (audioAppendBinding == null) {
      return 'AUDIO_APPROVAL_DRIFT: 缺少追加音频预览绑定快照，请重新预览';
    }
    if (!hostContext.audioRightsAttested || !audioAppendBinding.rightsAttested) {
      return 'AUDIO_RIGHTS_UNATTESTED: 请先在页内勾选确认有权在本工程中编辑并导出该音频';
    }
    if (hostContext.draftId != audioAppendBinding.draftId ||
        hostContext.projectGeneration != audioAppendBinding.projectGeneration ||
        plan.expectedRevision != audioAppendBinding.expectedRevision) {
      return 'AUDIO_APPROVAL_DRIFT: 审批前草稿、工程代次或修订号已变化，请重新预览';
    }
    final matching = hostContext.mediaBinEntries
        .where((e) => e.id == audioAppendBinding.mediaBinId)
        .toList();
    if (matching.length != 1) {
      return 'AUDIO_APPROVAL_DRIFT: 审批前素材箱条目已不存在，请重新预览';
    }
    final entry = matching.single;
    if (entry.type != MediaBinType.audio ||
        entry.offline ||
        entry.source.sourceHash != audioAppendBinding.sourceHash) {
      return 'AUDIO_APPROVAL_DRIFT: 审批前素材状态或哈希已变化，请重新预览';
    }
    final rawBytes = hostContext.mediaBytesByBinId[entry.id];
    if (rawBytes != null) {
      if (rawBytes.isEmpty) {
        return 'AUDIO_BYTES_UNAVAILABLE: 应用前音频字节为空，请重新预览';
      }
      if (rawBytes.length != audioAppendBinding.byteLength ||
          agentAudioBytesSha256Hex(rawBytes) != audioAppendBinding.sourceHash) {
        return 'AUDIO_BYTES_HASH_MISMATCH: 应用前重算字节哈希或长度与预览不一致，请重新预览';
      }
      final sig = detectAgentAudioSignature(rawBytes);
      if (sig == null || sig.mime != audioAppendBinding.mime) {
        return 'AUDIO_MIME_UNRECOGNIZED: 应用前音频文件签名与预览不一致，请重新预览';
      }
    }
    for (final step in audioSteps) {
      if (step.args['targetTrackId'] != audioAppendBinding.targetTrackId) {
        return 'AUDIO_APPROVAL_DRIFT: 审批前目标音轨已变化，请重新预览';
      }
      final rawBlob = step.args['blob'];
      if (rawBlob is! Map ||
          rawBlob['hash'] != 'sha256:${audioAppendBinding.sourceHash}' ||
          rawBlob['bytes'] != '${audioAppendBinding.byteLength}' ||
          rawBlob['mime'] != audioAppendBinding.mime) {
        return 'AUDIO_APPROVAL_DRIFT: 音频 blob 载荷与预览绑定不一致，请重新预览';
      }
      final rawRights = step.args['rights'];
      if (rawRights is! Map ||
          rawRights['kind'] != 'userAttestation' ||
          rawRights['verified'] != false) {
        return 'AUDIO_RIGHTS_UNATTESTED: 版权记录必须为用户确认且 verified=false';
      }
      final uses = rawRights['allowedUses'];
      if (uses is! List || !uses.contains('edit') || !uses.contains('export')) {
        return 'AUDIO_RIGHTS_UNATTESTED: 请先确认编辑与导出授权后再应用';
      }
    }
  }
  return null;
}

/// Re-reads real audio bytes via [AgentWorkbenchHostContext.originalMediaByteReader]
/// right before apply, recomputes SHA-256, and verifies all host approval bindings.
Future<String?> verifyAgentAudioAppendHostApproval({
  required TimelineEditPlan plan,
  required AgentWorkbenchHostContext? hostContext,
  required AgentAudioAppendApprovalBinding? audioAppendBinding,
}) async {
  final preErr = verifyAgentPlanHostApproval(
    plan: plan,
    hostContext: hostContext,
    audioAppendBinding: audioAppendBinding,
  );
  if (preErr != null) return preErr;
  if (hostContext == null || audioAppendBinding == null) return null;
  final entry = hostContext.mediaBinEntries
      .firstWhere((e) => e.id == audioAppendBinding.mediaBinId);
  final reader = hostContext.originalMediaByteReader;
  Uint8List? freshBytes;
  if (reader != null) {
    freshBytes = await reader(
      draftId: hostContext.draftId ?? '',
      mediaBinId: entry.id,
      sourceHash: entry.source.sourceHash,
      uri: entry.source.uri,
    );
  } else {
    freshBytes = hostContext.mediaBytesByBinId[entry.id];
  }
  if (freshBytes == null || freshBytes.isEmpty) {
    return 'AUDIO_BYTES_UNAVAILABLE: 应用前无法重新读取音频真实字节，请重新预览';
  }
  final refreshedCtx = hostContext.copyWith(
    mediaBytesByBinId: {...hostContext.mediaBytesByBinId, entry.id: freshBytes},
  );
  return verifyAgentPlanHostApproval(
    plan: plan,
    hostContext: refreshedCtx,
    audioAppendBinding: audioAppendBinding,
  );
}

/// Returns a copy of [plan] with `rights.allowedUses` updated according to
/// inline user rights attestation.
TimelineEditPlan applyRightsAttestationToAudioAppendPlan(
  TimelineEditPlan plan, {
  required bool attested,
}) {
  return TimelineEditPlan(
    planId: plan.planId,
    expectedRevision: plan.expectedRevision,
    mode: plan.mode,
    label: plan.label,
    steps: [
      for (final step in plan.steps)
        if (step.capabilityId == 'timeline.audio.appendAsset')
          TimelinePlanStep(
            stepId: step.stepId,
            capabilityId: step.capabilityId,
            args: {
              ...step.args,
              'rights': {
                ...Map<String, dynamic>.from(step.args['rights'] as Map),
                'allowedUses': attested ? const ['edit', 'export'] : const <String>[],
              },
            },
          )
        else
          step,
    ],
  );
}

List<MediaBinEntry> _matchAudioAppendCandidates(
  String prompt,
  List<MediaBinEntry> entries,
) {
  final lower = prompt.toLowerCase();
  final nameMatches = <MediaBinEntry>[];
  for (final e in entries) {
    final nameLower = e.name.toLowerCase();
    if (nameLower.isNotEmpty && lower.contains(nameLower)) {
      nameMatches.add(e);
    }
  }
  if (nameMatches.isNotEmpty) return nameMatches;
  final promptWithoutTrackTarget = lower
      .replaceAll(RegExp(r'(?:到|to)\s+\S+'), ' ');
  final idMatches = <MediaBinEntry>[];
  for (final e in entries) {
    final idLower = e.id.toLowerCase();
    if (idLower.isNotEmpty &&
        RegExp('(^|[^a-z0-9_\\-])${RegExp.escape(idLower)}(\$|[^a-z0-9_\\-])')
            .hasMatch(promptWithoutTrackTarget)) {
      idMatches.add(e);
    }
  }
  if (idMatches.isNotEmpty) return idMatches;
  // Also check if prompt contains a shared stem that matches multiple entries
  // (e.g. '追加音频素材 配乐 到 ...').
  final cleaned = prompt
      .replaceAll(RegExp(r'追加音频素材|append audio asset|timeline\.audio\.appendasset', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'到\s*\S+'), ' ')
      .trim()
      .toLowerCase();
  if (cleaned.isNotEmpty) {
    final tokens = cleaned.split(RegExp(r'[\s,，、]+')).where((t) => t.length >= 2).toList();
    if (tokens.isNotEmpty) {
      final partial = <MediaBinEntry>[];
      for (final e in entries) {
        final nameLower = e.name.toLowerCase();
        final idLower = e.id.toLowerCase();
        if (tokens.any((t) => nameLower.contains(t) || idLower.contains(t))) {
          partial.add(e);
        }
      }
      if (partial.isNotEmpty) return partial;
    }
  }
  return const [];
}

Q _computeAudioTrackTail(ProjectDocument document, String trackId) {
  final tracks = (document.toJson()['sequences'][0]['tracks'] as List).cast<Map>();
  final track = tracks.where((t) => t['id'] == trackId).firstOrNull;
  if (track == null) return Q.of(0);
  var tail = Q.of(0);
  for (final item in (track['items'] as List).cast<Map>()) {
    final range = item['timelineRange'] as Map?;
    if (range == null) continue;
    final end = Q.fromJson(range['start']) + Q.fromJson(range['duration']);
    if (end > tail) tail = end;
  }
  return tail;
}

/// Reads real bytes from [AgentWorkbenchHostContext.originalMediaByteReader]
/// when available, builds the `timeline.audio.appendAsset` plan, and captures
/// the preview-time [AgentAudioAppendApprovalBinding].
Future<({TimelineEditPlan plan, AgentAudioAppendApprovalBinding? binding})>
prepareAgentAudioAppendPlan({
  required String prompt,
  required ProjectDocument document,
  int sequence = 1,
  Q? playhead,
  List<String>? selectedClipIds,
  required AgentWorkbenchHostContext hostContext,
}) async {
  var effectiveCtx = hostContext;
  final candidates = _matchAudioAppendCandidates(prompt, hostContext.mediaBinEntries);
  if (candidates.length == 1) {
    final entry = candidates.single;
    if (!hostContext.mediaBytesByBinId.containsKey(entry.id) &&
        hostContext.originalMediaByteReader != null) {
      final bytes = await hostContext.originalMediaByteReader!(
        draftId: hostContext.draftId ?? '',
        mediaBinId: entry.id,
        sourceHash: entry.source.sourceHash,
        uri: entry.source.uri,
      );
      if (bytes != null) {
        effectiveCtx = hostContext.copyWith(
          mediaBytesByBinId: {...hostContext.mediaBytesByBinId, entry.id: bytes},
        );
      }
    }
  }
  final plan = buildAgentTimelinePlanFromIntent(
    prompt: prompt,
    document: document,
    sequence: sequence,
    playhead: playhead,
    selectedClipIds: selectedClipIds,
    hostContext: effectiveCtx,
  );
  final audioStep = plan.steps
      .where((s) => s.capabilityId == 'timeline.audio.appendAsset')
      .firstOrNull;
  if (audioStep == null || candidates.length != 1) {
    return (plan: plan, binding: null);
  }
  final entry = candidates.single;
  final targetTrackId = audioStep.args['targetTrackId'] as String;
  final blob = audioStep.args['blob'] as Map<String, dynamic>;
  final binding = AgentAudioAppendApprovalBinding(
    draftId: effectiveCtx.draftId,
    projectGeneration: effectiveCtx.projectGeneration,
    mediaBinId: entry.id,
    sourceHash: entry.source.sourceHash,
    byteLength: int.parse(blob['bytes'] as String),
    mime: blob['mime'] as String,
    targetTrackId: targetTrackId,
    appendStart: _computeAudioTrackTail(document, targetTrackId),
    rightsAttested: effectiveCtx.audioRightsAttested,
    expectedRevision: plan.expectedRevision,
  );
  return (plan: plan, binding: binding);
}

/// Classifies a capability descriptor map from `timeline.query.capabilities`
/// into one of the four R7/R3 display states.
AgentCapabilityDisplayState classifyAgentTimelineCapability(
  Map<String, Object?> capability,
) {
  final id = capability['capabilityId'] as String? ?? '';
  final status = capability['supportStatus'] as String? ?? '';
  if (_agentClosedCapabilityIds.contains(id)) {
    return AgentCapabilityDisplayState.closed;
  }
  if (status == TimelineSupportStatus.exempt.name) {
    return AgentCapabilityDisplayState.exempt;
  }
  if (_agentCatalogOnlyCapabilityIds.contains(id)) {
    return AgentCapabilityDisplayState.catalogOnly;
  }
  if (status == TimelineSupportStatus.routed.name) {
    return AgentCapabilityDisplayState.conversationWired;
  }
  return AgentCapabilityDisplayState.catalogOnly;
}

/// Returns true iff [plan] is non-empty and every step has `readOnly` side
/// effect in [catalog] (defaulting to [TimelineCapabilityCatalog.defaults]).
bool isReadOnlyTimelinePlan(
  TimelineEditPlan plan, {
  TimelineCapabilityCatalog? catalog,
}) {
  if (plan.steps.isEmpty) return false;
  final cat = catalog ?? TimelineCapabilityCatalog.defaults();
  for (final step in plan.steps) {
    final desc = cat.lookup(step.capabilityId);
    if (desc == null || desc.sideEffect != TimelineSideEffect.readOnly) {
      return false;
    }
  }
  return true;
}

({bool? muted, bool? solo})? _parseTrackMuteSoloIntent(
  String trimmed,
  String lower,
) {
  var unmute = false;
  var mute = false;
  var unsolo = false;
  var solo = false;

  var rest = trimmed;
  if (rest.contains('取消静音') || rest.contains('解除静音')) {
    unmute = true;
    rest = rest.replaceAll('取消静音', '').replaceAll('解除静音', '');
  }
  if (rest.contains('取消独奏') || rest.contains('解除独奏')) {
    unsolo = true;
    rest = rest.replaceAll('取消独奏', '').replaceAll('解除独奏', '');
  }

  final lowerRest = rest.toLowerCase();
  if (RegExp(r'\bunmute\b').hasMatch(lowerRest)) {
    unmute = true;
  }
  if (RegExp(r'\bunsolo\b').hasMatch(lowerRest)) {
    unsolo = true;
  }

  final hasCancelPrefix = rest.contains('取消') || rest.contains('解除');
  final hasMuteWord = rest.contains('静音') || RegExp(r'\bmute\b').hasMatch(lowerRest);
  final hasSoloWord = rest.contains('独奏') || RegExp(r'\bsolo\b').hasMatch(lowerRest);

  if (hasMuteWord) {
    if (hasCancelPrefix && !unmute) {
      unmute = true;
    } else {
      mute = true;
    }
  }
  if (hasSoloWord) {
    if (hasCancelPrefix && !unsolo) {
      unsolo = true;
    } else {
      solo = true;
    }
  }

  if (mute && unmute) return null;
  if (solo && unsolo) return null;
  if (!mute && !unmute && !solo && !unsolo) return null;

  return (
    muted: unmute ? false : (mute ? true : null),
    solo: unsolo ? false : (solo ? true : null),
  );
}

/// Inline card displaying an Agent [TimelineEditPlan] dry-run diff, approval
/// status, structured errors (including `REVISION_CONFLICT`), and inline
/// confirm / reject / re-preview / 1-step undo actions.
class AgentTimelinePlanApprovalCard extends StatefulWidget {
  const AgentTimelinePlanApprovalCard({
    super.key,
    required this.plan,
    required this.result,
    this.isBusy = false,
    this.isApplied = false,
    this.isRejected = false,
    this.isUndone = false,
    this.onConfirm,
    this.onReject,
    this.onReplan,
    this.onUndo,
    this.audioAppendBinding,
    this.rightsAttested,
    this.onRightsAttestationChanged,
  });

  final TimelineEditPlan plan;
  final TimelinePlanResult result;
  final bool isBusy;
  final bool isApplied;
  final bool isRejected;
  final bool isUndone;
  final VoidCallback? onConfirm;
  final VoidCallback? onReject;
  final VoidCallback? onReplan;
  final VoidCallback? onUndo;
  final AgentAudioAppendApprovalBinding? audioAppendBinding;
  final bool? rightsAttested;
  final ValueChanged<bool>? onRightsAttestationChanged;

  static const int _maxInlineEntities = 6;

  @override
  State<AgentTimelinePlanApprovalCard> createState() =>
      _AgentTimelinePlanApprovalCardState();
}

class _AgentTimelinePlanApprovalCardState
    extends State<AgentTimelinePlanApprovalCard> {
  bool _localRightsAttested = false;

  TimelineEditPlan get plan => widget.plan;
  TimelinePlanResult get result => widget.result;
  bool get isBusy => widget.isBusy;
  bool get isApplied => widget.isApplied;
  bool get isRejected => widget.isRejected;
  bool get isUndone => widget.isUndone;
  VoidCallback? get onConfirm => widget.onConfirm;
  VoidCallback? get onReject => widget.onReject;
  VoidCallback? get onReplan => widget.onReplan;
  VoidCallback? get onUndo => widget.onUndo;
  static const int _maxInlineEntities = AgentTimelinePlanApprovalCard._maxInlineEntities;

  @override
  void didUpdateWidget(covariant AgentTimelinePlanApprovalCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.plan.planId != widget.plan.planId) {
      _localRightsAttested = false;
    }
  }

  bool get _effectiveRightsAttested =>
      widget.rightsAttested ?? _localRightsAttested;

  void _toggleRightsAttestation() {
    final next = !_effectiveRightsAttested;
    setState(() => _localRightsAttested = next);
    widget.onRightsAttestationChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final err = result.error;
    final isConflict = err?.code == revisionConflict;
    final isReadOnly = isReadOnlyTimelinePlan(plan);
    final diff = result.diff;
    final audioAppendStep = plan.steps
        .where((s) => s.capabilityId == 'timeline.audio.appendAsset')
        .firstOrNull;
    final hasAudioAppend = audioAppendStep != null;

    final Color borderColor;
    if (isReadOnly && err == null) {
      borderColor = Color(palette.statusInfo);
    } else if (isApplied && !isUndone) {
      borderColor = Color(palette.statusOk);
    } else if (isConflict) {
      borderColor = Color(palette.statusWarn);
    } else if (err != null) {
      borderColor = Color(palette.statusError);
    } else if (result.approvalRequired && !isRejected) {
      borderColor = Color(palette.accent);
    } else {
      borderColor = Color(palette.hairline);
    }

    final (String statusLabel, Color statusColor) = _resolveStatusBadge(
      isConflict: isConflict,
      hasError: err != null,
      isReadOnly: isReadOnly,
    );

    final canConfirm =
        !isReadOnly &&
        !isBusy &&
        !isApplied &&
        !isRejected &&
        result.ok &&
        (!hasAudioAppend || _effectiveRightsAttested) &&
        onConfirm != null;
    final canReject =
        !isReadOnly && !isBusy && !isApplied && !isRejected && onReject != null;

    return Container(
      key: const Key('agent-diff-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                (plan.label != null && plan.label!.isNotEmpty) ? plan.label! : plan.planId,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(palette.textPrimary),
                ),
              ),
              _pill(statusLabel, statusColor),
              _pill(
                result.noDocumentChange
                    ? 'r${result.baseRevision}'
                    : 'r${result.baseRevision} → r${result.predictedRevision}',
                Color(palette.statusInfo),
              ),
              _pill(
                m69StepsCount(m69LocaleOf(context), plan.steps.length),
                Color(palette.textSecondary),
              ),
              Directionality(
                key: const Key('m69_agent_approval_card_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  '${plan.planId} · r${result.baseRevision}',
                  style: TextStyle(
                    fontSize: 10,
                    fontFamily: 'monospace',
                    color: Color(palette.textSecondary),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              for (final step in plan.steps)
                if (step.capabilityId == 'timeline.clip.paste' &&
                    step.args['mode'] == 'overwrite')
                  _pill(
                    m69PasteOverwrite(m69LocaleOf(context)),
                    Color(palette.statusWarn),
                  )
                else if (step.capabilityId == 'timeline.clip.paste' &&
                    step.args['mode'] == 'insert')
                  _pill(
                    m69PasteInsert(m69LocaleOf(context)),
                    Color(palette.statusWarn),
                  ),
            ],
          ),
          if (isReadOnly && result.ok) ...[
            const SizedBox(height: 10),
            _buildReadOnlyQuerySection(result.steps),
          ] else if (diff != null) ...[
            const SizedBox(height: 10),
            _buildDiffSection(diff),
          ],
          if (hasAudioAppend && err == null) ...[
            const SizedBox(height: 10),
            _buildAudioAppendInlineSection(audioAppendStep),
          ],
          if (err != null) ...[
            const SizedBox(height: 10),
            _buildErrorSection(err, isConflict: isConflict),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('agent-diff-confirm'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: canConfirm ? onConfirm : null,
                icon: Icon(
                  isApplied ? Icons.check_circle : Icons.check_rounded,
                  size: 18,
                ),
                label: Text(
                  isApplied
                      ? (isUndone ? m69StatusUndone(m69LocaleOf(context)) : m69StatusApplied(m69LocaleOf(context)))
                      : (result.approvalRequired ? m69ApproveAndApply(m69LocaleOf(context)) : m69ApplyToTimeline(m69LocaleOf(context))),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('agent-diff-reject'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: canReject ? onReject : null,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(isRejected ? m69StatusRejected(m69LocaleOf(context)) : m69RejectProposal(m69LocaleOf(context))),
              ),
              if ((isConflict || (err != null && err.recoverable)) &&
                  onReplan != null)
                OutlinedButton.icon(
                  key: const Key('agent-diff-replan'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: isBusy ? null : onReplan,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(m69ReplanLatest(m69LocaleOf(context))),
                ),
              if (isApplied && !isUndone && onUndo != null)
                OutlinedButton.icon(
                  key: const Key('agent-diff-undo'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: isBusy ? null : onUndo,
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: Text(m69OneStepUndo(m69LocaleOf(context))),
                ),
            ],
          ),
        ],
      ),
    );
  }

  (String, Color) _resolveStatusBadge({
    required bool isConflict,
    required bool hasError,
    bool isReadOnly = false,
  }) {
    final palette = EditingBayPalette.of(context);
    if (isUndone) {
      return (m69StatusUndone(m69LocaleOf(context)), Color(palette.statusInfo));
    }
    if (isApplied) {
      return (m69StatusApplied(m69LocaleOf(context)), Color(palette.statusOk));
    }
    if (isRejected) {
      return (m69StatusRejected(m69LocaleOf(context)), Color(palette.textSecondary));
    }
    if (isConflict) {
      return (m69StatusRevisionConflict(m69LocaleOf(context)), Color(palette.statusWarn));
    }
    if (hasError) {
      return (m69StatusValidationFailed(m69LocaleOf(context)), Color(palette.statusError));
    }
    if (isReadOnly) {
      return (m69StatusReadOnlyQuery(m69LocaleOf(context)), Color(palette.statusInfo));
    }
    if (result.approvalRequired) {
      return (m69StatusNeedsApproval(m69LocaleOf(context)), Color(palette.statusWarn));
    }
    return (m69StatusDryRunPassed(m69LocaleOf(context)), Color(palette.statusOk));
  }

  Widget _buildAudioAppendInlineSection(TimelinePlanStep step) {
    final palette = EditingBayPalette.of(context);
    final asset = step.args['asset'] as Map?;
    final blob = step.args['blob'] as Map?;
    final targetTrackId = step.args['targetTrackId'] as String? ?? '';
    final binding = widget.audioAppendBinding;
    final streams = asset?['streams'] as List?;
    final firstStream = streams != null && streams.isNotEmpty ? streams.first as Map? : null;
    final rawDuration = firstStream?['duration'];
    final durationText = rawDuration is Map
        ? formatRationalTimecode(Q.fromJson(Map<String, dynamic>.from(rawDuration)))
        : '--:--.--';
    final appendStartText = binding != null
        ? formatRationalTimecode(binding.appendStart)
        : m69TrackTail(m69LocaleOf(context));
    final attested = _effectiveRightsAttested;
    final canToggle = !isBusy && !isApplied && !isRejected;
    return Container(
      key: const Key('agent-audio-append-summary'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            m69AudioAppendSummary(m69LocaleOf(context), assetName: '${asset?['name'] ?? ''}', targetTrackId: targetTrackId, appendStartText: appendStartText, durationText: durationText),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(palette.textPrimary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            m69AudioBlobMeta(m69LocaleOf(context), mime: '${blob?['mime'] ?? ''}', bytes: '${blob?['bytes'] ?? '0'}'),
            style: TextStyle(
              fontSize: 11,
              color: Color(palette.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: Color(palette.surface),
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: Color(
                  attested
                      ? palette.accent
                      : palette.hairline,
                ),
              ),
            ),
            child: MergeSemantics(
              child: Semantics(
                button: true,
                enabled: canToggle,
                checked: attested,
                label: m69AudioRightsAttestationCopy(m69LocaleOf(context)),
                child: InkWell(
                  key: const Key('agent-audio-rights-attestation'),
                  onTap: canToggle ? _toggleRightsAttestation : null,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            attested
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            size: 20,
                            color: Color(
                              attested
                                  ? palette.accent
                                  : palette.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              m69AudioRightsAttestationCopy(m69LocaleOf(context)),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(palette.textPrimary),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyQuerySection(List<TimelineStepResult> steps) {
    final palette = EditingBayPalette.of(context);
    return Container(
      key: const Key('agent-readonly-query-result'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final step in steps)
            if (step.data != null) _buildSingleReadOnlyStep(step),
        ],
      ),
    );
  }

  Widget _buildSingleReadOnlyStep(TimelineStepResult step) {
    final palette = EditingBayPalette.of(context);
    final data = step.data!;
    if (step.capabilityId == 'timeline.query.capabilities') {
      final rawCaps = (data['capabilities'] as List? ?? const [])
          .cast<Map<String, Object?>>();
      final grouped = <AgentCapabilityDisplayState, List<String>>{
        for (final s in AgentCapabilityDisplayState.values) s: <String>[],
      };
      for (final cap in rawCaps) {
        final state = classifyAgentTimelineCapability(cap);
        final id = cap['capabilityId'] as String? ?? '';
        if (id.isNotEmpty) grouped[state]!.add(id);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            m69CapabilityCatalogHeader(m69LocaleOf(context), rawCaps.length),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(palette.textPrimary),
            ),
          ),
          const SizedBox(height: 6),
          for (final state in AgentCapabilityDisplayState.values) ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _pill(
                  '${m69CapabilityStateLabel(m69LocaleOf(context), state.name)} (${grouped[state]!.length})',
                  state == AgentCapabilityDisplayState.conversationWired
                      ? Color(palette.statusOk)
                      : (state == AgentCapabilityDisplayState.catalogOnly
                            ? Color(palette.statusInfo)
                            : (state == AgentCapabilityDisplayState.exempt
                                  ? Color(palette.statusWarn)
                                  : Color(palette.textSecondary))),
                ),
                Text(
                  grouped[state]!.take(6).join('、') +
                      (grouped[state]!.length > 6
                          ? m69MoreItemsSuffix(m69LocaleOf(context), grouped[state]!.length)
                          : ''),
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(palette.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
          ],
        ],
      );
    }
    if (step.capabilityId == 'timeline.query.clip') {
      final clipId = data['clipId'] ?? '';
      final trackId = data['trackId'] ?? '';
      final trackKind = data['trackKind'] ?? '';
      final name = data['name'] ?? '';
      final startMap = data['start'] as Map?;
      final durMap = data['duration'] as Map?;
      final startStr = startMap != null
          ? formatRationalTimecode(Q.fromJson(Map<String, dynamic>.from(startMap)))
          : '--';
      final durStr = durMap != null
          ? formatRationalTimecode(Q.fromJson(Map<String, dynamic>.from(durMap)))
          : '--';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            m69ClipDetailsTitle(m69LocaleOf(context), '$clipId', '$name'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(palette.textPrimary),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            m69ClipTrackLine(m69LocaleOf(context), trackId: '$trackId', trackKind: '$trackKind', startStr: startStr, durStr: durStr),
            style: TextStyle(
              fontSize: 12,
              color: Color(palette.textSecondary),
            ),
          ),
        ],
      );
    }
    // timeline.query.inspect (or generic read-only)
    final seq = data['sequence'] as Map?;
    final tracks = (seq?['tracks'] as List? ?? const []);
    final totalClips = data['totalClips'] ?? 0;
    final playheadMap = data['playhead'] as Map?;
    final selectionMap = data['selection'] as Map?;
    final selectedClips = (selectionMap?['clipIds'] as List? ?? const []);
    final playheadStr = playheadMap != null
        ? formatRationalTimecode(Q.fromJson(Map<String, dynamic>.from(playheadMap)))
        : m69NotProvided(m69LocaleOf(context));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          m69TimelineOverviewHeader(m69LocaleOf(context), '${data['revision'] ?? result.baseRevision}'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(palette.textPrimary),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          m69TimelineOverviewStats(m69LocaleOf(context), trackCount: tracks.length, clipCount: totalClips, playheadStr: playheadStr, selectedCount: selectedClips.length),
          style: TextStyle(
            fontSize: 12,
            color: Color(palette.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildDiffSection(TimelinePlanDiff diff) {
    final palette = EditingBayPalette.of(context);
    final entities = <(String, Color, TimelineEntityDiff)>[
      for (final e in diff.added)
        (m69DiffAddedTag(m69LocaleOf(context)), Color(palette.statusOk), e),
      for (final e in diff.modified)
        (m69DiffModifiedTag(m69LocaleOf(context)), Color(palette.statusInfo), e),
      for (final e in diff.removed)
        (m69DiffRemovedTag(m69LocaleOf(context)), Color(palette.statusWarn), e),
    ];
    final shownEntities = entities.take(_maxInlineEntities).toList();
    final overflowCount = entities.length - shownEntities.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            diff.summary.isNotEmpty
                ? diff.summary
                : (diff.noDocumentChange ? m69NoDocumentChangeSummary(m69LocaleOf(context)) : m69DryRunCompleteSummary(m69LocaleOf(context))),
            key: const Key('agent-diff-summary'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(palette.textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            key: const Key('agent-diff-tracks'),
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                m69AffectedTracksLabel(m69LocaleOf(context)),
                style: TextStyle(
                  fontSize: 12,
                  color: Color(palette.textSecondary),
                ),
              ),
              if (diff.affectedTrackIds.isEmpty)
                _pill(m69NoTrackChanges(m69LocaleOf(context)), Color(palette.textSecondary))
              else
                for (final tid in diff.affectedTrackIds)
                  _pill(tid, Color(palette.accent)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            key: const Key('agent-diff-range'),
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                diff.affectedRange != null
                    ? m69TimeRangeLine(m69LocaleOf(context), formatRationalTimecode(diff.affectedRange!.start), formatRationalTimecode(diff.affectedRange!.end))
                    : m69TimeRangeNone(m69LocaleOf(context)),
                style: TextStyle(
                  fontSize: 12,
                  color: Color(palette.textSecondary),
                ),
              ),
              Text(
                m69TotalDurationLine(m69LocaleOf(context), formatRationalTimecode(diff.durationBefore), formatRationalTimecode(diff.durationAfter), formatRationalDelta(diff.durationDelta)),
                style: TextStyle(
                  fontSize: 12,
                  color: Color(palette.textSecondary),
                ),
              ),
            ],
          ),
          if (shownEntities.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _pill(m69AddedCountPill(m69LocaleOf(context), diff.added.length), Color(palette.statusOk)),
                _pill(m69ModifiedCountPill(m69LocaleOf(context), diff.modified.length), Color(palette.statusInfo)),
                _pill(m69RemovedCountPill(m69LocaleOf(context), diff.removed.length), Color(palette.statusWarn)),
              ],
            ),
            const SizedBox(height: 6),
            for (final (tag, color, entity) in shownEntities)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$tag ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${entity.entityType} ${entity.entityId}${entity.trackId != null ? ' · ${entity.trackId}' : ''}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Color(palette.textPrimary),
                            ),
                          ),
                          if (entity.entityType == 'marker')
                            ...(() {
                              final detail = _formatMarkerDiffDetail(entity);
                              if (detail == null) return const <Widget>[];
                              return <Widget>[
                                const SizedBox(height: 2),
                                Text(
                                  detail,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(palette.textSecondary),
                                  ),
                                ),
                              ];
                            })(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (overflowCount > 0)
              Text(
                m69OverflowEntitiesNote(m69LocaleOf(context), overflowCount),
                style: TextStyle(
                  fontSize: 11,
                  color: Color(palette.textSecondary),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorSection(
    TimelineRouteError err, {
    required bool isConflict,
  }) {
    final palette = EditingBayPalette.of(context);
    final accent = isConflict
        ? Color(palette.statusWarn)
        : Color(palette.statusError);
    return Container(
      key: const Key('agent-structured-error'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isConflict) ...[
            Container(
              key: const Key('agent-revision-conflict-banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Color(palette.surface),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Color(palette.statusWarn),
                ),
              ),
              child: Text(
                m69RevisionConflictBanner(m69LocaleOf(context), err.currentRevision),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(palette.statusWarn),
                ),
              ),
            ),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                key: const Key('agent-error-code'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Color(palette.surface),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent),
                ),
                child: Text(
                  err.code,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              if (err.stepId != null && err.stepId!.isNotEmpty)
                _pill(m69StepPill(m69LocaleOf(context), '${err.stepId}'), Color(palette.textSecondary)),
              if (err.path.isNotEmpty)
                _pill(err.path, Color(palette.statusInfo)),
              if (err.currentRevision != null)
                _pill(m69LatestRevPill(m69LocaleOf(context), err.currentRevision), Color(palette.statusWarn)),
              _pill(
                m69RecoverablePill(m69LocaleOf(context), err.recoverable),
                err.recoverable
                    ? Color(palette.statusWarn)
                    : Color(palette.statusError),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            err.message,
            style: TextStyle(
              fontSize: 13,
              color: Color(palette.textPrimary),
            ),
          ),
          if (err.hint != null && err.hint!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              m69HintLine(m69LocaleOf(context), '${err.hint}'),
              style: TextStyle(
                fontSize: 12,
                color: Color(palette.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    final palette = EditingBayPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}


/// Web-safe [TimelineEditPort] bound directly to the live workbench

/// Reads the live workbench document. [ProfessionalNleAdapter.nleDocument]
/// rebuilds each clip's sourceRange / linear rate from microsecond session
/// values, which cannot represent a speed-curve average rate such as the
/// 英雄时刻 preset's 11/12 exactly, so reading it back after such a curve is
/// applied throws TIME_MAP_MISMATCH. In that case fall back to the stored
/// document JSON, which is the exact result written by applyEdit.
ProjectDocument _ag17LiveWorkbenchDocument(DesktopWorkbenchSession session) {
  try {
    return session.professional.nleDocument;
  } on StudioException {
    final stored = session.professional.data['nleDocument'];
    if (stored is! Map) rethrow;
    return ProjectDocument.fromJson(Map<String, dynamic>.from(stored));
  }
}

/// [DesktopWorkbenchSession] so approved Agent plans mutate `nleDocument`
/// and share the official 1-step Undo/Redo stack.
final class WorkbenchTimelineEditPort implements TimelineEditPort {
  WorkbenchTimelineEditPort(
    this.session, {
    this.supportsCompound = true,
  }) : _revision = _ag17LiveWorkbenchDocument(session).revision,
       _lastKnownContentHash = _contentHashIgnoringRevision(
         _ag17LiveWorkbenchDocument(session),
       );

  final DesktopWorkbenchSession session;
  BigInt _revision;
  String _lastKnownContentHash;
  final Map<String, AgentNestedApprovalBinding> _pendingNestedApprovalBindings =
      {};
  final Map<String, AgentPasteApprovalBinding> _pendingPasteApprovalBindings =
      {};
  final Map<String, AgentAudioAppendApprovalBinding>
      _pendingAudioAppendApprovalBindings = {};

  void recordAudioAppendApprovalBinding(
    String planId,
    AgentAudioAppendApprovalBinding binding,
  ) {
    _pendingAudioAppendApprovalBindings[planId] = binding;
  }

  AgentAudioAppendApprovalBinding? audioAppendApprovalBindingFor(
    String planId,
  ) => _pendingAudioAppendApprovalBindings[planId];

  void clearAudioAppendApprovalBinding(String planId) {
    _pendingAudioAppendApprovalBindings.remove(planId);
  }

  void recordNestedApprovalBinding(
    String planId,
    AgentNestedApprovalBinding binding,
  ) {
    _pendingNestedApprovalBindings[planId] = binding;
  }

  AgentNestedApprovalBinding? nestedApprovalBindingFor(String planId) =>
      _pendingNestedApprovalBindings[planId];

  void clearNestedApprovalBinding(String planId) {
    _pendingNestedApprovalBindings.remove(planId);
  }

  void recordPasteApprovalBinding(
    String planId,
    AgentPasteApprovalBinding binding,
  ) {
    _pendingPasteApprovalBindings[planId] = binding;
  }

  AgentPasteApprovalBinding? pasteApprovalBindingFor(String planId) =>
      _pendingPasteApprovalBindings[planId];

  void clearPasteApprovalBinding(String planId) {
    _pendingPasteApprovalBindings.remove(planId);
  }

  @override
  final bool supportsCompound;

  static String _contentHashIgnoringRevision(ProjectDocument doc) {
    final json = doc.toJson()..['revision'] = '0';
    return ProjectDocument.fromJson(json).canonicalJson;
  }

  /// Reads the live workbench document. [ProfessionalNleAdapter.nleDocument]
  /// rebuilds each clip's sourceRange / linear rate from microsecond session
  /// values, which cannot represent a speed-curve average rate such as the
  /// 英雄时刻 preset's 11/12 exactly, so reading it back after such a curve is
  /// applied throws TIME_MAP_MISMATCH. In that case fall back to the stored
  /// document JSON, which is the exact result written by applyEdit.
  ProjectDocument _liveDocument() => _ag17LiveWorkbenchDocument(session);

  void _syncExternalEdits() {
    final raw = _liveDocument();
    final hash = _contentHashIgnoringRevision(raw);
    if (hash != _lastKnownContentHash) {
      _revision = _revision + BigInt.one;
      _lastKnownContentHash = hash;
    }
  }

  ProjectDocument _withRevision(ProjectDocument doc) {
    final json = doc.toJson()..['revision'] = _revision.toString();
    return ProjectDocument.fromJson(json);
  }

  @override
  ProjectDocument get current {
    _syncExternalEdits();
    return _withRevision(_liveDocument());
  }

  @override
  BigInt get revision {
    _syncExternalEdits();
    return _revision;
  }

  @override
  Future<ProjectDocument> commit(
    EditOperation op, {
    required BigInt expectedRevision,
  }) async {
    _syncExternalEdits();
    if (session.hasActivePanelSession) {
      throw const StudioException('PANEL_SESSION_ACTIVE', 'panelSession');
    }
    if (_revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    if (op is SetVisualTrackMuteSolo) {
      final matches = session.tracks.where((t) => t.id == op.trackId).toList();
      if (matches.length != 1) {
        throw const StudioException('TRACK_NOT_FOUND', 'trackId');
      }
      final track = matches.single;
      final kind = session.professional.trackKindFor(op.trackId);
      if (kind != 'video' && kind != 'caption') {
        throw const StudioException('VISUAL_TRACK_REQUIRED', 'trackId');
      }
      if (track.locked) {
        throw const StudioException('FIELD_LOCKED', 'trackId');
      }
      session.professional.setTrackMuteSolo(
        op.trackId,
        muted: op.muted,
        solo: op.solo,
      );
      final afterMatches =
          session.tracks.where((t) => t.id == op.trackId).toList();
      if (afterMatches.length != 1 ||
          afterMatches.single.muted != op.muted ||
          afterMatches.single.solo != op.solo) {
        throw const StudioException('EDIT_FAILED', 'trackId');
      }
      _revision = _revision + BigInt.one;
      _lastKnownContentHash = _contentHashIgnoringRevision(
        _liveDocument(),
      );
      return _withRevision(_liveDocument());
    }
    if (op is CommitNestedWriteback) {
      final nestOutcome = session.professional.evaluateNestedWriteback(
        dryRun: false,
        rippleTrackIds: op.rippleTrackIds.isEmpty ? null : op.rippleTrackIds,
      );
      if (!nestOutcome.ok) {
        throw StudioException(
          nestOutcome.code ?? 'NEST_WRITEBACK_FAILED',
          'commitNestedWriteback',
        );
      }
      _revision = _revision + BigInt.one;
      _lastKnownContentHash = _contentHashIgnoringRevision(
        _liveDocument(),
      );
      return _withRevision(_liveDocument());
    }
    final outcome = session.professional.applyDocumentEditOperation(
      op,
      okMessage: '已应用 Agent 时间线变更',
      idPrefix: 'agent-m1',
    );
    if (!outcome.ok) {
      throw StudioException(
        outcome.code ?? 'EDIT_FAILED',
        outcome.path,
      );
    }
    _revision = _revision + BigInt.one;
    _lastKnownContentHash = _contentHashIgnoringRevision(
      _liveDocument(),
    );
    return _withRevision(_liveDocument());
  }

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async {
    _syncExternalEdits();
    if (session.hasActivePanelSession) {
      throw const StudioException('PANEL_SESSION_ACTIVE', 'panelSession');
    }
    if (!session.canUndo) {
      throw const StudioException('NOTHING_TO_UNDO', 'undoStack');
    }
    if (_revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    session.undo();
    _revision = _revision + BigInt.one;
    _lastKnownContentHash = _contentHashIgnoringRevision(
      _liveDocument(),
    );
    return _withRevision(_liveDocument());
  }

  /// Host bridge preview for adapter-only `extend` nested writeback (Step 4C).
  /// Calls [ProfessionalNleAdapter.evaluateNestedWriteback] with `dryRun: true`
  /// without mutating `nestedEntryStack` or the document.
  TimelinePlanResult previewNestedExtendWriteback(TimelineEditPlan plan) {
    _syncExternalEdits();
    final baseRev = _revision;
    if (plan.expectedRevision != baseRev) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRev,
        predictedRevision: baseRev,
        steps: const [],
        error: TimelineRouteError(
          code: revisionConflict,
          path: 'expectedRevision',
          message:
              'Expected revision ${plan.expectedRevision} does not match current revision $baseRev.',
          recoverable: true,
          currentRevision: baseRev.toString(),
        ),
      );
    }
    final beforeDoc = _withRevision(_liveDocument());
    final outcome = session.professional.evaluateNestedWriteback(dryRun: true);
    if (!outcome.ok || outcome.afterDocument == null) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRev,
        predictedRevision: baseRev,
        steps: const [],
        error: TimelineRouteError(
          code: outcome.code ?? 'NEST_WRITEBACK_FAILED',
          path: 'commitNestedWriteback',
          message: outcome.message,
          recoverable: false,
        ),
      );
    }
    final predictedRev = baseRev + BigInt.one;
    final afterDoc = ProjectDocument.fromJson(
      outcome.afterDocument!.toJson()..['revision'] = predictedRev.toString(),
    );
    final diff = _buildNestedExtendDiff(beforeDoc, afterDoc);
    return TimelinePlanResult(
      ok: true,
      baseRevision: baseRev,
      predictedRevision: predictedRev,
      steps: [
        TimelineStepResult(
          stepId: plan.steps.single.stepId,
          capabilityId: 'timeline.nest.commitWriteback',
          ok: true,
          data: const {'usedAdapterExtend': true},
        ),
      ],
      diff: diff,
      approvalRequired: false,
    );
  }

  /// Host bridge commit for adapter-only `extend` nested writeback (Step 4C).
  /// Enforces `PANEL_SESSION_ACTIVE` and `expectedRevision`, then commits in
  /// 1 undo step and pops `nestedEntryStack`.
  Future<TimelinePlanResult> applyNestedExtendWriteback(
    TimelineEditPlan plan,
  ) async {
    _syncExternalEdits();
    final baseRev = _revision;
    if (session.hasActivePanelSession) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRev,
        predictedRevision: baseRev,
        steps: const [],
        error: const TimelineRouteError(
          code: 'PANEL_SESSION_ACTIVE',
          path: 'panelSession',
          message: '活动面板会话进行中，拒绝嵌套写回',
          recoverable: false,
        ),
      );
    }
    if (plan.expectedRevision != baseRev) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRev,
        predictedRevision: baseRev,
        steps: const [],
        error: TimelineRouteError(
          code: revisionConflict,
          path: 'expectedRevision',
          message:
              'Expected revision ${plan.expectedRevision} does not match current revision $baseRev.',
          recoverable: true,
          currentRevision: baseRev.toString(),
        ),
      );
    }
    final beforeDoc = _withRevision(_liveDocument());
    final outcome = session.professional.evaluateNestedWriteback(dryRun: false);
    if (!outcome.ok) {
      return TimelinePlanResult(
        ok: false,
        baseRevision: baseRev,
        predictedRevision: baseRev,
        steps: const [],
        error: TimelineRouteError(
          code: outcome.code ?? 'NEST_WRITEBACK_FAILED',
          path: 'commitNestedWriteback',
          message: outcome.message,
          recoverable: false,
        ),
      );
    }
    _revision = _revision + BigInt.one;
    _lastKnownContentHash = _contentHashIgnoringRevision(_liveDocument());
    final afterDoc = _withRevision(_liveDocument());
    final diff = _buildNestedExtendDiff(beforeDoc, afterDoc);
    return TimelinePlanResult(
      ok: true,
      baseRevision: baseRev,
      predictedRevision: _revision,
      steps: [
        TimelineStepResult(
          stepId: plan.steps.single.stepId,
          capabilityId: 'timeline.nest.commitWriteback',
          ok: true,
          data: const {'usedAdapterExtend': true},
        ),
      ],
      diff: diff,
      approvalRequired: false,
    );
  }

  TimelinePlanDiff _buildNestedExtendDiff(
    ProjectDocument beforeDoc,
    ProjectDocument afterDoc,
  ) {
    Q seqDur(ProjectDocument d) {
      final seq = (d.toJson()['sequences'] as List).first as Map;
      return Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
    }

    final dBefore = seqDur(beforeDoc);
    final dAfter = seqDur(afterDoc);
    return TimelinePlanDiff(
      summary: '嵌套子序列写回父序列（extend，不推移后续片段）',
      affectedTrackIds: const [],
      affectedRange: null,
      added: const [],
      removed: const [],
      modified: const [],
      durationBefore: dBefore,
      durationAfter: dAfter,
      durationDelta: dAfter - dBefore,
      noDocumentChange: beforeDoc.canonicalJson == afterDoc.canonicalJson,
    );
  }

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async {
    _syncExternalEdits();
    if (session.hasActivePanelSession) {
      throw const StudioException('PANEL_SESSION_ACTIVE', 'panelSession');
    }
    if (!session.canRedo) {
      throw const StudioException('NOTHING_TO_REDO', 'undoStack');
    }
    if (_revision != expectedRevision) {
      throw const StudioException(revisionConflict);
    }
    session.redo();
    _revision = _revision + BigInt.one;
    _lastKnownContentHash = _contentHashIgnoringRevision(
      _liveDocument(),
    );
    return _withRevision(_liveDocument());
  }
}

/// Constructs a Web-safe [AgentHarness] wired to [TimelineCapabilityRouter]
/// over [port] for the product Agent route (`StudioDesktopRoute.agent`).
AgentHarness createWorkbenchAgentHarness({
  required TimelineEditPort port,
  TimelineCapabilityCatalog? catalog,
  TimelineViewStateProvider? viewStateProvider,
}) {
  final router = TimelineCapabilityRouter(
    catalog: catalog ?? TimelineCapabilityCatalog.defaults(),
    port: port,
    viewStateProvider: viewStateProvider,
  );
  return AgentHarness(
    runtime: FakeLlmRuntime(),
    registry: ToolRegistry.officialDefaults(sideEffectCounts: {}),
    packRegistry: ModelPackRegistry(trustedSignatures: const {}),
    timelineRouter: router,
  );
}

// ---------------------------------------------------------------------------
// AG8 K1: opacity / transform (single channel) / gain keyframe routing.
// Fail-closed: exactly one valid selected clip; keyframe time defaults to the
// playhead converted to clip-local time (clip end allowed); explicit times are
// accepted only when marked 片段内 / 局部 / local; off-grid times are passed
// through unchanged so the document layer reports KEYFRAME_NOT_ON_FRAME /
// KEYFRAME_NOT_ON_SAMPLE.
// ---------------------------------------------------------------------------

final RegExp _ag8FrameTimeRe = RegExp(
  r'(?<![\d.])(\d+)\s*(?:帧|frames?\b)',
  caseSensitive: false,
);
final RegExp _ag8MsTimeRe = RegExp(
  r'(?<![\d.])(\d+(?:\.\d+)?)\s*(?:毫秒|ms\b)',
  caseSensitive: false,
);
final RegExp _ag8SecTimeRe = RegExp(
  r'(?<![\d.])(\d+(?:\.\d+)?)\s*(?:秒钟|秒|secs?\b|s\b)',
  caseSensitive: false,
);

class _Ag8TimeScan {
  _Ag8TimeScan(this.times, this.stripped, this.malformed);
  final List<Q> times;
  final String stripped;
  final bool malformed;
}

_Ag8TimeScan _ag8ScanTimes(String input, FrameRate fps) {
  final times = <Q>[];
  var malformed = false;
  var stripped = input;
  stripped = stripped.replaceAllMapped(_ag8FrameTimeRe, (m) {
    times.add(fps.frameTime(BigInt.parse(m.group(1)!)));
    return ' ';
  });
  stripped = stripped.replaceAllMapped(_ag8MsTimeRe, (m) {
    final q = _decimalStringToNonNegativeQ(m.group(1)!, divideBy: BigInt.from(1000));
    if (q == null) {
      malformed = true;
    } else {
      times.add(q);
    }
    return ' ';
  });
  stripped = stripped.replaceAllMapped(_ag8SecTimeRe, (m) {
    final q = _decimalStringToNonNegativeQ(m.group(1)!);
    if (q == null) {
      malformed = true;
    } else {
      times.add(q);
    }
    return ' ';
  });
  return _Ag8TimeScan(times, stripped, malformed);
}

bool _ag8Has(String text, String lower, List<String> words) {
  for (final w in words) {
    if (text.contains(w) || lower.contains(w)) return true;
  }
  return false;
}

const Map<String, List<String>> _ag8TransformChannels = {
  'translateX': ['水平位置', '横向位置', 'x 位置', 'x位置', 'position x', 'translate x', 'translatex'],
  'translateY': ['垂直位置', '纵向位置', 'y 位置', 'y位置', 'position y', 'translate y', 'translatey'],
  'scaleX': ['水平缩放', '横向缩放', 'scale x', 'scalex'],
  'scaleY': ['垂直缩放', '纵向缩放', 'scale y', 'scaley'],
  'rotationDeg': ['旋转', '角度', 'rotation', 'rotate'],
  'anchorX': ['水平锚点', '锚点 x', '锚点x', 'anchor x', 'anchorx'],
  'anchorY': ['垂直锚点', '锚点 y', '锚点y', 'anchor y', 'anchory'],
};

final RegExp _ag8NumberRe = RegExp(r'(?<![\d.])([+-]?\d+(?:\.\d+)?)');

List<String> _ag8Numbers(String text) =>
    [for (final m in _ag8NumberRe.allMatches(text)) m.group(1)!];

/// Returns the single-step keyframe plan, or null to fail closed.
TimelineEditPlan? _ag8BuildKeyframePlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required Q? playhead,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
}) {
  // Target: exactly one valid selected clip (AG5 selection口径).
  if (selected.length != 1) return null;
  final target = selected.single;

  // Interpolation.
  final wantsHold = _ag8Has(trimmed, lower, ['保持', '阶跃', 'hold']);
  final wantsLinear = _ag8Has(trimmed, lower, ['线性', 'linear']);
  final wantsEase = _ag8Has(trimmed, lower, ['缓动', '缓入', '缓出', 'ease', 'easing']);
  if (wantsEase) return null;
  if (wantsHold && wantsLinear) return null;

  // Time.
  final fps = _rootSequenceFrameRate(json);
  final scan = _ag8ScanTimes(trimmed, fps);
  if (scan.malformed) return null;
  final markedLocal = _ag8Has(trimmed, lower, ['片段内', '局部', 'local']);
  Q? localTime;
  if (scan.times.isNotEmpty) {
    if (!markedLocal) return null;
    if (scan.times.length != 1) return null;
    localTime = scan.times.single;
  } else {
    if (playhead == null) return null;
    final range = target.item['timelineRange'];
    if (range is! Map) return null;
    final rawStart = range['start'];
    final rawDur = range['duration'];
    if (rawStart is! Map || rawDur is! Map) return null;
    final start = Q.fromJson(Map<String, dynamic>.from(rawStart));
    final dur = Q.fromJson(Map<String, dynamic>.from(rawDur));
    final end = start + dur;
    if (playhead < start || playhead > end) return null;
    localTime = playhead - start;
  }

  final text = scan.stripped;
  final textLower = text.toLowerCase();

  // Add vs remove.
  final isRemove = _ag8Has(trimmed, lower, ['删除', '删掉', '移除', '去掉', 'remove', 'delete']);

  // Channel.
  final isOpacity = _ag8Has(text, textLower, ['不透明度', '透明度', 'opacity']);
  final isGain = _ag8Has(text, textLower, ['音量', '增益', 'gain', '分贝', 'db']);
  final transformHits = <String>[];
  for (final entry in _ag8TransformChannels.entries) {
    if (_ag8Has(text, textLower, entry.value)) transformHits.add(entry.key);
  }
  final bareTransform = _ag8Has(
    text,
    textLower,
    ['缩放', '放大', '缩小', 'scale', '位置', '移动', 'position', '锚点', 'anchor'],
  );
  final isTransform = transformHits.isNotEmpty || bareTransform;
  final categories = (isOpacity ? 1 : 0) + (isGain ? 1 : 0) + (isTransform ? 1 : 0);
  if (categories != 1) return null;

  String? param;
  if (isTransform) {
    if (transformHits.length != 1) return null;
    param = transformHits.single;
  }

  final args = <String, Object?>{
    'clipId': target.id,
    'localTime': localTime.toJson(),
  };
  if (param != null) args['param'] = param;

  String capabilityId;
  String stepId;
  if (isRemove) {
    if (isOpacity) {
      capabilityId = 'timeline.keyframe.removeOpacity';
      stepId = 's1-keyframe-remove-opacity';
    } else if (isGain) {
      capabilityId = 'timeline.keyframe.removeGain';
      stepId = 's1-keyframe-remove-gain';
    } else {
      capabilityId = 'timeline.keyframe.removeTransform';
      stepId = 's1-keyframe-remove-transform';
    }
    return step(stepId, capabilityId, args);
  }

  // Values for add.
  if (isOpacity) {
    final pct = RegExp(r'(?<![\d.])([+-]?\d+(?:\.\d+)?)\s*%').allMatches(text).toList();
    final nums = _ag8Numbers(text);
    if (nums.length != 1) return null;
    double? value;
    if (pct.isNotEmpty) {
      if (pct.length != 1) return null;
      final n = double.tryParse(pct.single.group(1)!);
      if (n == null || !n.isFinite || n < 0.0 || n > 100.0) return null;
      value = n / 100.0;
    } else {
      final n = double.tryParse(nums.single);
      if (n == null || !n.isFinite || n < 0.0 || n > 1.0) return null;
      value = n;
    }
    args['value'] = value;
    capabilityId = 'timeline.keyframe.setOpacity';
    stepId = 's1-keyframe-set-opacity';
  } else if (isGain) {
    final dbMatches = RegExp(
      r'(?<![\d.])([+-]?\d+(?:\.\d+)?)\s*(?:dB|db|DB|分贝)',
    ).allMatches(text).toList();
    if (dbMatches.length != 1) return null;
    final raw = dbMatches.single.group(1)!;
    var value = double.tryParse(raw);
    if (value == null || !value.isFinite) return null;
    final hasExplicitSign = raw.startsWith('+') || raw.startsWith('-');
    if (!hasExplicitSign) {
      if (_ag8Has(trimmed, lower, ['降低', '压低', '减小', '调低', '降音'])) {
        value = -value;
      } else if (_ag8Has(trimmed, lower, ['提高', '增大', '调高'])) {
        value = value.abs();
      }
    }
    // Out of [-96, 12] is routed as-is; the document layer returns
    // AUDIO_PARAMETER_RANGE.
    args['gainDb'] = value;
    capabilityId = 'timeline.keyframe.setGain';
    stepId = 's1-keyframe-set-gain';
  } else {
    final nums = _ag8Numbers(text);
    if (nums.length != 1) return null;
    final raw = nums.single;
    final n = double.tryParse(raw);
    if (n == null || !n.isFinite) return null;
    double value = n;
    if (param == 'scaleX' || param == 'scaleY') {
      final pct = RegExp(r'(?<![\d.])([+-]?\d+(?:\.\d+)?)\s*%').firstMatch(text);
      if (pct != null) value = n / 100.0;
    }
    // Range errors are left to the document layer.
    args['value'] = value;
    capabilityId = 'timeline.keyframe.setTransform';
    stepId = 's1-keyframe-set-transform';
  }

  if (wantsHold) args['interpolation'] = 'hold';
  return step(stepId, capabilityId, args);
}

/// Maps a user's natural-language editing intent into a dry-run
/// [TimelineEditPlan] targeting registered capabilities in
/// [TimelineCapabilityCatalog.defaults].
///
/// Unrecognized intents intentionally emit an unregistered capability ID
/// (`timeline.intent.unrecognized`) so [TimelineCapabilityRouter] produces a
/// structured `CAPABILITY_UNKNOWN` error inline instead of silently falling
/// back to a plain-text proposal card.
TimelineEditPlan buildAgentTimelinePlanFromIntent({
  required String prompt,
  required ProjectDocument document,
  int sequence = 1,
  Q? playhead,
  List<String>? selectedClipIds,
  AgentWorkbenchHostContext? hostContext,
}) {
  final anchor = playhead ?? Q.of(0);
  final trimmed = prompt.trim();
  final lower = trimmed.toLowerCase();
  final planId = 'agent-plan-$sequence';
  final rev = document.revision;
  final json = document.toJson();
  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  final firstSeq = sequences.isNotEmpty ? sequences.first : null;
  final seqId = firstSeq?['id'] as String?;
  final tracks = (firstSeq?['tracks'] as List? ?? const []).cast<Map>();

  bool isGapItem(Map item) =>
      (item['id'] as String? ?? '').startsWith('pro-gap-');

  Map? firstClipOfKind(String kind) {
    for (final t in tracks) {
      if (t['kind'] != kind) continue;
      final items = (t['items'] as List? ?? const []).cast<Map>();
      for (final item in items) {
        if (!isGapItem(item)) return item;
      }
    }
    return null;
  }

  ({Map? clip, String? gapId}) resolveClipAtPlayhead(String kind, Q pos) {
    String? hitGapId;
    for (final t in tracks) {
      if (t['kind'] != kind) continue;
      final items = (t['items'] as List? ?? const []).cast<Map>();
      for (final item in items) {
        final range = item['timelineRange'];
        if (range is! Map) continue;
        final rawStart = range['start'];
        final rawDur = range['duration'];
        if (rawStart is! Map || rawDur is! Map) continue;
        final start = Q.fromJson(Map<String, dynamic>.from(rawStart));
        final dur = Q.fromJson(Map<String, dynamic>.from(rawDur));
        final end = start + dur;
        if (pos >= start && pos < end) {
          if (isGapItem(item)) {
            hitGapId ??= item['id'] as String?;
          } else {
            return (clip: item, gapId: null);
          }
        }
      }
    }
    return (clip: null, gapId: hitGapId);
  }

  // AG3: valid selection = ids present in the first sequence and not gaps,
  // de-duplicated in input order. Only consulted when playhead != null, so an
  // omitted selection or a null playhead keeps the AG1 behavior exactly.
  final validSelected = <({String id, String kind, Map item})>[];
  if (playhead != null && selectedClipIds != null && selectedClipIds.isNotEmpty) {
    final byId = <String, ({String kind, Map item})>{};
    for (final t in tracks) {
      final kind = t['kind'] as String? ?? '';
      final items = (t['items'] as List? ?? const []).cast<Map>();
      for (final item in items) {
        final id = item['id'] as String?;
        if (id == null || isGapItem(item)) continue;
        byId.putIfAbsent(id, () => (kind: kind, item: item));
      }
    }
    final seen = <String>{};
    for (final id in selectedClipIds) {
      if (!seen.add(id)) continue;
      final found = byId[id];
      if (found == null) continue;
      validSelected.add((id: id, kind: found.kind, item: found.item));
    }
  }

  // AG5: valid selection for move/slip/slide/roll/rippleTrim, consulted even
  // when playhead == null (e.g. roll with 1 selected clip and null playhead
  // must see both adjacent cuts and fail closed). AG1-AG4 continue using
  // validSelected unchanged.
  final ag5ValidSelected = <({String id, String kind, Map item})>[];
  if (selectedClipIds != null && selectedClipIds.isNotEmpty) {
    final byId = <String, ({String kind, Map item})>{};
    for (final t in tracks) {
      final kind = t['kind'] as String? ?? '';
      final items = (t['items'] as List? ?? const []).cast<Map>();
      for (final item in items) {
        final id = item['id'] as String?;
        if (id == null || isGapItem(item)) continue;
        byId.putIfAbsent(id, () => (kind: kind, item: item));
      }
    }
    final seen = <String>{};
    for (final id in selectedClipIds) {
      if (!seen.add(id)) continue;
      final found = byId[id];
      if (found == null) continue;
      ag5ValidSelected.add((id: id, kind: found.kind, item: found.item));
    }
  }

  // Step 4A: Read-only queries (capabilities / clip / inspect) before edit routing,
  // excluded if the prompt carries write verbs.
  final hasWriteVerb = trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      trimmed.contains('移除') ||
      trimmed.contains('添加') ||
      trimmed.contains('新增') ||
      trimmed.contains('修改') ||
      trimmed.contains('设置') ||
      trimmed.contains('调整') ||
      trimmed.contains('分割') ||
      trimmed.contains('裁剪') ||
      trimmed.contains('移动') ||
      trimmed.contains('静音') ||
      trimmed.contains('独奏') ||
      trimmed.contains('锁定') ||
      trimmed.contains('解锁') ||
      trimmed.contains('重命名') ||
      trimmed.contains('粘贴') ||
      trimmed.contains('写回') ||
      RegExp(r'\b(delete|remove|add|set|split|trim|move|mute|unmute|solo|unsolo|lock|unlock|rename|paste)\b')
          .hasMatch(lower);

  final wantsReadQuery = !hasWriteVerb &&
      (trimmed.contains('查看') ||
          trimmed.contains('查询') ||
          trimmed.contains('观测') ||
          trimmed.contains('检查') ||
          trimmed.contains('有哪些') ||
          trimmed.contains('支持哪些') ||
          trimmed.contains('能力目录') ||
          trimmed.contains('时间线全貌') ||
          trimmed.contains('片段详情') ||
          RegExp(r'\b(inspect|query|list|show|capabilities)\b').hasMatch(lower));

  if (wantsReadQuery) {
    if (trimmed.contains('能力') || lower.contains('capabilit')) {
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: const [
          TimelinePlanStep(
            stepId: 's1-query-capabilities',
            capabilityId: 'timeline.query.capabilities',
            args: {'includeUnsupported': true},
          ),
        ],
      );
    }
    if (trimmed.contains('片段') || RegExp(r'\bclip\b').hasMatch(lower)) {
      String? explicitClipId;
      final explicitMatches = <String>[];
      for (final t in tracks) {
        final items = (t['items'] as List? ?? const []).cast<Map>();
        for (final item in items) {
          final id = item['id'] as String?;
          if (id != null && !isGapItem(item) && trimmed.contains(id)) {
            explicitMatches.add(id);
          }
        }
      }
      if (explicitMatches.length == 1) {
        explicitClipId = explicitMatches.single;
      } else if (explicitMatches.isEmpty && ag5ValidSelected.length == 1) {
        explicitClipId = ag5ValidSelected.single.id;
      }
      if (explicitClipId == null) {
        return TimelineEditPlan(
          planId: planId,
          expectedRevision: rev,
          mode: TimelinePlanMode.dryRun,
          label: trimmed,
          steps: const [
            TimelinePlanStep(
              stepId: 's1-unrecognized',
              capabilityId: 'timeline.intent.unrecognized',
              args: {},
            ),
          ],
        );
      }
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-query-clip',
            capabilityId: 'timeline.query.clip',
            args: {'clipId': explicitClipId},
          ),
        ],
      );
    }
    if (trimmed.contains('时间线') ||
        trimmed.contains('全貌') ||
        trimmed.contains('工程状态') ||
        lower.contains('timeline') ||
        lower.contains('inspect')) {
      final isFull = trimmed.contains('详细') ||
          trimmed.contains('完整') ||
          lower.contains('full');
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-query-inspect',
            capabilityId: 'timeline.query.inspect',
            args: {'detail': isFull ? 'full' : 'summary'},
          ),
        ],
      );
    }
  }

  // Keep timeline.caption.explicitSourceCrop closed in conversation.
  if (trimmed.contains('显式源裁剪') || lower.contains('explicitsourcecrop')) {
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: 'timeline.caption.explicitSourceCrop 在对话入口已关闭',
      steps: const [
        TimelinePlanStep(
          stepId: 's1-unrecognized',
          capabilityId: 'timeline.intent.unrecognized',
          args: {},
        ),
      ],
    );
  }

  // Group A #2: timeline.audio.appendAsset routing (host-supplied real bytes + inline user rights attestation).
  final wantsAudioAppend =
      trimmed.contains('追加音频素材') ||
      lower.contains('append audio asset') ||
      lower.contains('timeline.audio.appendasset');
  if (wantsAudioAppend) {
    TimelineEditPlan refuseAudioAppend(String code, String reason) => TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: '$code: $reason',
      steps: const [
        TimelinePlanStep(
          stepId: 's1-unrecognized',
          capabilityId: 'timeline.intent.unrecognized',
          args: {},
        ),
      ],
    );

    if (trimmed.contains('{') ||
        lower.contains('"asset"') ||
        lower.contains('"blob"') ||
        lower.contains('"rights"') ||
        lower.contains('"originalblobhash"') ||
        lower.contains('"packagepath"') ||
        lower.contains('asset:') ||
        lower.contains('blob:') ||
        lower.contains('rights:')) {
      return refuseAudioAppend(
        'AUDIO_FORGED_PAYLOAD',
        '拒绝接受提示词或模型伪造的资产/blob/版权载荷，载荷只能来自素材箱真实字节与用户页内确认',
      );
    }
    if (hostContext == null || !hostContext.usesWorkbenchPort) {
      return refuseAudioAppend(
        'WORKBENCH_PORT_REQUIRED',
        '外部端口不支持追加素材箱音频资产',
      );
    }
    if (hostContext.hasActivePanelSession) {
      return refuseAudioAppend(
        'PANEL_SESSION_ACTIVE',
        '工作台面板会话正在编辑中，请先应用或取消面板后再追加音频',
      );
    }
    if (hostContext.nestedState != null &&
        hostContext.nestedState!.layers.isNotEmpty) {
      return refuseAudioAppend(
        'NESTED_SEQUENCE_ACTIVE',
        '当前处于嵌套子序列编辑中，不能在嵌套子序列内追加音频资产',
      );
    }
    if (trimmed.contains('播放头') ||
        lower.contains('playhead') ||
        trimmed.contains('指定入点') ||
        RegExp(r'(?:在|at)\s*\d+(?:\.\d+)?\s*(?:秒|s\b|sec)', caseSensitive: false).hasMatch(trimmed)) {
      return refuseAudioAppend(
        'AUDIO_APPEND_TAIL_ONLY',
        '本能力仅追加到目标音轨末尾，不支持放到播放头或指定入点',
      );
    }

    final candidates = _matchAudioAppendCandidates(
      trimmed,
      hostContext.mediaBinEntries,
    );
    if (candidates.length != 1) {
      final candidateNames = candidates.isEmpty
          ? [for (final e in hostContext.mediaBinEntries) e.name]
          : [for (final e in candidates) e.name];
      final listed = candidateNames.isEmpty
          ? '（当前素材箱为空）'
          : '候选：${candidateNames.join('、')}';
      return refuseAudioAppend(
        'AUDIO_ASSET_AMBIGUOUS',
        '请明确点名唯一一条素材箱音频素材（$listed）',
      );
    }
    final entry = candidates.single;
    if (entry.type != MediaBinType.audio) {
      return refuseAudioAppend(
        'AUDIO_ASSET_KIND_INVALID',
        '所选素材「${entry.name}」不是独立音频，带画面的视频不走本能力',
      );
    }
    if (entry.offline) {
      return refuseAudioAppend(
        'AUDIO_ASSET_OFFLINE',
        '所选音频素材「${entry.name}」当前处于离线状态',
      );
    }
    final uriLower = entry.source.uri.toLowerCase();
    final isWebEntry = hostContext.isWebOrigin ||
        uriLower.startsWith('blob:') ||
        uriLower.startsWith('http://') ||
        uriLower.startsWith('https://');
    if (isWebEntry && entry.source.durationUs == agentWebPlaceholderDurationUs) {
      return refuseAudioAppend(
        'AUDIO_DURATION_UNVERIFIED',
        'Web 探测的 1 秒占位时长未经核实，不能写入工程文档',
      );
    }
    final bytes = hostContext.mediaBytesByBinId[entry.id];
    if (bytes == null || bytes.isEmpty) {
      return refuseAudioAppend(
        'AUDIO_BYTES_UNAVAILABLE',
        '无法读取所选音频素材「${entry.name}」的真实字节',
      );
    }
    final computedHash = agentAudioBytesSha256Hex(bytes);
    if (computedHash != entry.source.sourceHash) {
      return refuseAudioAppend(
        'AUDIO_BYTES_HASH_MISMATCH',
        '读取的真实字节 SHA-256 与素材记录不一致，已拒绝写入',
      );
    }
    final sig = detectAgentAudioSignature(bytes);
    if (sig == null) {
      return refuseAudioAppend(
        'AUDIO_MIME_UNRECOGNIZED',
        '无法从文件字节签名识别受支持的音频格式（支持 WAV/MP3/M4A/OGG/FLAC）',
      );
    }

    // Resolve target audio track
    final mentionedTracks = <Map>[];
    for (final t in tracks) {
      final tid = t['id'] as String? ?? '';
      final tname = t['name'] as String? ?? '';
      if ((tid.isNotEmpty && lower.contains(tid.toLowerCase())) ||
          (tname.isNotEmpty && lower.contains(tname.toLowerCase()))) {
        mentionedTracks.add(t);
      }
    }
    Map? targetTrack;
    if (mentionedTracks.length == 1) {
      targetTrack = mentionedTracks.single;
    } else if (mentionedTracks.length > 1) {
      return refuseAudioAppend(
        'TARGET_TRACK_REQUIRED',
        '匹配到多条轨道，请明确指定一条目标音轨',
      );
    } else {
      // Check if prompt explicitly named an unknown track id after 到 / to
      final explicitTrackMatch = RegExp(
        r'(?:到|to)\s+([A-Za-z0-9_\-]+)',
        caseSensitive: false,
      ).firstMatch(trimmed);
      if (explicitTrackMatch != null) {
        final rawTrackRef = explicitTrackMatch.group(1)!;
        if (rawTrackRef.toLowerCase() != entry.id.toLowerCase() &&
            rawTrackRef != '时间线' &&
            rawTrackRef.toLowerCase() != 'timeline') {
          return refuseAudioAppend(
            'TRACK_NOT_FOUND',
            '未找到指定的目标轨道：$rawTrackRef',
          );
        }
      }
      final audioTracks = [
        for (final t in tracks)
          if (t['kind'] == 'audio') t,
      ];
      if (audioTracks.length != 1) {
        return refuseAudioAppend(
          'TARGET_TRACK_REQUIRED',
          '未点名目标音轨且当前工程音轨不是恰好一条，请指定目标音轨',
        );
      }
      targetTrack = audioTracks.single;
    }
    if (targetTrack['kind'] != 'audio') {
      return refuseAudioAppend(
        'TRACK_KIND_MISMATCH',
        '目标轨道「${targetTrack['id']}」不是音频轨',
      );
    }
    if (targetTrack['locked'] == true) {
      return refuseAudioAppend(
        'FIELD_LOCKED',
        '目标音轨「${targetTrack['id']}」已锁定，请解锁后重试',
      );
    }
    final targetTrackId = targetTrack['id'] as String;

    final assetId = 'asset-${entry.id}';
    final existingAssets = (json['assets'] as List? ?? const []).cast<Map>();
    if (existingAssets.any((a) => a['id'] == assetId)) {
      return refuseAudioAppend(
        'DUPLICATE_ID',
        '该素材（$assetId）已在工程文档中，本能力不重复导入',
      );
    }

    final blobHash = 'sha256:${entry.source.sourceHash}';
    final rightsId = 'right-agent-append-${entry.id}';
    final channelLayout = switch (entry.source.channels) {
      1 => 'mono',
      2 => 'stereo',
      _ => 'unknown',
    };
    final blob = <String, dynamic>{
      'hash': blobHash,
      'bytes': '${bytes.length}',
      'mime': sig.mime,
      'packagePath': 'originals/${entry.source.sourceHash}',
      'role': 'original',
    };
    final asset = <String, dynamic>{
      'id': assetId,
      'version': '1',
      'name': entry.name,
      'kind': 'audio',
      'originalBlobHash': blobHash,
      'externalLocator': null,
      'streams': [
        {
          'id': '$assetId-audio',
          'type': 'audio',
          'codec': sig.codec,
          'profile': null,
          'timeBase': Q.of(1, entry.source.sampleRate).toJson(),
          'startPTS': '0',
          'duration': Q.of(entry.source.durationUs, 1000000).toJson(),
          'variableFrameRate': false,
          'rotationDeg': 0,
          'nominalFrameRate': null,
          'width': null,
          'height': null,
          'pixelFormat': null,
          'color': null,
          'sampleRate': entry.source.sampleRate,
          'channels': entry.source.channels,
          'channelLayout': channelLayout,
        },
      ],
      'proxyRefs': <Map<String, dynamic>>[],
      'rightsId': rightsId,
      'contentFingerprint': blobHash,
      'status': 'ready',
    };
    final rights = <String, dynamic>{
      'id': rightsId,
      'kind': 'userAttestation',
      'assetIds': [assetId],
      'holder': '',
      'statement': agentAudioAppendRightsAttestationStatement,
      'evidenceBlobHash': null,
      'providerTermsRef': null,
      'allowedUses': hostContext.audioRightsAttested
          ? const ['edit', 'export']
          : const <String>[],
      'territories': const <String>[],
      'expiresAt': null,
      'consentId': null,
      'verified': false,
    };
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-append-audio-asset',
          capabilityId: 'timeline.audio.appendAsset',
          args: {
            'asset': asset,
            'blob': blob,
            'rights': rights,
            'targetTrackId': targetTrackId,
          },
        ),
      ],
    );
  }

  // Step 4B: timeline.clip.paste routing (host-supplied session clipboard only)
  final wantsPaste =
      trimmed.contains('粘贴') || RegExp(r'\bpaste\b').hasMatch(lower);
  if (wantsPaste) {
    TimelineEditPlan refusePaste(String reason) => TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: reason,
      steps: const [
        TimelinePlanStep(
          stepId: 's1-unrecognized',
          capabilityId: 'timeline.intent.unrecognized',
          args: {},
        ),
      ],
    );

    // Reject forged model-supplied payloads in prompt text
    if (trimmed.contains('{') ||
        lower.contains('"clipids"') ||
        lower.contains('"projectid"') ||
        lower.contains('payload:')) {
      return refusePaste('拒绝接受模型伪造的剪贴板载荷，请使用工作台会话剪贴板');
    }
    if (hostContext == null || !hostContext.usesWorkbenchPort) {
      return refusePaste('外部端口不支持会话剪贴板粘贴');
    }
    final clipSnap = hostContext.clipboard;
    if (clipSnap == null || clipSnap.draftId != hostContext.draftId) {
      return refusePaste('会话剪贴板为空或不属于当前工程');
    }

    final mode = (trimmed.contains('覆盖') || lower.contains('overwrite'))
        ? 'overwrite'
        : ((trimmed.contains('插入') ||
                  trimmed.contains('波纹') ||
                  lower.contains('insert'))
              ? 'insert'
              : 'reject');

    // Parse optional explicit target time (e.g. "5 秒" / "5s"), else playhead
    Q pasteAt = anchor;
    final secMatch = RegExp(
      r'(\d+(?:\.\d+)?)\s*(?:秒|sec(?:ond)?s?\b|s\b)',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (secMatch != null) {
      final parsedSec = _decimalStringToNonNegativeQ(secMatch.group(1)!);
      if (parsedSec != null) pasteAt = parsedSec;
    }

    // Optional targetTrackMap when user explicitly names a destination track
    Map<String, String>? targetTrackMap;
    final trackById = <String, Map>{
      for (final t in tracks)
        if (t['id'] is String) t['id'] as String: t,
    };
    final mentionedDestTracks = <Map>[];
    for (final t in tracks) {
      final tid = t['id'] as String? ?? '';
      final tname = t['name'] as String? ?? '';
      if ((tid.isNotEmpty &&
              (trimmed.contains('到 $tid') ||
                  trimmed.contains('到$tid') ||
                  lower.contains('to ${tid.toLowerCase()}'))) ||
          (tname.isNotEmpty &&
              (trimmed.contains('到 $tname') || trimmed.contains('到$tname')))) {
        mentionedDestTracks.add(t);
      }
    }
    if (mentionedDestTracks.length > 1) {
      return refusePaste('目标轨道不唯一，请指定单条目标轨道');
    }
    if (mentionedDestTracks.length == 1) {
      final dest = mentionedDestTracks.single;
      final destId = dest['id'] as String;
      final destKind = dest['kind'];
      final srcTracks = clipSnap.payload.tracks;
      final map = <String, String>{};
      for (final srcTrackId in srcTracks) {
        final srcTrack = trackById[srcTrackId];
        if (srcTrack == null || srcTrack['kind'] != destKind) {
          return refusePaste('跨类型轨道粘贴被拒绝（源轨与目标轨类型不一致）');
        }
        map[srcTrackId] = destId;
      }
      targetTrackMap = map;
    }

    final args = <String, Object?>{
      'payload': clipSnap.payload.toJson(),
      'at': pasteAt.toJson(),
      'mode': mode,
    };
    if (targetTrackMap != null && targetTrackMap.isNotEmpty) {
      args['targetTrackMap'] = targetTrackMap;
    }
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-paste',
          capabilityId: 'timeline.clip.paste',
          args: args,
        ),
      ],
    );
  }

  // Step 4C: timeline.nest.commitWriteback routing (real nestedEntryStack only)
  final wantsNestWriteback =
      trimmed.contains('写回嵌套') ||
      trimmed.contains('嵌套写回') ||
      trimmed.contains('提交嵌套') ||
      trimmed.contains('写回父序列') ||
      lower.contains('commit nest') ||
      lower.contains('nest writeback');
  if (wantsNestWriteback) {
    TimelineEditPlan refuseNest(String reason) => TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: reason,
      steps: const [
        TimelinePlanStep(
          stepId: 's1-unrecognized',
          capabilityId: 'timeline.intent.unrecognized',
          args: {},
        ),
      ],
    );

    if (hostContext == null || !hostContext.usesWorkbenchPort) {
      return refuseNest('外部端口不支持嵌套写回');
    }
    final nested = hostContext.nestedState;
    if (nested == null ||
        nested.layers.isEmpty ||
        nested.draftId != hostContext.draftId) {
      return refuseNest('当前未进入嵌套子序列（禁止回落到首个复合片段）');
    }
    final topPolicy = nested.layers.last.lengthPolicy;
    if (nested.durationChanged && topPolicy == null) {
      return refuseNest('子序列时长已变化，请先选择 clamp / extend / ripple 策略');
    }
    final mappedPolicy = switch (topPolicy) {
      'clamp' => 'trim',
      'extend' => 'ripple',
      'ripple' => 'ripple',
      _ => null,
    };
    final entryPath = [
      for (final l in nested.layers)
        {'nestClipId': l.nestClipId, 'pinnedVersion': l.pinnedVersion},
    ];
    final layerPolicies = [
      for (final l in nested.layers)
        <String, Object?>{
          'nestClipId': l.nestClipId,
          if (nested.durationChanged && mappedPolicy != null)
            'lengthPolicy': mappedPolicy,
        },
    ];
    final args = <String, Object?>{
      'entryPath': entryPath,
      'editedChildSequence': agentJsonDecode(agentJsonEncode(nested.editedChildSequence)),
      'layerPolicies': layerPolicies,
    };
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-nest-writeback',
          capabilityId: 'timeline.nest.commitWriteback',
          args: args,
        ),
      ],
    );
  }

  String? resolveAg5SingleTargetId() {
    if (ag5ValidSelected.length >= 2) return null;
    if (ag5ValidSelected.length == 1) return ag5ValidSelected.single.id;
    if (playhead != null) {
      return (resolveClipAtPlayhead('video', playhead).clip?['id'] as String?) ??
          (resolveClipAtPlayhead('audio', playhead).clip?['id'] as String?);
    }
    return (firstClipOfKind('video')?['id'] as String?) ??
        (firstClipOfKind('audio')?['id'] as String?);
  }

  Q? itemStart(Map item) {
    final range = item['timelineRange'];
    if (range is! Map) return null;
    final rawStart = range['start'];
    if (rawStart is! Map) return null;
    return Q.fromJson(Map<String, dynamic>.from(rawStart));
  }

  Q? itemEnd(Map item) {
    final range = item['timelineRange'];
    if (range is! Map) return null;
    final rawStart = range['start'];
    final rawDur = range['duration'];
    if (rawStart is! Map || rawDur is! Map) return null;
    return Q.fromJson(Map<String, dynamic>.from(rawStart)) +
        Q.fromJson(Map<String, dynamic>.from(rawDur));
  }

  bool containsHalfOpen(Map item, Q pos) {
    final start = itemStart(item);
    final end = itemEnd(item);
    if (start == null || end == null) return false;
    return pos >= start && pos < end;
  }

  bool containsInterior(Map item, Q pos) {
    final start = itemStart(item);
    final end = itemEnd(item);
    if (start == null || end == null) return false;
    return pos > start && pos < end;
  }

  TimelineEditPlan unrecognizedPlan() => TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: const [
          TimelinePlanStep(
            stepId: 's1-unrecognized',
            capabilityId: 'timeline.intent.unrecognized',
            args: {},
          ),
        ],
      );


  TimelineEditPlan ag6Step(String stepId, String capabilityId, Map<String, Object?> args) =>
      TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(stepId: stepId, capabilityId: capabilityId, args: args),
        ],
      );

  bool ag6MentionsTrack() =>
      trimmed.contains('轨') || lower.contains('track');

  Map? ag6ResolveTrack() {
    final named = <Map>[];
    for (final t in tracks) {
      final id = t['id'] as String? ?? '';
      final name = t['name'] as String? ?? '';
      if ((id.isNotEmpty && trimmed.contains(id)) ||
          (name.isNotEmpty && trimmed.contains(name))) {
        named.add(t);
      }
    }
    if (named.length > 1) return null;
    if (named.length == 1) return named.single;

    final ordinal = RegExp(r'第\s*(\d+)\s*条\s*(音频轨|视频轨|画中画|字幕轨)').firstMatch(trimmed) ??
        RegExp(r'(音频轨|视频轨|字幕轨)\s*(\d+)').firstMatch(trimmed);
    if (ordinal != null) {
      final a = ordinal.group(1)!;
      final b = ordinal.group(2)!;
      final digits = RegExp(r'^\d+$').hasMatch(a) ? a : b;
      final kindWord = RegExp(r'^\d+$').hasMatch(a) ? b : a;
      final index = int.parse(digits);
      final kind = kindWord.contains('音频')
          ? 'audio'
          : kindWord.contains('字幕')
              ? 'caption'
              : 'video';
      final same = [for (final t in tracks) if (t['kind'] == kind) t];
      if (index < 1 || index > same.length) return null;
      return same[index - 1];
    }

    if (trimmed.contains('主轨') || trimmed.contains('主视频轨') || trimmed.contains('主轨道')) {
      if (tracks.isNotEmpty && tracks.first['kind'] == 'video') return tracks.first;
      return null;
    }

    if (ag5ValidSelected.isNotEmpty) {
      final trackIds = <String>{};
      for (final sel in ag5ValidSelected) {
        for (final t in tracks) {
          final items = (t['items'] as List? ?? const []).cast<Map>();
          if (items.any((item) => item['id'] == sel.id)) {
            final id = t['id'] as String?;
            if (id != null) trackIds.add(id);
          }
        }
      }
      if (trackIds.length > 1) return null;
      if (trackIds.length == 1) {
        for (final t in tracks) {
          if (t['id'] == trackIds.single) return t;
        }
      }
    }

    final wantsAudio = trimmed.contains('音频轨') || lower.contains('audio track');
    final wantsCaption = trimmed.contains('字幕轨') ||
        lower.contains('caption track') ||
        lower.contains('subtitle track');
    final wantsVideo = trimmed.contains('视频轨') ||
        trimmed.contains('画中画') ||
        lower.contains('video track');
    final kinds = <String>[
      if (wantsAudio) 'audio',
      if (wantsVideo) 'video',
      if (wantsCaption) 'caption',
    ];
    if (kinds.length != 1) return null;
    final same = [for (final t in tracks) if (t['kind'] == kinds.single) t];
    if (same.length == 1) return same.single;
    return null;
  }

  bool ag6SyncLockPhrase() =>
      trimmed.contains('同步锁定') ||
      trimmed.contains('同步锁') ||
      lower.contains('sync lock') ||
      lower.contains('sync-lock');

  bool ag6HidePhrase() =>
      trimmed.contains('隐藏') || trimmed.contains('显示轨道');

  // G0. Caption-track guard before caption writes, plus adding a caption track.
  final ag6AddWords = trimmed.contains('新增') ||
      trimmed.contains('添加') ||
      trimmed.contains('新建') ||
      trimmed.contains('加一条') ||
      trimmed.contains('加一个') ||
      RegExp(r'\b(add|new)\s+track\b').hasMatch(lower);
  if (trimmed.contains('字幕轨') && ag6AddWords) {
    return unrecognizedPlan();
  }
  final ag6G0Verb = trimmed.contains('锁定') ||
      trimmed.contains('解锁') ||
      trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      trimmed.contains('静音') ||
      trimmed.contains('独奏') ||
      trimmed.contains('隐藏') ||
      lower.contains('lock') ||
      lower.contains('unlock') ||
      lower.contains('mute') ||
      lower.contains('solo');
  if ((trimmed.contains('字幕轨') ||
          lower.contains('caption track') ||
          lower.contains('subtitle track')) &&
      ag6G0Verb) {
    if (ag6HidePhrase() || ag6SyncLockPhrase()) return unrecognizedPlan();
    final target = ag6ResolveTrack();
    if (target == null) return unrecognizedPlan();
    final trackId = target['id'] as String?;
    if (trackId == null) return unrecognizedPlan();
    final isDelete = trimmed.contains('删除') ||
        trimmed.contains('删掉') ||
        trimmed.contains('移除') ||
        lower.contains('delete') ||
        lower.contains('remove');
    if (isDelete) {
      final args = <String, Object?>{'trackId': trackId};
      if (trimmed.contains('连同内容') ||
          trimmed.contains('包括轨道内容') ||
          trimmed.contains('连同轨道上的片段') ||
          trimmed.contains('强制删除')) {
        args['contentPolicy'] = 'removeContents';
      }
      return ag6Step('s1-track-remove', 'timeline.track.remove', args);
    }
    final unlock = trimmed.contains('解锁') ||
        trimmed.contains('取消锁定') ||
        lower.contains('unlock');
    final lock = trimmed.contains('锁定') || lower.contains('lock');
    if (unlock || lock) {
      if (unlock && trimmed.contains('锁定') && !trimmed.contains('取消锁定') && !trimmed.contains('解锁')) {
        return unrecognizedPlan();
      }
      if (unlock && lock && !trimmed.contains('解锁') && !trimmed.contains('取消锁定')) {
        return unrecognizedPlan();
      }
      return ag6Step('s1-track-state', 'timeline.track.setState', {
        'trackId': trackId,
        'locked': !unlock,
      });
    }
    final parsed = _parseTrackMuteSoloIntent(trimmed, lower);
    if (parsed == null) return unrecognizedPlan();
    final args = <String, Object?>{'trackId': trackId};
    if (parsed.muted != null) args['muted'] = parsed.muted;
    if (parsed.solo != null) args['solo'] = parsed.solo;
    return ag6Step('s1-visual-mute-solo', 'timeline.track.setVisualMuteSolo', args);
  }


  // AG7 H6. Canvas background color, after G0 and before 1. caption.
  // Prompts mentioning 字幕 / caption / subtitle or rename are not taken over.
  final ag7MentionsCaption = trimmed.contains('字幕') ||
      lower.contains('caption') ||
      lower.contains('subtitle');
  final ag7MentionsRename =
      trimmed.contains('重命名') || trimmed.contains('改名') || lower.contains('rename');
  final ag7BackgroundPhrase = trimmed.contains('背景色') ||
      trimmed.contains('背景颜色') ||
      trimmed.contains('画布背景') ||
      trimmed.contains('画布颜色') ||
      lower.contains('background color') ||
      lower.contains('canvas background');
  if (ag7BackgroundPhrase && !ag7MentionsCaption && !ag7MentionsRename) {
    List<num>? rgba;
    var ambiguous = false;
    final hex = RegExp(r'#([0-9a-fA-F]{8}|[0-9a-fA-F]{6}|[0-9a-fA-F]{3})(?![0-9a-fA-F])')
        .firstMatch(trimmed);
    if (hex != null) {
      var h = hex.group(1)!;
      if (h.length == 3) {
        h = '${h[0]}${h[0]}${h[1]}${h[1]}${h[2]}${h[2]}';
      }
      final r = int.parse(h.substring(0, 2), radix: 16) / 255;
      final g = int.parse(h.substring(2, 4), radix: 16) / 255;
      final b = int.parse(h.substring(4, 6), radix: 16) / 255;
      num a = 1;
      if (h.length == 8) {
        final aa = int.parse(h.substring(6, 8), radix: 16);
        if (aa != 0xFF) a = aa / 255;
      }
      rgba = [r, g, b, a];
    } else {
      final names = <List<String>, List<num>>{
        ['黑', 'black']: [0, 0, 0, 1],
        ['白', 'white']: [1, 1, 1, 1],
        ['红', 'red']: [1, 0, 0, 1],
        ['绿', 'green']: [0, 1, 0, 1],
        ['蓝', 'blue']: [0, 0, 1, 1],
        ['黄', 'yellow']: [1, 1, 0, 1],
        ['灰', 'gray', 'grey']: [0.5, 0.5, 0.5, 1],
      };
      final hits = <List<num>>[];
      names.forEach((words, value) {
        if (words.any((w) => lower.contains(w))) hits.add(value);
      });
      if (hits.length >= 2) {
        ambiguous = true;
      } else if (hits.length == 1) {
        rgba = hits.single;
      } else if (trimmed.contains('透明') || lower.contains('transparent')) {
        // Transparent is routed as-is; the document layer rejects it with
        // TIMELINE_BACKGROUND_UNSUPPORTED, shown inline on the approval card.
        rgba = [0, 0, 0, 0];
      }
    }
    if (ambiguous || rgba == null) return unrecognizedPlan();
    return ag6Step('s1-background-rgba', 'timeline.project.setBackgroundRgba', {
      'rgba': rgba,
    });
  }

  // W1 (AG20). Sequence file LUT preset / inline .cube routing via
  // timeline.effect.setFileLut, before V1 (AG19) and AG14.
  final ag20Plan = _ag20BuildSetFileLutPlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag20Plan != null) return ag20Plan;

  // V1 (AG19). Audio track to bus routing via timeline.audio.setBusRoutes, before U1 (AG18).
  final ag19Plan = _ag19BuildAudioBusRoutePlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    tracks: tracks,
    selected: ag5ValidSelected,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag19Plan != null) return ag19Plan;

  // U1 (AG18). Caption style enable / disable toggle, before S1 (AG16).
  // Only flips SetCaptionStyle.enabled and keeps existing parameters.
  final ag18Plan = _ag18BuildCaptionStyleTogglePlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selectedClipIds: selectedClipIds,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag18Plan != null) return ag18Plan;

  // S1 (AG16). Caption style set (timeline.caption.setStyle), after AG7 H6 and
  // before R1 (AG15), so style setting and style field wording is not returned
  // as unrecognized by AG15 and is not swallowed as a new caption.
  // Removal wording is left to AG15 removeStyle; motion wording is left to
  // AG15 setMotion; style enable / disable wording is not taken over.
  final ag16Plan = _ag16BuildCaptionSetStylePlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selectedClipIds: selectedClipIds,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag16Plan != null) return ag16Plan;

  // R1 (AG15). Caption style removal and caption motion set / clear, after
  // AG7 H6 and before 1. Caption so style / motion wording is not treated as
  // a new caption.
  final ag15Plan = _ag15BuildCaptionStyleMotionPlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selectedClipIds: selectedClipIds,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag15Plan != null) return ag15Plan;

  // 1. Caption intent -> timeline.caption.set (preserves existing captions,
  //    automatic: true protects manual fields, zero burn-in).
  if (trimmed.contains('字幕') || lower.contains('caption') || lower.contains('subtitle')) {
    final existing = <Map<String, Object?>>[
      for (final raw in (json['captions'] as List? ?? const []).cast<Map>())
        _captionMapToCapabilityArg(raw),
    ];
    final cueText = _extractPayloadAfterColon(trimmed) ?? trimmed;
    existing.add({
      'id': 'agent-cue-$sequence',
      'start': anchor.toJson(),
      'duration': Q.of(3).toJson(),
      'text': cueText,
      'language': 'zh',
    });
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-caption',
          capabilityId: 'timeline.caption.set',
          args: {
            'automatic': true,
            'cues': existing,
          },
        ),
      ],
    );
  }

  // N1 (AG11). Static crop / basic color and crop / basic color raster
  // keyframe add and remove (placed after 1 caption and before K1 AG8, so
  // crop / color keyframe wording is handled here instead of failing closed
  // inside K1, and before 2 marker, 4 trim and 6 delete). Only crop /
  // basic-color words take over; once taken over, ambiguous type, non-unique
  // target, missing or ambiguous parameters and static delete verbs fail
  // closed here and never fall through to later branches.
  final ag11Plan = _ag11BuildCropColorPlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selected: ag5ValidSelected,
    playhead: playhead,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag11Plan != null) return ag11Plan;

  // O1 (AG12). Clip mask set / remove, mask transform and mask transform
  // keyframe add / remove (placed after N1 AG11 and before K1 AG8, so mask
  // keyframe wording is handled here instead of failing closed inside K1,
  // and before 2 marker, 4 trim and 6 delete, so 「删除蒙版」 never falls into
  // clip.delete). Only mask words take over; once taken over, a non-unique
  // target, an unresolved mask blob, missing or ambiguous parameters, shape
  // or feather words and conflicting flags fail closed here and never fall
  // through to later branches.
  final ag12Plan = _ag12BuildMaskPlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selected: ag5ValidSelected,
    playhead: playhead,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag12Plan != null) return ag12Plan;

  // P1 (AG13). Compound clip make / nest upgrade. After O1 (AG12) and before
  // K1 (AG8). Marker prompts that mention 复合片段 stay on marker.set.
  final ag13Plan = _ag13BuildNestPlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selected: ag5ValidSelected,
    selectedClipIds: selectedClipIds,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag13Plan != null) return ag13Plan;

  // T1 (AG17). Set speed curve presets (timeline.effect.setSpeedCurve), placed
  // after P1 (AG13) and before Q1 (AG14), so a closed preset request is routed
  // before AG14 returns unrecognized for set-curve wording. Removal, enable /
  // disable, keyframe, LUT and curve wording without exactly one preset yield.
  final ag17Plan = _ag17BuildSpeedCurveSetPlan(
    trimmed: trimmed,
    lower: lower,
    selected: ag5ValidSelected,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag17Plan != null) return ag17Plan;

  // Q1 (AG14). Remove speed curve, remove sequence file LUT, and effect
  // enable / disable (placed after P1 AG13 and before K1 AG8, so
  // 「曲线变速关键帧」 fails closed here instead of falling into K1).
  // Mask, marker and caption wording yields to the existing branches.
  final ag14Plan = _ag14BuildEffectPlan(
    trimmed: trimmed,
    lower: lower,
    json: json,
    selected: ag5ValidSelected,
    step: ag6Step,
    unrecognized: unrecognizedPlan,
  );
  if (ag14Plan != null) return ag14Plan;

  // K1 (AG8). Keyframe intent -> timeline.keyframe.* (placed after 1 caption
  // and before 2 marker, so 「关键帧打点」 never falls into marker.set and
  // 「删除…关键帧」 never falls into clip.delete). Once the prompt mentions
  // 关键帧 / keyframe, incomplete or ambiguous requests fail closed here and
  // never fall through to later branches.
  if (trimmed.contains('关键帧') || lower.contains('keyframe')) {
    final ag8Plan = _ag8BuildKeyframePlan(
      trimmed: trimmed,
      lower: lower,
      json: json,
      selected: ag5ValidSelected,
      playhead: playhead,
      step: ag6Step,
    );
    return ag8Plan ?? unrecognizedPlan();
  }

  // M1 (AG10). Iris / clock / luma wipe transition add and remove (placed
  // after K1 keyframe and before L1 AG9, so 「光圈推入转场」 is taken over here
  // and fails closed instead of being rewritten as setPush by L1, and before
  // 2 marker, G1 wipe and 2b dissolve). Only explicit remaining-wipe type
  // words take over; once taken over, missing duration, missing or
  // out-of-range explicit luma softness, ambiguous cut or conflicting types
  // fail closed here and never fall through to later branches.
  final ag10Kind = _ag10RemainingWipeKind(trimmed, lower);
  if (ag10Kind != null) {
    final ag10Plan = _ag10BuildRemainingWipePlan(
      kind: ag10Kind,
      trimmed: trimmed,
      lower: lower,
      json: json,
      selected: ag5ValidSelected,
      playhead: playhead,
      step: ag6Step,
    );
    return ag10Plan ?? unrecognizedPlan();
  }

  // L1 (AG9). Push / slide / dip-to-color / zoom transition add and remove
  // (placed after K1 keyframe and before 2 marker, and therefore before G1
  // wipe, 2b dissolve, 2d transform, 2f slide and 6 delete). Only explicit
  // transition-type words (推入 / 滑动转场 / 闪黑 / 闪白 / dip to color /
  // 缩放转场 and the English equivalents) take over; once taken over, missing
  // duration, ambiguous cut or conflicting parameters fail closed here and
  // never fall through to later branches.
  final ag9Kind = _ag9TransitionKind(trimmed, lower);
  if (ag9Kind != null) {
    final ag9Plan = _ag9BuildTransitionPlan(
      kind: ag9Kind,
      trimmed: trimmed,
      lower: lower,
      json: json,
      selected: ag5ValidSelected,
      playhead: playhead,
      step: ag6Step,
    );
    return ag9Plan ?? unrecognizedPlan();
  }

  // 2. Marker intent -> timeline.marker.set (edit or add, preserving colorRGBA & anchor).
  if (trimmed.contains('标记') || trimmed.contains('打点') || lower.contains('marker')) {
    return _buildAgentMarkerPlan(
      trimmed: trimmed,
      lower: lower,
      json: json,
      seqId: seqId,
      anchor: anchor,
      planId: planId,
      rev: rev,
      sequence: sequence,
    );
  }


  // G1. Wipe transition, before dissolve because "擦除转场" contains "转场".
  final ag6WipeWord = trimmed.contains('擦除') || lower.contains('wipe');
  final ag6OtherWipe = trimmed.contains('亮度') ||
      lower.contains('luma') ||
      trimmed.contains('圆形') ||
      trimmed.contains('光圈') ||
      lower.contains('iris') ||
      trimmed.contains('时钟') ||
      lower.contains('clock');
  if (ag6WipeWord && !ag6OtherWipe) {
    final isRemove = trimmed.contains('删除') ||
        trimmed.contains('移除') ||
        trimmed.contains('去掉') ||
        trimmed.contains('取消') ||
        lower.contains('remove') ||
        lower.contains('delete');
    if (isRemove) {
      final effects = [
        for (final e in (json['effects'] as List? ?? const []))
          if (e is Map && e['type'] == 'studio.fx/wipeTransition') e,
      ];
      String? effectId;
      final selectedIds = [for (final sel in ag5ValidSelected) sel.id];
      if (selectedIds.length == 2) {
        final sel = selectedIds.toSet();
        final matched = [
          for (final e in effects)
            if (e['parameters'] is Map &&
                sel.contains((e['parameters'] as Map)['leftClipId']) &&
                sel.contains((e['parameters'] as Map)['rightClipId']))
              e,
        ];
        if (matched.length == 1) {
          effectId = matched.single['id'] as String?;
        } else {
          return unrecognizedPlan();
        }
      } else if (effects.length == 1) {
        effectId = effects.single['id'] as String?;
      } else if (playhead != null) {
        final atCut = [
          for (final e in effects)
            if (e['parameters'] is Map &&
                (e['parameters'] as Map)['cut'] is Map &&
                Q.fromJson(Map<String, dynamic>.from((e['parameters'] as Map)['cut'] as Map)) == playhead)
              e,
        ];
        if (atCut.length == 1) effectId = atCut.single['id'] as String?;
      }
      if (effectId == null) return unrecognizedPlan();
      return ag6Step('s1-remove-wipe', 'timeline.transition.removeWipe', {
        'effectId': effectId,
      });
    }
    if (trimmed.contains('羽化') || trimmed.contains('柔化') || trimmed.contains('软边')) {
      return unrecognizedPlan();
    }
    final direction = _ag6WipeDirection(trimmed);
    if (direction == '') return unrecognizedPlan();
    final total = _ag6WipeTotal(trimmed, _rootSequenceFrameRate(json));
    if (total == null || total <= Q.of(0)) return unrecognizedPlan();
    final fps = _rootSequenceFrameRate(json);
    final before = fps.quantize(total / Q.of(2), Rounding.tiesToEven);
    final after = total - before;
    if (before + after <= Q.of(0)) return unrecognizedPlan();
    final pair = _resolveAdjacentVideoClipPair(
      json: json,
      playhead: playhead,
      selectedClipIds: [for (final sel in ag5ValidSelected) sel.id],
    );
    if (pair == null) return unrecognizedPlan();
    final args = <String, Object?>{
      'leftClipId': pair.leftClipId,
      'rightClipId': pair.rightClipId,
      'before': before.toJson(),
      'after': after.toJson(),
    };
    if (direction != null) args['direction'] = direction;
    return ag6Step('s1-set-wipe', 'timeline.transition.setWipe', args);
  }

  // 2b. Dissolve transition intents -> timeline.transition.removeDissolve / setDissolve
  //     (placed before rippleDelete/delete so "删除叠化转场" is never hijacked by clip.delete).
  final hasTransitionKeyword = trimmed.contains('叠化') ||
      trimmed.contains('转场') ||
      lower.contains('dissolve');
  if (hasTransitionKeyword) {
    final isRemoveDissolve = trimmed.contains('删除') ||
        trimmed.contains('移除') ||
        trimmed.contains('去掉') ||
        trimmed.contains('取消') ||
        lower.contains('remove') ||
        lower.contains('delete');
    if (isRemoveDissolve) {
      final transitionId = _resolveDissolveTransitionId(
        json: json,
        playhead: playhead,
        selectedClipIds: [for (final s in validSelected) s.id],
      );
      if (transitionId == null) return unrecognizedPlan();
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-remove-dissolve',
            capabilityId: 'timeline.transition.removeDissolve',
            args: {'transitionId': transitionId},
          ),
        ],
      );
    }

    final pair = _resolveAdjacentVideoClipPair(
      json: json,
      playhead: playhead,
      selectedClipIds: [
        for (final s in validSelected)
          if (s.kind == 'video') s.id,
      ],
    );
    if (pair == null) return unrecognizedPlan();
    final totalSec = _parseTransitionDurationSec(trimmed);
    if (totalSec == null) return unrecognizedPlan();
    final fps = _rootSequenceFrameRate(json);
    final halfQ = _doubleSecondsToQ(totalSec / 2.0);
    final oneFrame = fps.frameTime(BigInt.one);
    var quantizedHalf = fps.quantize(halfQ, Rounding.tiesToEven);
    if (quantizedHalf <= Q.of(0)) {
      quantizedHalf = oneFrame;
    }
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-set-dissolve',
          capabilityId: 'timeline.transition.setDissolve',
          args: {
            'leftClipId': pair.leftClipId,
            'rightClipId': pair.rightClipId,
            'before': quantizedHalf.toJson(),
            'after': quantizedHalf.toJson(),
          },
        ),
      ],
    );
  }

  // 2c. Opacity intent -> timeline.clip.setOpacity (AG3 single-selection priority, fail-closed).
  if (trimmed.contains('不透明度') ||
      trimmed.contains('透明度') ||
      lower.contains('opacity')) {
    final selectedVideo = [
      for (final s in validSelected)
        if (s.kind == 'video') s,
    ];
    if (selectedVideo.length >= 2) return unrecognizedPlan();
    final opacityValue = _parseOpacityValue(trimmed);
    if (opacityValue == null) return unrecognizedPlan();
    final targetId = selectedVideo.length == 1
        ? selectedVideo.single.id
        : (playhead != null
                ? (resolveClipAtPlayhead('video', playhead).clip?['id'] as String?)
                : null) ??
            (firstClipOfKind('video')?['id'] as String?);
    if (targetId == null) return unrecognizedPlan();
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-opacity',
          capabilityId: 'timeline.clip.setOpacity',
          args: {'clipId': targetId, 'value': opacityValue},
        ),
      ],
    );
  }

  // 2d. Transform intent -> timeline.clip.setTransform (scale / rotation / identity reset).
  final isResetTransform = trimmed.contains('重置变换') ||
      trimmed.contains('恢复默认画面') ||
      trimmed.contains('恢复画面') ||
      lower.contains('reset transform');
  final isTransformIntent = isResetTransform ||
      trimmed.contains('缩放') ||
      trimmed.contains('放大') ||
      trimmed.contains('缩小') ||
      trimmed.contains('旋转') ||
      lower.contains('scale') ||
      lower.contains('rotate');
  if (isTransformIntent) {
    final selectedVideo = [
      for (final s in validSelected)
        if (s.kind == 'video') s,
    ];
    if (selectedVideo.length >= 2) return unrecognizedPlan();
    final targetId = selectedVideo.length == 1
        ? selectedVideo.single.id
        : (playhead != null
                ? (resolveClipAtPlayhead('video', playhead).clip?['id'] as String?)
                : null) ??
            (firstClipOfKind('video')?['id'] as String?);
    if (targetId == null) return unrecognizedPlan();
    final Map<String, Object?> args;
    if (isResetTransform) {
      args = {
        'clipId': targetId,
        'translateX': 0.0,
        'translateY': 0.0,
        'scaleX': 1.0,
        'scaleY': 1.0,
        'rotationDeg': 0.0,
        'anchorX': 0.0,
        'anchorY': 0.0,
      };
    } else {
      final parsed = _parseTransformArgs(trimmed);
      if (parsed == null) return unrecognizedPlan();
      args = {'clipId': targetId, ...parsed};
    }
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-transform',
          capabilityId: 'timeline.clip.setTransform',
          args: args,
        ),
      ],
    );
  }

  // 2e. Slip intent -> timeline.clip.slip (before slide so "滑移" is never misclassified).
  if (trimmed.contains('滑移') || RegExp(r'\bslip\b').hasMatch(lower)) {
    final sourceDelta =
        _parseAg5SignedDelta(trimmed, _rootSequenceFrameRate(json));
    final targetId = resolveAg5SingleTargetId();
    if (sourceDelta == null || targetId == null) return unrecognizedPlan();
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-slip',
          capabilityId: 'timeline.clip.slip',
          args: {
            'clipId': targetId,
            'sourceDelta': sourceDelta.toJson(),
          },
        ),
      ],
    );
  }

  // 2f. Slide intent -> timeline.clip.slide (requires touching left & right neighbors on same track).
  if (trimmed.contains('滑动') || RegExp(r'\bslide\b').hasMatch(lower)) {
    final delta = _parseAg5SignedDelta(trimmed, _rootSequenceFrameRate(json));
    final targetId = resolveAg5SingleTargetId();
    if (delta == null || targetId == null) return unrecognizedPlan();
    final triple = _resolveSlideTriple(json: json, clipId: targetId);
    if (triple == null) return unrecognizedPlan();
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-slide',
          capabilityId: 'timeline.clip.slide',
          args: {
            'leftClipId': triple.leftClipId,
            'clipId': targetId,
            'rightClipId': triple.rightClipId,
            'delta': delta.toJson(),
          },
        ),
      ],
    );
  }

  // 2g. Roll intent -> timeline.clip.roll (moves shared cut between adjacent clips; total duration unchanged).
  if (trimmed.contains('滚动剪辑') ||
      trimmed.contains('滚动编辑') ||
      RegExp(r'\broll\b').hasMatch(lower)) {
    final delta = _parseAg5SignedDelta(trimmed, _rootSequenceFrameRate(json));
    if (delta == null) return unrecognizedPlan();
    final pair = _resolveRollClipPair(
      json: json,
      playhead: playhead,
      selectedClipIds: [for (final s in ag5ValidSelected) s.id],
    );
    if (pair == null) return unrecognizedPlan();
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-roll',
          capabilityId: 'timeline.clip.roll',
          args: {
            'leftClipId': pair.leftClipId,
            'rightClipId': pair.rightClipId,
            'delta': delta.toJson(),
          },
        ),
      ],
    );
  }

  // 2h. Ripple trim intent -> timeline.clip.rippleTrim (before rippleDelete & normal trim).
  if (trimmed.contains('波纹修剪') ||
      RegExp(r'\bripple\s+trim\b').hasMatch(lower)) {
    final isIn = trimmed.contains('开头') ||
        trimmed.contains('入点') ||
        trimmed.contains('左侧') ||
        RegExp(r'\bin\b').hasMatch(lower);
    final isOut = trimmed.contains('结尾') ||
        trimmed.contains('出点') ||
        trimmed.contains('右侧') ||
        RegExp(r'\bout\b').hasMatch(lower);
    if (isIn == isOut) return unrecognizedPlan();
    final delta = _parseAg5SignedDelta(trimmed, _rootSequenceFrameRate(json));
    final targetId = resolveAg5SingleTargetId();
    if (delta == null || targetId == null) return unrecognizedPlan();
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-ripple-trim',
          capabilityId: 'timeline.clip.rippleTrim',
          args: {
            'clipId': targetId,
            'edge': isIn ? 'in' : 'out',
            'delta': delta.toJson(),
          },
        ),
      ],
    );
  }


  // G2. Track add / remove / lock, before ripple delete and clip.delete.
  final ag6TrackWord = ag6MentionsTrack();
  final ag6IsAdd = ag6TrackWord && ag6AddWords;
  final ag6IsRemove = ag6TrackWord &&
      (trimmed.contains('删除') ||
          trimmed.contains('删掉') ||
          trimmed.contains('移除') ||
          lower.contains('remove') ||
          lower.contains('delete'));
  final ag6IsLock = ag6TrackWord &&
      (trimmed.contains('锁定') ||
          trimmed.contains('解锁') ||
          lower.contains('lock') ||
          lower.contains('unlock'));
  final ag6IsHide = ag6TrackWord && (trimmed.contains('隐藏') || trimmed.contains('显示'));
  if (ag6IsHide && !ag6IsAdd) return unrecognizedPlan();
  if (ag6IsAdd || ag6IsRemove || ag6IsLock) {
    if (ag6SyncLockPhrase()) return unrecognizedPlan();
    if (ag6IsAdd) {
      final audio = trimmed.contains('音频') || lower.contains('audio');
      final video = trimmed.contains('视频') ||
          trimmed.contains('画中画') ||
          lower.contains('video');
      if (trimmed.contains('字幕') || audio == video) return unrecognizedPlan();
      final args = <String, Object?>{'kind': audio ? 'audio' : 'video'};
      final nameMatch = RegExp(r'(?:命名为|名叫|叫做|名称[:：])\s*(\S+)').firstMatch(trimmed);
      if (nameMatch != null) args['name'] = nameMatch.group(1);
      return ag6Step('s1-track-add', 'timeline.track.add', args);
    }
    final target = ag6ResolveTrack();
    if (target == null) return unrecognizedPlan();
    final trackId = target['id'] as String?;
    if (trackId == null) return unrecognizedPlan();
    if (ag6IsRemove) {
      final args = <String, Object?>{'trackId': trackId};
      if (trimmed.contains('连同内容') ||
          trimmed.contains('包括轨道内容') ||
          trimmed.contains('连同轨道上的片段') ||
          trimmed.contains('强制删除')) {
        args['contentPolicy'] = 'removeContents';
      }
      return ag6Step('s1-track-remove', 'timeline.track.remove', args);
    }
    final unlock = trimmed.contains('解锁') ||
        trimmed.contains('取消锁定') ||
        lower.contains('unlock');
    final lockOnly = (trimmed.contains('锁定') || lower.contains('lock')) && !unlock;
    if (unlock == lockOnly && unlock) {
      // both? unlock phrase contains 锁定 sometimes: 取消锁定
    }
    if (unlock && trimmed.contains('锁定') && !trimmed.contains('取消锁定')) {
      return unrecognizedPlan();
    }
    return ag6Step('s1-track-state', 'timeline.track.setState', {
      'trackId': trackId,
      'locked': !unlock,
    });
  }


  // AG7 H1-H5. Group / ungroup, lift (leave-gap delete), unlink, extract audio,
  // link. Placed after G2 and before 3. ripple delete, so phrases containing
  // 删除 or audio never fall into clip.delete / clip.rippleDelete / setClipGain.
  // Selection uses the AG5口径 (read even when playhead == null).
  bool ag7SelectionHasCaption() {
    final captionIds = <String>{};
    for (final raw in (json['captions'] as List? ?? const [])) {
      if (raw is Map && raw['id'] is String) captionIds.add(raw['id'] as String);
    }
    if (selectedClipIds != null) {
      for (final id in selectedClipIds) {
        if (captionIds.contains(id)) return true;
      }
    }
    for (final s in ag5ValidSelected) {
      if (s.kind == 'caption') return true;
    }
    return false;
  }

  final ag7DeleteWord = trimmed.contains('删除') || trimmed.contains('删掉');
  final ag7Ungroup = trimmed.contains('取消编组') ||
      trimmed.contains('解除编组') ||
      trimmed.contains('取消组合') ||
      trimmed.contains('解除组合') ||
      trimmed.contains('拆分组合') ||
      lower.contains('ungroup') ||
      (ag7DeleteWord && (trimmed.contains('组合') || trimmed.contains('编组')));
  if (ag7Ungroup) {
    final groupIds = <String>{};
    for (final s in ag5ValidSelected) {
      final g = s.item['selectionGroupId'];
      if (g is String && g.isNotEmpty) groupIds.add(g);
    }
    if (groupIds.isEmpty) return unrecognizedPlan();
    final sorted = groupIds.toList()..sort();
    return ag6Step('s1-ungroup', 'timeline.clip.ungroup', {'groupIds': sorted});
  }
  final ag7GroupWord = trimmed.contains('编组') ||
      trimmed.contains('组合') ||
      trimmed.contains('组成一组') ||
      trimmed.contains('建组') ||
      lower.contains('group');
  final ag7Compound = trimmed.contains('复合片段') ||
      trimmed.contains('嵌套') ||
      lower.contains('compound');
  if (ag7GroupWord && !ag7Compound) {
    if (ag5ValidSelected.length < 2) return unrecognizedPlan();
    if (ag7SelectionHasCaption()) return unrecognizedPlan();
    return ag6Step('s1-group', 'timeline.clip.group', {
      'clipIds': [for (final s in ag5ValidSelected) s.id],
    });
  }

  // H2. Lift.
  final ag7Lift = trimmed.contains('留空删除') ||
      trimmed.contains('删除并保留空隙') ||
      trimmed.contains('删除并留下空隙') ||
      trimmed.contains('留下空隙删除') ||
      trimmed.contains('提取删除') ||
      lower.contains('lift');
  if (ag7Lift && !(trimmed.contains('波纹') || lower.contains('ripple'))) {
    if (ag5ValidSelected.isEmpty) return unrecognizedPlan();
    return ag6Step('s1-lift', 'timeline.clip.lift', {
      'clipIds': [for (final s in ag5ValidSelected) s.id],
    });
  }

  // H3. Unlink.
  final ag7Unlink = trimmed.contains('取消链接') ||
      trimmed.contains('解除链接') ||
      trimmed.contains('断开链接') ||
      trimmed.contains('分离音画') ||
      trimmed.contains('取消音画同步') ||
      lower.contains('unlink');
  if (ag7Unlink) {
    final linkIds = <String>{};
    for (final s in ag5ValidSelected) {
      final g = s.item['linkGroupId'];
      if (g is String && g.isNotEmpty) linkIds.add(g);
    }
    if (linkIds.length != 1) return unrecognizedPlan();
    return ag6Step('s1-unlink', 'timeline.audio.unlink', {'groupId': linkIds.single});
  }

  // H4. Extract audio.
  final ag7Extract = trimmed.contains('提取音频') ||
      trimmed.contains('分离音频') ||
      trimmed.contains('音频分离') ||
      lower.contains('extract audio') ||
      lower.contains('separate audio');
  if (ag7Extract) {
    final videos = [for (final s in ag5ValidSelected) if (s.kind == 'video') s];
    if (videos.length != 1) return unrecognizedPlan();
    final video = videos.single.item;
    final source = video['source'];
    if (source is! Map) return unrecognizedPlan();
    final assetId = source['id'];
    final audioStreams = <String>[];
    for (final raw in (json['assets'] as List? ?? const [])) {
      if (raw is! Map || raw['id'] != assetId) continue;
      for (final st in (raw['streams'] as List? ?? const [])) {
        if (st is Map && st['type'] == 'audio' && st['id'] is String) {
          audioStreams.add(st['id'] as String);
        }
      }
    }
    String? streamId;
    if (audioStreams.length == 1) {
      streamId = audioStreams.single;
    } else if (audioStreams.length > 1) {
      final mentioned = [for (final id in audioStreams) if (trimmed.contains(id)) id];
      // A full id that is only present as a prefix of another mentioned full id
      // (e.g. stream-v1-audio inside stream-v1-audio-2) is not a separate hit.
      final named = [
        for (final id in mentioned)
          if (!mentioned.any((other) => other != id && other.contains(id))) id,
      ];
      if (named.length != 1) return unrecognizedPlan();
      streamId = named.single;
    } else {
      // No audio stream: route anyway so the document layer returns
      // AUDIO_STREAM_REQUIRED inline.
      final fallback = source['streamId'];
      if (fallback is! String) return unrecognizedPlan();
      streamId = fallback;
    }
    return ag6Step('s1-audio-extract', 'timeline.audio.extract', {
      'videoClipId': videos.single.id,
      'audioStreamId': streamId,
    });
  }

  // H5. Link.
  final ag7Link = trimmed.contains('链接') ||
      trimmed.contains('建立链接') ||
      trimmed.contains('音画链接') ||
      trimmed.contains('绑定音画') ||
      lower.contains('link');
  if (ag7Link) {
    if (ag7SelectionHasCaption()) return unrecognizedPlan();
    if (ag5ValidSelected.length != 2) return unrecognizedPlan();
    final videos = [for (final s in ag5ValidSelected) if (s.kind == 'video') s];
    final audios = [for (final s in ag5ValidSelected) if (s.kind == 'audio') s];
    if (videos.length != 1 || audios.length != 1) return unrecognizedPlan();
    return ag6Step('s1-audio-link', 'timeline.audio.link', {
      'videoClipId': videos.single.id,
      'audioClipId': audios.single.id,
    });
  }

  // 3. Ripple delete intent -> timeline.clip.rippleDelete (must match before normal delete).
  if (trimmed.contains('波纹删除') ||
      trimmed.contains('波纹删掉') ||
      lower.contains('ripple delete')) {
    if (validSelected.length >= 2) return unrecognizedPlan();
    final targetId = validSelected.length == 1
        ? validSelected.single.id
        : playhead != null
        ? (() {
            final hit = resolveClipAtPlayhead('video', playhead);
            return (hit.clip?['id'] as String?) ??
                hit.gapId ??
                'agent-playhead-no-target';
          })()
        : (firstClipOfKind('video')?['id'] as String?);
    if (targetId != null) {
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-ripple-delete',
            capabilityId: 'timeline.clip.rippleDelete',
            args: {
              'clipIds': [targetId],
            },
          ),
        ],
      );
    }
  }

  // 4. Trim intent -> timeline.clip.trim (requires explicit front/back direction and playhead hit).
  final isTrimIn = trimmed.contains('剪掉前半段') ||
      trimmed.contains('删除播放头左侧') ||
      trimmed.contains('裁掉开头到播放头');
  final isTrimOut = trimmed.contains('剪掉后半段') ||
      trimmed.contains('删除播放头右侧') ||
      trimmed.contains('裁掉播放头到结尾');
  if (isTrimIn != isTrimOut) {
    if (playhead != null && validSelected.isNotEmpty) {
      final only = validSelected.length == 1 ? validSelected.single : null;
      if (only == null ||
          only.kind != 'video' ||
          !containsInterior(only.item, playhead)) {
        return unrecognizedPlan();
      }
      final range = only.item['timelineRange'] as Map;
      final start =
          Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur =
          Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      final end = start + dur;
      final delta = isTrimIn ? (playhead - start) : (playhead - end);
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-trim',
            capabilityId: 'timeline.clip.trim',
            args: {
              'clipId': only.id,
              'edge': isTrimIn ? 'in' : 'out',
              'delta': delta.toJson(),
              'ripple': false,
            },
          ),
        ],
      );
    }
    if (playhead != null) {
      final hit = resolveClipAtPlayhead('video', playhead);
      final clip = hit.clip;
      if (clip != null) {
        final range = clip['timelineRange'] as Map;
        final start =
            Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
        final dur =
            Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
        final end = start + dur;
        final delta = isTrimIn ? (playhead - start) : (playhead - end);
        return TimelineEditPlan(
          planId: planId,
          expectedRevision: rev,
          mode: TimelinePlanMode.dryRun,
          label: trimmed,
          steps: [
            TimelinePlanStep(
              stepId: 's1-trim',
              capabilityId: 'timeline.clip.trim',
              args: {
                'clipId': clip['id'],
                'edge': isTrimIn ? 'in' : 'out',
                'delta': delta.toJson(),
                'ripple': false,
              },
            ),
          ],
        );
      }
    }
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: const [
        TimelinePlanStep(
          stepId: 's1-unrecognized',
          capabilityId: 'timeline.intent.unrecognized',
          args: {},
        ),
      ],
    );
  }

  // 5. Split intent -> timeline.clip.split (playhead hit when playhead != null; legacy midpoint when null).
  if (trimmed.contains('切分') ||
      trimmed.contains('分割') ||
      trimmed.contains('剪开') ||
      lower.contains('split') ||
      lower.contains('cut')) {
    if (playhead != null) {
      final String targetId;
      if (validSelected.isNotEmpty) {
        final candidates = [
          for (final s in validSelected)
            if (s.kind == 'video' && containsHalfOpen(s.item, playhead)) s.id,
        ];
        if (candidates.length >= 2) return unrecognizedPlan();
        targetId = candidates.length == 1
            ? candidates.single
            : 'agent-selection-not-at-playhead';
      } else {
        final hit = resolveClipAtPlayhead('video', playhead);
        targetId = (hit.clip?['id'] as String?) ??
            hit.gapId ??
            'agent-playhead-no-target';
      }
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-split',
            capabilityId: 'timeline.clip.split',
            args: {
              'clipId': targetId,
              'at': playhead.toJson(),
              'rightClipId': '$targetId-r$sequence',
            },
          ),
        ],
      );
    }
    final clip = firstClipOfKind('video');
    if (clip != null) {
      final range = clip['timelineRange'] as Map;
      final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      final mid = Q(start.n * dur.d * BigInt.two + dur.n * start.d, start.d * dur.d * BigInt.two);
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-split',
            capabilityId: 'timeline.clip.split',
            args: {
              'clipId': clip['id'],
              'at': mid.toJson(),
              'rightClipId': '${clip['id']}-r$sequence',
            },
          ),
        ],
      );
    }
  }

  // 6. Delete intent -> timeline.clip.delete (requires approval; playhead hit when playhead != null).
  if (trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      lower.contains('delete') ||
      lower.contains('remove')) {
    if (validSelected.length >= 2) return unrecognizedPlan();
    final targetId = validSelected.length == 1
        ? validSelected.single.id
        : playhead != null
        ? (() {
            final hit = resolveClipAtPlayhead('video', playhead);
            return (hit.clip?['id'] as String?) ??
                hit.gapId ??
                'agent-playhead-no-target';
          })()
        : (firstClipOfKind('video')?['id'] as String?);
    if (targetId != null) {
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-delete',
            capabilityId: 'timeline.clip.delete',
            args: {'clipId': targetId},
          ),
        ],
      );
    }
  }

  // 6b. Move / MoveMany intent -> timeline.clip.move / timeline.clip.moveMany.
  if (trimmed.contains('移动') ||
      trimmed.contains('挪动') ||
      trimmed.contains('前移') ||
      trimmed.contains('后移') ||
      trimmed.contains('左移') ||
      trimmed.contains('右移') ||
      RegExp(r'\bmove\b').hasMatch(lower)) {
    final delta = _parseAg5SignedDelta(trimmed, _rootSequenceFrameRate(json));
    if (delta == null) return unrecognizedPlan();
    final hasOverwrite =
        trimmed.contains('覆盖') || RegExp(r'\boverwrite\b').hasMatch(lower);
    final hasInsert =
        trimmed.contains('插入') || RegExp(r'\binsert\b').hasMatch(lower);
    if (hasOverwrite && hasInsert) return unrecognizedPlan();
    if (ag5ValidSelected.length >= 2) {
      final mode = hasOverwrite ? 'overwrite' : (hasInsert ? 'insert' : 'reject');
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-move-many',
            capabilityId: 'timeline.clip.moveMany',
            args: {
              'clipIds': [for (final s in ag5ValidSelected) s.id],
              'delta': delta.toJson(),
              'mode': mode,
              'includeLinks': true,
            },
          ),
        ],
      );
    }
    final targetId = resolveAg5SingleTargetId();
    if (targetId == null) return unrecognizedPlan();
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-move',
          capabilityId: 'timeline.clip.move',
          args: {
            'clipId': targetId,
            'delta': delta.toJson(),
          },
        ),
      ],
    );
  }


  // G3. Master bus, before clip gain.
  final ag6Master = trimmed.contains('主总线') ||
      trimmed.contains('主音量') ||
      trimmed.contains('全局音量') ||
      trimmed.contains('总音量') ||
      trimmed.contains('主轨音量') ||
      lower.contains('master') ||
      ((trimmed.contains('主轨') || trimmed.contains('全局') || trimmed.contains('全部')) &&
          (trimmed.contains('静音') || trimmed.contains('声像') || trimmed.contains('独奏')));
  if (ag6Master) {
    final args = <String, Object?>{};
    num currentGain = 0;
    final masterId = firstSeq?['masterBusId'];
    for (final bus in (json['audioBuses'] as List? ?? const []).cast<Map>()) {
      if (bus['id'] == masterId && bus['gainDb'] is num) {
        currentGain = bus['gainDb'] as num;
      }
    }
    final dbMatch = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*(?:dB|db|分贝)').firstMatch(trimmed);
    if (dbMatch != null) {
      final raw = dbMatch.group(1)!;
      final value = _ag6Decimal(raw);
      if (value == null) return unrecognizedPlan();
      final absoluteVerb = trimmed.contains('设为') ||
          trimmed.contains('设置为') ||
          trimmed.contains('调到') ||
          trimmed.contains('调整为') ||
          trimmed.contains('设成');
      final up = trimmed.contains('提高') ||
          trimmed.contains('调高') ||
          trimmed.contains('增大') ||
          trimmed.contains('加大');
      final down = trimmed.contains('降低') ||
          trimmed.contains('调低') ||
          trimmed.contains('减小') ||
          trimmed.contains('压低');
      num next;
      if (absoluteVerb) {
        next = value;
      } else if (up && !down) {
        next = currentGain + value.abs();
      } else if (down && !up) {
        next = currentGain - value.abs();
      } else if (raw.startsWith('+') || raw.startsWith('-')) {
        next = value;
      } else {
        return unrecognizedPlan();
      }
      if (next < -96 || next > 12) return unrecognizedPlan();
      args['gainDb'] = next;
    } else if (trimmed.contains('音量') &&
        !trimmed.contains('静音') &&
        !trimmed.contains('声像') &&
        !trimmed.contains('独奏')) {
      return unrecognizedPlan();
    }

    final unmute = trimmed.contains('取消静音') || trimmed.contains('解除静音') || lower.contains('unmute');
    if (unmute) {
      args['muted'] = false;
    } else if (trimmed.contains('静音') || lower.contains('mute')) {
      args['muted'] = true;
    }
    final unsolo = trimmed.contains('取消独奏');
    if (unsolo) {
      args['solo'] = false;
    } else if (trimmed.contains('独奏') || lower.contains('solo')) {
      args['solo'] = true;
    }

    if (trimmed.contains('声像') || trimmed.contains('平衡') || lower.contains('pan')) {
      if (trimmed.contains('居中') || trimmed.contains('重置声像')) {
        args['pan'] = 0;
      } else {
        final left = trimmed.contains('偏左') || trimmed.contains('左');
        final right = trimmed.contains('偏右') || trimmed.contains('右');
        if (left == right) return unrecognizedPlan();
        final panMatch = RegExp(r'(\d+(?:\.\d+)?)\s*(%)?').firstMatch(trimmed);
        if (panMatch == null) return unrecognizedPlan();
        var pan = _ag6Decimal(panMatch.group(1)!);
        if (pan == null) return unrecognizedPlan();
        if (panMatch.group(2) == '%') pan = pan / 100;
        if (pan > 1) return unrecognizedPlan();
        args['pan'] = left ? -pan : pan;
      }
    }
    if (args.isEmpty) return unrecognizedPlan();
    return ag6Step('s1-master', 'timeline.audio.setMaster', args);
  }

  // G4. Audio track mute/solo, visual tracks stay on the exempt capability.
  final ag6MuteSolo = trimmed.contains('静音') ||
      trimmed.contains('独奏') ||
      lower.contains('mute') ||
      lower.contains('solo');
  if (ag6MuteSolo && ag6MentionsTrack() && !ag6Master) {
    final target = ag6ResolveTrack();
    if (target == null) return unrecognizedPlan();
    final trackId = target['id'] as String?;
    if (trackId == null) return unrecognizedPlan();
    final kind = target['kind'];
    final parsed = _parseTrackMuteSoloIntent(trimmed, lower);
    if (parsed == null) return unrecognizedPlan();
    if (kind == 'video' || kind == 'caption') {
      final args = <String, Object?>{'trackId': trackId};
      if (parsed.muted != null) args['muted'] = parsed.muted;
      if (parsed.solo != null) args['solo'] = parsed.solo;
      return ag6Step('s1-visual-mute-solo', 'timeline.track.setVisualMuteSolo', args);
    }
    if (kind != 'audio') return unrecognizedPlan();
    if (parsed.muted != null && parsed.solo != null) return unrecognizedPlan();
    final currentMuted = target['muted'] == true;
    final currentSolo = target['solo'] == true;
    return ag6Step('s1-audio-track-state', 'timeline.track.setAudioState', {
      'trackId': trackId,
      'muted': parsed.muted ?? currentMuted,
      'solo': parsed.solo ?? currentSolo,
    });
  }

  // 7. Audio gain intent -> timeline.audio.setClipGain (playhead audio clip with safe fallback, +-N dB parsing).
  if (trimmed.contains('音量') ||
      trimmed.contains('增益') ||
      trimmed.contains('降音') ||
      lower.contains('gain') ||
      lower.contains('audio')) {
    final selectedAudio = [
      for (final s in validSelected)
        if (s.kind == 'audio') s,
    ];
    if (selectedAudio.length >= 2) return unrecognizedPlan();
    final clip = selectedAudio.length == 1
        ? selectedAudio.single.item
        : (playhead != null
                ? resolveClipAtPlayhead('audio', playhead).clip
                : null) ??
            firstClipOfKind('audio');
    if (clip != null) {
      final gainArg = _parseGainDbArg(trimmed);
      return TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: trimmed,
        steps: [
          TimelinePlanStep(
            stepId: 's1-gain',
            capabilityId: 'timeline.audio.setClipGain',
            args: {'clipId': clip['id'], 'gainDb': gainArg},
          ),
        ],
      );
    }
  }

  // 6. Rename project intent -> timeline.project.rename.
  if (trimmed.contains('重命名') || trimmed.contains('改名') || lower.contains('rename')) {
    final nextTitle = _extractPayloadAfterColon(trimmed) ?? trimmed;
    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-rename',
          capabilityId: 'timeline.project.rename',
          args: {'title': nextTitle},
        ),
      ],
    );
  }

  // 7. Unrecognized intent -> route through TimelineCapabilityRouter so it
  //    produces a structured CAPABILITY_UNKNOWN error inline (never silent text).
  return TimelineEditPlan(
    planId: planId,
    expectedRevision: rev,
    mode: TimelinePlanMode.dryRun,
    label: trimmed,
    steps: const [
      TimelinePlanStep(
        stepId: 's1-unrecognized',
        capabilityId: 'timeline.intent.unrecognized',
        args: {},
      ),
    ],
  );
}


num? _ag6Decimal(String raw) {
  final q = _decimalStringToNonNegativeQ(raw);
  if (q == null) return null;
  final sign = raw.startsWith('-') ? -1 : 1;
  return sign * (q.n.toDouble() / q.d.toDouble());
}

Q? _ag6WipeTotal(String input, FrameRate fps) {
  final frameMatch = RegExp(
    r'(?<![\d.])(\d+)\s*(?:帧|frames?\b)',
    caseSensitive: false,
  ).firstMatch(input);
  if (frameMatch != null) {
    final count = BigInt.tryParse(frameMatch.group(1)!);
    if (count == null || count == BigInt.zero) return null;
    return fps.frameTime(count);
  }
  final msMatch = RegExp(
    r'(\d+(?:\.\d+)?)\s*(?:ms|毫秒)',
    caseSensitive: false,
  ).firstMatch(input);
  if (msMatch != null) {
    final mag = _decimalStringToNonNegativeQ(msMatch.group(1)!, divideBy: BigInt.from(1000));
    if (mag == null || mag == Q.of(0)) return null;
    final quantized = fps.quantize(mag, Rounding.tiesToEven);
    return quantized == Q.of(0) ? null : quantized;
  }
  final secMatch = RegExp(
    r'(\d+(?:\.\d+)?)\s*(?:秒|sec(?:ond)?s?\b|s\b)',
    caseSensitive: false,
  ).firstMatch(input);
  if (secMatch != null) {
    final mag = _decimalStringToNonNegativeQ(secMatch.group(1)!);
    if (mag == null || mag == Q.of(0)) return null;
    final quantized = fps.quantize(mag, Rounding.tiesToEven);
    return quantized == Q.of(0) ? null : quantized;
  }
  return null;
}

String? _ag6WipeDirection(String input) {
  var rest = input;
  final found = <String>{};
  const compounds = <String, String>{
    '从右向左': 'left',
    '从左向右': 'right',
    '从下向上': 'up',
    '从上向下': 'down',
  };
  for (final entry in compounds.entries) {
    if (rest.contains(entry.key)) {
      found.add(entry.value);
      rest = rest.replaceAll(entry.key, ' ');
    }
  }
  final lower = rest.toLowerCase();
  if (rest.contains('向左') || rest.contains('往左') || RegExp(r'\bleft\b').hasMatch(lower)) {
    found.add('left');
  }
  if (rest.contains('向右') || rest.contains('往右') || RegExp(r'\bright\b').hasMatch(lower)) {
    found.add('right');
  }
  if (rest.contains('向上') || rest.contains('往上') || RegExp(r'\bup\b').hasMatch(lower)) {
    found.add('up');
  }
  if (rest.contains('向下') || rest.contains('往下') || RegExp(r'\bdown\b').hasMatch(lower)) {
    found.add('down');
  }
  if (found.length > 1) return '';
  if (found.length == 1) return found.single;
  return null;
}

FrameRate _rootSequenceFrameRate(Map<String, dynamic> json) {
  final rootSeqId = json['rootSequenceId'] as String?;
  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  Map? seq;
  for (final s in sequences) {
    if (s['id'] == rootSeqId) {
      seq = s;
      break;
    }
  }
  seq ??= sequences.isNotEmpty ? sequences.first : null;
  final rawFps = seq?['frameRate'];
  if (rawFps is Map) {
    final n = rawFps['n'];
    final d = rawFps['d'];
    if (n is int && d is int && n > 0 && d > 0) {
      return FrameRate(n, d);
    }
  }
  return FrameRate(30, 1);
}

Q _doubleSecondsToQ(double seconds) {
  final micros = (seconds * 1000000.0).round();
  return Q(BigInt.from(micros), BigInt.from(1000000));
}

Q? _decimalStringToNonNegativeQ(String raw, {BigInt? divideBy}) {
  final cleaned =
      (raw.startsWith('+') || raw.startsWith('-')) ? raw.substring(1) : raw;
  final parts = cleaned.split('.');
  if (parts.length > 2) return null;
  final whole = BigInt.tryParse(parts[0]);
  if (whole == null) return null;
  var num = whole;
  var den = BigInt.one;
  if (parts.length == 2 && parts[1].isNotEmpty) {
    final frac = BigInt.tryParse(parts[1]);
    if (frac == null) return null;
    final scale = BigInt.from(10).pow(parts[1].length);
    num = num * scale + frac;
    den = scale;
  }
  if (divideBy != null) {
    den = den * divideBy;
  }
  return Q(num, den);
}

Q? _parseAg5SignedDelta(String input, FrameRate fps) {
  final hasPosDir = input.contains('向右') ||
      input.contains('往右') ||
      input.contains('右移') ||
      input.contains('向后') ||
      input.contains('往后') ||
      input.contains('后移') ||
      RegExp(r'\b(right|later|forward)\b', caseSensitive: false)
          .hasMatch(input);
  final hasNegDir = input.contains('向左') ||
      input.contains('往左') ||
      input.contains('左移') ||
      input.contains('向前') ||
      input.contains('往前') ||
      input.contains('前移') ||
      RegExp(r'\b(left|earlier|backward)\b', caseSensitive: false)
          .hasMatch(input);
  if (hasPosDir && hasNegDir) return null;

  int? resolveSign(String rawNum) {
    final explicitPos = rawNum.startsWith('+');
    final explicitNeg = rawNum.startsWith('-');
    if (explicitPos && hasNegDir) return null;
    if (explicitNeg && hasPosDir) return null;
    if (explicitNeg || hasNegDir) return -1;
    if (explicitPos || hasPosDir) return 1;
    return null;
  }

  final frameMatch = RegExp(
    r'(?<![\d.])([+-]?\d+)\s*(?:帧|frames?\b|f\b)',
    caseSensitive: false,
  ).firstMatch(input);
  if (frameMatch != null) {
    final raw = frameMatch.group(1)!;
    final sign = resolveSign(raw);
    final count = BigInt.tryParse(raw);
    if (sign == null || count == null || count == BigInt.zero) return null;
    final signedFrames = count.abs() * BigInt.from(sign);
    return fps.frameTime(signedFrames);
  }

  final msMatch = RegExp(
    r'([+-]?\d+(?:\.\d+)?)\s*(?:ms|毫秒)',
    caseSensitive: false,
  ).firstMatch(input);
  if (msMatch != null) {
    final raw = msMatch.group(1)!;
    final sign = resolveSign(raw);
    if (sign == null) return null;
    final mag = _decimalStringToNonNegativeQ(raw, divideBy: BigInt.from(1000));
    if (mag == null || mag == Q.of(0)) return null;
    final signed = sign < 0 ? Q(-mag.n, mag.d) : mag;
    final quantized = fps.quantize(signed, Rounding.tiesToEven);
    return quantized == Q.of(0) ? null : quantized;
  }

  final secMatch = RegExp(
    r'([+-]?\d+(?:\.\d+)?)\s*(?:秒|sec(?:ond)?s?\b|s\b)',
    caseSensitive: false,
  ).firstMatch(input);
  if (secMatch != null) {
    final raw = secMatch.group(1)!;
    final sign = resolveSign(raw);
    if (sign == null) return null;
    final mag = _decimalStringToNonNegativeQ(raw);
    if (mag == null || mag == Q.of(0)) return null;
    final signed = sign < 0 ? Q(-mag.n, mag.d) : mag;
    final quantized = fps.quantize(signed, Rounding.tiesToEven);
    return quantized == Q.of(0) ? null : quantized;
  }

  return null;
}

({String leftClipId, String rightClipId})? _resolveSlideTriple({
  required Map<String, dynamic> json,
  required String clipId,
}) {
  final rootSeqId = json['rootSequenceId'] as String?;
  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  Map? seq;
  for (final s in sequences) {
    if (s['id'] == rootSeqId) {
      seq = s;
      break;
    }
  }
  seq ??= sequences.isNotEmpty ? sequences.first : null;
  if (seq == null) return null;

  for (final track in (seq['tracks'] as List? ?? const []).cast<Map>()) {
    final clips = <({String id, Q start, Q end})>[];
    for (final raw in (track['items'] as List? ?? const []).cast<Map>()) {
      if (!raw.containsKey('source')) continue;
      final id = raw['id'] as String?;
      final range = raw['timelineRange'] as Map?;
      if (id == null || range == null) continue;
      final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      clips.add((id: id, start: start, end: start + dur));
    }
    clips.sort((a, b) => a.start.compareTo(b.start));
    for (var i = 0; i < clips.length; i++) {
      if (clips[i].id != clipId) continue;
      if (i == 0 || i + 1 >= clips.length) return null;
      if (clips[i - 1].end == clips[i].start &&
          clips[i].end == clips[i + 1].start) {
        return (leftClipId: clips[i - 1].id, rightClipId: clips[i + 1].id);
      }
      return null;
    }
  }
  return null;
}

({String leftClipId, String rightClipId})? _resolveRollClipPair({
  required Map<String, dynamic> json,
  required Q? playhead,
  required List<String> selectedClipIds,
}) {
  final rootSeqId = json['rootSequenceId'] as String?;
  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  Map? seq;
  for (final s in sequences) {
    if (s['id'] == rootSeqId) {
      seq = s;
      break;
    }
  }
  seq ??= sequences.isNotEmpty ? sequences.first : null;
  if (seq == null) return null;

  final pairs = <({String leftId, String rightId, Q cut})>[];
  for (final track in (seq['tracks'] as List? ?? const []).cast<Map>()) {
    final clips = <({String id, Q start, Q end})>[];
    for (final raw in (track['items'] as List? ?? const []).cast<Map>()) {
      if (!raw.containsKey('source')) continue;
      final id = raw['id'] as String?;
      final range = raw['timelineRange'] as Map?;
      if (id == null || range == null) continue;
      final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      clips.add((id: id, start: start, end: start + dur));
    }
    clips.sort((a, b) => a.start.compareTo(b.start));
    for (var i = 0; i + 1 < clips.length; i++) {
      if (clips[i].end == clips[i + 1].start) {
        pairs.add((
          leftId: clips[i].id,
          rightId: clips[i + 1].id,
          cut: clips[i].end,
        ));
      }
    }
  }
  if (pairs.isEmpty) return null;

  ({String leftClipId, String rightClipId})? pickNearest(
    List<({String leftId, String rightId, Q cut})> candidates,
    Q pos,
  ) {
    if (candidates.isEmpty) return null;
    Q? bestDist;
    var best = <({String leftId, String rightId, Q cut})>[];
    for (final p in candidates) {
      final diff = pos - p.cut;
      final dist = Q(diff.n.abs(), diff.d);
      if (bestDist == null || dist < bestDist) {
        bestDist = dist;
        best = [p];
      } else if (dist == bestDist) {
        best.add(p);
      }
    }
    if (best.length != 1) return null;
    return (leftClipId: best.single.leftId, rightClipId: best.single.rightId);
  }

  if (selectedClipIds.length > 2) return null;
  if (selectedClipIds.length == 2) {
    final selSet = selectedClipIds.toSet();
    final matched = [
      for (final p in pairs)
        if (selSet.contains(p.leftId) && selSet.contains(p.rightId)) p,
    ];
    if (matched.length == 1) {
      return (leftClipId: matched.single.leftId, rightClipId: matched.single.rightId);
    }
    return null;
  }

  if (selectedClipIds.length == 1) {
    final selId = selectedClipIds.single;
    final touching = [
      for (final p in pairs)
        if (p.leftId == selId || p.rightId == selId) p,
    ];
    if (touching.isEmpty) return null;
    if (touching.length == 1) {
      return (leftClipId: touching.single.leftId, rightClipId: touching.single.rightId);
    }
    if (playhead == null) return null;
    return pickNearest(touching, playhead);
  }

  if (playhead != null) {
    return pickNearest(pairs, playhead);
  }
  if (pairs.length == 1) {
    return (leftClipId: pairs.single.leftId, rightClipId: pairs.single.rightId);
  }
  return null;
}

double? _parseOpacityValue(String input) {
  final pct = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*%').firstMatch(input);
  if (pct != null) {
    final v = double.tryParse(pct.group(1)!);
    if (v == null || !v.isFinite || v < 0.0 || v > 100.0) return null;
    return v / 100.0;
  }
  final numMatch = RegExp(r'([+-]?\d+(?:\.\d+)?)').firstMatch(input);
  if (numMatch == null) return null;
  final v = double.tryParse(numMatch.group(1)!);
  if (v == null || !v.isFinite || v < 0.0 || v > 1.0) return null;
  return v;
}

Map<String, Object?>? _parseTransformArgs(String input) {
  final lower = input.toLowerCase();
  final isRotate = input.contains('旋转') || lower.contains('rotate');
  final isScale = input.contains('缩放') ||
      input.contains('放大') ||
      input.contains('缩小') ||
      lower.contains('scale');
  final out = <String, Object?>{};
  if (isScale) {
    final pct = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*%').firstMatch(input);
    final mult = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*(?:倍|x|X)').firstMatch(input);
    final plain = RegExp(r'([+-]?\d+(?:\.\d+)?)').firstMatch(input);
    double? scale;
    if (pct != null) {
      final v = double.tryParse(pct.group(1)!);
      if (v != null && v.isFinite) scale = v / 100.0;
    } else if (mult != null) {
      scale = double.tryParse(mult.group(1)!);
    } else if (plain != null && !isRotate) {
      scale = double.tryParse(plain.group(1)!);
    }
    if (scale == null || !scale.isFinite || scale <= 0.0 || scale > 10.0) {
      return null;
    }
    out['scaleX'] = scale;
    out['scaleY'] = scale;
  }
  if (isRotate) {
    final deg = RegExp(r'([+-]?\d+(?:\.\d+)?)\s*(?:度|°|deg)?', caseSensitive: false)
        .firstMatch(input);
    if (deg == null) return null;
    final v = double.tryParse(deg.group(1)!);
    if (v == null || !v.isFinite || v < -3600.0 || v > 3600.0) return null;
    out['rotationDeg'] = v;
  }
  return out.isEmpty ? null : out;
}

double? _parseTransitionDurationSec(String input) {
  final msMatch =
      RegExp(r'([+-]?\d+(?:\.\d+)?)\s*(?:ms|毫秒)', caseSensitive: false)
          .firstMatch(input);
  if (msMatch != null) {
    final ms = double.tryParse(msMatch.group(1)!);
    if (ms == null || !ms.isFinite || ms <= 0.0 || ms > 10000.0) return null;
    return ms / 1000.0;
  }
  final secMatch =
      RegExp(r'([+-]?\d+(?:\.\d+)?)\s*(?:秒|s)', caseSensitive: false)
          .firstMatch(input);
  if (secMatch != null) {
    final sec = double.tryParse(secMatch.group(1)!);
    if (sec == null || !sec.isFinite || sec <= 0.0 || sec > 10.0) return null;
    return sec;
  }
  return 0.5;
}

({String leftClipId, String rightClipId})? _resolveAdjacentVideoClipPair({
  required Map<String, dynamic> json,
  required Q? playhead,
  required List<String> selectedClipIds,
}) {
  final rootSeqId = json['rootSequenceId'] as String?;
  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  Map? seq;
  for (final s in sequences) {
    if (s['id'] == rootSeqId) {
      seq = s;
      break;
    }
  }
  seq ??= sequences.isNotEmpty ? sequences.first : null;
  if (seq == null) return null;

  final pairs = <({String leftId, String rightId, Q cut})>[];
  for (final track in (seq['tracks'] as List? ?? const []).cast<Map>()) {
    if (track['kind'] != 'video') continue;
    final clips = <({String id, Q start, Q end})>[];
    for (final raw in (track['items'] as List? ?? const []).cast<Map>()) {
      if (!raw.containsKey('source')) continue;
      final id = raw['id'] as String?;
      final range = raw['timelineRange'] as Map?;
      if (id == null || range == null) continue;
      final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      clips.add((id: id, start: start, end: start + dur));
    }
    clips.sort((a, b) => a.start.compareTo(b.start));
    for (var i = 0; i + 1 < clips.length; i++) {
      if (clips[i].end == clips[i + 1].start) {
        pairs.add((
          leftId: clips[i].id,
          rightId: clips[i + 1].id,
          cut: clips[i].end,
        ));
      }
    }
  }
  if (pairs.isEmpty) return null;

  if (selectedClipIds.length == 2) {
    final selSet = selectedClipIds.toSet();
    final matched = [
      for (final p in pairs)
        if (selSet.contains(p.leftId) && selSet.contains(p.rightId)) p,
    ];
    if (matched.length == 1) {
      return (leftClipId: matched.single.leftId, rightClipId: matched.single.rightId);
    }
    return null;
  }
  if (selectedClipIds.length > 2) return null;

  if (playhead != null) {
    final atCut = [for (final p in pairs) if (p.cut == playhead) p];
    if (atCut.length == 1) {
      return (leftClipId: atCut.single.leftId, rightClipId: atCut.single.rightId);
    }
  }
  if (pairs.length == 1) {
    return (leftClipId: pairs.single.leftId, rightClipId: pairs.single.rightId);
  }
  return null;
}

String? _resolveDissolveTransitionId({
  required Map<String, dynamic> json,
  required Q? playhead,
  required List<String> selectedClipIds,
}) {
  final transitions = (json['transitions'] as List? ?? const []).cast<Map>();
  if (transitions.isEmpty) return null;

  if (selectedClipIds.length == 2) {
    final selSet = selectedClipIds.toSet();
    final matched = [
      for (final t in transitions)
        if (selSet.contains(t['leftClipId']) && selSet.contains(t['rightClipId']))
          t['id'] as String,
    ];
    return matched.length == 1 ? matched.single : null;
  }
  if (transitions.length == 1) {
    return transitions.single['id'] as String?;
  }
  if (playhead != null) {
    final pair = _resolveAdjacentVideoClipPair(
      json: json,
      playhead: playhead,
      selectedClipIds: const [],
    );
    if (pair != null) {
      final matched = [
        for (final t in transitions)
          if (t['leftClipId'] == pair.leftClipId &&
              t['rightClipId'] == pair.rightClipId)
            t['id'] as String,
      ];
      return matched.length == 1 ? matched.single : null;
    }
  }
  return null;
}

Object _parseGainDbArg(String input) {
  final match = RegExp(
    r'([+-]?\d+(?:\.\d+)?)\s*(?:dB|db|DB|分贝)',
  ).firstMatch(input);
  if (match == null) return -6.0;
  final raw = match.group(1)!;
  var value = double.tryParse(raw);
  if (value == null || !value.isFinite) return raw;
  final hasExplicitSign = raw.startsWith('+') || raw.startsWith('-');
  if (!hasExplicitSign) {
    if (input.contains('降低') ||
        input.contains('压低') ||
        input.contains('减小') ||
        input.contains('调低') ||
        input.contains('降音')) {
      value = -value;
    } else if (input.contains('提高') ||
        input.contains('增大') ||
        input.contains('调高')) {
      value = value.abs();
    }
  }
  if (value < -60.0 || value > 20.0) {
    return raw;
  }
  return value;
}

String? _extractPayloadAfterColon(String input) {
  final idxZh = input.indexOf('：');
  final idxEn = input.indexOf(':');
  final idx = idxZh >= 0 && idxEn >= 0
      ? (idxZh < idxEn ? idxZh : idxEn)
      : (idxZh >= 0 ? idxZh : idxEn);
  if (idx < 0 || idx + 1 >= input.length) return null;
  final tail = input.substring(idx + 1).trim();
  return tail.isEmpty ? null : tail;
}

const Map<String, List<num>> _markerNamedColors = {
  '红': [1, 0, 0, 1],
  'red': [1, 0, 0, 1],
  '橙': [1, 0.5, 0, 1],
  'orange': [1, 0.5, 0, 1],
  '黄': [1, 0.8, 0.2, 1],
  'yellow': [1, 0.8, 0.2, 1],
  '绿': [0, 0.7, 0.2, 1],
  'green': [0, 0.7, 0.2, 1],
  '蓝': [0.2, 0.5, 1, 1],
  'blue': [0.2, 0.5, 1, 1],
  '紫': [0.6, 0.3, 0.9, 1],
  'purple': [0.6, 0.3, 0.9, 1],
};

Map<String, Object?> _markerMapToCapabilityArg(Map raw) {
  final out = <String, Object?>{
    if (raw['id'] != null) 'id': raw['id'],
    if (raw['sequenceId'] != null) 'sequenceId': raw['sequenceId'],
    'label': raw['label'] ?? '标记',
    'time': raw['time'] ?? Q.of(0).toJson(),
    if (raw['duration'] != null) 'duration': raw['duration'],
    if (raw['ripple'] != null) 'ripple': raw['ripple'],
    if (raw['colorRGBA'] is List) 'colorRGBA': List<num>.from(raw['colorRGBA'] as List),
  };
  final rawAnchor = raw['anchor'];
  if (rawAnchor is Map) {
    final kind = rawAnchor['kind'] as String?;
    final clipId = rawAnchor['clipId'] as String?;
    if (kind == 'absolute' || kind == 'clipLocal') {
      out['anchorKind'] = kind;
      if (kind == 'clipLocal' && clipId != null && clipId.isNotEmpty) {
        out['anchorClipId'] = clipId;
      }
    }
  } else if (raw['anchorKind'] is String) {
    final kind = raw['anchorKind'] as String;
    final clipId = raw['anchorClipId'] as String?;
    if (kind == 'absolute' || kind == 'clipLocal') {
      out['anchorKind'] = kind;
      if (kind == 'clipLocal' && clipId != null && clipId.isNotEmpty) {
        out['anchorClipId'] = clipId;
      }
    }
  }
  return out;
}

FrameRate? _tryRootSequenceFrameRate(Map<String, dynamic> json) {
  final rootSeqId = json['rootSequenceId'] as String?;
  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  Map? seq;
  for (final s in sequences) {
    if (s['id'] == rootSeqId) {
      seq = s;
      break;
    }
  }
  seq ??= sequences.isNotEmpty ? sequences.first : null;
  final rawFps = seq?['frameRate'];
  if (rawFps is! Map) return null;
  try {
    final n = rawFps['n'];
    final d = rawFps['d'];
    if (n is! num || d is! num || n <= 0 || d <= 0) return null;
    return FrameRate(n.toInt(), d.toInt());
  } catch (_) {
    return null;
  }
}

final RegExp _markerNegativeTimeRe = RegExp(
  r'-s*d+(?:.d+)?s*(?:秒钟|秒|secs?|s|毫秒|ms|帧|frames?)',
  caseSensitive: false,
);

Q? _parseSingleMarkerTime(String input, Map<String, dynamic> json) {
  if (_markerNegativeTimeRe.hasMatch(input)) return null;
  final hasFrameUnit = _ag8FrameTimeRe.hasMatch(input);
  final FrameRate fps;
  if (hasFrameUnit) {
    final resolved = _tryRootSequenceFrameRate(json);
    if (resolved == null) return null;
    fps = resolved;
  } else {
    fps = _rootSequenceFrameRate(json);
  }
  final scan = _ag8ScanTimes(input, fps);
  if (scan.malformed || scan.times.length != 1) return null;
  final t = scan.times.single;
  if (t < Q.of(0)) return null;
  return t;
}

List<num>? _parseMarkerColor(String trimmed, String lower) {
  final matched = <String, List<num>>{};
  const zhColors = <String, String>{
    '红': 'red',
    '橙': 'orange',
    '黄': 'yellow',
    '绿': 'green',
    '蓝': 'blue',
    '紫': 'purple',
  };
  for (final entry in zhColors.entries) {
    if (trimmed.contains(entry.key) ||
        RegExp('\b${entry.value}\b').hasMatch(lower)) {
      matched[entry.value] = _markerNamedColors[entry.value]!;
    }
  }
  if (matched.length != 1) return null;
  return List<num>.from(matched.values.single);
}

TimelineEditPlan _buildAgentMarkerPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required String? seqId,
  required Q anchor,
  required String planId,
  required BigInt rev,
  required int sequence,
}) {
  TimelineEditPlan unrecognized(String label) => TimelineEditPlan(
        planId: planId,
        expectedRevision: rev,
        mode: TimelinePlanMode.dryRun,
        label: label,
        steps: const [
          TimelinePlanStep(
            stepId: 's1-unrecognized',
            capabilityId: 'timeline.intent.unrecognized',
            args: {},
          ),
        ],
      );

  final existing = <Map<String, Object?>>[
    for (final raw in (json['markers'] as List? ?? const []).cast<Map>())
      _markerMapToCapabilityArg(raw),
  ];

  final isDelete = trimmed.contains('删除') ||
      trimmed.contains('移除') ||
      trimmed.contains('去掉') ||
      trimmed.contains('清除') ||
      trimmed.contains('取消') ||
      RegExp(r'\b(delete|remove)\b').hasMatch(lower);
  final isRename = trimmed.contains('重命名') ||
      trimmed.contains('改名') ||
      RegExp(r'\brename\b').hasMatch(lower);
  final isMove = trimmed.contains('移动') ||
      trimmed.contains('移到') ||
      trimmed.contains('挪到') ||
      RegExp(r'\bmove\b').hasMatch(lower);
  final isRecolor = trimmed.contains('颜色') ||
      trimmed.contains('改色') ||
      RegExp(r'\bcolor\b').hasMatch(lower);
  final hasAddWord = trimmed.contains('添加') ||
      trimmed.contains('新增') ||
      trimmed.contains('新建') ||
      trimmed.contains('打点') ||
      RegExp(r'\b(add|new)\b').hasMatch(lower);
  final isRangeEdit = !hasAddWord &&
      (trimmed.contains('区间') ||
          trimmed.contains('时长') ||
          RegExp(r'\bduration\b').hasMatch(lower));

  final editVerbCount = [isDelete, isRename, isMove, isRecolor, isRangeEdit]
      .where((v) => v)
      .length;
  if (editVerbCount > 1) {
    return unrecognized('不支持同时执行多项标记编辑：$trimmed');
  }

  if (editVerbCount == 1) {
    // 2.3 Target marker selection: id -> unique label after colon (except rename) -> playhead.
    int? targetIndex;

    final idMatches = <int>[];
    for (var i = 0; i < existing.length; i++) {
      final id = existing[i]['id'];
      if (id is String && id.isNotEmpty && trimmed.contains(id)) {
        idMatches.add(i);
      }
    }
    if (idMatches.length > 1) {
      return unrecognized('目标标记不唯一：$trimmed');
    }
    if (idMatches.length == 1) {
      targetIndex = idMatches.single;
    }

    if (targetIndex == null && !isRename) {
      final payload = _extractPayloadAfterColon(trimmed);
      if (payload != null) {
        final labelMatches = <int>[];
        for (var i = 0; i < existing.length; i++) {
          if (existing[i]['label'] == payload) {
            labelMatches.add(i);
          }
        }
        if (labelMatches.length > 1) {
          return unrecognized('目标标记不唯一：$trimmed');
        }
        if (labelMatches.length == 1) {
          targetIndex = labelMatches.single;
        }
      }
    }

    if (targetIndex == null) {
      final playheadMatches = <int>[];
      for (var i = 0; i < existing.length; i++) {
        final rawTime = existing[i]['time'];
        if (rawTime is! Map) continue;
        final t = Q.fromJson(Map<String, dynamic>.from(rawTime));
        final rawDur = existing[i]['duration'];
        final d = rawDur is Map
            ? Q.fromJson(Map<String, dynamic>.from(rawDur))
            : Q.of(0);
        final hit = d == Q.of(0)
            ? t == anchor
            : (anchor >= t && anchor < t + d);
        if (hit) {
          playheadMatches.add(i);
        }
      }
      if (playheadMatches.length > 1) {
        return unrecognized('目标标记不唯一：$trimmed');
      }
      if (playheadMatches.length == 1) {
        targetIndex = playheadMatches.single;
      }
    }

    if (targetIndex == null) {
      return unrecognized('未找到唯一的目标标记：$trimmed');
    }

    if (isDelete) {
      existing.removeAt(targetIndex);
    } else if (isRename) {
      final newLabel = _extractPayloadAfterColon(trimmed);
      if (newLabel == null || newLabel.isEmpty) {
        return unrecognized('重命名标记缺少新标签：$trimmed');
      }
      existing[targetIndex]['label'] = newLabel;
    } else if (isMove) {
      final newTime = _parseSingleMarkerTime(trimmed, json);
      if (newTime == null) {
        return unrecognized('移动标记需要唯一有效的非负时间：$trimmed');
      }
      existing[targetIndex]['time'] = newTime.toJson();
    } else if (isRecolor) {
      final color = _parseMarkerColor(trimmed, lower);
      if (color == null) {
        return unrecognized('未识别的标记颜色：$trimmed');
      }
      existing[targetIndex]['colorRGBA'] = color;
    } else if (isRangeEdit) {
      final newDuration = _parseSingleMarkerTime(trimmed, json);
      if (newDuration == null) {
        return unrecognized('修改标记区间需要唯一有效的非负时长：$trimmed');
      }
      existing[targetIndex]['duration'] = newDuration.toJson();
    }

    return TimelineEditPlan(
      planId: planId,
      expectedRevision: rev,
      mode: TimelinePlanMode.dryRun,
      label: trimmed,
      steps: [
        TimelinePlanStep(
          stepId: 's1-marker',
          capabilityId: 'timeline.marker.set',
          args: {'markers': existing},
        ),
      ],
    );
  }

  // Add marker (point by default; range if 区间 + single valid duration given).
  var newDuration = Q.of(0);
  if (trimmed.contains('区间')) {
    final idxZh = trimmed.indexOf('：');
    final idxEn = trimmed.indexOf(':');
    final colonIdx = idxZh >= 0 && idxEn >= 0
        ? (idxZh < idxEn ? idxZh : idxEn)
        : (idxZh >= 0 ? idxZh : idxEn);
    final timeRegion = colonIdx >= 0 ? trimmed.substring(0, colonIdx) : trimmed;
    final parsedDur = _parseSingleMarkerTime(timeRegion, json);
    if (parsedDur != null) {
      newDuration = parsedDur;
    }
  }

  final markerLabel = _extractPayloadAfterColon(trimmed) ?? trimmed;
  existing.add({
    'id': 'agent-marker-$sequence',
    'sequenceId': ?seqId,
    'label': markerLabel,
    'time': anchor.toJson(),
    'duration': newDuration.toJson(),
  });
  return TimelineEditPlan(
    planId: planId,
    expectedRevision: rev,
    mode: TimelinePlanMode.dryRun,
    label: trimmed,
    steps: [
      TimelinePlanStep(
        stepId: 's1-marker',
        capabilityId: 'timeline.marker.set',
        args: {'markers': existing},
      ),
    ],
  );
}

String? _formatMarkerColorLabel(Object? rawColor) {
  if (rawColor is! List || rawColor.length != 4) return null;
  final vals = [for (final v in rawColor) if (v is num) v.toDouble()];
  if (vals.length != 4) return null;
  const known = <(String, List<double>)>[
    ('红', [1.0, 0.0, 0.0, 1.0]),
    ('橙', [1.0, 0.5, 0.0, 1.0]),
    ('黄', [1.0, 0.8, 0.2, 1.0]),
    ('绿', [0.0, 0.7, 0.2, 1.0]),
    ('蓝', [0.2, 0.5, 1.0, 1.0]),
    ('紫', [0.6, 0.3, 0.9, 1.0]),
  ];
  for (final (name, ref) in known) {
    var eq = true;
    for (var i = 0; i < 4; i++) {
      if ((vals[i] - ref[i]).abs() > 1e-6) {
        eq = false;
        break;
      }
    }
    if (eq) return name;
  }
  return 'rgba(${vals.map((v) => v.toStringAsFixed(2)).join(',')})';
}

String? _formatMarkerSnapshot(Map<String, Object?>? snap) {
  if (snap == null) return null;
  final parts = <String>[];
  final label = snap['label'];
  if (label is String && label.isNotEmpty) {
    parts.add('标签「$label」');
  }
  final rawTime = snap['time'];
  if (rawTime is Map) {
    try {
      final t = Q.fromJson(Map<String, dynamic>.from(rawTime));
      parts.add('时间 ${formatRationalTimecode(t)}');
    } catch (_) {}
  }
  final rawDur = snap['duration'];
  if (rawDur is Map) {
    try {
      final d = Q.fromJson(Map<String, dynamic>.from(rawDur));
      parts.add('时长 ${formatRationalTimecode(d)}');
    } catch (_) {}
  }
  final colorLabel = _formatMarkerColorLabel(snap['colorRGBA']);
  if (colorLabel != null) {
    parts.add('颜色 $colorLabel');
  }
  final rawAnchor = snap['anchor'];
  if (rawAnchor is Map) {
    final kind = rawAnchor['kind'];
    final clipId = rawAnchor['clipId'];
    if (kind == 'clipLocal' && clipId is String && clipId.isNotEmpty) {
      parts.add('锚点 clipLocal($clipId)');
    } else if (kind is String && kind.isNotEmpty) {
      parts.add('锚点 $kind');
    }
  } else if (snap['anchorKind'] is String) {
    final kind = snap['anchorKind'] as String;
    final clipId = snap['anchorClipId'] as String?;
    if (kind == 'clipLocal' && clipId != null && clipId.isNotEmpty) {
      parts.add('锚点 clipLocal($clipId)');
    } else {
      parts.add('锚点 $kind');
    }
  }
  return parts.isEmpty ? null : parts.join(' · ');
}

String? _formatMarkerDiffDetail(TimelineEntityDiff entity) {
  final beforeText = _formatMarkerSnapshot(entity.before);
  final afterText = _formatMarkerSnapshot(entity.after);
  if (beforeText != null && afterText != null) {
    return '之前：$beforeText → 之后：$afterText';
  }
  if (afterText != null) {
    return '之后：$afterText';
  }
  if (beforeText != null) {
    return '之前：$beforeText';
  }
  return null;
}

Map<String, Object?> _captionMapToCapabilityArg(Map raw) {
  final range = raw['range'] as Map?;
  return {
    if (raw['id'] != null) 'id': raw['id'],
    'start': range?['start'] ?? Q.of(0).toJson(),
    'duration': range?['duration'] ?? Q.of(1).toJson(),
    'text': raw['text'] ?? '',
    if (raw['language'] is String && (raw['language'] as String).length >= 2)
      'language': raw['language'],
    if (raw['manualFields'] is List) 'manualFields': raw['manualFields'],
  };
}


/// Immutable record of one approved & applied Agent timeline edit in the
/// current session, rendered by [AgentAppliedHistoryStrip].
@immutable
final class AgentAppliedHistoryEntry {
  const AgentAppliedHistoryEntry({
    required this.planId,
    required this.title,
    required this.capabilitySummary,
    required this.affectedEntityCount,
    required this.appliedRevision,
    this.undone = false,
  });

  final String planId;
  final String title;
  final String capabilitySummary;
  final int affectedEntityCount;
  final BigInt appliedRevision;
  final bool undone;

  AgentAppliedHistoryEntry copyWith({bool? undone}) => AgentAppliedHistoryEntry(
    planId: planId,
    title: title,
    capabilitySummary: capabilitySummary,
    affectedEntityCount: affectedEntityCount,
    appliedRevision: appliedRevision,
    undone: undone ?? this.undone,
  );
}

/// Inline history & 1-step rollback strip for recently applied Agent edits.
/// Pure Flutter/Dart Web-safe, 100% [EditingBayTokens], `>=48x48dp` targets.
final class AgentAppliedHistoryStrip extends StatelessWidget {
  const AgentAppliedHistoryStrip({
    super.key,
    required this.entries,
    required this.busy,
    this.onUndoLatest,
    this.inlineError,
  });

  final List<AgentAppliedHistoryEntry> entries;
  final bool busy;
  final VoidCallback? onUndoLatest;
  final String? inlineError;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    if (entries.isEmpty) return const SizedBox.shrink();
    final surface = Color(palette.surface);
    final surfaceRaised = Color(palette.surfaceRaised);
    final hairline = Color(palette.hairline);
    final textPrimary = Color(palette.textPrimary);
    final textSecondary = Color(palette.textSecondary);
    final statusOk = Color(palette.statusOk);
    final statusWarn = Color(palette.statusWarn);
    final statusError = Color(palette.statusError);

    return Container(
      key: const Key('agent-applied-history-strip'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Text(
                m69AppliedHistoryHeader(m69LocaleOf(context), entries.length),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              Directionality(
                key: const Key('m69_agent_applied_history_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  'REV:${entries.first.appliedRevision} · N:${entries.length}',
                  style: TextStyle(
                    fontSize: 10,
                    fontFamily: 'monospace',
                    color: textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (entries.first.undone == false)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: EditingBayTokens.minTouch,
                    minWidth: 132,
                  ),
                  child: OutlinedButton(
                    key: const Key('agent-applied-strip-undo'),
                    onPressed: busy ? null : onUndoLatest,
                    child: Text(m69UndoThisStep(m69LocaleOf(context))),
                  ),
                ),
            ],
          ),
          if (inlineError != null && inlineError!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              key: const Key('agent-applied-strip-error'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: surfaceRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: statusError),
              ),
              child: Text(
                inlineError!,
                style: TextStyle(fontSize: 12, color: statusError),
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            Container(
              key: Key('agent-applied-history-item-$i'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: surfaceRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: hairline),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: entries[i].undone ? statusWarn : statusOk,
                      ),
                    ),
                    child: Text(
                      entries[i].undone ? m69StatusUndone(m69LocaleOf(context)) : m69StatusApplied(m69LocaleOf(context)),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: entries[i].undone ? statusWarn : statusOk,
                      ),
                    ),
                  ),
                  Text(
                    entries[i].title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    m69HistoryEntrySubtitle(m69LocaleOf(context), capabilitySummary: entries[i].capabilitySummary, affectedCount: entries[i].affectedEntityCount, appliedRevision: entries[i].appliedRevision),
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// AG9 L1: push / slide / dip-to-color / zoom transition routing.
// Returns null when the prompt has no explicit AG9 transition-type word, so
// the caller leaves every later branch untouched. Returns 'ambiguous' when L1
// takes over but must fail closed (two types, or a type mixed with dissolve /
// wipe wording).
String? _ag9TransitionKind(String trimmed, String lower) {
  final kinds = <String>{};
  if (trimmed.contains('推入') || RegExp(r'\bpush\s+transition\b').hasMatch(lower)) {
    kinds.add('push');
  }
  if (trimmed.contains('滑动转场') || RegExp(r'\bslide\s+transition\b').hasMatch(lower)) {
    kinds.add('slide');
  }
  if (trimmed.contains('闪黑') ||
      trimmed.contains('闪白') ||
      RegExp(r'\bdip\s+to\s+colou?r\b').hasMatch(lower)) {
    kinds.add('dip');
  }
  if (trimmed.contains('缩放转场') || RegExp(r'\bzoom\s+transition\b').hasMatch(lower)) {
    kinds.add('zoom');
  }
  if (kinds.isEmpty) return null;
  if (kinds.length > 1) return 'ambiguous';
  if (trimmed.contains('叠化') ||
      lower.contains('dissolve') ||
      trimmed.contains('擦除') ||
      lower.contains('wipe')) {
    return 'ambiguous';
  }
  return kinds.single;
}

/// Dip-to-color colour: [0,0,0] black, [255,255,255] white, empty = compiler
/// default (black), null = fail closed (black and white together, or another
/// colour name that this slice does not map to RGB).
List<int>? _ag9DipColor(String trimmed, String lower) {
  const otherColors = ['红色', '蓝色', '绿色', '黄色', '紫色', '橙色', '粉色', '灰色'];
  for (final c in otherColors) {
    if (trimmed.contains(c)) return null;
  }
  if (RegExp(r'\b(red|blue|green|yellow|purple|orange|pink|gray|grey)\b').hasMatch(lower)) {
    return null;
  }
  final black = trimmed.contains('闪黑') ||
      trimmed.contains('黑色') ||
      trimmed.contains('黑') ||
      RegExp(r'\bblack\b').hasMatch(lower);
  final white = trimmed.contains('闪白') ||
      trimmed.contains('白色') ||
      trimmed.contains('白') ||
      RegExp(r'\bwhite\b').hasMatch(lower);
  if (black && white) return null;
  if (black) return const [0, 0, 0];
  if (white) return const [255, 255, 255];
  return const [];
}

/// Zoom transition mode: 'zoomIn', 'zoomOut', '' = compiler default, null =
/// both directions mentioned.
String? _ag9ZoomMode(String trimmed, String lower) {
  final zin = trimmed.contains('推进') ||
      trimmed.contains('放大') ||
      RegExp(r'\bzoom\s*in\b').hasMatch(lower);
  final zout = trimmed.contains('拉远') ||
      trimmed.contains('缩小') ||
      RegExp(r'\bzoom\s*out\b').hasMatch(lower);
  if (zin && zout) return null;
  if (zin) return 'zoomIn';
  if (zout) return 'zoomOut';
  return '';
}

const _ag9EffectTypes = <String, String>{
  'push': 'studio.fx/pushTransition',
  'slide': 'studio.fx/slideTransition',
  'dip': 'studio.fx/dipToColorTransition',
  'zoom': 'studio.fx/zoomTransition',
};

const _ag9RemoveCapabilities = <String, String>{
  'push': 'timeline.transition.removePush',
  'slide': 'timeline.transition.removeSlide',
  'dip': 'timeline.transition.removeDipToColor',
  'zoom': 'timeline.transition.removeZoom',
};

const _ag9SetCapabilities = <String, String>{
  'push': 'timeline.transition.setPush',
  'slide': 'timeline.transition.setSlide',
  'dip': 'timeline.transition.setDipToColor',
  'zoom': 'timeline.transition.setZoom',
};

TimelineEditPlan? _ag9BuildTransitionPlan({
  required String kind,
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required Q? playhead,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
}) {
  if (kind == 'ambiguous') return null;
  final isRemove = trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      trimmed.contains('移除') ||
      trimmed.contains('去掉') ||
      trimmed.contains('取消') ||
      lower.contains('remove') ||
      lower.contains('delete');
  final selectedIds = [for (final sel in selected) sel.id];
  if (isRemove) {
    final type = _ag9EffectTypes[kind];
    final effects = [
      for (final e in (json['effects'] as List? ?? const []))
        if (e is Map && e['type'] == type) e,
    ];
    String? effectId;
    if (selectedIds.length == 2) {
      final sel = selectedIds.toSet();
      final matched = [
        for (final e in effects)
          if (e['parameters'] is Map &&
              sel.contains((e['parameters'] as Map)['leftClipId']) &&
              sel.contains((e['parameters'] as Map)['rightClipId']))
            e,
      ];
      if (matched.length != 1) return null;
      effectId = matched.single['id'] as String?;
    } else if (effects.length == 1) {
      effectId = effects.single['id'] as String?;
    } else if (playhead != null) {
      final atCut = [
        for (final e in effects)
          if (e['parameters'] is Map &&
              (e['parameters'] as Map)['cut'] is Map &&
              Q.fromJson(Map<String, dynamic>.from((e['parameters'] as Map)['cut'] as Map)) ==
                  playhead)
            e,
      ];
      if (atCut.length == 1) effectId = atCut.single['id'] as String?;
    }
    if (effectId == null) return null;
    return step('s1-remove-$kind-transition', _ag9RemoveCapabilities[kind]!, {
      'effectId': effectId,
    });
  }

  String? direction;
  if (kind == 'push' || kind == 'slide') {
    direction = _ag6WipeDirection(trimmed);
    if (direction == '') return null;
  }
  List<int>? color;
  if (kind == 'dip') {
    color = _ag9DipColor(trimmed, lower);
    if (color == null) return null;
  }
  String? mode;
  if (kind == 'zoom') {
    mode = _ag9ZoomMode(trimmed, lower);
    if (mode == null) return null;
  }
  final fps = _rootSequenceFrameRate(json);
  final total = _ag6WipeTotal(trimmed, fps);
  if (total == null || total <= Q.of(0)) return null;
  final before = fps.quantize(total / Q.of(2), Rounding.tiesToEven);
  final after = total - before;
  if (before + after <= Q.of(0)) return null;
  final pair = _resolveAdjacentVideoClipPair(
    json: json,
    playhead: playhead,
    selectedClipIds: selectedIds,
  );
  if (pair == null) return null;
  final args = <String, Object?>{
    'leftClipId': pair.leftClipId,
    'rightClipId': pair.rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
  };
  if (direction != null) args['direction'] = direction;
  if (color != null && color.isNotEmpty) args['colorRgb'] = color;
  if (mode != null && mode.isNotEmpty) args['mode'] = mode;
  return step('s1-set-$kind-transition', _ag9SetCapabilities[kind]!, args);
}

// AG10 M1: iris / clock / luma wipe transition routing (remaining wipes).
// Returns null when the prompt has no explicit AG10 wipe-type word, so the
// caller leaves L1 and every later branch untouched. Returns 'ambiguous' when
// M1 takes over but must fail closed (two AG10 types, or an AG10 type mixed
// with AG9 push / slide / dip / zoom wording or dissolve wording).
String? _ag10RemainingWipeKind(String trimmed, String lower) {
  final kinds = <String>{};
  final enContext = RegExp(r'\b(wipe|transition)s?\b').hasMatch(lower);
  if (trimmed.contains('光圈') ||
      trimmed.contains('虹膜') ||
      trimmed.contains('圆形擦除') ||
      trimmed.contains('圆形划像') ||
      (RegExp(r'\biris\b').hasMatch(lower) && enContext)) {
    kinds.add('iris');
  }
  if (trimmed.contains('时钟擦除') ||
      trimmed.contains('时钟划像') ||
      trimmed.contains('时钟转场') ||
      (RegExp(r'\bclock\b').hasMatch(lower) && enContext)) {
    kinds.add('clock');
  }
  if (trimmed.contains('亮度擦除') ||
      trimmed.contains('亮度划像') ||
      trimmed.contains('亮度转场') ||
      (RegExp(r'\bluma\b').hasMatch(lower) && enContext)) {
    kinds.add('luma');
  }
  if (kinds.isEmpty) return null;
  if (kinds.length > 1) return 'ambiguous';
  final ag9Word = trimmed.contains('推入') ||
      trimmed.contains('滑动转场') ||
      trimmed.contains('闪黑') ||
      trimmed.contains('闪白') ||
      trimmed.contains('缩放转场') ||
      RegExp(r'\bpush\s+transition\b').hasMatch(lower) ||
      RegExp(r'\bslide\s+transition\b').hasMatch(lower) ||
      RegExp(r'\bdip\s+to\s+colou?r\b').hasMatch(lower) ||
      RegExp(r'\bzoom\s+transition\b').hasMatch(lower);
  if (ag9Word || trimmed.contains('叠化') || lower.contains('dissolve')) {
    return 'ambiguous';
  }
  return kinds.single;
}

/// Iris mode: 'open', 'close', '' = compiler default (open), null = both.
String? _ag10IrisMode(String trimmed, String lower) {
  final open = trimmed.contains('展开') ||
      trimmed.contains('张开') ||
      trimmed.contains('打开') ||
      trimmed.contains('由中心向外') ||
      RegExp(r'\b(iris\s+open|open\s+iris)\b').hasMatch(lower);
  final close = trimmed.contains('收合') ||
      trimmed.contains('闭合') ||
      trimmed.contains('收缩') ||
      trimmed.contains('关闭') ||
      trimmed.contains('由外向中心') ||
      RegExp(r'\b(iris\s+close|close\s+iris)\b').hasMatch(lower);
  if (open && close) return null;
  if (open) return 'open';
  if (close) return 'close';
  return '';
}

/// Clock direction: 'clockwise', 'counterClockwise', '' = compiler default
/// (clockwise), null = conflicting directions or a linear direction word.
String? _ag10ClockDirection(String trimmed, String lower) {
  final linear = _ag6WipeDirection(trimmed);
  if (linear != null) return null;
  var rest = lower;
  var ccw = trimmed.contains('逆时针');
  for (final form in ['counterclockwise', 'counter-clockwise', 'counter clockwise']) {
    if (rest.contains(form)) {
      ccw = true;
      rest = rest.replaceAll(form, ' ');
    }
  }
  rest = rest.replaceAll('逆时针', ' ');
  final cw = rest.contains('顺时针') || RegExp(r'\bclockwise\b').hasMatch(rest);
  if (cw && ccw) return null;
  if (ccw) return 'counterClockwise';
  if (cw) return 'clockwise';
  return '';
}

final _ag10TimeUnitAfter = RegExp(
  r'^\s*(?:帧|frames?\b|毫秒|ms\b|秒|sec(?:ond)?s?\b|s\b)',
  caseSensitive: false,
);

/// Luma softness: must be given explicitly after exactly one softness word
/// (柔化 / 柔边 / 羽化 / 软边 / softness) as exactly one decimal in
/// 0.001..0.5. Returns null (fail closed) otherwise; never invents a default.
double? _ag10LumaSoftness(String trimmed, String lower) {
  final wordRe = RegExp(r'柔化|柔边|羽化|软边|softness');
  final words = wordRe.allMatches(lower).toList();
  if (words.length != 1) return null;
  final tail = lower.substring(words.single.end);
  final valueMatch = RegExp(r'^\s*[:：=为是]?\s*(\d+(?:\.\d+)?|\.\d+)').firstMatch(tail);
  if (valueMatch == null) return null;
  final after = tail.substring(valueMatch.end);
  if (after.startsWith('%') || after.startsWith('％')) return null;
  if (_ag10TimeUnitAfter.hasMatch(after)) return null;
  final raw = valueMatch.group(1)!;
  final normalized = raw.startsWith('.') ? '0$raw' : raw;
  final value = _decimalStringToNonNegativeQ(normalized);
  if (value == null) return null;
  if (value < Q(BigInt.one, BigInt.from(1000)) || value > Q(BigInt.one, BigInt.two)) {
    return null;
  }
  // Exactly one softness value: any other bare number (not a duration with a
  // time unit) in the prompt counts as a second softness value.
  final valueStart = words.single.end + valueMatch.start + valueMatch.group(0)!.lastIndexOf(raw);
  final valueEnd = valueStart + raw.length;
  for (final m in RegExp(r'\d+(?:\.\d+)?|\.\d+').allMatches(lower)) {
    if (m.start >= valueStart && m.end <= valueEnd) continue;
    if (m.start > 0 && lower[m.start - 1] == '.') continue;
    if (_ag10TimeUnitAfter.hasMatch(lower.substring(m.end))) continue;
    return null;
  }
  return double.parse(normalized);
}

const _ag10EffectTypes = <String, String>{
  'iris': 'studio.fx/irisWipeTransition',
  'clock': 'studio.fx/clockWipeTransition',
  'luma': 'studio.fx/lumaWipe',
};

const _ag10RemoveCapabilities = <String, String>{
  'iris': 'timeline.transition.removeIrisWipe',
  'clock': 'timeline.transition.removeClockWipe',
  'luma': 'timeline.transition.removeLumaWipe',
};

const _ag10SetCapabilities = <String, String>{
  'iris': 'timeline.transition.setIrisWipe',
  'clock': 'timeline.transition.setClockWipe',
  'luma': 'timeline.transition.setLumaWipe',
};

TimelineEditPlan? _ag10BuildRemainingWipePlan({
  required String kind,
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required Q? playhead,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
}) {
  if (kind == 'ambiguous') return null;
  final isRemove = trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      trimmed.contains('移除') ||
      trimmed.contains('去掉') ||
      trimmed.contains('取消') ||
      lower.contains('remove') ||
      lower.contains('delete');
  final selectedIds = [for (final sel in selected) sel.id];
  if (isRemove) {
    final type = _ag10EffectTypes[kind];
    final effects = [
      for (final e in (json['effects'] as List? ?? const []))
        if (e is Map && e['type'] == type) e,
    ];
    String? effectId;
    if (selectedIds.length == 2) {
      final sel = selectedIds.toSet();
      final matched = [
        for (final e in effects)
          if (e['parameters'] is Map &&
              sel.contains((e['parameters'] as Map)['leftClipId']) &&
              sel.contains((e['parameters'] as Map)['rightClipId']))
            e,
      ];
      if (matched.length != 1) return null;
      effectId = matched.single['id'] as String?;
    } else if (effects.length == 1) {
      effectId = effects.single['id'] as String?;
    } else if (playhead != null) {
      final atCut = [
        for (final e in effects)
          if (e['parameters'] is Map &&
              (e['parameters'] as Map)['cut'] is Map &&
              Q.fromJson(Map<String, dynamic>.from((e['parameters'] as Map)['cut'] as Map)) ==
                  playhead)
            e,
      ];
      if (atCut.length == 1) effectId = atCut.single['id'] as String?;
    }
    if (effectId == null) return null;
    return step('s1-remove-$kind-wipe', _ag10RemoveCapabilities[kind]!, {
      'effectId': effectId,
    });
  }

  String? mode;
  if (kind == 'iris') {
    mode = _ag10IrisMode(trimmed, lower);
    if (mode == null) return null;
  }
  String? direction;
  if (kind == 'clock') {
    direction = _ag10ClockDirection(trimmed, lower);
    if (direction == null) return null;
  }
  double? softness;
  bool? invert;
  if (kind == 'luma') {
    softness = _ag10LumaSoftness(trimmed, lower);
    if (softness == null) return null;
    if (trimmed.contains('不反转')) {
      invert = false;
    } else if (trimmed.contains('反转') || lower.contains('invert')) {
      invert = true;
    }
  }
  final fps = _rootSequenceFrameRate(json);
  final total = _ag6WipeTotal(trimmed, fps);
  if (total == null || total <= Q.of(0)) return null;
  final before = fps.quantize(total / Q.of(2), Rounding.tiesToEven);
  final after = total - before;
  if (before + after <= Q.of(0)) return null;
  final pair = _resolveAdjacentVideoClipPair(
    json: json,
    playhead: playhead,
    selectedClipIds: selectedIds,
  );
  if (pair == null) return null;
  final args = <String, Object?>{
    'leftClipId': pair.leftClipId,
    'rightClipId': pair.rightClipId,
    'before': before.toJson(),
    'after': after.toJson(),
  };
  if (mode != null && mode.isNotEmpty) args['mode'] = mode;
  if (direction != null && direction.isNotEmpty) args['direction'] = direction;
  if (softness != null) args['softness'] = softness;
  if (invert != null) args['invert'] = invert;
  return step('s1-set-$kind-wipe', _ag10SetCapabilities[kind]!, args);
}

// ---------------------------------------------------------------------------
// N1 (AG11): static crop / basic color and crop / basic color raster
// keyframe routing. Taken over only by crop / basic-color words; once taken
// over, an ambiguous type, a non-unique target, a missing or ambiguous
// parameter, or a static delete verb fails closed and never falls through to
// K1, marker.set, clip.trim, clip.delete or later branches. Marker wording
// (标记 / marker, or 打点 without 关键帧 / keyframe) is left to 2 marker.
// ---------------------------------------------------------------------------

final RegExp _ag11CropWordRe = RegExp(r'裁剪|\bcrop\b', caseSensitive: false);
final RegExp _ag11ColorWordRe = RegExp(
  r'调色|曝光|对比度|饱和度|\bexposure\b|\bcontrast\b|\bsaturation\b|\bcolor\s+basic\b',
  caseSensitive: false,
);
final RegExp _ag11OtherEffectRe = RegExp(
  r'\blut\b|滤镜|蒙版|\bmask\b|曲线变速|变速曲线|speed\s*curve',
  caseSensitive: false,
);
final RegExp _ag11KeyframeRe = RegExp(r'关键帧|\bkeyframes?\b', caseSensitive: false);
final RegExp _ag11DeleteRe = RegExp(
  r'删除|删掉|移除|去掉|\bremove\b|\bdelete\b',
  caseSensitive: false,
);

const Map<String, String> _ag11CropEdges = {
  'left': r'(?:左边|左侧|\bleft\b)',
  'right': r'(?:右边|右侧|\bright\b)',
  'top': r'(?:上边|上侧|顶部|\btop\b)',
  'bottom': r'(?:下边|下侧|底部|\bbottom\b)',
};
const Map<String, String> _ag11ColorParams = {
  'exposureStops': r'(?:曝光|\bexposure\b)',
  'contrast': r'(?:对比度|\bcontrast\b)',
  'saturation': r'(?:饱和度|\bsaturation\b)',
};
const String _ag11Sep = r'\s*(?:[:：=]|设为|为|到)?\s*';
const String _ag11Num = r'([+-]?\d+(?:\.\d+)?)';

class _Ag11Value {
  _Ag11Value(this.value, this.percent, this.start, this.end);
  final double value;
  final bool percent;
  final int start;
  final int end;
}

/// Finds every occurrence of [word] and the single number that follows it
/// (after allowed separators). Returns null when an occurrence is not
/// followed by a number.
List<_Ag11Value>? _ag11ValuesAfter(String text, String word) {
  final out = <_Ag11Value>[];
  for (final m in RegExp(word, caseSensitive: false).allMatches(text)) {
    final tail = text.substring(m.end);
    final vm = RegExp('^$_ag11Sep$_ag11Num\\s*(%?)').firstMatch(tail);
    if (vm == null) return null;
    final n = double.tryParse(vm.group(1)!);
    if (n == null || !n.isFinite) return null;
    out.add(_Ag11Value(n, vm.group(2) == '%', m.start, m.end + vm.end));
  }
  return out;
}

int _ag11Count(String text, String word) =>
    RegExp(word, caseSensitive: false).allMatches(text).length;

bool _ag11HasDigit(String text) => RegExp(r'\d').hasMatch(text);

/// Converts a crop edge value: percent / 100, otherwise a 0..1 normalized
/// value. Returns null (fail closed) for negatives or bare values above 1.
double? _ag11CropValue(_Ag11Value v) {
  if (v.value < 0) return null;
  if (v.percent) return v.value / 100.0;
  if (v.value > 1.0) return null;
  return v.value;
}

/// Converts a basic-color value. Exposure never accepts percent; contrast and
/// saturation accept percent / 100 or a non-negative multiplier.
double? _ag11ColorValue(String param, _Ag11Value v, String tail) {
  if (param == 'exposureStops') {
    if (v.percent) return null;
    return v.value;
  }
  if (v.value < 0) return null;
  if (v.percent) return v.value / 100.0;
  return v.value;
}

/// Returns null when N1 does not take over; otherwise the routed plan or the
/// unrecognized plan (fail closed).
TimelineEditPlan? _ag11BuildCropColorPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required Q? playhead,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  final isCrop = _ag11CropWordRe.hasMatch(trimmed);
  final isColor = _ag11ColorWordRe.hasMatch(trimmed);
  if (!isCrop && !isColor) return null;

  final isKeyframe = _ag11KeyframeRe.hasMatch(trimmed);
  // Marker exception: keep 2 marker behaviour.
  if (trimmed.contains('标记') || lower.contains('marker')) return null;
  if (!isKeyframe && trimmed.contains('打点')) return null;

  if (isCrop && isColor) return unrecognized();
  if (_ag11OtherEffectRe.hasMatch(trimmed)) return unrecognized();

  // Target: exactly one valid selected video clip with a source.
  if (selected.length != 1) return unrecognized();
  final target = selected.single;
  if (target.kind != 'video' || target.item['source'] == null) {
    return unrecognized();
  }
  final clipId = target.id;
  final isRemove = _ag11DeleteRe.hasMatch(trimmed);

  if (!isKeyframe) {
    if (isRemove) return unrecognized();
    if (isCrop) {
      final reset = _ag8Has(trimmed, lower, ['无裁剪', '重置裁剪', '恢复裁剪']);
      final args = <String, Object?>{'clipId': clipId};
      var mentions = 0;
      var rest = trimmed;
      for (final entry in _ag11CropEdges.entries) {
        final count = _ag11Count(trimmed, entry.value);
        if (count == 0) continue;
        mentions += count;
        if (count > 1) return unrecognized();
        final vals = _ag11ValuesAfter(trimmed, entry.value);
        if (vals == null || vals.length != 1) return unrecognized();
        final v = _ag11CropValue(vals.single);
        if (v == null) return unrecognized();
        args[entry.key] = v;
        final m = RegExp(entry.value, caseSensitive: false).firstMatch(rest);
        if (m != null) {
          final tail = rest.substring(m.end);
          final vm = RegExp('^$_ag11Sep$_ag11Num\\s*%?').firstMatch(tail)!;
          rest = rest.replaceRange(m.start, m.end + vm.end, ' ');
        }
      }
      if (reset) {
        if (mentions > 0) return unrecognized();
        args['left'] = 0.0;
        args['top'] = 0.0;
        args['right'] = 1.0;
        args['bottom'] = 1.0;
        return step('s1-effect-set-crop', 'timeline.effect.setCrop', args);
      }
      if (mentions == 0) return unrecognized();
      if (_ag11HasDigit(rest)) return unrecognized();
      return step('s1-effect-set-crop', 'timeline.effect.setCrop', args);
    }

    final reset = _ag8Has(trimmed, lower, ['重置调色', '恢复默认调色']);
    final args = <String, Object?>{'clipId': clipId};
    var mentions = 0;
    var rest = trimmed;
    for (final entry in _ag11ColorParams.entries) {
      final count = _ag11Count(trimmed, entry.value);
      if (count == 0) continue;
      mentions += count;
      if (count > 1) return unrecognized();
      final vals = _ag11ValuesAfter(trimmed, entry.value);
      if (vals == null || vals.length != 1) return unrecognized();
      final v = _ag11ColorValue(entry.key, vals.single, '');
      if (v == null) return unrecognized();
      args[entry.key] = v;
      final m = RegExp(entry.value, caseSensitive: false).firstMatch(rest);
      if (m != null) {
        final tail = rest.substring(m.end);
        final vm = RegExp('^$_ag11Sep$_ag11Num\\s*(?:%|档|EV|ev)?').firstMatch(tail)!;
        rest = rest.replaceRange(m.start, m.end + vm.end, ' ');
      }
    }
    if (reset) {
      if (mentions > 0) return unrecognized();
      args['exposureStops'] = 0.0;
      args['contrast'] = 1.0;
      args['saturation'] = 1.0;
      return step('s1-effect-set-color-basic', 'timeline.effect.setColorBasic', args);
    }
    if (mentions == 0) return unrecognized();
    if (_ag11HasDigit(rest)) return unrecognized();
    return step('s1-effect-set-color-basic', 'timeline.effect.setColorBasic', args);
  }

  // Keyframe path: exactly one parameter word.
  final hits = <({String param, String effect})>[];
  var occurrences = 0;
  for (final entry in _ag11CropEdges.entries) {
    final c = _ag11Count(trimmed, entry.value);
    if (c > 0) {
      occurrences += c;
      hits.add((param: entry.key, effect: 'crop'));
    }
  }
  for (final entry in _ag11ColorParams.entries) {
    final c = _ag11Count(trimmed, entry.value);
    if (c > 0) {
      occurrences += c;
      hits.add((param: entry.key, effect: 'colorBasic'));
    }
  }
  if (hits.length != 1 || occurrences != 1) return unrecognized();
  final hit = hits.single;
  if (isCrop && hit.effect != 'crop') return unrecognized();
  if (isColor && hit.effect != 'colorBasic') return unrecognized();

  // Interpolation (add only).
  final wantsHold = _ag8Has(trimmed, lower, ['保持', '阶跃', 'hold']);
  final wantsLinear = _ag8Has(trimmed, lower, ['线性', 'linear']);
  final wantsEase = _ag8Has(trimmed, lower, ['缓动', '缓入', '缓出', 'ease', 'easing']);
  if (!isRemove) {
    if (wantsEase) return unrecognized();
    if (wantsHold && wantsLinear) return unrecognized();
  }

  // Time (AG8 rules).
  final fps = _rootSequenceFrameRate(json);
  final scan = _ag8ScanTimes(trimmed, fps);
  if (scan.malformed) return unrecognized();
  final markedLocal = _ag8Has(trimmed, lower, ['片段内', '局部', 'local']);
  Q localTime;
  if (scan.times.isNotEmpty) {
    if (!markedLocal) return unrecognized();
    if (scan.times.length != 1) return unrecognized();
    localTime = scan.times.single;
  } else {
    if (playhead == null) return unrecognized();
    final range = target.item['timelineRange'];
    if (range is! Map) return unrecognized();
    final rawStart = range['start'];
    final rawDur = range['duration'];
    if (rawStart is! Map || rawDur is! Map) return unrecognized();
    final start = Q.fromJson(Map<String, dynamic>.from(rawStart));
    final dur = Q.fromJson(Map<String, dynamic>.from(rawDur));
    final end = start + dur;
    if (playhead < start || playhead > end) return unrecognized();
    localTime = playhead - start;
  }

  final args = <String, Object?>{
    'clipId': clipId,
    'effectType': hit.effect,
    'localTime': localTime.toJson(),
    'param': hit.param,
  };
  if (isRemove) {
    return step('s1-keyframe-remove-raster', 'timeline.keyframe.removeRasterEffect', args);
  }

  final text = scan.stripped;
  final nums = _ag8Numbers(text);
  if (nums.length != 1) return unrecognized();
  final nm = _ag8NumberRe.firstMatch(text)!;
  final after = text.substring(nm.end);
  final percent = RegExp(r'^\s*%').hasMatch(after);
  final n = double.tryParse(nums.single);
  if (n == null || !n.isFinite) return unrecognized();
  final v = _Ag11Value(n, percent, nm.start, nm.end);
  final value = hit.effect == 'crop' ? _ag11CropValue(v) : _ag11ColorValue(hit.param, v, after);
  if (value == null) return unrecognized();
  args['value'] = value;
  if (wantsHold) args['interpolation'] = 'hold';
  return step('s1-keyframe-set-raster', 'timeline.keyframe.setRasterEffect', args);
}

// ---------------------------------------------------------------------------
// O1 (AG12): clip mask set / remove, mask transform and mask transform
// keyframe routing. Taken over only by mask words; once taken over, a
// non-unique target, an unresolved blobHash, missing or ambiguous matrix
// components, shape / feather words, open / close ambiguity or conflicting
// invert / enabled flags fail closed and never fall through to K1,
// marker.set, clip.trim, clip.delete or later branches. Marker wording
// (标记 / marker, or 打点 without 关键帧 / keyframe) is left to 2 marker.
// ---------------------------------------------------------------------------

final RegExp _ag12MaskWordRe = RegExp(r'蒙版|\bmasks?\b', caseSensitive: false);
final RegExp _ag12OtherEffectRe = RegExp(
  r'裁剪|调色|曝光|对比度|饱和度|LUT|滤镜|曲线变速|变速曲线|\bcrop\b|\blut\b|speed\s*curve',
  caseSensitive: false,
);
final RegExp _ag12KeyframeRe = RegExp(r'关键帧|\bkeyframes?\b', caseSensitive: false);
final RegExp _ag12DeleteRe = RegExp(
  r'删除|删掉|移除|去掉|\bremove\b|\bdelete\b',
  caseSensitive: false,
);
final RegExp _ag12TransformWordRe = RegExp(
  r'蒙版变换|蒙版矩阵|蒙版位置|蒙版平移|蒙版缩放|蒙版旋转|蒙版大小|\bmask\s+transform\b|\bmask\s+matrix\b',
  caseSensitive: false,
);
final RegExp _ag12ShapeRe = RegExp(
  r'圆形|矩形|方形|镜面|椭圆|星形|心形|多边形|羽化|\bcircle\b|\brectangle\b|\bellipse\b|\bstar\b|\bpolygon\b|\bfeather\b',
  caseSensitive: false,
);
final RegExp _ag12LinearRe = RegExp(r'线性|\blinear\b', caseSensitive: false);
final RegExp _ag12ShaTokenRe = RegExp(r'sha256:[0-9A-Za-z]*', caseSensitive: false);
final RegExp _ag12ShaValidRe = RegExp(r'^sha256:[0-9a-f]{64}$');

const List<double> _ag12Identity = [1.0, 0.0, 0.0, 1.0, 0.0, 0.0];

/// Mask effects referenced by [clip].
List<Map> _ag12ClipMasks(Map<String, dynamic> json, Map clip) {
  final ids = (clip['effectIds'] as List? ?? const []).toSet();
  return [
    for (final e in (json['effects'] as List? ?? const []))
      if (e is Map && e['type'] == 'mask' && ids.contains(e['id'])) e,
  ];
}

/// Distinct `role: 'mask'` blob hashes in the project.
List<String> _ag12ProjectMaskBlobHashes(Map<String, dynamic> json) {
  final out = <String>[];
  for (final b in (json['blobs'] as List? ?? const [])) {
    if (b is Map && b['role'] == 'mask' && b['hash'] is String) {
      final h = b['hash'] as String;
      if (!out.contains(h)) out.add(h);
    }
  }
  return out;
}

class _Ag12Matrix {
  _Ag12Matrix(this.values);
  final List<double>? values;
}

/// Parses the 6-component matrix from [text] (time text and hashes already
/// removed). Returns null to fail closed. A reset request writes the identity
/// matrix and must not carry numbers.
_Ag12Matrix? _ag12ParseMatrix(String text, String lower, {required bool required}) {
  final reset = _ag8Has(text, lower, ['重置蒙版变换', '恢复蒙版变换', '蒙版变换复位']);
  final nums = <double>[];
  for (final m in _ag8NumberRe.allMatches(text)) {
    final after = text.substring(m.end);
    if (RegExp(r'^\s*%').hasMatch(after)) return null;
    final n = double.tryParse(m.group(1)!);
    if (n == null || !n.isFinite) return null;
    nums.add(n);
  }
  if (reset) {
    if (nums.isNotEmpty) return null;
    return _Ag12Matrix(List<double>.of(_ag12Identity));
  }
  if (nums.length == 6) return _Ag12Matrix(nums);
  if (!required && nums.isEmpty) return _Ag12Matrix(null);
  return null;
}

/// Returns null when O1 does not take over; otherwise the routed plan or the
/// unrecognized plan (fail closed).
TimelineEditPlan? _ag12BuildMaskPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required Q? playhead,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  if (!_ag12MaskWordRe.hasMatch(trimmed)) return null;

  final isKeyframe = _ag12KeyframeRe.hasMatch(trimmed);
  // Marker exception: keep 2 marker behaviour.
  if (trimmed.contains('标记') || lower.contains('marker')) return null;
  if (!isKeyframe && trimmed.contains('打点')) return null;

  if (_ag12OtherEffectRe.hasMatch(trimmed)) return unrecognized();

  // Shape / feather words are not parameters of timeline.mask.*.
  if (_ag12ShapeRe.hasMatch(trimmed)) return unrecognized();
  // 「线性」 is a shape word outside the keyframe path and an interpolation
  // word inside it.
  if (!isKeyframe && _ag12LinearRe.hasMatch(trimmed)) return unrecognized();

  // 「关闭蒙版」 / 「打开蒙版」 are ambiguous between disable/remove and enable/add.
  if (trimmed.contains('关闭蒙版') || trimmed.contains('打开蒙版')) {
    return unrecognized();
  }

  // Target: exactly one valid selected video clip with a source.
  if (selected.length != 1) return unrecognized();
  final target = selected.single;
  if (target.kind != 'video' || target.item['source'] == null) {
    return unrecognized();
  }
  final clipId = target.id;
  final isRemove = _ag12DeleteRe.hasMatch(trimmed);

  final fps = _rootSequenceFrameRate(json);
  final scan = _ag8ScanTimes(trimmed, fps);
  final hashless = scan.stripped.replaceAll(_ag12ShaTokenRe, ' ');
  final numberCount = _ag8Numbers(hashless).length;
  final hasTransformWord = _ag12TransformWordRe.hasMatch(trimmed);

  if (isKeyframe) {
    // Interpolation (add only).
    final wantsHold = _ag8Has(trimmed, lower, ['保持', '阶跃', 'hold']);
    final wantsLinear = _ag12LinearRe.hasMatch(trimmed);
    final wantsEase = _ag8Has(trimmed, lower, ['缓动', '缓入', '缓出', 'ease', 'easing']);
    if (!isRemove) {
      if (wantsEase) return unrecognized();
      if (wantsHold && wantsLinear) return unrecognized();
    }

    if (scan.malformed) return unrecognized();
    final markedLocal = _ag8Has(trimmed, lower, ['片段内', '局部', 'local']);
    Q localTime;
    if (scan.times.isNotEmpty) {
      if (!markedLocal) return unrecognized();
      if (scan.times.length != 1) return unrecognized();
      localTime = scan.times.single;
    } else {
      if (playhead == null) return unrecognized();
      final range = target.item['timelineRange'];
      if (range is! Map) return unrecognized();
      final rawStart = range['start'];
      final rawDur = range['duration'];
      if (rawStart is! Map || rawDur is! Map) return unrecognized();
      final start = Q.fromJson(Map<String, dynamic>.from(rawStart));
      final dur = Q.fromJson(Map<String, dynamic>.from(rawDur));
      final end = start + dur;
      if (playhead < start || playhead > end) return unrecognized();
      localTime = playhead - start;
    }

    final args = <String, Object?>{
      'clipId': clipId,
      'localTime': localTime.toJson(),
    };
    if (isRemove) {
      return step(
        's1-mask-remove-transform-keyframe',
        'timeline.mask.removeTransformKeyframe',
        args,
      );
    }
    final matrix = _ag12ParseMatrix(hashless, hashless.toLowerCase(), required: true);
    if (matrix == null || matrix.values == null) return unrecognized();
    args['transform'] = matrix.values;
    if (wantsHold) args['interpolation'] = 'hold';
    return step(
      's1-mask-set-transform-keyframe',
      'timeline.mask.setTransformKeyframe',
      args,
    );
  }

  // Static paths.
  if (isRemove && hasTransformWord) return unrecognized();
  if (isRemove) {
    return step('s1-mask-remove', 'timeline.mask.remove', {'clipId': clipId});
  }
  if (hasTransformWord || numberCount == 6) {
    if (scan.malformed) return unrecognized();
    final matrix = _ag12ParseMatrix(hashless, hashless.toLowerCase(), required: true);
    if (matrix == null || matrix.values == null) return unrecognized();
    return step('s1-mask-set-transform', 'timeline.mask.setTransform', {
      'clipId': clipId,
      'transform': matrix.values,
    });
  }

  // timeline.mask.set
  final masks = _ag12ClipMasks(json, target.item);
  final current = masks.length == 1 ? masks.single : null;

  // blobHash: explicit hash, else current mask, else the unique project mask blob.
  final tokens = [for (final m in _ag12ShaTokenRe.allMatches(trimmed)) m.group(0)!];
  String? blobHash;
  if (tokens.isNotEmpty) {
    final distinct = <String>[];
    for (final t in tokens) {
      if (!_ag12ShaValidRe.hasMatch(t)) return unrecognized();
      if (!distinct.contains(t)) distinct.add(t);
    }
    if (distinct.length != 1) return unrecognized();
    blobHash = distinct.single;
  } else if (current != null) {
    final params = current['parameters'];
    if (params is! Map || params['blobHash'] is! String) return unrecognized();
    blobHash = params['blobHash'] as String;
  } else {
    final projectMasks = _ag12ProjectMaskBlobHashes(json);
    if (projectMasks.length != 1) return unrecognized();
    blobHash = projectMasks.single;
  }

  final cancelInvert = _ag8Has(trimmed, lower, ['取消反转', '不反转', '关闭反转']);
  final wantsInvert = trimmed.contains('反转') || lower.contains('invert');
  if (cancelInvert && trimmed.replaceAll('取消反转', '').replaceAll('不反转', '').replaceAll('关闭反转', '').contains('反转')) {
    return unrecognized();
  }
  final disable = _ag8Has(trimmed, lower, ['停用', '禁用', 'disable']);
  final enable = _ag8Has(trimmed, lower, ['启用', 'enable']);
  if (disable && enable) return unrecognized();

  final args = <String, Object?>{'clipId': clipId, 'blobHash': blobHash};
  if (cancelInvert) {
    args['invert'] = false;
  } else if (wantsInvert) {
    args['invert'] = true;
  } else if (current != null) {
    final params = current['parameters'];
    args['invert'] = params is Map && params['invert'] == true;
  }
  if (disable) {
    args['enabled'] = false;
  } else if (enable) {
    args['enabled'] = true;
  } else if (current != null) {
    args['enabled'] = current['enabled'] != false;
  }
  return step('s1-mask-set', 'timeline.mask.set', args);
}

final _ag13CompoundRe = RegExp(r'复合片段|嵌套|\bcompound\b|\bnest(?:ed)?\b', caseSensitive: false);
final _ag13WritebackRe = RegExp(r'写回|提交嵌套|writeback', caseSensitive: false);
final _ag13KeyframeRe = RegExp(r'关键帧|keyframe', caseSensitive: false);
final _ag13UncompoundRe = RegExp(
  r'解除复合|取消复合|拆开复合|解散复合|分离复合|释放复合|uncompound|decompose',
  caseSensitive: false,
);
final _ag13RenameRe = RegExp(r'重命名|改名|rename', caseSensitive: false);
final _ag13UpgradeRe = RegExp(r'升级|更新版本|同步版本|upgrade', caseSensitive: false);
final _ag13DeleteRe = RegExp(r'删除|删掉|移除|去掉|\bremove\b|\bdelete\b', caseSensitive: false);
final _ag13CreateRe = RegExp(r'新建|创建|生成|合成|打包|合并为|做成|\bmake\b|\bcreate\b', caseSensitive: false);
final _ag13UngroupRe = RegExp(r'取消编组');
final _ag13NameCueRe = RegExp(
  r'(命名为|名为|名称|叫做|叫|named|called)\s*[：:]?\s*(.*)$',
  caseSensitive: false,
);
final _ag13QuoteRe = RegExp(r'「([^」]*)」|“([^”]*)”|"([^"]*)"');
final _ag13FitRe = RegExp(r'适配|适应时长|保持时间线时长|\bfit\b', caseSensitive: false);
final _ag13TrimPolicyRe = RegExp(r'裁剪时长|截断|\btrim\b', caseSensitive: false);
final _ag13RippleRe = RegExp(r'波纹|推移后续|\bripple\b', caseSensitive: false);
final _ag13TrackRe = RegExp(r'轨道|\btrack\b', caseSensitive: false);
final _ag13VersionRe = RegExp(r'(?:版本|version)\s*[：:]?\s*([0-9]+)', caseSensitive: false);

TimelineEditPlan? _ag13BuildNestPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required List<String>? selectedClipIds,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  if (!_ag13CompoundRe.hasMatch(trimmed)) return null;
  // Keep 「添加标记 复合片段」 on the existing marker branch.
  if (trimmed.contains('标记') || lower.contains('marker')) return null;

  bool selectionHasCaption() {
    final captionIds = <String>{};
    for (final raw in (json['captions'] as List? ?? const [])) {
      if (raw is Map && raw['id'] is String) captionIds.add(raw['id'] as String);
    }
    if (selectedClipIds != null) {
      for (final id in selectedClipIds) {
        if (captionIds.contains(id)) return true;
      }
    }
    for (final sel in selected) {
      if (sel.kind == 'caption') return true;
    }
    return false;
  }

  bool selectionIncomplete() {
    if (selectionHasCaption()) return true;
    if (selectedClipIds == null) return selected.isEmpty;
    final unique = <String>{...selectedClipIds};
    return unique.length != selected.length;
  }

  if (_ag13WritebackRe.hasMatch(trimmed)) return unrecognized();
  if (_ag13KeyframeRe.hasMatch(trimmed)) return unrecognized();
  if (_ag13UncompoundRe.hasMatch(trimmed)) return unrecognized();
  if (_ag13RenameRe.hasMatch(trimmed)) return unrecognized();

  if (_ag13UpgradeRe.hasMatch(trimmed)) {
    if (selected.isEmpty || selectionIncomplete()) return unrecognized();
    if (_ag13TrackRe.hasMatch(trimmed)) return unrecognized();
    final policies = <String>[
      if (_ag13FitRe.hasMatch(trimmed)) 'fit',
      if (_ag13TrimPolicyRe.hasMatch(trimmed)) 'trim',
      if (_ag13RippleRe.hasMatch(trimmed)) 'ripple',
    ];
    if (policies.length != 1) return unrecognized();

    final fromVersions = <String>{};
    final childIds = <String>{};
    for (final sel in selected) {
      final source = sel.item['source'];
      if (source is! Map || source['kind'] != 'sequence') return unrecognized();
      final version = source['version'];
      final id = source['id'];
      if (version is! String || id is! String) return unrecognized();
      fromVersions.add(version);
      childIds.add(id);
    }
    if (fromVersions.length != 1 || childIds.length != 1) return unrecognized();
    final fromVersion = fromVersions.single;
    final childId = childIds.single;
    final matches = <Map>[
      for (final raw in (json['sequences'] as List? ?? const []))
        if (raw is Map && raw['id'] == childId) raw,
    ];
    if (matches.length != 1) return unrecognized();
    final toVersion = matches.single['version'];
    if (toVersion is! String) return unrecognized();
    if (fromVersion == toVersion) return unrecognized();
    final explicit = _ag13VersionRe.firstMatch(trimmed);
    if (explicit != null && explicit.group(1) != toVersion) return unrecognized();

    return step('s1-nest-upgrade', 'timeline.nest.upgrade', {
      'clipIds': [for (final sel in selected) sel.id],
      'fromVersion': fromVersion,
      'toVersion': toVersion,
      'lengthPolicy': policies.single,
    });
  }

  if (_ag13DeleteRe.hasMatch(trimmed) && !_ag13CreateRe.hasMatch(trimmed)) {
    return unrecognized();
  }
  if (_ag13UngroupRe.hasMatch(trimmed)) return unrecognized();

  final creates = _ag13CreateRe.hasMatch(trimmed);
  final bareCompound = trimmed.contains('复合片段') ||
      RegExp(r'\bcompound\b', caseSensitive: false).hasMatch(trimmed);
  if (!creates && !bareCompound) return unrecognized();
  // Bare 「嵌套」 without a create verb is not a make request.
  if (!creates && !trimmed.contains('复合片段') &&
      !RegExp(r'\bcompound\b', caseSensitive: false).hasMatch(trimmed)) {
    return unrecognized();
  }

  if (selected.isEmpty || selectionIncomplete()) return unrecognized();

  String? cueName;
  var cuePresent = false;
  final cue = _ag13NameCueRe.firstMatch(trimmed);
  if (cue != null) {
    cuePresent = true;
    cueName = (cue.group(2) ?? '').trim();
  }
  String? quoteName;
  var quotePresent = false;
  final quote = _ag13QuoteRe.firstMatch(trimmed);
  if (quote != null) {
    quotePresent = true;
    quoteName = (quote.group(1) ?? quote.group(2) ?? quote.group(3) ?? '').trim();
  }
  if (cuePresent && quotePresent && cueName != quoteName) return unrecognized();
  String name = '复合片段';
  if (cuePresent || quotePresent) {
    name = (cuePresent ? cueName : quoteName) ?? '';
    if (name.isEmpty || name.length > 256) return unrecognized();
  }

  return step('s1-nest-make-compound', 'timeline.nest.makeCompound', {
    'clipIds': [for (final sel in selected) sel.id],
    'name': name,
  });
}


final RegExp _ag14SpeedCurveRe = RegExp(
  r'曲线变速|变速曲线|speed\s*curve',
  caseSensitive: false,
);
final RegExp _ag14LutWordRe = RegExp(r'\blut\b|文件\s*lut', caseSensitive: false);
final RegExp _ag14FilterWordRe = RegExp(r'滤镜');
final RegExp _ag14MaskWordRe = RegExp(r'蒙版|\bmasks?\b', caseSensitive: false);
final RegExp _ag14CaptionWordRe = RegExp(r'字幕|\bcaptions?\b|\bsubtitles?\b', caseSensitive: false);
final RegExp _ag14RemoveRe = RegExp(
  r'删除|删掉|移除|去掉|清除|\bremove\b|\bdelete\b',
  caseSensitive: false,
);
final RegExp _ag14DisableRe = RegExp(
  r'停用|禁用|旁路|\bdisable\b|\bbypass\b',
  caseSensitive: false,
);
final RegExp _ag14EnableRe = RegExp(r'启用|\benable\b', caseSensitive: false);
final RegExp _ag14KeyframeRe = RegExp(r'关键帧|keyframe', caseSensitive: false);
final RegExp _ag14TransitionRe = RegExp(r'转场|叠化|擦除');
final RegExp _ag14ColorWordRe = RegExp(r'裁剪|调色|曝光|对比度|饱和度');
final RegExp _ag14SetCurveRe = RegExp(
  r'设置曲线变速|添加曲线变速|应用曲线变速|设置变速曲线|添加变速曲线|应用变速曲线|控制点',
);
final RegExp _ag14SetLutRe = RegExp(
  r'设置\s*(?:文件\s*)?lut|添加\s*(?:文件\s*)?lut|应用\s*(?:文件\s*)?lut|导入\s*(?:文件\s*)?lut|\.cube',
  caseSensitive: false,
);

bool _ag14IsFileLutType(Object? type) {
  if (type is! String) return false;
  return type == 'fileLut' || type == 'lut' || type == 'lut3d' || type.startsWith('lut');
}

String? _ag14MainSequenceId(Map<String, dynamic> json) {
  final sequences = json['sequences'];
  if (sequences is! List || sequences.isEmpty || sequences.first is! Map) return null;
  final id = (sequences.first as Map)['id'];
  return id is String ? id : null;
}

List<Map> _ag14SpeedCurvesOnClip(Map<String, dynamic> json, String clipId) {
  final out = <Map>[];
  for (final raw in (json['effects'] as List? ?? const [])) {
    if (raw is! Map) continue;
    if (raw['type'] != 'studio.fx/speedCurve') continue;
    final owner = raw['owner'];
    if (owner is! Map || owner['kind'] != 'clip' || owner['id'] != clipId) continue;
    out.add(raw);
  }
  return out;
}

List<Map> _ag14SequenceFileLuts(
  Map<String, dynamic> json, {
  required bool activeOnly,
}) {
  final sequenceId = _ag14MainSequenceId(json);
  if (sequenceId == null) return const [];
  final out = <Map>[];
  for (final raw in (json['effects'] as List? ?? const [])) {
    if (raw is! Map) continue;
    if (activeOnly && raw['enabled'] == false) continue;
    if (!_ag14IsFileLutType(raw['type'])) continue;
    final owner = raw['owner'];
    if (owner is! Map || owner['kind'] != 'sequence' || owner['id'] != sequenceId) {
      continue;
    }
    out.add(raw);
  }
  return out;
}

List<Map> _ag14EffectsOwnedByClip(Map<String, dynamic> json, Map clip, String clipId) {
  final ids = <String>{};
  for (final id in (clip['effectIds'] as List? ?? const [])) {
    if (id is String) ids.add(id);
  }
  final out = <Map>[];
  final seen = <String>{};
  for (final raw in (json['effects'] as List? ?? const [])) {
    if (raw is! Map || raw['id'] is! String) continue;
    final id = raw['id'] as String;
    final owner = raw['owner'];
    final owned = owner is Map && owner['kind'] == 'clip' && owner['id'] == clipId;
    if (!ids.contains(id) && !owned) continue;
    if (!seen.add(id)) continue;
    out.add(raw);
  }
  return out;
}

({String id, String kind, Map item})? _ag14SingleVideo(
  List<({String id, String kind, Map item})> selected,
) {
  if (selected.length != 1) return null;
  final target = selected.single;
  if (target.kind != 'video' || target.item['source'] == null) return null;
  return target;
}

/// Q1 (AG14). Returns null when the prompt is not an effect request, or when
/// mask / marker / caption wording must stay on an existing branch.
TimelineEditPlan? _ag14BuildEffectPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<({String id, String kind, Map item})> selected,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  if (_ag14MaskWordRe.hasMatch(trimmed)) return null;
  if (_ag14CaptionWordRe.hasMatch(trimmed)) return null;
  final hasMarker = trimmed.contains('标记') || lower.contains('marker');
  final hasKeyframe = _ag14KeyframeRe.hasMatch(trimmed);
  final hasDot = trimmed.contains('打点');
  if (hasMarker || (hasDot && !hasKeyframe)) return null;

  final hasSpeed = _ag14SpeedCurveRe.hasMatch(trimmed);
  final explicitLut = _ag14LutWordRe.hasMatch(trimmed);
  final filterWord = _ag14FilterWordRe.hasMatch(trimmed);
  if (filterWord && !explicitLut && _ag14ColorWordRe.hasMatch(trimmed)) {
    return null;
  }
  final hasLut = explicitLut || filterWord;
  final hasEffectWord = trimmed.contains('效果') || lower.contains('effect');
  final switchVerb = _ag14DisableRe.hasMatch(trimmed) ||
      _ag14EnableRe.hasMatch(trimmed) ||
      (trimmed.contains('打开') && hasEffectWord) ||
      lower.contains('disable') ||
      lower.contains('enable') ||
      lower.contains('bypass');
  final effectSwitch = hasEffectWord && switchVerb;
  if (!hasSpeed && !hasLut && !effectSwitch) return null;

  if (hasKeyframe) return unrecognized();

  final removing = _ag14RemoveRe.hasMatch(trimmed);
  if (!removing && hasSpeed && _ag14SetCurveRe.hasMatch(trimmed)) {
    return unrecognized();
  }
  if (!removing && hasLut && _ag14SetLutRe.hasMatch(trimmed)) {
    return unrecognized();
  }

  if (removing) {
    if (hasSpeed && hasLut) return unrecognized();
    if (hasSpeed) {
      final target = _ag14SingleVideo(selected);
      if (target == null) return unrecognized();
      final curves = _ag14SpeedCurvesOnClip(json, target.id);
      if (curves.length != 1 || curves.single['id'] is! String) {
        return unrecognized();
      }
      return step(
        's1-effect-remove-speed-curve',
        'timeline.effect.removeSpeedCurve',
        {'effectId': curves.single['id']},
      );
    }
    if (hasLut) {
      final luts = _ag14SequenceFileLuts(json, activeOnly: true);
      if (luts.isEmpty) return unrecognized();
      return step(
        's1-effect-remove-file-lut',
        'timeline.effect.removeFileLut',
        <String, Object?>{},
      );
    }
    return unrecognized();
  }

  final disable = _ag14DisableRe.hasMatch(trimmed);
  final enable = _ag14EnableRe.hasMatch(trimmed) ||
      (trimmed.contains('打开') && hasEffectWord);
  if (!disable && !enable) return unrecognized();
  if (disable && enable) return unrecognized();
  if (_ag14TransitionRe.hasMatch(trimmed)) return unrecognized();
  final enabled = enable;

  String? effectId;
  if (hasSpeed && hasLut) return unrecognized();
  if (hasSpeed) {
    final target = _ag14SingleVideo(selected);
    if (target == null) return unrecognized();
    final curves = _ag14SpeedCurvesOnClip(json, target.id);
    if (curves.length != 1 || curves.single['id'] is! String) {
      return unrecognized();
    }
    effectId = curves.single['id'] as String;
  } else if (hasLut) {
    final luts = _ag14SequenceFileLuts(json, activeOnly: false);
    if (luts.length != 1 || luts.single['id'] is! String) {
      return unrecognized();
    }
    effectId = luts.single['id'] as String;
  } else if (trimmed.contains('基础调色') || trimmed.contains('调色')) {
    final target = _ag14SingleVideo(selected);
    if (target == null) return unrecognized();
    final owned = [
      for (final e in _ag14EffectsOwnedByClip(json, target.item, target.id))
        if (e['type'] == 'colorBasic') e,
    ];
    if (owned.length != 1 || owned.single['id'] is! String) {
      return unrecognized();
    }
    effectId = owned.single['id'] as String;
  } else if (trimmed.contains('裁剪')) {
    final target = _ag14SingleVideo(selected);
    if (target == null) return unrecognized();
    final owned = [
      for (final e in _ag14EffectsOwnedByClip(json, target.item, target.id))
        if (e['type'] == 'crop') e,
    ];
    if (owned.length != 1 || owned.single['id'] is! String) {
      return unrecognized();
    }
    effectId = owned.single['id'] as String;
  } else if (hasEffectWord) {
    if (selected.length != 1) return unrecognized();
    final target = selected.single;
    final owned = _ag14EffectsOwnedByClip(json, target.item, target.id);
    if (owned.length != 1 || owned.single['id'] is! String) {
      return unrecognized();
    }
    effectId = owned.single['id'] as String;
  } else {
    return unrecognized();
  }

  // Document-layer admission boundary (read-only check of studio_document):
  // requireSpeedCurveProfile rejects a studio.fx/speedCurve effect with
  // enabled == false, and local admission rejects a disabled sequence file
  // LUT (isAdmittedSequenceFileLut requires enabled != false). Disabling
  // either one fails at apply with UNSUPPORTED_EDIT_TECHNIQUE, so Q1 fails
  // closed instead of staging a plan that cannot be applied. Enabling stays
  // routed (already enabled is a document-layer no-op).
  if (!enabled && _ag14DisableRejectedByAdmission(json, effectId)) {
    return unrecognized();
  }

  return step(
    's1-effect-set-enabled',
    'timeline.effect.setEnabled',
    {'effectId': effectId, 'enabled': enabled},
  );
}

bool _ag14DisableRejectedByAdmission(Map<String, dynamic> json, String effectId) {
  final sequenceId = _ag14MainSequenceId(json);
  for (final raw in (json['effects'] as List? ?? const [])) {
    if (raw is! Map || raw['id'] != effectId) continue;
    if (raw['type'] == 'studio.fx/speedCurve') return true;
    final owner = raw['owner'];
    if (_ag14IsFileLutType(raw['type']) &&
        owner is Map &&
        owner['kind'] == 'sequence' &&
        owner['id'] == sequenceId) {
      return true;
    }
    return false;
  }
  return false;
}

// R1 (AG15). Caption style removal and caption motion set / clear.
// Placed after AG7 H6 and before 1. Caption, so style / motion wording that
// mentions 字幕 is not swallowed as a new caption by timeline.caption.set.
// Prompts mentioning 字幕轨, 标记 / marker, or no caption word are not taken
// over. Once taken over, ambiguous targets, style setting, partial motion
// clears, ambiguous presets, directions or durations fail closed here.
TimelineEditPlan? _ag15BuildCaptionStyleMotionPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<String>? selectedClipIds,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  final hasCaptionWord = trimmed.contains('字幕') ||
      RegExp(r'\bcaptions?\b').hasMatch(lower) ||
      RegExp(r'\bsubtitles?\b').hasMatch(lower);
  if (!hasCaptionWord) return null;
  if (trimmed.contains('字幕轨')) return null;
  if (trimmed.contains('标记') || lower.contains('marker')) return null;

  final hasStyleWord = trimmed.contains('样式') || RegExp(r'\bstyle\b').hasMatch(lower);
  final presetHits = _ag15DetectPresets(trimmed, lower);
  final hasMotionWord = trimmed.contains('动效') ||
      trimmed.contains('动画') ||
      trimmed.contains('入场') ||
      trimmed.contains('出场') ||
      trimmed.contains('退场') ||
      trimmed.contains('循环') ||
      RegExp(r'\b(motion|animation)\b').hasMatch(lower) ||
      presetHits.isNotEmpty ||
      _ag15BareBounce(trimmed, lower);
  if (!hasStyleWord && !hasMotionWord) return null;
  if (hasStyleWord && hasMotionWord) return unrecognized();

  final isRemove = trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      trimmed.contains('移除') ||
      trimmed.contains('去掉') ||
      trimmed.contains('清除') ||
      trimmed.contains('恢复默认') ||
      trimmed.contains('重置') ||
      RegExp(r'\b(remove|delete|clear|reset)\b').hasMatch(lower);

  if (hasStyleWord && !isRemove) return unrecognized();

  final captionId = _ag15ResolveCaptionId(trimmed, json, selectedClipIds);
  if (captionId == null) return unrecognized();

  if (hasStyleWord) {
    return step('s1-caption-remove-style', 'timeline.caption.removeStyle', {
      'captionId': captionId,
    });
  }

  if (isRemove) {
    final namesSlot = trimmed.contains('入场') ||
        trimmed.contains('出场') ||
        trimmed.contains('退场') ||
        trimmed.contains('循环') ||
        trimmed.contains('逐字') ||
        trimmed.contains('高亮') ||
        presetHits.isNotEmpty ||
        _ag15BareBounce(trimmed, lower);
    if (namesSlot) return unrecognized();
    return step('s1-caption-set-motion', 'timeline.caption.setMotion', {
      'captionId': captionId,
    });
  }

  if (_ag15BareBounce(trimmed, lower)) return unrecognized();
  if (presetHits.length != 1) return unrecognized();
  final hit = presetHits.single;

  final directions = <String>{};
  if (trimmed.contains('左') || RegExp(r'\bleft\b').hasMatch(lower)) directions.add('left');
  if (trimmed.contains('右') || RegExp(r'\bright\b').hasMatch(lower)) directions.add('right');
  if (trimmed.contains('上') || RegExp(r'\bup\b').hasMatch(lower)) directions.add('up');
  if (trimmed.contains('下') || RegExp(r'\bdown\b').hasMatch(lower)) directions.add('down');
  final isSlide = hit.preset == 'slideIn' || hit.preset == 'slideOut';
  if (directions.length > 1) return unrecognized();
  if (!isSlide && directions.isNotEmpty) return unrecognized();

  final durations = _ag15ParseDurations(lower);
  if (durations == null || durations.length > 1) return unrecognized();
  final explicitMs = durations.isEmpty ? null : durations.single;
  if (explicitMs != null && explicitMs < 1) return unrecognized();
  if (explicitMs != null && hit.slot == 'wordHighlight') return unrecognized();

  final spec = _ag15BaseSpec(json, captionId);
  if (spec == null) return unrecognized();

  switch (hit.slot) {
    case 'enter':
      final enter = <String, Object?>{
        'preset': hit.preset,
        'durationMs': explicitMs ?? (hit.preset == 'slideIn' ? 350 : 300),
        'direction': isSlide ? (directions.isEmpty ? 'up' : directions.single) : null,
        'easing': hit.preset == 'typewriter' ? 'linear' : 'easeOut',
      };
      spec['enter'] = enter;
    case 'exit':
      spec['exit'] = <String, Object?>{
        'preset': hit.preset,
        'durationMs': explicitMs ?? 250,
        'direction': isSlide ? (directions.isEmpty ? 'down' : directions.single) : null,
        'easing': 'easeIn',
      };
    case 'loop':
      final defaults = <String, List<int>>{
        'sway': [1000, 100],
        'blink': [1000, 300],
        'breathe': [1200, 60],
        'perCharPulse': [800, 120],
      };
      final d = defaults[hit.preset]!;
      spec['loop'] = <String, Object?>{
        'preset': hit.preset,
        'cycleMs': explicitMs ?? d[0],
        'amplitudePermille': d[1],
      };
    default:
      spec['wordHighlight'] = <String, Object?>{'mode': hit.preset};
  }

  return step('s1-caption-set-motion', 'timeline.caption.setMotion', {
    'captionId': captionId,
    'spec': spec,
  });
}

bool _ag15BareBounce(String trimmed, String lower) {
  final zh = trimmed.contains('弹跳') &&
      !trimmed.contains('弹跳入场') &&
      !trimmed.contains('逐字弹跳');
  final en = RegExp(r'\bbounce\b').hasMatch(lower) &&
      !RegExp(r'\bbounce\s*in\b').hasMatch(lower);
  return zh || en;
}

List<({String slot, String preset})> _ag15DetectPresets(String trimmed, String lower) {
  final table = <({String slot, String preset, List<String> zh, RegExp? en})>[
    (slot: 'enter', preset: 'fadeIn', zh: ['渐显', '淡入'], en: RegExp(r'\bfade\s*in\b')),
    (slot: 'enter', preset: 'slideIn', zh: ['滑入'], en: RegExp(r'\bslide\s*in\b')),
    (slot: 'enter', preset: 'scaleIn', zh: ['缩放进入', '放大入场'], en: RegExp(r'\bscale\s*in\b')),
    (slot: 'enter', preset: 'bounceIn', zh: ['弹跳入场'], en: RegExp(r'\bbounce\s*in\b')),
    (slot: 'enter', preset: 'typewriter', zh: ['打字机'], en: RegExp(r'\btypewriter\b')),
    (slot: 'exit', preset: 'fadeOut', zh: ['渐隐', '淡出'], en: RegExp(r'\bfade\s*out\b')),
    (slot: 'exit', preset: 'slideOut', zh: ['滑出'], en: RegExp(r'\bslide\s*out\b')),
    (slot: 'loop', preset: 'sway', zh: ['摇摆'], en: RegExp(r'\bsway\b')),
    (slot: 'loop', preset: 'blink', zh: ['闪烁'], en: RegExp(r'\bblink\b')),
    (slot: 'loop', preset: 'breathe', zh: ['呼吸'], en: RegExp(r'\bbreathe\b')),
    (slot: 'loop', preset: 'perCharPulse', zh: ['逐字脉冲'], en: RegExp(r'\bpercharpulse\b')),
    (slot: 'wordHighlight', preset: 'karaoke', zh: ['卡拉ok', '卡拉 ok'], en: RegExp(r'\bkaraoke\b')),
    (slot: 'wordHighlight', preset: 'bounce', zh: ['逐字弹跳'], en: null),
  ];
  final hits = <({String slot, String preset})>[];
  for (final row in table) {
    final zhHit = row.zh.any((w) => lower.contains(w));
    final enHit = row.en?.hasMatch(lower) ?? false;
    if (zhHit || enHit) hits.add((slot: row.slot, preset: row.preset));
  }
  return hits;
}

/// Returns parsed durations in ms, or null when a duration is malformed.
List<int>? _ag15ParseDurations(String lower) {
  final out = <int>[];
  final re = RegExp(r'(\d+(?:\.\d+)?)\s*(毫秒|ms|秒钟|秒|s)(?![a-z])');
  for (final m in re.allMatches(lower)) {
    final raw = m.group(1)!;
    final unit = m.group(2)!;
    final value = double.tryParse(raw);
    if (value == null || !value.isFinite) return null;
    final ms = (unit == '毫秒' || unit == 'ms') ? value : value * 1000;
    if (ms != ms.roundToDouble()) return null;
    out.add(ms.round());
  }
  // A bare number with an unknown unit is ambiguous.
  if (RegExp(r'\d\s*(分钟|分|小时|帧|frames?)').hasMatch(lower)) return null;
  return out;
}

String? _ag15ResolveCaptionId(
  String trimmed,
  Map<String, dynamic> json,
  List<String>? selectedClipIds,
) {
  final captions = (json['captions'] as List? ?? const []).whereType<Map>().toList();
  final ids = <String>[
    for (final c in captions)
      if (c['id'] is String && (c['id'] as String).isNotEmpty) c['id'] as String,
  ];
  final named = <String>{};
  for (final id in ids) {
    final re = RegExp('(?<![A-Za-z0-9_-])${RegExp.escape(id)}(?![A-Za-z0-9_-])');
    if (re.hasMatch(trimmed)) named.add(id);
  }
  if (named.length == 1) return named.single;
  if (named.length > 1) return null;

  final idSet = ids.toSet();
  final selected = <String>{};
  for (final id in selectedClipIds ?? const <String>[]) {
    if (idSet.contains(id)) selected.add(id);
  }
  if (selected.length == 1) return selected.single;
  if (selected.length > 1) return null;

  if (ids.length == 1) return ids.single;
  return null;
}

/// Existing motion spec JSON for [captionId], or the all-none default.
/// Returns null when the stored motion extension cannot be read.
Map<String, Object?>? _ag15BaseSpec(Map<String, dynamic> json, String captionId) {
  try {
    final existing = readProjectCaptionMotion(json).byCaptionId[captionId];
    if (existing != null) return Map<String, Object?>.from(existing.toJson());
  } catch (_) {
    return null;
  }
  return <String, Object?>{
    'timeBase': 'captionLocalMs',
    'enter': <String, Object?>{
      'preset': 'none',
      'durationMs': 0,
      'direction': null,
      'easing': 'linear',
    },
    'exit': <String, Object?>{
      'preset': 'none',
      'durationMs': 0,
      'direction': null,
      'easing': 'linear',
    },
    'loop': <String, Object?>{
      'preset': 'none',
      'cycleMs': 0,
      'amplitudePermille': 0,
    },
    'wordHighlight': <String, Object?>{'mode': 'none'},
  };
}

// V1 (AG19). Audio track to bus routing via timeline.audio.setBusRoutes.
// CapCut / Audition habit: one audio track's output is sent to one submix bus
// (voice / music / sfx / dialogue) or straight to the master output; other
// tracks and existing bus fields stay untouched. The full topology is copied
// from the current document audioBuses. A standard sub-bus is appended only
// when the prompt explicitly asks to create it. Returns null when the prompt
// is not a bus-routing request or mixes in another audio intent.
const List<({String key, String name, List<String> words})> _ag19StandardBuses = [
  (key: 'voice', name: '人声', words: ['人声', '语音', 'voice']),
  (key: 'music', name: '音乐', words: ['音乐', 'music']),
  (key: 'sfx', name: '音效', words: ['音效', 'sfx']),
  (key: 'dialogue', name: '对白', words: ['对白', 'dialogue']),
];

Object? _ag19DeepCopy(Object? value) {
  if (value is Map) {
    return <String, dynamic>{
      for (final e in value.entries) e.key.toString(): _ag19DeepCopy(e.value),
    };
  }
  if (value is List) {
    return <Object?>[for (final v in value) _ag19DeepCopy(v)];
  }
  return value;
}

bool _ag19ReachesMaster(List<Map<String, dynamic>> buses, String targetId, String masterId) {
  final byId = <String, Map<String, dynamic>>{
    for (final b in buses)
      if (b['id'] is String) b['id'] as String: b,
  };
  final seen = <String>{};
  String? cursor = targetId;
  while (cursor != null) {
    if (cursor == masterId) return true;
    if (!seen.add(cursor)) return false;
    final bus = byId[cursor];
    if (bus == null) return false;
    final next = bus['outputBusId'];
    cursor = next is String ? next : null;
  }
  return false;
}

bool _ag19Word(String lower, String word) =>
    RegExp(r"(^|[^a-z])" + word + r"([^a-z]|$)").hasMatch(lower);

TimelineEditPlan? _ag19BuildAudioBusRoutePlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<Map> tracks,
  required List<({String id, String kind, Map item})> selected,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  final hasBusWord = trimmed.contains('总线') ||
      trimmed.contains('母线') ||
      _ag19Word(lower, 'bus') ||
      lower.contains('submix');
  final hasRouteVerb = trimmed.contains('路由') ||
      trimmed.contains('输出到') ||
      trimmed.contains('发送到') ||
      trimmed.contains('送到') ||
      trimmed.contains('接入') ||
      trimmed.contains('分配到') ||
      trimmed.contains('指派到') ||
      trimmed.contains('改接到') ||
      _ag19Word(lower, 'route') ||
      lower.contains('send to') ||
      lower.contains('assign to') ||
      lower.contains('output to');
  if (!hasBusWord || !hasRouteVerb) return null;

  // Mixed with another audio intent: hand back to the existing branches.
  final mixed = trimmed.contains('音量') ||
      trimmed.contains('增益') ||
      trimmed.contains('静音') ||
      trimmed.contains('独奏') ||
      trimmed.contains('声像') ||
      trimmed.contains('平衡') ||
      trimmed.contains('闪避') ||
      trimmed.contains('淡入') ||
      trimmed.contains('淡出') ||
      trimmed.contains('限幅') ||
      trimmed.contains('均衡') ||
      _ag19Word(lower, 'gain') ||
      _ag19Word(lower, 'volume') ||
      _ag19Word(lower, 'mute') ||
      _ag19Word(lower, 'solo') ||
      _ag19Word(lower, 'pan') ||
      _ag19Word(lower, 'duck') ||
      lower.contains('fade') ||
      _ag19Word(lower, 'limiter') ||
      _ag19Word(lower, 'eq') ||
      _ag19Word(lower, 'equalizer') ||
      RegExp(r'\d\s*(db|分贝)').hasMatch(lower);
  if (mixed) return null;

  // Fail closed without falling through (caption creation, batch, deletion).
  if (trimmed.contains('字幕') || lower.contains('caption') || lower.contains('subtitle')) {
    return unrecognized();
  }
  if (trimmed.contains('全部') ||
      trimmed.contains('所有') ||
      trimmed.contains('每条') ||
      _ag19Word(lower, 'all') ||
      _ag19Word(lower, 'every')) {
    return unrecognized();
  }
  if (trimmed.contains('删除') ||
      trimmed.contains('删掉') ||
      trimmed.contains('移除') ||
      _ag19Word(lower, 'delete') ||
      _ag19Word(lower, 'remove')) {
    return unrecognized();
  }

  final sequences = (json['sequences'] as List? ?? const []).cast<Map>();
  if (sequences.length != 1) return unrecognized();
  final masterRaw = sequences.first['masterBusId'];
  if (masterRaw is! String || masterRaw.isEmpty) return unrecognized();
  final masterId = masterRaw;
  final buses = <Map<String, dynamic>>[
    for (final b in (json['audioBuses'] as List? ?? const []))
      if (b is Map) Map<String, dynamic>.from(_ag19DeepCopy(b) as Map),
  ];
  if (!buses.any((b) => b['id'] == masterId)) return unrecognized();

  // ---- target audio track ----
  final named = <Map>[];
  for (final t in tracks) {
    final id = t['id'] as String? ?? '';
    final name = t['name'] as String? ?? '';
    if ((id.isNotEmpty && trimmed.contains(id)) || (name.isNotEmpty && trimmed.contains(name))) {
      named.add(t);
    }
  }
  Map? targetTrack;
  if (named.length > 1) return unrecognized();
  if (named.length == 1) {
    if (named.single['kind'] != 'audio') return unrecognized();
    targetTrack = named.single;
  }
  final audioTracks = [for (final t in tracks) if (t['kind'] == 'audio') t];
  if (targetTrack == null) {
    final ordinal = RegExp(r'第\s*(\d+)\s*条音频轨').firstMatch(trimmed) ??
        RegExp(r'音频轨\s*(\d+)').firstMatch(trimmed) ??
        RegExp(r'audio\s+track\s+(\d+)').firstMatch(lower);
    if (ordinal != null) {
      final n = int.parse(ordinal.group(1)!);
      if (n < 1 || n > audioTracks.length) return unrecognized();
      targetTrack = audioTracks[n - 1];
    }
  }
  if (targetTrack == null && selected.isNotEmpty) {
    final trackIds = <String>{};
    for (final sel in selected) {
      final tid = sel.item['trackId'];
      if (tid is String) trackIds.add(tid);
    }
    if (trackIds.length != 1) return unrecognized();
    final found = tracks.where((t) => t['id'] == trackIds.single).toList();
    if (found.length != 1 || found.single['kind'] != 'audio') return unrecognized();
    targetTrack = found.single;
  }
  if (targetTrack == null) {
    final mentionsAudioTrack = trimmed.contains('音频轨') || lower.contains('audio track');
    final namesOtherKind = trimmed.contains('视频轨') ||
        trimmed.contains('字幕轨') ||
        lower.contains('video track') ||
        lower.contains('caption track');
    if (audioTracks.length == 1 && (mentionsAudioTrack || !namesOtherKind)) {
      targetTrack = audioTracks.single;
    }
  }
  if (targetTrack == null) return unrecognized();
  final targetTrackId = targetTrack['id'];
  if (targetTrackId is! String) return unrecognized();

  // ---- target bus ----
  final targets = <String>{};
  final wantsMaster = trimmed.contains('主总线') ||
      trimmed.contains('主母线') ||
      trimmed.contains('主输出') ||
      lower.contains('master bus') ||
      _ag19Word(lower, 'master') ||
      lower.contains('main bus') ||
      trimmed.contains('回到主输出') ||
      trimmed.contains('恢复默认输出') ||
      lower.contains('reset to master');
  if (wantsMaster) targets.add(masterId);

  for (final b in buses) {
    final id = b['id'] as String? ?? '';
    if (id == masterId || id.isEmpty) continue;
    final name = b['name'] as String? ?? '';
    final idHit = trimmed.contains(id) || lower.contains(id.toLowerCase());
    final nameHit = name.isNotEmpty &&
        name != 'Master' &&
        (trimmed.contains(name) || lower.contains(name.toLowerCase()));
    if (idHit || nameHit) targets.add(id);
  }

  var createStandard = false;
  ({String key, String name, List<String> words})? standard;
  if (targets.isEmpty) {
    final stdHits = <({String key, String name, List<String> words})>[];
    for (final s in _ag19StandardBuses) {
      final hit = s.words.any((w) => trimmed.contains(w) || lower.contains(w));
      if (hit) stdHits.add(s);
    }
    if (stdHits.length > 1) return unrecognized();
    if (stdHits.length == 1) {
      final std = stdHits.single;
      standard = std;
      final existing = buses.where((b) {
        if (b['id'] == masterId) return false;
        final name = b['name'] as String? ?? '';
        return b['id'] == std.key || std.words.contains(name) ||
            std.words.contains(name.toLowerCase());
      }).toList();
      if (existing.length > 1) return unrecognized();
      if (existing.length == 1) {
        targets.add(existing.single['id'] as String);
      } else {
        final explicitCreate = trimmed.contains('新建') ||
            trimmed.contains('创建') ||
            trimmed.contains('新增') ||
            trimmed.contains('添加') ||
            _ag19Word(lower, 'create') ||
            _ag19Word(lower, 'add');
        if (!explicitCreate) return unrecognized();
        if (buses.any((b) => b['id'] == standard!.key)) return unrecognized();
        createStandard = true;
        targets.add(standard.key);
      }
    }
  }
  if (targets.length != 1) return unrecognized();
  final targetBusId = targets.single;

  if (createStandard && standard != null) {
    if (buses.length + 1 > 64) return unrecognized();
    buses.add(<String, dynamic>{
      'id': standard.key,
      'name': standard.name,
      'inputBusIds': <String>[],
      'gainDb': 0,
      'pan': 0,
      'effectIds': <Object?>[],
      'muted': false,
      'solo': false,
      'outputBusId': masterId,
    });
    final master = buses.firstWhere((b) => b['id'] == masterId);
    final inputs = master['inputBusIds'];
    master['inputBusIds'] = <Object?>[
      if (inputs is List) ...inputs,
      standard.key,
    ];
  }

  for (final b in buses) {
    final fx = b['effectIds'];
    if (fx is List && fx.isNotEmpty) return unrecognized();
  }
  if (!_ag19ReachesMaster(buses, targetBusId, masterId)) return unrecognized();

  return step('s1-audio-bus-routes', 'timeline.audio.setBusRoutes', {
    'masterId': masterId,
    'buses': buses,
    'trackBusIds': <String, String>{targetTrackId: targetBusId},
  });
}

// U1 (AG18). Caption style enable / disable via timeline.caption.setStyle.
// CapCut habit: disabling keeps the stored style parameters; enabling restores
// them. A missing entry is created only when enabling, using the inspector's
// first closed preset. Disabling a missing entry stays unrecognized.
TimelineEditPlan? _ag18BuildCaptionStyleTogglePlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<String>? selectedClipIds,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  final hasStyleContext = trimmed.contains('字幕样式') ||
      lower.contains('caption style') ||
      (trimmed.contains('字幕') && trimmed.contains('样式'));
  if (!hasStyleContext) return null;
  if (trimmed.contains('字幕轨')) return null;
  if (trimmed.contains('标记') || lower.contains('marker')) return null;

  final disable = trimmed.contains('停用') ||
      trimmed.contains('禁用') ||
      RegExp(r'\bdisable\b').hasMatch(lower);
  final enable =
      trimmed.contains('启用') || RegExp(r'\benable\b').hasMatch(lower);
  if (!disable && !enable) return null;

  final presetHits = _ag16PresetLabels.values.any(
    (labels) => labels.any((label) => lower.contains(label)),
  );
  final mentionsFontWord = (trimmed.contains('字体') && !trimmed.contains('字体颜色')) ||
      (RegExp(r'\bfont\b').hasMatch(lower) && !lower.contains('font color'));
  final hasFieldWord = trimmed.contains('字号') ||
      lower.contains('font size') ||
      mentionsFontWord ||
      trimmed.contains('颜色') ||
      RegExp(r'\bcolou?r\b').hasMatch(lower) ||
      trimmed.contains('描边') ||
      RegExp(r'\b(outline|stroke)\b').hasMatch(lower) ||
      trimmed.contains('底色') ||
      trimmed.contains('背景') ||
      trimmed.contains('加粗') ||
      trimmed.contains('粗体') ||
      RegExp(r'\bbold\b').hasMatch(lower) ||
      trimmed.contains('对齐') ||
      RegExp(r'\balign').hasMatch(lower) ||
      trimmed.contains('位置') ||
      RegExp(r'\bposition\b').hasMatch(lower) ||
      presetHits;
  if (hasFieldWord) return null;

  if (disable && enable) return unrecognized();
  if (trimmed.contains('全部') ||
      trimmed.contains('所有') ||
      RegExp(r'\ball\b').hasMatch(lower)) {
    return unrecognized();
  }

  final captionId = _ag15ResolveCaptionId(trimmed, json, selectedClipIds);
  if (captionId == null) return unrecognized();

  Map<String, dynamic>? existing;
  try {
    existing = readProjectCaptionStyle(json, captionId);
  } catch (_) {
    return unrecognized();
  }

  if (existing == null) {
    if (!enable) return unrecognized();
    return step('u1-caption-style-toggle', 'timeline.caption.setStyle', {
      'captionId': captionId,
      'parameters': Map<String, Object?>.from(_ag16Presets['clean_white']!),
      'enabled': true,
    });
  }

  final parameters = existing['parameters'] is Map
      ? Map<String, Object?>.from(existing['parameters'] as Map)
      : <String, Object?>{};
  return step('u1-caption-style-toggle', 'timeline.caption.setStyle', {
    'captionId': captionId,
    'parameters': parameters,
    'enabled': enable,
  });
}

// S1 (AG16). Caption style set via timeline.caption.setStyle.
// Writes C1 inspector vocabulary (presetId, fontSize, textColor, outlineColor,
// outlineWidth, backgroundColor, backgroundOpacity, bold, fontRef) plus the
// TextParams alignment / layoutRect metadata. alignment and layoutRect are
// stored as style metadata only; preview / export placement is not claimed.
// SetCaptionStyle replaces the whole entry, so the route reads the existing
// entry and merges before writing. styleEffectId is never touched (zero burn-in).
const Map<String, Map<String, Object?>> _ag16Presets = {
  'clean_white': {
    'presetId': 'clean_white',
    'fontSize': 44,
    'textColor': '#FFFFFF',
    'outlineColor': '#000000',
    'outlineWidth': 2,
    'backgroundOpacity': 0.0,
    'bold': false,
  },
  'black_box': {
    'presetId': 'black_box',
    'fontSize': 44,
    'textColor': '#FFFFFF',
    'outlineColor': '#000000',
    'outlineWidth': 1,
    'backgroundColor': '#000000',
    'backgroundOpacity': 0.72,
    'bold': false,
  },
  'yellow_outline': {
    'presetId': 'yellow_outline',
    'fontSize': 48,
    'textColor': '#FFE047',
    'outlineColor': '#000000',
    'outlineWidth': 3,
    'backgroundOpacity': 0.0,
    'bold': true,
  },
  'bold_emphasis': {
    'presetId': 'bold_emphasis',
    'fontSize': 52,
    'textColor': '#FFFFFF',
    'outlineColor': '#111827',
    'outlineWidth': 3,
    'backgroundColor': '#1E293B',
    'backgroundOpacity': 0.55,
    'bold': true,
  },
};

const Map<String, List<String>> _ag16PresetLabels = {
  'clean_white': ['干净白字', 'clean white', 'clean_white'],
  'black_box': ['黑底白字', 'black box', 'black_box'],
  'yellow_outline': ['黑描边黄字', 'yellow outline', 'yellow_outline'],
  'bold_emphasis': ['粗体强调', 'bold emphasis', 'bold_emphasis'],
};

const Map<String, String> _ag16ColorNames = {
  '白': '#FFFFFF',
  '黑': '#000000',
  '黄': '#FFE047',
  '红': '#FF0000',
  '绿': '#00FF00',
  '蓝': '#0000FF',
  'white': '#FFFFFF',
  'black': '#000000',
  'yellow': '#FFE047',
  'red': '#FF0000',
  'green': '#00FF00',
  'blue': '#0000FF',
};

const int _ag16MinFontSize = 16;
const int _ag16MaxFontSize = 120;
const int _ag16DefaultFontSize = 44;

TimelineEditPlan? _ag16BuildCaptionSetStylePlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required List<String>? selectedClipIds,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  final hasCaptionWord = trimmed.contains('字幕') ||
      RegExp(r'\bcaptions?\b').hasMatch(lower) ||
      RegExp(r'\bsubtitles?\b').hasMatch(lower);
  if (!hasCaptionWord) return null;
  if (trimmed.contains('字幕轨')) return null;
  if (trimmed.contains('标记') || lower.contains('marker')) return null;

  final hasStyleWord = trimmed.contains('样式') || RegExp(r'\bstyle\b').hasMatch(lower);
  final presetHits = <String>[
    for (final entry in _ag16PresetLabels.entries)
      if (entry.value.any((label) => lower.contains(label))) entry.key,
  ];
  final mentionsFontWord = (trimmed.contains('字体') && !trimmed.contains('字体颜色')) ||
      (RegExp(r'\bfont\b').hasMatch(lower) && !lower.contains('font color'));
  final hasFieldWord = trimmed.contains('字号') ||
      lower.contains('font size') ||
      mentionsFontWord ||
      trimmed.contains('颜色') ||
      RegExp(r'\bcolou?r\b').hasMatch(lower) ||
      trimmed.contains('描边') ||
      RegExp(r'\b(outline|stroke)\b').hasMatch(lower) ||
      trimmed.contains('底色') ||
      trimmed.contains('背景') ||
      trimmed.contains('加粗') ||
      trimmed.contains('粗体') ||
      RegExp(r'\bbold\b').hasMatch(lower) ||
      trimmed.contains('对齐') ||
      RegExp(r'\balign').hasMatch(lower) ||
      trimmed.contains('位置') ||
      RegExp(r'\bposition\b').hasMatch(lower) ||
      presetHits.isNotEmpty;
  if (!hasStyleWord && !hasFieldWord) return null;

  // 「去掉底色」/「去掉描边」 are field edits, not style removal.
  final removeProbe = trimmed
      .replaceAll('去掉底色', '')
      .replaceAll('去掉描边', '')
      .toLowerCase();
  final isRemove = removeProbe.contains('删除') ||
      removeProbe.contains('删掉') ||
      removeProbe.contains('移除') ||
      removeProbe.contains('去掉') ||
      removeProbe.contains('清除') ||
      (removeProbe.contains('恢复默认') && !removeProbe.contains('恢复默认字体')) ||
      removeProbe.contains('重置') ||
      RegExp(r'\b(remove|delete|clear|reset)\b').hasMatch(removeProbe);
  if (isRemove) return null;

  final motionPresets = _ag15DetectPresets(trimmed, lower);
  final hasMotionWord = trimmed.contains('动效') ||
      trimmed.contains('动画') ||
      trimmed.contains('入场') ||
      trimmed.contains('出场') ||
      trimmed.contains('退场') ||
      trimmed.contains('循环') ||
      RegExp(r'\b(motion|animation)\b').hasMatch(lower) ||
      motionPresets.isNotEmpty ||
      _ag15BareBounce(trimmed, lower);
  if (hasMotionWord) return unrecognized();

  if (trimmed.contains('全部') ||
      trimmed.contains('所有') ||
      RegExp(r'\ball\b').hasMatch(lower)) {
    return unrecognized();
  }

  final edits = _ag16ParseFields(trimmed, lower, json, presetHits);
  if (edits == null) return unrecognized();

  final toggleWord = trimmed.contains('停用') ||
      trimmed.contains('禁用') ||
      trimmed.contains('启用') ||
      RegExp(r'\b(disable|enable)\b').hasMatch(lower);
  if (toggleWord) {
    // Style enable / disable is not taken over by AG16 (keeps AG15 T2).
    if (!edits.hasAnyEdit) return null;
    return unrecognized();
  }

  // Only the style word, no preset or field: do not guess a preset.
  if (!edits.hasAnyEdit) return unrecognized();

  final captionId = _ag15ResolveCaptionId(trimmed, json, selectedClipIds);
  if (captionId == null) return unrecognized();

  Map<String, dynamic>? existing;
  try {
    existing = readProjectCaptionStyle(json, captionId);
  } catch (_) {
    return unrecognized();
  }
  final existingParams = existing?['parameters'] is Map
      ? Map<String, Object?>.from(existing!['parameters'] as Map)
      : null;

  if (existingParams != null) {
    final presetTouchesSize = edits.presetId != null;
    if (existingParams.containsKey('fontSizePx') && (edits.editsFontSize || presetTouchesSize)) {
      return unrecognized();
    }
    if (existingParams.containsKey('fillRGBA') && (edits.textColor != null || presetTouchesSize)) {
      return unrecognized();
    }
    if (existingParams.containsKey('strokePx') && (edits.outlineWidth != null || presetTouchesSize)) {
      return unrecognized();
    }
  }

  final Map<String, Object?> parameters;
  if (edits.presetId != null) {
    parameters = Map<String, Object?>.from(_ag16Presets[edits.presetId]!);
    final oldFont = existingParams?['fontRef'];
    if (oldFont is String) parameters['fontRef'] = oldFont;
  } else if (existingParams != null) {
    parameters = Map<String, Object?>.from(existingParams);
  } else {
    parameters = Map<String, Object?>.from(_ag16Presets['clean_white']!);
  }

  if (edits.fontSize != null) {
    parameters['fontSize'] = edits.fontSize;
  } else if (edits.fontSizeDelta != null) {
    final raw = parameters['fontSize'];
    final base = raw is num ? raw.round() : _ag16DefaultFontSize;
    parameters['fontSize'] =
        (base + edits.fontSizeDelta!).clamp(_ag16MinFontSize, _ag16MaxFontSize);
  }
  if (edits.textColor != null) parameters['textColor'] = edits.textColor;
  if (edits.outlineWidth != null) {
    parameters['outlineWidth'] = edits.outlineWidth;
    if (edits.outlineWidth! > 0 && parameters['outlineColor'] is! String) {
      parameters['outlineColor'] = '#000000';
    }
  }
  if (edits.outlineColor != null) parameters['outlineColor'] = edits.outlineColor;
  if (edits.backgroundOn != null) {
    if (edits.backgroundOn!) {
      parameters['backgroundOpacity'] = 0.72;
      if (parameters['backgroundColor'] is! String) {
        parameters['backgroundColor'] = '#000000';
      }
    } else {
      parameters['backgroundOpacity'] = 0.0;
    }
  }
  if (edits.bold != null) parameters['bold'] = edits.bold;
  if (edits.clearFontRef) {
    parameters.remove('fontRef');
  } else if (edits.fontRef != null) {
    parameters['fontRef'] = edits.fontRef;
  }
  if (edits.alignment != null) parameters['alignment'] = edits.alignment;
  if (edits.position != null) {
    final old = parameters['layoutRect'];
    final base = old is List && old.length == 4 && old.every((v) => v is num)
        ? <double>[for (final v in old) (v as num).toDouble()]
        : <double>[0.1, 0.8, 0.8, 0.15];
    final h = base[3];
    final double y;
    switch (edits.position!) {
      case 'top':
        y = 0.05;
      case 'middle':
        y = (1 - h) / 2;
      default:
        y = 1 - h - 0.05;
    }
    parameters['layoutRect'] = <double>[base[0], y, base[2], base[3]];
  }

  final bool enabled;
  if (edits.presetId != null) {
    enabled = true;
  } else if (existing?['enabled'] is bool) {
    enabled = existing!['enabled'] as bool;
  } else {
    enabled = true;
  }

  return step('s1-caption-set-style', 'timeline.caption.setStyle', {
    'captionId': captionId,
    'parameters': parameters,
    'enabled': enabled,
  });
}

class _Ag16Edits {
  String? presetId;
  int? fontSize;
  int? fontSizeDelta;
  bool editsFontSize = false;
  String? textColor;
  int? outlineWidth;
  String? outlineColor;
  bool? backgroundOn;
  bool? bold;
  String? fontRef;
  bool clearFontRef = false;
  String? alignment;
  String? position;

  bool get hasAnyEdit =>
      presetId != null ||
      editsFontSize ||
      textColor != null ||
      outlineWidth != null ||
      outlineColor != null ||
      backgroundOn != null ||
      bold != null ||
      fontRef != null ||
      clearFontRef ||
      alignment != null ||
      position != null;
}

/// Parses the color token right after [from] in [lower]. Returns the
/// normalized uppercase hex color, or null when no closed-table color follows.
String? _ag16ColorAfter(String lower, int from) {
  final tail = lower.substring(from);
  final m = RegExp(
    r'^[\s:：=,，]*(?:改成|改为|换成|设为|设置成|变成|为|成|用)?[\s:：=,，]*(#[0-9a-f]{6}|#[0-9a-f]{3}|[\u4e00-\u9fff]+|[a-z]+)',
  ).firstMatch(tail);
  if (m == null) return null;
  final token = m.group(1)!;
  if (token.startsWith('#')) {
    var h = token.substring(1);
    if (h.length == 3) h = h[0] + h[0] + h[1] + h[1] + h[2] + h[2];
    return '#${h.toUpperCase()}';
  }
  for (final entry in _ag16ColorNames.entries) {
    if (token.startsWith(entry.key)) return entry.value;
  }
  return null;
}

/// Returns parsed edits, or null when any mentioned field cannot be parsed
/// uniquely (caller fails closed).
_Ag16Edits? _ag16ParseFields(
  String trimmed,
  String lower,
  Map<String, dynamic> json,
  List<String> presetHits,
) {
  final edits = _Ag16Edits();
  if (presetHits.length > 1) return null;
  if (presetHits.length == 1) edits.presetId = presetHits.single;

  // Work on text with preset labels removed so 「粗体强调」 is not read as bold
  // and 「黑底白字」 is not read as a background toggle.
  var work = lower;
  for (final labels in _ag16PresetLabels.values) {
    for (final label in labels) {
      work = work.replaceAll(label, ' ');
    }
  }

  // Font size.
  if (work.contains('字号') || work.contains('font size')) {
    edits.editsFontSize = true;
    if (RegExp(r'(字号|font size)\s*(加大|增大|调大|increase)').hasMatch(work)) {
      edits.fontSizeDelta = 2;
    } else if (RegExp(r'(字号|font size)\s*(减小|缩小|调小|decrease)').hasMatch(work)) {
      edits.fontSizeDelta = -2;
    } else {
      final m = RegExp(
        r'(?:字号|font size)\s*(?:改成|改为|设为|调到|调成|为|成|到|to|=|:|：)?\s*(\d+(?:\.\d+)?)\s*(px)?(?![0-9a-z.])',
      ).firstMatch(work);
      if (m == null) return null;
      final raw = m.group(1)!;
      if (raw.contains('.')) return null;
      final value = int.parse(raw);
      if (value < _ag16MinFontSize || value > _ag16MaxFontSize) return null;
      edits.fontSize = value;
    }
  }

  // Outline color before text color, so 「描边颜色」 is not a text color.
  final outlineColorMatch =
      RegExp(r'描边颜色|描边的颜色|outline colou?r|stroke colou?r').firstMatch(work);
  if (outlineColorMatch != null) {
    final c = _ag16ColorAfter(work, outlineColorMatch.end);
    if (c == null) return null;
    edits.outlineColor = c;
    final span = outlineColorMatch.end - outlineColorMatch.start;
    work = work.replaceRange(
      outlineColorMatch.start,
      outlineColorMatch.end,
      List.filled(span, ' ').join(),
    );
  }

  // Text color.
  final colorMatches =
      RegExp(r'文字颜色|字体颜色|颜色|\bcolou?rs?\b').allMatches(work).toList();
  if (colorMatches.isNotEmpty) {
    if (colorMatches.length > 1) return null;
    final c = _ag16ColorAfter(work, colorMatches.single.end);
    if (c == null) return null;
    edits.textColor = c;
  }

  // Outline width.
  final outlineProbe =
      work.replaceAll(RegExp(r'描边颜色|outline colou?r|stroke colou?r'), ' ');
  if (outlineProbe.contains('描边') ||
      RegExp(r'\b(outline|stroke)\b').hasMatch(outlineProbe)) {
    final widths = <int>{};
    if (outlineProbe.contains('无描边') ||
        outlineProbe.contains('去掉描边') ||
        outlineProbe.contains('关闭描边')) {
      widths.add(0);
    }
    if (outlineProbe.contains('细描边')) widths.add(2);
    if (outlineProbe.contains('粗描边')) widths.add(4);
    final m = RegExp(
      r'(?:描边|outline|stroke)\s*(?:宽度)?\s*(?:改成|改为|设为|为|成|到)?\s*(\d+(?:\.\d+)?)',
    ).firstMatch(outlineProbe);
    if (m != null) {
      final raw = m.group(1)!;
      if (raw.contains('.')) return null;
      widths.add(int.parse(raw));
    }
    if (widths.length != 1) {
      // Outline color alone is fine.
      if (!(widths.isEmpty && edits.outlineColor != null)) return null;
    } else {
      final w = widths.single;
      if (w < 0 || w > 32) return null;
      edits.outlineWidth = w;
    }
  }

  // Background.
  if (work.contains('底色') || work.contains('背景')) {
    final off = work.contains('关闭底色') ||
        work.contains('去掉底色') ||
        work.contains('取消底色') ||
        work.contains('无底色') ||
        work.contains('关闭背景');
    final on = work.contains('开启底色') ||
        work.contains('打开底色') ||
        work.contains('加底色') ||
        work.contains('添加底色') ||
        work.contains('加上底色') ||
        work.contains('黑底') ||
        work.contains('开启背景');
    if (off == on) return null;
    edits.backgroundOn = on;
  }

  // Bold.
  if (work.contains('加粗') || work.contains('粗体') || RegExp(r'\bbold\b').hasMatch(work)) {
    final off = work.contains('取消加粗') ||
        work.contains('不加粗') ||
        work.contains('取消粗体') ||
        work.contains('去掉加粗') ||
        work.contains('不粗体');
    edits.bold = !off;
  }

  // Font.
  final fontMention = (work.contains('字体') && !work.contains('字体颜色')) ||
      (RegExp(r'\bfont\b').hasMatch(work) &&
          !work.contains('font size') &&
          !work.contains('font color'));
  if (fontMention) {
    if (work.contains('默认字体') || work.contains('default font')) {
      edits.clearFontRef = true;
    } else {
      final refs = (json['fontRefs'] as List? ?? const []).whereType<Map>();
      final hits = <String>{};
      for (final ref in refs) {
        final id = ref['id'];
        final family = ref['family'];
        var hit = false;
        if (id is String && id.isNotEmpty) {
          final re = RegExp(
            '(?<![A-Za-z0-9_-])${RegExp.escape(id.toLowerCase())}(?![A-Za-z0-9_-])',
          );
          if (re.hasMatch(work)) hit = true;
        }
        if (!hit &&
            family is String &&
            family.isNotEmpty &&
            work.contains(family.toLowerCase())) {
          hit = true;
        }
        if (hit && id is String) hits.add(id);
      }
      if (hits.length != 1) return null;
      edits.fontRef = hits.single;
    }
  }

  // Alignment.
  if (work.contains('对齐') || RegExp(r'\balign').hasMatch(work)) {
    final found = <String>{};
    if (work.contains('左对齐') ||
        RegExp(r'\balign\s*left\b|\bleft\s*align').hasMatch(work)) {
      found.add('left');
    }
    if (work.contains('右对齐') ||
        RegExp(r'\balign\s*right\b|\bright\s*align').hasMatch(work)) {
      found.add('right');
    }
    if (work.contains('两端对齐') || RegExp(r'\bjustify\b').hasMatch(work)) {
      found.add('justify');
    }
    if ((work.contains('居中对齐') || work.contains('中间对齐')) &&
        !work.contains('两端对齐')) {
      found.add('center');
    }
    if (found.length != 1) return null;
    edits.alignment = found.single;
  }

  // Position.
  if (work.contains('位置') || RegExp(r'\bposition\b').hasMatch(work)) {
    final found = <String>{};
    if (work.contains('顶部') || work.contains('上方') || RegExp(r'\btop\b').hasMatch(work)) {
      found.add('top');
    }
    if (work.contains('底部') ||
        work.contains('下方') ||
        RegExp(r'\bbottom\b').hasMatch(work)) {
      found.add('bottom');
    }
    if (work.contains('居中位置') ||
        work.contains('中间位置') ||
        RegExp(r'\b(center|middle)\b').hasMatch(work)) {
      found.add('middle');
    }
    if (found.length != 1) return null;
    edits.position = found.single;
  }

  return edits;
}

// T1 (AG17). Closed speed-curve presets, copied 1:1 from the inspector table
// speedCurvePresets (normalized u in [0, 1]). Rational Q only.
final List<(String, List<(Q, Q)>)> _ag17SpeedCurvePresets = [
  ('匀速', [(Q.of(0), Q.of(1)), (Q.of(1), Q.of(1))]),
  ('缓入加速', [(Q.of(0), Q.of(1, 4)), (Q.of(1, 2), Q.of(1)), (Q.of(1), Q.of(2))]),
  ('高潮减速', [(Q.of(0), Q.of(2)), (Q.of(2, 3), Q.of(1)), (Q.of(1), Q.of(1, 2))]),
  (
    '蒙太奇快切',
    [
      (Q.of(0), Q.of(1)),
      (Q.of(1, 4), Q.of(3)),
      (Q.of(1, 2), Q.of(3)),
      (Q.of(3, 4), Q.of(1)),
      (Q.of(1), Q.of(1)),
    ],
  ),
  (
    '英雄时刻',
    [
      (Q.of(0), Q.of(1)),
      (Q.of(1, 3), Q.of(1)),
      (Q.of(1, 2), Q.of(1, 2)),
      (Q.of(2, 3), Q.of(1)),
      (Q.of(1), Q.of(1)),
    ],
  ),
  (
    '子弹时间',
    [
      (Q.of(0), Q.of(1)),
      (Q.of(1, 4), Q.of(1)),
      (Q.of(1, 3), Q.of(1, 4)),
      (Q.of(2, 3), Q.of(1, 4)),
      (Q.of(3, 4), Q.of(1)),
      (Q.of(1), Q.of(1)),
    ],
  ),
];

final RegExp _ag17SpeedCurveRe = RegExp(
  r'曲线变速|变速曲线|speed\s*curve',
  caseSensitive: false,
);
final RegExp _ag17CaptionWordRe = RegExp(
  r'字幕|caption|subtitle',
  caseSensitive: false,
);
final RegExp _ag17MarkerWordRe = RegExp(r'标记|marker', caseSensitive: false);
final RegExp _ag17MaskWordRe = RegExp(r'蒙版|mask', caseSensitive: false);
final RegExp _ag17RemoveRe = RegExp(
  r'删除|删掉|移除|去掉|清除|remove|delete|clear',
  caseSensitive: false,
);
final RegExp _ag17SwitchRe = RegExp(
  r'启用|停用|禁用|旁路|打开|enable|disable|bypass',
  caseSensitive: false,
);
final RegExp _ag17KeyframeRe = RegExp(r'关键帧|keyframe', caseSensitive: false);
final RegExp _ag17LutWordRe = RegExp(r'lut|滤镜|\.cube', caseSensitive: false);
final RegExp _ag17BatchRe = RegExp(r'全部|所有|all', caseSensitive: false);

/// T1 (AG17). Returns null when the prompt is not a speed-curve preset set
/// request, so AG14 and later branches keep their existing behavior.
TimelineEditPlan? _ag17BuildSpeedCurveSetPlan({
  required String trimmed,
  required String lower,
  required List<({String id, String kind, Map item})> selected,
  required TimelineEditPlan Function(String, String, Map<String, Object?>) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  if (!_ag17SpeedCurveRe.hasMatch(trimmed)) return null;
  if (_ag17CaptionWordRe.hasMatch(trimmed)) return null;
  if (_ag17MarkerWordRe.hasMatch(trimmed)) return null;
  if (_ag17MaskWordRe.hasMatch(trimmed)) return null;
  if (_ag17RemoveRe.hasMatch(trimmed)) return null;
  if (_ag17SwitchRe.hasMatch(trimmed)) return null;
  if (_ag17KeyframeRe.hasMatch(trimmed)) return null;
  if (_ag17LutWordRe.hasMatch(trimmed)) return null;

  final hits = [
    for (final preset in _ag17SpeedCurvePresets)
      if (trimmed.contains(preset.$1)) preset,
  ];
  if (hits.isEmpty) return null;
  if (hits.length >= 2) return unrecognized();
  if (_ag17BatchRe.hasMatch(trimmed) || _ag17BatchRe.hasMatch(lower)) {
    return unrecognized();
  }

  final target = _ag14SingleVideo(selected);
  if (target == null) return unrecognized();

  Q duration;
  try {
    final range = target.item['timelineRange'];
    if (range is! Map || range['duration'] == null) return unrecognized();
    duration = Q.fromJson(range['duration']);
  } catch (_) {
    return unrecognized();
  }
  if (duration <= Q.of(0)) return unrecognized();

  final points = <Map<String, Object?>>[
    for (final p in hits.single.$2)
      {'u': (p.$1 * duration).toJson(), 'rate': p.$2.toJson()},
  ];
  return step(
    's1-effect-set-speed-curve',
    'timeline.effect.setSpeedCurve',
    {'clipId': target.id, 'points': points},
  );
}


/// W1 (AG20). Sequence file LUT preset and inline `.cube` routing via
/// `timeline.effect.setFileLut` (CapCut-aligned 6 built-in presets + inline
/// `.cube` strict validation, Fail-Closed on bare/ambiguous/invalid inputs).
final RegExp _ag20InlineCubeFenceRe = RegExp(
  r'```(?:cube|lut|text)?\s*\r?\n([\s\S]*?)```',
  caseSensitive: false,
);
final RegExp _ag20InlineCubeStartRe = RegExp(
  r'(?:^|\r?\n)((?:TITLE\s+"[^\r\n]*"\r?\n)?LUT_3D_SIZE\s+[\s\S]+)$',
);
final RegExp _ag20BusDomainRe = RegExp(
  r'母线|总线|路由|\bbus\b|\broute\b',
  caseSensitive: false,
);

final List<({String id, RegExp pattern, String cubeText})> _ag20Presets = [
  (
    id: 'warm_film',
    pattern: RegExp(r'暖色胶片|暖调胶片|暖色|暖调|\bwarm\s*film\b|\bwarm\b', caseSensitive: false),
    cubeText:
        'TITLE "Warm Film"\n'
        'LUT_3D_SIZE 2\n'
        '0.02 0.00 0.00\n'
        '1.00 0.05 0.00\n'
        '0.05 0.96 0.00\n'
        '1.00 0.96 0.05\n'
        '0.00 0.00 0.90\n'
        '1.00 0.05 0.90\n'
        '0.05 0.95 0.90\n'
        '1.00 0.98 0.92\n',
  ),
  (
    id: 'cinematic_cool',
    pattern: RegExp(
      r'电影冷调|冷色电影|青橙电影|青橙|冷调|\bcinematic\s*cool\b|\bteal\s*orange\b|\bcool\b',
      caseSensitive: false,
    ),
    cubeText:
        'TITLE "Cinematic Cool"\n'
        'LUT_3D_SIZE 2\n'
        '0.00 0.02 0.05\n'
        '0.92 0.04 0.06\n'
        '0.00 0.95 0.08\n'
        '0.94 0.96 0.10\n'
        '0.00 0.06 1.00\n'
        '0.90 0.08 1.00\n'
        '0.02 0.96 1.00\n'
        '0.94 0.98 1.00\n',
  ),
  (
    id: 'monochrome_film',
    pattern: RegExp(
      r'黑白胶片|黑白|单色|\bmonochrome\s*film\b|\bmonochrome\b|\bb&w\b|\bbw\b',
      caseSensitive: false,
    ),
    cubeText:
        'TITLE "Monochrome Film"\n'
        'LUT_3D_SIZE 2\n'
        '0.00 0.00 0.00\n'
        '0.30 0.30 0.30\n'
        '0.59 0.59 0.59\n'
        '0.89 0.89 0.89\n'
        '0.11 0.11 0.11\n'
        '0.41 0.41 0.41\n'
        '0.70 0.70 0.70\n'
        '1.00 1.00 1.00\n',
  ),
  (
    id: 'vivid',
    pattern: RegExp(r'鲜明|鲜艳|高饱和|\bvivid\b', caseSensitive: false),
    cubeText:
        'TITLE "Vivid"\n'
        'LUT_3D_SIZE 2\n'
        '0.00 0.00 0.00\n'
        '1.00 0.00 0.00\n'
        '0.00 1.00 0.00\n'
        '1.00 1.00 0.00\n'
        '0.00 0.00 1.00\n'
        '1.00 0.00 1.00\n'
        '0.00 1.00 1.00\n'
        '1.00 1.00 1.00\n',
  ),
  (
    id: 'vintage',
    pattern: RegExp(r'复古|怀旧|\bvintage\b|\bretro\b', caseSensitive: false),
    cubeText:
        'TITLE "Vintage"\n'
        'LUT_3D_SIZE 2\n'
        '0.06 0.04 0.02\n'
        '0.92 0.12 0.08\n'
        '0.08 0.88 0.10\n'
        '0.94 0.90 0.16\n'
        '0.08 0.10 0.82\n'
        '0.90 0.16 0.82\n'
        '0.12 0.86 0.84\n'
        '0.95 0.92 0.86\n',
  ),
  (
    id: 'identity',
    pattern: RegExp(r'原片恒等|恒等|原片|\bidentity\b|\bneutral\b', caseSensitive: false),
    cubeText:
        'TITLE "Identity"\n'
        'LUT_3D_SIZE 2\n'
        '0.00 0.00 0.00\n'
        '1.00 0.00 0.00\n'
        '0.00 1.00 0.00\n'
        '1.00 1.00 0.00\n'
        '0.00 0.00 1.00\n'
        '1.00 0.00 1.00\n'
        '0.00 1.00 1.00\n'
        '1.00 1.00 1.00\n',
  ),
];

String? _ag20ExtractInlineCubeText(String trimmed) {
  final fenceMatch = _ag20InlineCubeFenceRe.firstMatch(trimmed);
  if (fenceMatch != null) {
    final body = fenceMatch.group(1)?.trim();
    if (body != null && body.contains('LUT_3D_SIZE')) {
      return '$body\n';
    }
  }
  final plainMatch = _ag20InlineCubeStartRe.firstMatch(trimmed);
  if (plainMatch != null) {
    final body = plainMatch.group(1)?.trim();
    if (body != null && body.contains('LUT_3D_SIZE')) {
      return '$body\n';
    }
  }
  return null;
}

TimelineEditPlan? _ag20BuildSetFileLutPlan({
  required String trimmed,
  required String lower,
  required Map<String, dynamic> json,
  required TimelineEditPlan Function(
    String stepId,
    String capabilityId,
    Map<String, Object?> args,
  ) step,
  required TimelineEditPlan Function() unrecognized,
}) {
  final hasInlineCubeMarker = trimmed.contains('LUT_3D_SIZE');
  final hasExplicitLut = _ag14LutWordRe.hasMatch(trimmed);
  if (!hasExplicitLut && !hasInlineCubeMarker) return null;

  // Defer removal and enable/disable to AG14 unchanged.
  if (_ag14RemoveRe.hasMatch(trimmed) ||
      _ag14DisableRe.hasMatch(trimmed) ||
      _ag14EnableRe.hasMatch(trimmed) ||
      lower.contains('disable') ||
      lower.contains('enable') ||
      lower.contains('bypass')) {
    return null;
  }

  // Fail closed on cross-domain prompts.
  if (_ag14MaskWordRe.hasMatch(trimmed) ||
      _ag14CaptionWordRe.hasMatch(trimmed) ||
      _ag14SpeedCurveRe.hasMatch(trimmed) ||
      _ag14KeyframeRe.hasMatch(trimmed) ||
      _ag14TransitionRe.hasMatch(trimmed) ||
      _ag14ColorWordRe.hasMatch(trimmed) ||
      _ag20BusDomainRe.hasMatch(trimmed)) {
    return unrecognized();
  }

  if (_ag14MainSequenceId(json) == null) return unrecognized();

  String? cubeText;
  if (hasInlineCubeMarker) {
    final extracted = _ag20ExtractInlineCubeText(trimmed);
    if (extracted == null) return unrecognized();
    cubeText = extracted;
  } else {
    final matched = [
      for (final preset in _ag20Presets)
        if (preset.pattern.hasMatch(trimmed)) preset,
    ];
    if (matched.length != 1) return unrecognized();
    cubeText = matched.single.cubeText;
  }

  if (cubeText.codeUnits.length > 262144) return unrecognized();
  try {
    validateS2FileLutCubeTextForWrite(cubeText);
  } catch (_) {
    return unrecognized();
  }

  return step(
    's1-effect-set-file-lut',
    'timeline.effect.setFileLut',
    {'cubeText': cubeText},
  );
}

/// Public read-only wrapper for Group A #2 multi-step composer: converts
/// existing captions in [document] to `timeline.caption.set` cue argument maps,
/// preserving timelineRange, language, manualFields, and anchor fields.
List<Map<String, Object?>> agentComposerCaptionArgs(ProjectDocument document) {
  final json = document.toJson();
  final rawList = (json['captions'] as List? ?? const []).cast<Map>();
  final out = <Map<String, Object?>>[];
  for (final raw in rawList) {
    final range = (raw['timelineRange'] as Map?) ?? (raw['range'] as Map?);
    final entry = <String, Object?>{
      if (raw['id'] != null) 'id': raw['id'],
      'start': range?['start'] ?? Q.of(0).toJson(),
      'duration': range?['duration'] ?? Q.of(1).toJson(),
      'text': raw['text'] ?? '',
      if (raw['language'] is String && (raw['language'] as String).length >= 2)
        'language': raw['language'],
      if (raw['manualFields'] is List)
        'manualFields': List<Object?>.from(raw['manualFields'] as List),
    };
    final rawAnchor = raw['anchor'];
    if (rawAnchor is Map) {
      final kind = rawAnchor['kind'] as String?;
      final clipId = rawAnchor['clipId'] as String?;
      final anchorRange = rawAnchor['range'];
      if (kind == 'absolute' || kind == 'clipLocal') {
        entry['anchorKind'] = kind;
      }
      if (clipId != null && clipId.isNotEmpty) {
        entry['anchorClipId'] = clipId;
      }
      if (anchorRange is Map) {
        entry['anchorRange'] = Map<String, Object?>.from(anchorRange);
      }
    }
    out.add(entry);
  }
  return out;
}

/// Public read-only wrapper for Group A #2 multi-step composer: converts
/// existing markers in [document] to `timeline.marker.set` argument maps,
/// preserving colorRGBA, duration, ripple, sequenceId, and anchor fields.
List<Map<String, Object?>> agentComposerMarkerArgs(ProjectDocument document) {
  final json = document.toJson();
  return <Map<String, Object?>>[
    for (final raw in (json['markers'] as List? ?? const []).cast<Map>())
      _markerMapToCapabilityArg(raw),
  ];
}
