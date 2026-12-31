/// Group A #2: Agent multi-step timeline composer, parser, sandbox compiler,
/// and interactive step-by-step preview panel.
///
/// Web-safe (pure Dart/Flutter UI without platform I/O, FFI, isolate, or DOM APIs), uses package:material_ui/material_ui.dart,
/// M47 [EditingBayPalette], and 5-locale [WorkbenchLocaleStore] + RTL.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'agent_approval_diff_card.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';

/// Maximum number of steps allowed in a single multi-step composer draft.
const int kAgentMultistepMaxSteps = 8;

/// Read-only snapshot of workbench / port state for multi-step compilation.
@immutable
final class AgentMultistepContext {
  const AgentMultistepContext({
    required this.document,
    required this.revision,
    required this.playhead,
    this.selectedClipIds = const [],
    this.draftId,
    this.projectGeneration = 0,
    this.sessionLockedTrackIds = const {},
    this.hasActivePanelSession = false,
    this.nestedActive = false,
  });

  final ProjectDocument document;
  final BigInt revision;
  final Q playhead;
  final List<String> selectedClipIds;
  final String? draftId;
  final int projectGeneration;
  final Set<String> sessionLockedTrackIds;
  final bool hasActivePanelSession;
  final bool nestedActive;

  String get projectId => document.projectId;
}

enum AgentMultistepAction {
  split,
  delete,
  setOpacity,
  scale,
  rotate,
  resetTransform,
  setAudioGain,
  addDissolve,
  addCaption,
  addMarker,
  invalid,
}

enum AgentMultistepTargetKind {
  defaultVideo,
  defaultAudio,
  explicitClip,
  splitRef,
  unbound,
}

@immutable
final class AgentMultistepTarget {
  const AgentMultistepTarget({
    required this.kind,
    this.clipId,
    this.splitStepUid,
    this.isRight = false,
  });

  const AgentMultistepTarget.defaultVideo()
      : kind = AgentMultistepTargetKind.defaultVideo,
        clipId = null,
        splitStepUid = null,
        isRight = false;

  const AgentMultistepTarget.defaultAudio()
      : kind = AgentMultistepTargetKind.defaultAudio,
        clipId = null,
        splitStepUid = null,
        isRight = false;

  const AgentMultistepTarget.explicitClip(String id)
      : kind = AgentMultistepTargetKind.explicitClip,
        clipId = id,
        splitStepUid = null,
        isRight = false;

  const AgentMultistepTarget.splitRef(int uid, {required this.isRight})
      : kind = AgentMultistepTargetKind.splitRef,
        clipId = null,
        splitStepUid = uid;

  const AgentMultistepTarget.unbound({this.isRight = false})
      : kind = AgentMultistepTargetKind.unbound,
        clipId = null,
        splitStepUid = null;

  final AgentMultistepTargetKind kind;
  final String? clipId;
  final int? splitStepUid;
  final bool isRight;
}

@immutable
final class AgentMultistepStep {
  const AgentMultistepStep({
    required this.uid,
    required this.rawText,
    required this.action,
    this.target = const AgentMultistepTarget.defaultVideo(),
    this.timeSeconds,
    this.usePlayhead = true,
    this.numberValue,
    this.keepGap = false,
    this.textPayload,
    this.parseError,
    this.dissolveLeftClipId,
    this.dissolveRightClipId,
  });

  final int uid;
  final String rawText;
  final AgentMultistepAction action;
  final AgentMultistepTarget target;
  final double? timeSeconds;
  final bool usePlayhead;
  final double? numberValue;
  final bool keepGap;
  final String? textPayload;
  final String? parseError;
  final String? dissolveLeftClipId;
  final String? dissolveRightClipId;

  bool get isValidSyntax => action != AgentMultistepAction.invalid && parseError == null;
}

enum AgentMultistepStepStatus { ok, noChange, error, unchecked }

@immutable
final class AgentMultistepStepResult {
  const AgentMultistepStepResult({
    required this.stepUid,
    required this.status,
    required this.summary,
    this.targetLabel = '',
    this.errorCode,
    this.errorMessage,
    this.diff,
    this.stepId,
  });

  final int stepUid;
  final AgentMultistepStepStatus status;
  final String summary;
  final String targetLabel;
  final String? errorCode;
  final String? errorMessage;
  final TimelinePlanDiff? diff;
  final String? stepId;
}

@immutable
final class AgentMultistepPreview {
  const AgentMultistepPreview({
    required this.stepResults,
    this.plan,
    this.harnessResult,
    this.overallDiff,
    this.errorStepUid,
    this.errorCode,
    this.errorMessage,
    this.hasDelete = false,
    this.deleteCount = 0,
    this.hasChanges = false,
  });

  final TimelineEditPlan? plan;
  final TimelinePlanResult? harnessResult;
  final List<AgentMultistepStepResult> stepResults;
  final TimelinePlanDiff? overallDiff;
  final int? errorStepUid;
  final String? errorCode;
  final String? errorMessage;
  final bool hasDelete;
  final int deleteCount;
  final bool hasChanges;

  bool get isValid =>
      plan != null &&
      harnessResult != null &&
      harnessResult!.ok &&
      errorCode == null &&
      errorStepUid == null &&
      hasChanges;
}

// ---------------------------------------------------------------------------
// Five-locale message catalog (zhHans, en, ja, es, ar) with identical keys.
// ---------------------------------------------------------------------------

const Map<StudioUiLocale, Map<String, String>> agentMultistepStrings = {
  StudioUiLocale.zhHans: {
    'title': '组合剪辑',
    'toggle': '组合剪辑',
    'stepsRatio': '{n}/8 步',
    'planLabel': '组合剪辑（{n} 步）',
    'addHint': '输入 1 步或多步（用分号或换行分隔）…',
    'addBtn': '添加步骤',
    'confirm': '应用到时间线',
    'confirmDelete': '批准删除并应用全部（将删除 {n} 个片段）',
    'discard': '放弃组合',
    'repreview': '按最新时间线重新预览',
    'undo': '撤销整个组合',
    'redo': '重做整个组合',
    'restore': '恢复刚移除的步骤',
    'edit': '编辑',
    'save': '保存',
    'cancel': '取消',
    'moveUp': '上移',
    'moveDown': '下移',
    'remove': '移除',
    'details': '详情',
    'statusOk': '预览通过',
    'statusNoChange': '无变化',
    'statusError': '错误',
    'statusUnchecked': '因前步错误未检查',
    'emptyState': '当前没有步骤，请在下方添加 1–8 步剪辑指令。',
    'limitExceeded': '一次最多组合 8 步，已保留原有步骤。',
    'noTimelineChange': '时间线没有变化',
    'lockedError': '轨道或片段已锁定，请回剪辑台自行解锁后重新预览。',
    'manualEditGuard': '时间线已有其他更改，请到剪辑台的历史记录中撤销或重做。',
    'noCompound': '当前工程暂不支持一次应用多个步骤。',
    'panelActive': '工作台面板会话正在编辑中，请先应用或取消面板。',
    'nestedActive': '当前处于嵌套子序列编辑中，请退出嵌套编辑后再试。',
    'projectChanged': '工程或草稿已切换，旧组合已失效。',
    'revisionConflict': '时间线版本已更新，请按最新时间线重新预览。',
    'splitDepUnavailable': '依赖的分割步骤不可用。',
    'appliedBadge': '已应用（1 步撤销）',
    'undoneBadge': '已撤销整组',
    'replaceBanner': '当前已有未应用的组合草稿，是否用新复合句替换？',
    'replaceBtn': '替换当前组合',
    'keepBtn': '保留当前组合',
    'leftPart': '左半段',
    'rightPart': '右半段',
    'stepRef': '第 {n} 步 · {side}',
    'opSplit': '分割',
    'opDelete': '删除',
    'opOpacity': '不透明度',
    'opScale': '缩放',
    'opRotate': '旋转',
    'opResetTransform': '重置变换',
    'opAudioGain': '音频音量',
    'opDissolve': '叠化转场',
    'opCaption': '新增字幕',
    'opMarker': '新增标记',
    'opInvalid': '无法识别',
    'diffSummary': '总体差异：+{a} / ~{m} / -{r}',
    'sampleSplit': '在播放头分割',
    'sampleGain': '将音频音量设为 -6 dB',
    'sampleDissolve': '添加叠化转场',
    'sampleCaption': '加一条字幕：开场字幕',
  },
  StudioUiLocale.en: {
    'title': 'Combined edit',
    'toggle': 'Combined edit',
    'stepsRatio': '{n}/8 steps',
    'planLabel': 'Combined edit ({n} steps)',
    'addHint': 'Enter one or more steps separated by semicolons…',
    'addBtn': 'Add step',
    'confirm': 'Apply to timeline',
    'confirmDelete': 'Approve delete & apply all ({n} clips)',
    'discard': 'Discard',
    'repreview': 'Re-preview on latest timeline',
    'undo': 'Undo combined edit',
    'redo': 'Redo combined edit',
    'restore': 'Restore removed step',
    'edit': 'Edit',
    'save': 'Save',
    'cancel': 'Cancel',
    'moveUp': 'Move up',
    'moveDown': 'Move down',
    'remove': 'Remove',
    'details': 'Details',
    'statusOk': 'Preview OK',
    'statusNoChange': 'No change',
    'statusError': 'Error',
    'statusUnchecked': 'Unchecked',
    'emptyState': 'No steps yet. Add 1–8 timeline steps below.',
    'limitExceeded': 'Up to 8 steps per combined edit; existing steps kept.',
    'noTimelineChange': 'No timeline changes',
    'lockedError': 'Track or clip is locked. Unlock in the workbench and re-preview.',
    'manualEditGuard': 'Timeline changed after apply. Use workbench history to undo or redo.',
    'noCompound': 'This project does not support atomic multi-step edits.',
    'panelActive': 'A workbench panel session is active. Apply or cancel it first.',
    'nestedActive': 'Exit nested sequence editing before applying to root timeline.',
    'projectChanged': 'Project or draft switched; previous combined edit expired.',
    'revisionConflict': 'Timeline revision changed; re-preview on latest timeline.',
    'splitDepUnavailable': 'Referenced split step is unavailable.',
    'appliedBadge': 'Applied (1 undo step)',
    'undoneBadge': 'Combined edit undone',
    'replaceBanner': 'Replace the unapplied combined edit with the new prompt?',
    'replaceBtn': 'Replace current',
    'keepBtn': 'Keep current',
    'leftPart': 'left part',
    'rightPart': 'right part',
    'stepRef': 'Step {n} · {side}',
    'opSplit': 'Split',
    'opDelete': 'Delete',
    'opOpacity': 'Opacity',
    'opScale': 'Scale',
    'opRotate': 'Rotate',
    'opResetTransform': 'Reset transform',
    'opAudioGain': 'Audio gain',
    'opDissolve': 'Dissolve',
    'opCaption': 'Add caption',
    'opMarker': 'Add marker',
    'opInvalid': 'Unrecognized',
    'diffSummary': 'Overall diff: +{a} / ~{m} / -{r}',
    'sampleSplit': 'split at playhead',
    'sampleGain': 'set audio gain to -6 dB',
    'sampleDissolve': 'add dissolve 0.5s',
    'sampleCaption': 'add caption: Opening title',
  },
  StudioUiLocale.ja: {
    'title': '組み合わせ編集',
    'toggle': '組み合わせ編集',
    'stepsRatio': '{n}/8 ステップ',
    'planLabel': '組み合わせ編集（{n} ステップ）',
    'addHint': 'セミコロンまたは改行で手順を入力…',
    'addBtn': 'ステップ追加',
    'confirm': 'タイムラインに適用',
    'confirmDelete': '削除を承認してすべて適用（{n} クリップ）',
    'discard': '破棄',
    'repreview': '最新タイムラインで再プレビュー',
    'undo': '組み合わせ編集を元に戻す',
    'redo': '組み合わせ編集をやり直す',
    'restore': '削除したステップを復元',
    'edit': '編集',
    'save': '保存',
    'cancel': 'キャンセル',
    'moveUp': '上へ',
    'moveDown': '下へ',
    'remove': '削除',
    'details': '詳細',
    'statusOk': 'プレビューOK',
    'statusNoChange': '変更なし',
    'statusError': 'エラー',
    'statusUnchecked': '未確認',
    'emptyState': 'ステップがありません。下で1〜8件追加してください。',
    'limitExceeded': '最大 8 ステップまでです。既存のステップを保持しました。',
    'noTimelineChange': 'タイムラインに変更はありません',
    'lockedError': 'トラックまたはクリップがロックされています。解除後に再プレビューしてください。',
    'manualEditGuard': '適用後に他の変更がありました。編集履歴から元に戻してください。',
    'noCompound': 'このプロジェクトは複数ステップの一括適用に対応していません。',
    'panelActive': 'パネル編集中です。先に適用またはキャンセルしてください。',
    'nestedActive': 'ネスト編集を終了してからルートタイムラインに適用してください。',
    'projectChanged': 'プロジェクトが切り替わり、下書きは無効になりました。',
    'revisionConflict': 'タイムラインが更新されました。最新状態で再プレビューしてください。',
    'splitDepUnavailable': '参照先の分割ステップが利用できません。',
    'appliedBadge': '適用済み（1回の取り消し）',
    'undoneBadge': '元に戻しました',
    'replaceBanner': '未適用の組み合わせ編集を新しい指示で置き換えますか？',
    'replaceBtn': '置き換える',
    'keepBtn': '現在のまま保持',
    'leftPart': '左半分',
    'rightPart': '右半分',
    'stepRef': '手順 {n} · {side}',
    'opSplit': '分割',
    'opDelete': '削除',
    'opOpacity': '不透明度',
    'opScale': '拡大縮小',
    'opRotate': '回転',
    'opResetTransform': '変形リセット',
    'opAudioGain': '音声ゲイン',
    'opDissolve': 'ディゾルブ',
    'opCaption': '字幕追加',
    'opMarker': 'マーカー追加',
    'opInvalid': '未対応',
    'diffSummary': '差分：+{a} / ~{m} / -{r}',
    'sampleSplit': '再生ヘッドで分割',
    'sampleGain': '音声を -6 dB に設定',
    'sampleDissolve': 'ディゾルブを追加 0.5秒',
    'sampleCaption': '字幕を追加：オープニング',
  },
  StudioUiLocale.es: {
    'title': 'Edición combinada',
    'toggle': 'Edición combinada',
    'stepsRatio': '{n}/8 pasos',
    'planLabel': 'Edición combinada ({n} pasos)',
    'addHint': 'Introduce uno o más pasos separados por punto y coma…',
    'addBtn': 'Añadir paso',
    'confirm': 'Aplicar a la línea de tiempo',
    'confirmDelete': 'Aprobar eliminación y aplicar ({n} clips)',
    'discard': 'Descartar',
    'repreview': 'Volver a previsualizar',
    'undo': 'Deshacer edición combinada',
    'redo': 'Rehacer edición combinada',
    'restore': 'Restaurar paso eliminado',
    'edit': 'Editar',
    'save': 'Guardar',
    'cancel': 'Cancelar',
    'moveUp': 'Subir',
    'moveDown': 'Bajar',
    'remove': 'Quitar',
    'details': 'Detalles',
    'statusOk': 'Vista previa OK',
    'statusNoChange': 'Sin cambios',
    'statusError': 'Error',
    'statusUnchecked': 'Sin comprobar',
    'emptyState': 'No hay pasos. Añade de 1 a 8 pasos abajo.',
    'limitExceeded': 'Máximo 8 pasos por edición combinada; se mantienen los actuales.',
    'noTimelineChange': 'Sin cambios en la línea de tiempo',
    'lockedError': 'La pista o el clip está bloqueado. Desbloquéalo y vuelve a previsualizar.',
    'manualEditGuard': 'Hubo cambios posteriores. Usa el historial del editor para deshacer.',
    'noCompound': 'Este proyecto no admite aplicar varios pasos a la vez.',
    'panelActive': 'Hay una sesión de panel activa. Aplícala o cancélala primero.',
    'nestedActive': 'Sal de la secuencia anidada antes de aplicar en la raíz.',
    'projectChanged': 'El proyecto cambió; el borrador anterior caducó.',
    'revisionConflict': 'La línea de tiempo cambió; vuelve a previsualizar.',
    'splitDepUnavailable': 'El paso de división referido no está disponible.',
    'appliedBadge': 'Aplicado (1 paso de deshacer)',
    'undoneBadge': 'Edición combinada deshecha',
    'replaceBanner': '¿Reemplazar la edición combinada pendiente con el nuevo comando?',
    'replaceBtn': 'Reemplazar',
    'keepBtn': 'Conservar actual',
    'leftPart': 'parte izquierda',
    'rightPart': 'parte derecha',
    'stepRef': 'Paso {n} · {side}',
    'opSplit': 'Dividir',
    'opDelete': 'Eliminar',
    'opOpacity': 'Opacidad',
    'opScale': 'Escala',
    'opRotate': 'Rotar',
    'opResetTransform': 'Restablecer transformación',
    'opAudioGain': 'Audio',
    'opDissolve': 'Disolvencia',
    'opCaption': 'Añadir subtítulo',
    'opMarker': 'Añadir marcador',
    'opInvalid': 'No reconocido',
    'diffSummary': 'Resumen: +{a} / ~{m} / -{r}',
    'sampleSplit': 'dividir en el cursor',
    'sampleGain': 'ajustar audio a -6 dB',
    'sampleDissolve': 'añadir disolvencia 0.5s',
    'sampleCaption': 'añadir subtítulo: Inicio',
  },
  StudioUiLocale.ar: {
    'title': 'تحرير مركب',
    'toggle': 'تحرير مركب',
    'stepsRatio': '{n}/8 خطوات',
    'planLabel': 'تحرير مركب ({n} خطوات)',
    'addHint': 'أدخل خطوة أو أكثر مفصولة بفاصلة منقوطة…',
    'addBtn': 'إضافة خطوة',
    'confirm': 'تطبيق على المخطط الزمني',
    'confirmDelete': 'تأكيد الحذف وتطبيق الكل ({n} مقاطع)',
    'discard': 'تجاهل',
    'repreview': 'إعادة المعاينة على أحدث نسخة',
    'undo': 'تراجع عن التحرير المركب',
    'redo': 'إعادة التحرير المركب',
    'restore': 'استعادة الخطوة المحذوفة',
    'edit': 'تعديل',
    'save': 'حفظ',
    'cancel': 'إلغاء',
    'moveUp': 'أعلى',
    'moveDown': 'أسفل',
    'remove': 'إزالة',
    'details': 'تفاصيل',
    'statusOk': 'المعاينة جاهزة',
    'statusNoChange': 'لا تغيير',
    'statusError': 'خطأ',
    'statusUnchecked': 'لم يُفحص',
    'emptyState': 'لا توجد خطوات بعد. أضف من 1 إلى 8 خطوات أدناه.',
    'limitExceeded': 'الحد الأقصى 8 خطوات للتحرير المركب؛ تم الاحتفاظ بالخطوات الحالية.',
    'noTimelineChange': 'لا توجد تغييرات في المخطط الزمني',
    'lockedError': 'المسار أو المقطع مقفل. افتح القفل في ساحة التحرير ثم أعد المعاينة.',
    'manualEditGuard': 'تم تعديل المخطط الزمني لاحقًا. استخدم سجل المحرر للتراجع.',
    'noCompound': 'المشروع الحالي لا يدعم تطبيق عدة خطوات دفعة واحدة.',
    'panelActive': 'توجد جلسة لوحة نشطة. طبّقها أو ألغها أولًا.',
    'nestedActive': 'اخرج من تحرير التسلسل المتداخل أولًا.',
    'projectChanged': 'تم تبديل المشروع؛ انتهت صلاحية المسودة السابقة.',
    'revisionConflict': 'تغيّرت نسخة المخطط الزمني؛ أعد المعاينة.',
    'splitDepUnavailable': 'خطوة التقسيم المشار إليها غير متاحة.',
    'appliedBadge': 'تم التطبيق (خطوة تراجع واحدة)',
    'undoneBadge': 'تم التراجع عن المجموعة',
    'replaceBanner': 'هل تريد استبدال المسودة المركبة الحالية بالأمر الجديد؟',
    'replaceBtn': 'استبدال الحالي',
    'keepBtn': 'الاحتفاظ بالحالي',
    'leftPart': 'الجزء الأيسر',
    'rightPart': 'الجزء الأيمن',
    'stepRef': 'خطوة {n} · {side}',
    'opSplit': 'تقسيم',
    'opDelete': 'حذف',
    'opOpacity': 'الشفافية',
    'opScale': 'الحجم',
    'opRotate': 'تدوير',
    'opResetTransform': 'إعادة ضبط التحويل',
    'opAudioGain': 'مستوى الصوت',
    'opDissolve': 'تداخل',
    'opCaption': 'إضافة ترجمة',
    'opMarker': 'إضافة علامة',
    'opInvalid': 'غير معروف',
    'diffSummary': 'الفروق: +{a} / ~{m} / -{r}',
    'sampleSplit': 'قسّم عند رأس التشغيل',
    'sampleGain': 'اضبط الصوت على -6 dB',
    'sampleDissolve': 'أضف تداخلًا 0.5s',
    'sampleCaption': 'أضف ترجمة：مقدمة',
  },
};

String agentMultistepTr(
  StudioUiLocale locale,
  String key, [
  Map<String, Object> args = const {},
]) {
  final map =
      agentMultistepStrings[locale] ?? agentMultistepStrings[StudioUiLocale.zhHans]!;
  var value = map[key] ?? agentMultistepStrings[StudioUiLocale.zhHans]![key] ?? key;
  args.forEach((k, v) {
    value = value.replaceAll('{$k}', '$v');
  });
  return value;
}

// ---------------------------------------------------------------------------
// Compound sentence splitting & multi-locale step parsing
// ---------------------------------------------------------------------------

String _normalizeDigits(String raw) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    final ch = raw[i];
    final idx = arabicIndic.indexOf(ch);
    if (idx >= 0) {
      buf.write(idx);
    } else if (ch == '٫') {
      buf.write('.');
    } else {
      buf.write(ch);
    }
  }
  return buf.toString();
}

final RegExp _compoundShorthandRe = RegExp(
  r'^(?:在\s*(播放头|[\d٠-٩]+(?:[\.٫][\d٠-٩]+)?\s*(?:秒|s))\s*)?(?:切开|分割)并删(?:除)?右半段(?:\s*\[([^\]]+)\])?$',
  caseSensitive: false,
);
final RegExp _compoundShorthandEnRe = RegExp(
  r'^split(?:\s+at\s+(playhead|[\d\.]+s?))?\s+and\s+delete\s+right\s+part(?:\s*\[([^\]]+)\])?$',
  caseSensitive: false,
);

/// Splits a raw prompt into step text segments, honoring quotes and caption/marker
/// colon payloads. Throws [FormatException] on unmatched quotes or empty middle segments.
List<String> splitAgentMultistepSegments(String rawInput) {
  final input = rawInput.trim();
  if (input.isEmpty) return const [];

  final hardSegments = <String>[];
  final buf = StringBuffer();
  String? quoteClose;

  void flushHard({required bool allowTrailingEmpty}) {
    final s = buf.toString().trim();
    buf.clear();
    if (s.isEmpty) {
      if (!allowTrailingEmpty) {
        throw const FormatException('EMPTY_STEP_SEGMENT');
      }
      return;
    }
    hardSegments.add(s);
  }

  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (quoteClose != null) {
      buf.write(ch);
      if (ch == quoteClose) quoteClose = null;
      continue;
    }
    if (ch == '「') {
      quoteClose = '」';
      buf.write(ch);
      continue;
    }
    if (ch == '『') {
      quoteClose = '』';
      buf.write(ch);
      continue;
    }
    if (ch == '“') {
      quoteClose = '”';
      buf.write(ch);
      continue;
    }
    if (ch == '"') {
      quoteClose = '"';
      buf.write(ch);
      continue;
    }
    if (ch == ';' || ch == '；' || ch == '؛' || ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
        i++;
      }
      final remaining = input.substring(i + 1).trim();
      flushHard(allowTrailingEmpty: remaining.isEmpty && hardSegments.isNotEmpty);
      continue;
    }
    if (ch == ' ' &&
        i + 2 < input.length &&
        input[i + 1] == '+' &&
        input[i + 2] == ' ') {
      final remaining = input.substring(i + 3).trim();
      flushHard(allowTrailingEmpty: remaining.isEmpty && hardSegments.isNotEmpty);
      i += 2;
      continue;
    }
    buf.write(ch);
  }
  if (quoteClose != null) {
    throw const FormatException('UNMATCHED_QUOTE');
  }
  if (buf.isNotEmpty) {
    flushHard(allowTrailingEmpty: true);
  }

  final softSegments = <String>[];
  for (final seg in hardSegments) {
    final isColonPayload = _looksLikeColonPayloadSegment(seg);
    if (isColonPayload) {
      softSegments.add(seg);
      continue;
    }
    final parts = _splitBySoftConnectors(seg);
    for (final p in parts) {
      final t = p.trim();
      if (t.isEmpty) {
        throw const FormatException('EMPTY_STEP_SEGMENT');
      }
      softSegments.add(t);
    }
  }

  final expanded = <String>[];
  for (var i = 0; i < softSegments.length; i++) {
    var s = softSegments[i].trim();
    if (i == 0 && s.startsWith('先') && s.length > 1) {
      s = s.substring(1).trim();
    }
    final mZh = _compoundShorthandRe.firstMatch(s);
    if (mZh != null) {
      final atPart = mZh.group(1);
      final clipId = mZh.group(2);
      final clipSuffix = clipId != null ? ' [$clipId]' : '';
      if (atPart == null || atPart == '播放头') {
        expanded.add('在播放头分割$clipSuffix');
      } else {
        expanded.add('在 $atPart分割$clipSuffix');
      }
      expanded.add('删除右半段');
      continue;
    }
    final mEn = _compoundShorthandEnRe.firstMatch(s);
    if (mEn != null) {
      final atPart = mEn.group(1);
      final clipId = mEn.group(2);
      final clipSuffix = clipId != null ? ' [$clipId]' : '';
      if (atPart == null || atPart.toLowerCase() == 'playhead') {
        expanded.add('split at playhead$clipSuffix');
      } else {
        expanded.add('split at $atPart$clipSuffix');
      }
      expanded.add('delete right part');
      continue;
    }
    expanded.add(s);
  }
  return expanded;
}

bool _looksLikeColonPayloadSegment(String seg) {
  final idx = seg.indexOf(RegExp(r'[:：]'));
  if (idx <= 0) return false;
  final head = seg.substring(0, idx).toLowerCase();
  return head.contains('字幕') ||
      head.contains('caption') ||
      head.contains('subtitle') ||
      head.contains('subtítulo') ||
      head.contains('ترجمة') ||
      head.contains('标记') ||
      head.contains('打点') ||
      head.contains('marker') ||
      head.contains('マーカー') ||
      head.contains('marcador') ||
      head.contains('علامة');
}

List<String> _splitBySoftConnectors(String seg) {
  final connectorRe = RegExp(
    r'(?:然后|接着|随后|その後|\bthen\b|\bluego\b|(?<!\S)ثم(?!\S))',
    caseSensitive: false,
  );
  final result = <String>[];
  var start = 0;
  String? quoteClose;
  var i = 0;
  while (i < seg.length) {
    final ch = seg[i];
    if (quoteClose != null) {
      if (ch == quoteClose) quoteClose = null;
      i++;
      continue;
    }
    if (ch == '「') {
      quoteClose = '」';
      i++;
      continue;
    }
    if (ch == '『') {
      quoteClose = '』';
      i++;
      continue;
    }
    if (ch == '“') {
      quoteClose = '”';
      i++;
      continue;
    }
    if (ch == '"') {
      quoteClose = '"';
      i++;
      continue;
    }
    final match = connectorRe.matchAsPrefix(seg, i);
    if (match != null) {
      result.add(seg.substring(start, i));
      i = match.end;
      start = i;
      continue;
    }
    i++;
  }
  result.add(seg.substring(start));
  return result;
}

/// Returns true when [rawInput] should automatically route into the multi-step
/// composer instead of the single-intent legacy builder.
bool isCompoundMultistepInput(String rawInput) {
  final trimmed = rawInput.trim();
  if (trimmed.isEmpty) return false;
  try {
    final segs = splitAgentMultistepSegments(trimmed);
    return segs.length >= 2;
  } on FormatException {
    return trimmed.contains(';') ||
        trimmed.contains('；') ||
        trimmed.contains('؛') ||
        trimmed.contains('\n');
  }
}

String _unquotePayload(String raw) {
  final s = raw.trim();
  if (s.length >= 2) {
    if ((s.startsWith('「') && s.endsWith('」')) ||
        (s.startsWith('『') && s.endsWith('』')) ||
        (s.startsWith('“') && s.endsWith('”')) ||
        (s.startsWith('"') && s.endsWith('"'))) {
      return s.substring(1, s.length - 1);
    }
  }
  return s;
}

/// Parses one step string into an [AgentMultistepStep], resolving relative
/// split references against [precedingSteps].
AgentMultistepStep parseAgentMultistepStep({
  required int uid,
  required String rawText,
  required List<AgentMultistepStep> precedingSteps,
}) {
  final s = rawText.trim();
  if (s.isEmpty) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.invalid,
      parseError: 'EMPTY_STEP',
    );
  }

  final negationRe = RegExp(
    r"(?:不要|别|不删除|不修改|取消|\bdon't\b|\bdo not\b|\bnever\b|しないで|no\s+eliminar|لا\s+تحذف)",
    caseSensitive: false,
  );
  if (negationRe.hasMatch(s) && !_looksLikeColonPayloadSegment(s)) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.invalid,
      parseError: 'UNSUPPORTED_NEGATION',
    );
  }

  AgentMultistepTarget resolveTargetToken(String? token, {bool isAudio = false}) {
    if (token == null || token.trim().isEmpty) {
      return isAudio
          ? const AgentMultistepTarget.defaultAudio()
          : const AgentMultistepTarget.defaultVideo();
    }
    final t = token.trim();
    final bracket = RegExp(r'^\[([^\]]+)\]$').firstMatch(t);
    if (bracket != null) {
      return AgentMultistepTarget.explicitClip(bracket.group(1)!.trim());
    }
    final stepZh = RegExp(r'^第\s*([\d٠-٩]+)\s*步\s*(左半段|右半段)$').firstMatch(t);
    if (stepZh != null) {
      final idx = int.tryParse(_normalizeDigits(stepZh.group(1)!)) ?? -1;
      final isRight = stepZh.group(2) == '右半段';
      if (idx >= 1 &&
          idx <= precedingSteps.length &&
          precedingSteps[idx - 1].action == AgentMultistepAction.split) {
        return AgentMultistepTarget.splitRef(
          precedingSteps[idx - 1].uid,
          isRight: isRight,
        );
      }
      return AgentMultistepTarget.unbound(isRight: isRight);
    }
    final stepEn =
        RegExp(r'^step\s*(\d+)\.(left|right)$', caseSensitive: false).firstMatch(t);
    if (stepEn != null) {
      final idx = int.tryParse(stepEn.group(1)!) ?? -1;
      final isRight = stepEn.group(2)!.toLowerCase() == 'right';
      if (idx >= 1 &&
          idx <= precedingSteps.length &&
          precedingSteps[idx - 1].action == AgentMultistepAction.split) {
        return AgentMultistepTarget.splitRef(
          precedingSteps[idx - 1].uid,
          isRight: isRight,
        );
      }
      return AgentMultistepTarget.unbound(isRight: isRight);
    }
    final lower = t.toLowerCase();
    final isLeft = t == '左半段' ||
        t == '左半分' ||
        lower == 'left part' ||
        lower == 'parte izquierda' ||
        t == 'الجزء الأيسر';
    final isRight = t == '右半段' ||
        t == '右半分' ||
        lower == 'right part' ||
        lower == 'parte derecha' ||
        t == 'الجزء الأيمن';
    if (isLeft || isRight) {
      for (var i = precedingSteps.length - 1; i >= 0; i--) {
        if (precedingSteps[i].action == AgentMultistepAction.split) {
          return AgentMultistepTarget.splitRef(
            precedingSteps[i].uid,
            isRight: isRight,
          );
        }
      }
      return AgentMultistepTarget.unbound(isRight: isRight);
    }
    final isCurrent = t == '当前片段' ||
        t == '現在のクリップ' ||
        lower == 'current clip' ||
        lower == 'clip actual' ||
        t == 'المقطع الحالي';
    if (isCurrent) {
      return isAudio
          ? const AgentMultistepTarget.defaultAudio()
          : const AgentMultistepTarget.defaultVideo();
    }
    return const AgentMultistepTarget.unbound();
  }

  const targetPat =
      r'(?:\[[^\]]+\]|第\s*[\d٠-٩]+\s*步\s*(?:左半段|右半段)|step\s*\d+\.(?:left|right)|左半段|右半段|当前片段|left\s+part|right\s+part|current\s+clip|左半分|右半分|現在のクリップ|parte\s+izquierda|parte\s+derecha|clip\s+actual|الجزء\s+الأيسر|الجزء\s+الأيمن|المقطع\s+الحالي)';

  // 1. Caption
  final capRe = RegExp(
    r'^(?:加一条字幕|添加字幕|add\s+(?:a\s+)?caption|字幕を追加|añadir\s+subtítulo|أضف\s+ترجمة)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  final capM = capRe.firstMatch(s);
  if (capM != null) {
    final payload = _unquotePayload(capM.group(1)!);
    if (payload.isEmpty) {
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.invalid,
        parseError: 'EMPTY_CAPTION',
      );
    }
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.addCaption,
      textPayload: payload,
    );
  }

  // 2. Marker
  final markRe = RegExp(
    r'^(?:(?:在播放头)?打点标记|添加标记|add\s+(?:a\s+)?marker|マーカーを追加|añadir\s+marcador|أضف\s+علامة)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  final markM = markRe.firstMatch(s);
  if (markM != null) {
    final payload = _unquotePayload(markM.group(1)!);
    if (payload.isEmpty) {
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.invalid,
        parseError: 'EMPTY_MARKER',
      );
    }
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.addMarker,
      textPayload: payload,
    );
  }

  // 3. Split (zh / en / ja / es / ar)
  final splitZh = RegExp(
    '^在\\s*(播放头|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:秒|s)?\\s*(?:分割|切分)(?:\\s*($targetPat))?\$',
    caseSensitive: false,
  ).firstMatch(s);
  if (splitZh != null) {
    final timeRaw = splitZh.group(1)!;
    final targetTok = splitZh.group(2);
    final usePlayhead = timeRaw == '播放头';
    final secs = usePlayhead ? null : double.tryParse(_normalizeDigits(timeRaw));
    if (!usePlayhead && (secs == null || secs < 0)) {
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.invalid,
        parseError: 'INVALID_TIME',
      );
    }
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.split,
      target: resolveTargetToken(targetTok),
      usePlayhead: usePlayhead,
      timeSeconds: secs,
    );
  }
  final splitEn = RegExp(
    '^split(?:\\s+($targetPat))?\\s+at\\s+(playhead|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?s?)(?:\\s+($targetPat))?\$',
    caseSensitive: false,
  ).firstMatch(s);
  if (splitEn != null) {
    final timeRaw = splitEn.group(2)!.toLowerCase();
    final targetTok = splitEn.group(1) ?? splitEn.group(3);
    final usePlayhead = timeRaw == 'playhead';
    final secs = usePlayhead
        ? null
        : double.tryParse(_normalizeDigits(timeRaw.replaceAll('s', '')));
    if (!usePlayhead && (secs == null || secs < 0)) {
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.invalid,
        parseError: 'INVALID_TIME',
      );
    }
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.split,
      target: resolveTargetToken(targetTok),
      usePlayhead: usePlayhead,
      timeSeconds: secs,
    );
  }
  final splitJa = RegExp(
    '^(再生ヘッド|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:秒|s)?で分割(?:\\s*($targetPat))?\$',
  ).firstMatch(s);
  if (splitJa != null) {
    final timeRaw = splitJa.group(1)!;
    final usePlayhead = timeRaw == '再生ヘッド';
    final secs = usePlayhead ? null : double.tryParse(_normalizeDigits(timeRaw));
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.split,
      target: resolveTargetToken(splitJa.group(2)),
      usePlayhead: usePlayhead,
      timeSeconds: secs,
    );
  }
  final splitEs = RegExp(
    '^dividir\\s+en\\s+(el\\s+cursor|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?s?)(?:\\s+($targetPat))?\$',
    caseSensitive: false,
  ).firstMatch(s);
  if (splitEs != null) {
    final timeRaw = splitEs.group(1)!.toLowerCase();
    final usePlayhead = timeRaw.contains('cursor');
    final secs = usePlayhead
        ? null
        : double.tryParse(_normalizeDigits(timeRaw.replaceAll('s', '')));
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.split,
      target: resolveTargetToken(splitEs.group(2)),
      usePlayhead: usePlayhead,
      timeSeconds: secs,
    );
  }
  final splitAr = RegExp(
    '^قسّم\\s+عند\\s+(رأس\\s+التشغيل|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?s?)(?:\\s+($targetPat))?\$',
  ).firstMatch(s);
  if (splitAr != null) {
    final timeRaw = splitAr.group(1)!;
    final usePlayhead = timeRaw.contains('رأس');
    final secs = usePlayhead
        ? null
        : double.tryParse(_normalizeDigits(timeRaw.replaceAll('s', '')));
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.split,
      target: resolveTargetToken(splitAr.group(2)),
      usePlayhead: usePlayhead,
      timeSeconds: secs,
    );
  }

  // 4. Delete (zh / en / ja / es / ar)
  final delZh = RegExp(
    '^删(?:除)?\\s*($targetPat)(?:并保留空隙)?\$',
  ).firstMatch(s);
  if (delZh != null) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.delete,
      target: resolveTargetToken(delZh.group(1)),
      keepGap: s.contains('保留空隙'),
    );
  }
  final delEn = RegExp(
    '^delete\\s+($targetPat)(?:\\s+and\\s+keep\\s+gap)?\$',
    caseSensitive: false,
  ).firstMatch(s);
  if (delEn != null) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.delete,
      target: resolveTargetToken(delEn.group(1)),
      keepGap: s.toLowerCase().contains('keep gap'),
    );
  }
  final delJa = RegExp('^($targetPat)を削除\$').firstMatch(s);
  if (delJa != null) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.delete,
      target: resolveTargetToken(delJa.group(1)),
    );
  }
  final delEs = RegExp(
    '^eliminar\\s+($targetPat)\$',
    caseSensitive: false,
  ).firstMatch(s);
  if (delEs != null) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.delete,
      target: resolveTargetToken(delEs.group(1)),
    );
  }
  final delAr = RegExp('^احذف\\s+($targetPat)\$').firstMatch(s);
  if (delAr != null) {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.delete,
      target: resolveTargetToken(delAr.group(1)),
    );
  }

  // 5. Opacity (0..100%)
  final opReList = [
    RegExp('^将\\s*($targetPat)?\\s*不透明度设为\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$'),
    RegExp('^set\\s+opacity(?:\\s+of\\s+($targetPat))?\\s+to\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$', caseSensitive: false),
    RegExp('^($targetPat)の不透明度を\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%に設定\$'),
    RegExp('^ajustar\\s+opacidad(?:\\s+de\\s+($targetPat))?\\s+a\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$', caseSensitive: false),
    RegExp('^اضبط\\s+شفافية\\s+($targetPat)\\s+على\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$'),
  ];
  for (final re in opReList) {
    final m = re.firstMatch(s);
    if (m != null) {
      final pct = double.tryParse(_normalizeDigits(m.group(2)!));
      if (pct == null || pct < 0 || pct > 100) {
        return AgentMultistepStep(
          uid: uid,
          rawText: rawText,
          action: AgentMultistepAction.invalid,
          parseError: 'OPACITY_OUT_OF_RANGE',
        );
      }
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.setOpacity,
        target: resolveTargetToken(m.group(1)),
        numberValue: pct / 100.0,
      );
    }
  }

  // 6. Scale (>0..1000%)
  final scaleReList = [
    RegExp('^将\\s*($targetPat)?\\s*缩放(?:为|设为)\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$'),
    RegExp('^scale\\s+($targetPat)\\s+to\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$', caseSensitive: false),
    RegExp('^($targetPat)を\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%に拡大縮小\$'),
    RegExp('^escalar\\s+($targetPat)\\s+a\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$', caseSensitive: false),
    RegExp('^غيّر\\s+حجم\\s+($targetPat)\\s+إلى\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$'),
  ];
  for (final re in scaleReList) {
    final m = re.firstMatch(s);
    if (m != null) {
      final pct = double.tryParse(_normalizeDigits(m.group(2)!));
      if (pct == null || pct <= 0 || pct > 1000) {
        return AgentMultistepStep(
          uid: uid,
          rawText: rawText,
          action: AgentMultistepAction.invalid,
          parseError: 'SCALE_OUT_OF_RANGE',
        );
      }
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.scale,
        target: resolveTargetToken(m.group(1)),
        numberValue: pct / 100.0,
      );
    }
  }

  // 7. Rotate (-3600..3600 deg)
  final rotReList = [
    RegExp('^将\\s*($targetPat)?\\s*旋转\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:度|°|deg)\$', caseSensitive: false),
    RegExp('^rotate\\s+($targetPat)\\s+by\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:deg|°)\$', caseSensitive: false),
    RegExp('^($targetPat)を\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:度|°)回転\$'),
    RegExp('^girar\\s+($targetPat)\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:deg|°)\$', caseSensitive: false),
    RegExp('^أدر\\s+($targetPat)\\s+بمقدار\\s+(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:deg|°)\$', caseSensitive: false),
  ];
  for (final re in rotReList) {
    final m = re.firstMatch(s);
    if (m != null) {
      final deg = double.tryParse(_normalizeDigits(m.group(2)!));
      if (deg == null || deg < -3600 || deg > 3600) {
        return AgentMultistepStep(
          uid: uid,
          rawText: rawText,
          action: AgentMultistepAction.invalid,
          parseError: 'ROTATION_OUT_OF_RANGE',
        );
      }
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.rotate,
        target: resolveTargetToken(m.group(1)),
        numberValue: deg,
      );
    }
  }

  // 8. Reset transform
  final resetReList = [
    RegExp('^重置\\s*($targetPat)?\\s*变换\$'),
    RegExp('^reset\\s+transform(?:\\s+of\\s+($targetPat))?\$', caseSensitive: false),
    RegExp('^($targetPat)の変形をリセット\$'),
    RegExp('^restablecer\\s+transformación(?:\\s+de\\s+($targetPat))?\$', caseSensitive: false),
    RegExp('^أعد\\s+ضبط\\s+تحويل\\s+($targetPat)\$'),
  ];
  for (final re in resetReList) {
    final m = re.firstMatch(s);
    if (m != null) {
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.resetTransform,
        target: resolveTargetToken(m.group(1)),
      );
    }
  }

  // 9. Audio gain (-60..+20 dB)
  if (s == '降低音频增益') {
    return AgentMultistepStep(
      uid: uid,
      rawText: rawText,
      action: AgentMultistepAction.setAudioGain,
      target: const AgentMultistepTarget.defaultAudio(),
      numberValue: -6.0,
    );
  }
  final gainReList = [
    RegExp('^将(?:音频(?:音量|增益)|音量)(?:\\s*(\\[[^\\]]+\\]))?设为\\s*([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\$', caseSensitive: false),
    RegExp('^set\\s+audio\\s+gain(?:\\s+of\\s+(\\[[^\\]]+\\]))?\\s+to\\s+([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\$', caseSensitive: false),
    RegExp('^音声(?:\\s*(\\[[^\\]]+\\]))?を\\s*([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\\s*に設定\$', caseSensitive: false),
    RegExp('^ajustar\\s+audio(?:\\s+de\\s+(\\[[^\\]]+\\]))?\\s+a\\s+([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\$', caseSensitive: false),
    RegExp('^اضبط\\s+الصوت(?:\\s*(\\[[^\\]]+\\]))?\\s+على\\s+([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\$', caseSensitive: false),
  ];
  for (final re in gainReList) {
    final m = re.firstMatch(s);
    if (m != null) {
      final db = double.tryParse(_normalizeDigits(m.group(2)!));
      if (db == null || db < -60 || db > 20) {
        return AgentMultistepStep(
          uid: uid,
          rawText: rawText,
          action: AgentMultistepAction.invalid,
          parseError: 'GAIN_OUT_OF_RANGE',
        );
      }
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.setAudioGain,
        target: resolveTargetToken(m.group(1), isAudio: true),
        numberValue: db,
      );
    }
  }

  // 10. Dissolve (>0..10s, default 0.5s)
  final disReList = [
    RegExp(r'^添加叠化转场(?:\s*([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*(?:秒|s))?$', caseSensitive: false),
    RegExp(r'^add\s+dissolve(?:\s+([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*s?)?$', caseSensitive: false),
    RegExp(r'^ディゾルブを追加(?:\s*([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*(?:秒|s))?$', caseSensitive: false),
    RegExp(r'^añadir\s+disolvencia(?:\s+([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*s?)?$', caseSensitive: false),
    RegExp(r'^أضف\s+تداخلًا(?:\s*([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*s?)?$', caseSensitive: false),
  ];
  for (final re in disReList) {
    final m = re.firstMatch(s);
    if (m != null) {
      final rawDur = m.group(1);
      final dur = rawDur == null ? 0.5 : double.tryParse(_normalizeDigits(rawDur));
      if (dur == null || dur <= 0 || dur > 10) {
        return AgentMultistepStep(
          uid: uid,
          rawText: rawText,
          action: AgentMultistepAction.invalid,
          parseError: 'DISSOLVE_OUT_OF_RANGE',
        );
      }
      return AgentMultistepStep(
        uid: uid,
        rawText: rawText,
        action: AgentMultistepAction.addDissolve,
        numberValue: dur,
      );
    }
  }

  return AgentMultistepStep(
    uid: uid,
    rawText: rawText,
    action: AgentMultistepAction.invalid,
    parseError: 'UNRECOGNIZED_STEP',
  );
}

// ---------------------------------------------------------------------------
// Sandbox step-by-step compiler & lock / zero-burn-in guards
// ---------------------------------------------------------------------------

class _TrackInfo {
  _TrackInfo({
    required this.id,
    required this.kind,
    required this.locked,
    required this.order,
    required this.items,
  });
  final String id;
  final String kind;
  final bool locked;
  final int order;
  final List<Map<String, dynamic>> items;
}

class _ClipInfo {
  _ClipInfo({
    required this.id,
    required this.trackId,
    required this.trackKind,
    required this.isMainVideoTrack,
    required this.trackLocked,
    required this.start,
    required this.duration,
    required this.lockedFields,
    required this.name,
  });
  final String id;
  final String trackId;
  final String trackKind;
  final bool isMainVideoTrack;
  final bool trackLocked;
  final Q start;
  final Q duration;
  final List<String> lockedFields;
  final String name;
  Q get end => start + duration;
}

class _SplitRecord {
  _SplitRecord({
    required this.uid,
    required this.leftClipId,
    required this.rightClipId,
    required this.trackId,
    required this.splitAt,
    required this.originalClipId,
  });
  final int uid;
  final String leftClipId;
  final String rightClipId;
  final String trackId;
  final Q splitAt;
  final String originalClipId;
}

List<_TrackInfo> _readTracks(ProjectDocument doc) {
  final json = doc.toJson();
  final seqs = (json['sequences'] as List? ?? const []).cast<Map>();
  if (seqs.isEmpty) return const [];
  final rawTracks = (seqs.first['tracks'] as List? ?? const []).cast<Map>();
  return [
    for (final t in rawTracks)
      _TrackInfo(
        id: t['id'] as String? ?? '',
        kind: t['kind'] as String? ?? '',
        locked: t['locked'] == true,
        order: (t['order'] as num?)?.toInt() ?? 0,
        items: [
          for (final it in (t['items'] as List? ?? const []).cast<Map>())
            Map<String, dynamic>.from(it),
        ],
      ),
  ];
}

List<_ClipInfo> _readClips(ProjectDocument doc) {
  final tracks = _readTracks(doc);
  String? mainVideoTrackId;
  for (final t in tracks) {
    if (t.kind == 'video') {
      mainVideoTrackId = t.id;
      break;
    }
  }
  final out = <_ClipInfo>[];
  for (final t in tracks) {
    for (final it in t.items) {
      if (it['source'] == null) continue;
      final range = it['timelineRange'] as Map?;
      if (range == null) continue;
      final start = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
      final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
      out.add(
        _ClipInfo(
          id: it['id'] as String? ?? '',
          trackId: t.id,
          trackKind: t.kind,
          isMainVideoTrack: t.id == mainVideoTrackId,
          trackLocked: t.locked,
          start: start,
          duration: dur,
          lockedFields: [
            for (final f in (it['lockedFields'] as List? ?? const []))
              if (f is String) f,
          ],
          name: it['name'] as String? ?? (it['id'] as String? ?? ''),
        ),
      );
    }
  }
  return out;
}

FrameRate _sequenceFrameRate(ProjectDocument doc) {
  final seqs = (doc.toJson()['sequences'] as List? ?? const []).cast<Map>();
  if (seqs.isNotEmpty && seqs.first['frameRate'] is Map) {
    final fr = seqs.first['frameRate'] as Map;
    final n = (fr['n'] as num?)?.toInt() ?? 30;
    final d = (fr['d'] as num?)?.toInt() ?? 1;
    if (n > 0 && d > 0) return FrameRate(n, d);
  }
  return FrameRate(30, 1);
}

Q _secondsToQ(double seconds) {
  final us = (seconds * 1000000).round();
  return Q(BigInt.from(us), BigInt.from(1000000));
}

bool _matchesLockedField(List<String> lockedFields, List<String> requiredFields) {
  for (final locked in lockedFields) {
    if (locked == '*') return true;
    for (final req in requiredFields) {
      if (locked == req ||
          req.startsWith('$locked.') ||
          locked.startsWith('$req.')) {
        return true;
      }
    }
  }
  return false;
}

String _allocateUniqueId(String base, Set<String> existing) {
  final trimmedBase = base.length > 120 ? base.substring(0, 120) : base;
  if (!existing.contains(trimmedBase)) {
    existing.add(trimmedBase);
    return trimmedBase;
  }
  var n = 2;
  while (existing.contains('$trimmedBase-$n')) {
    n++;
  }
  final chosen = '$trimmedBase-$n';
  existing.add(chosen);
  return chosen;
}

Set<String> _collectDocumentIds(ProjectDocument doc) {
  final ids = <String>{};
  final json = doc.toJson();
  for (final c in _readClips(doc)) {
    ids.add(c.id);
  }
  for (final raw in (json['captions'] as List? ?? const []).cast<Map>()) {
    if (raw['id'] is String) ids.add(raw['id'] as String);
  }
  for (final raw in (json['markers'] as List? ?? const []).cast<Map>()) {
    if (raw['id'] is String) ids.add(raw['id'] as String);
  }
  return ids;
}

bool _deepJsonEqualsIgnoringVersion(Object? a, Object? b) {
  if (a is Map && b is Map) {
    final keysA = a.keys.where((k) => k != 'version').toSet();
    final keysB = b.keys.where((k) => k != 'version').toSet();
    if (keysA.length != keysB.length || !keysA.containsAll(keysB)) return false;
    for (final k in keysA) {
      if (!_deepJsonEqualsIgnoringVersion(a[k], b[k])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepJsonEqualsIgnoringVersion(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

String _localeToCaptionLang(StudioUiLocale locale) => switch (locale) {
      StudioUiLocale.zhHans => 'zh',
      StudioUiLocale.en => 'en',
      StudioUiLocale.ja => 'ja',
      StudioUiLocale.es => 'es',
      StudioUiLocale.ar => 'ar',
    };

/// Compiles [steps] against [context] in an isolated sandbox and runs final
/// [AgentHarness.previewTimelinePlan] dryRun without mutating the real port.
Future<AgentMultistepPreview> compileAgentMultistepPreview({
  required AgentHarness harness,
  required AgentMultistepContext context,
  required List<AgentMultistepStep> steps,
  required int draftSeq,
  required int previewSeq,
  required StudioUiLocale locale,
}) async {
  final realRouter = harness.timelineRouter;
  if (realRouter == null) {
    return AgentMultistepPreview(
      stepResults: const [],
      errorCode: 'ROUTER_UNAVAILABLE',
      errorMessage: agentMultistepTr(locale, 'noCompound'),
    );
  }
  if (!realRouter.port.supportsCompound) {
    return AgentMultistepPreview(
      stepResults: [
        for (final s in steps)
          AgentMultistepStepResult(
            stepUid: s.uid,
            status: AgentMultistepStepStatus.unchecked,
            summary: s.rawText,
          ),
      ],
      errorCode: 'TRANSACTION_UNAVAILABLE',
      errorMessage: agentMultistepTr(locale, 'noCompound'),
    );
  }
  if (context.nestedActive) {
    return AgentMultistepPreview(
      stepResults: [
        for (final s in steps)
          AgentMultistepStepResult(
            stepUid: s.uid,
            status: AgentMultistepStepStatus.unchecked,
            summary: s.rawText,
          ),
      ],
      errorCode: 'NESTED_SEQUENCE_ACTIVE',
      errorMessage: agentMultistepTr(locale, 'nestedActive'),
    );
  }
  if (steps.isEmpty) {
    return const AgentMultistepPreview(stepResults: []);
  }

  final sandboxPort = MemoryTimelineEditPort(
    context.document,
    supportsCompound: true,
  );
  final sandboxRouter = TimelineCapabilityRouter(
    catalog: realRouter.catalog,
    port: sandboxPort,
  );
  final usedIds = _collectDocumentIds(context.document);
  final splitRecords = <int, _SplitRecord>{};
  final splitClipIds = <String>{};
  final lastSplitOnClipId = <String, int>{};
  final deletedClipIds = <String>{};
  final clipOriginMap = <String, String>{};
  final stepResults = <AgentMultistepStepResult>[];
  final compiledSteps = <TimelinePlanStep>[];
  int? lastSplitUid;
  var hasDelete = false;
  var deleteCount = 0;

  AgentMultistepPreview failAt(
    int stepIndex,
    String code,
    String message,
  ) {
    final s = steps[stepIndex];
    stepResults.add(
      AgentMultistepStepResult(
        stepUid: s.uid,
        status: AgentMultistepStepStatus.error,
        summary: s.rawText,
        errorCode: code,
        errorMessage: message,
      ),
    );
    for (var j = stepIndex + 1; j < steps.length; j++) {
      stepResults.add(
        AgentMultistepStepResult(
          stepUid: steps[j].uid,
          status: AgentMultistepStepStatus.unchecked,
          summary: steps[j].rawText,
        ),
      );
    }
    return AgentMultistepPreview(
      stepResults: stepResults,
      errorStepUid: s.uid,
      errorCode: code,
      errorMessage: message,
      hasDelete: hasDelete,
      deleteCount: deleteCount,
    );
  }

  for (var i = 0; i < steps.length; i++) {
    final step = steps[i];
    if (!step.isValidSyntax) {
      return failAt(
        i,
        step.parseError ?? 'UNRECOGNIZED_STEP',
        '${agentMultistepTr(locale, 'opInvalid')}: ${step.rawText}',
      );
    }

    final docNow = sandboxPort.current;
    final clipsNow = _readClips(docNow);
    final tracksNow = _readTracks(docNow);
    final clipsById = {for (final c in clipsNow) c.id: c};

    bool isTrackLocked(String trackId) {
      if (context.sessionLockedTrackIds.contains(trackId)) return true;
      for (final t in tracksNow) {
        if (t.id == trackId && t.locked) return true;
      }
      return false;
    }

    ({String? clipId, String? planRef, String? errorCode, String? errorMsg, String label})
        resolveClip({
      required AgentMultistepTarget target,
      required bool wantAudio,
      Q? splitAtForDefault,
    }) {
      switch (target.kind) {
        case AgentMultistepTargetKind.unbound:
          return (
            clipId: null,
            planRef: null,
            errorCode: 'SPLIT_DEP_UNAVAILABLE',
            errorMsg: agentMultistepTr(locale, 'splitDepUnavailable'),
            label: '',
          );
        case AgentMultistepTargetKind.explicitClip:
          final id = target.clipId!;
          final clip = clipsById[id];
          if (clip == null) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'CLIP_NOT_FOUND',
              errorMsg: 'CLIP_NOT_FOUND: $id',
              label: id,
            );
          }
          if (wantAudio && clip.trackKind != 'audio') {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'AUDIO_CLIP_REQUIRED',
              errorMsg: 'AUDIO_CLIP_REQUIRED: $id',
              label: id,
            );
          }
          return (
            clipId: id,
            planRef: id,
            errorCode: null,
            errorMsg: null,
            label: '${clip.trackId} · $id',
          );
        case AgentMultistepTargetKind.splitRef:
          final refUid = target.splitStepUid!;
          final rec = splitRecords[refUid];
          if (rec == null) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'SPLIT_DEP_UNAVAILABLE',
              errorMsg: agentMultistepTr(locale, 'splitDepUnavailable'),
              label: '',
            );
          }
          final resolvedId = target.isRight ? rec.rightClipId : rec.leftClipId;
          final splitAgainUid = lastSplitOnClipId[resolvedId];
          if (splitAgainUid != null && splitAgainUid != refUid) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'AMBIGUOUS_SPLIT_DESCENDANT',
              errorMsg: 'AMBIGUOUS_SPLIT_DESCENDANT: $resolvedId',
              label: resolvedId,
            );
          }
          final clip = clipsById[resolvedId];
          if (clip == null) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'CLIP_ALREADY_DELETED',
              errorMsg: 'CLIP_ALREADY_DELETED: $resolvedId',
              label: resolvedId,
            );
          }
          final refIdx = steps.indexWhere((st) => st.uid == refUid) + 1;
          final sideLabel = agentMultistepTr(
            locale,
            target.isRight ? 'rightPart' : 'leftPart',
          );
          final label = agentMultistepTr(
            locale,
            'stepRef',
            {'n': refIdx, 'side': sideLabel},
          );
          final planRef = target.isRight
              ? '\$ms$refUid.rightClipId'
              : '\$ms$refUid.leftClipId';
          return (
            clipId: resolvedId,
            planRef: planRef,
            errorCode: null,
            errorMsg: null,
            label: '$label ($resolvedId)',
          );
        case AgentMultistepTargetKind.defaultAudio:
          final selAudio = [
            for (final id in context.selectedClipIds)
              if (clipsById[id]?.trackKind == 'audio') clipsById[id]!,
          ];
          if (selAudio.length > 1) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'AMBIGUOUS_AUDIO_SELECTION',
              errorMsg: 'AMBIGUOUS_AUDIO_SELECTION',
              label: '',
            );
          }
          if (selAudio.length == 1) {
            final c = selAudio.single;
            return (
              clipId: c.id,
              planRef: c.id,
              errorCode: null,
              errorMsg: null,
              label: '${c.trackId} · ${c.id}',
            );
          }
          final at = context.playhead;
          final hits = [
            for (final c in clipsNow)
              if (c.trackKind == 'audio' && at >= c.start && at < c.end) c,
          ];
          if (hits.length != 1) {
            return (
              clipId: null,
              planRef: null,
              errorCode: hits.isEmpty ? 'AUDIO_CLIP_NOT_FOUND' : 'AMBIGUOUS_AUDIO_TARGET',
              errorMsg: hits.isEmpty ? 'AUDIO_CLIP_NOT_FOUND' : 'AMBIGUOUS_AUDIO_TARGET',
              label: '',
            );
          }
          final c = hits.single;
          return (
            clipId: c.id,
            planRef: c.id,
            errorCode: null,
            errorMsg: null,
            label: '${c.trackId} · ${c.id}',
          );
        case AgentMultistepTargetKind.defaultVideo:
          final selVideoIds = <String>[];
          for (final id in context.selectedClipIds) {
            if (deletedClipIds.contains(id)) {
              return (
                clipId: null,
                planRef: null,
                errorCode: 'SELECTED_CLIP_DELETED',
                errorMsg: 'SELECTED_CLIP_DELETED: $id',
                label: id,
              );
            }
            final c = clipsById[id];
            if (c != null && c.trackKind == 'video') {
              selVideoIds.add(id);
            }
          }
          if (selVideoIds.length > 1) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'AMBIGUOUS_VIDEO_SELECTION',
              errorMsg: 'AMBIGUOUS_VIDEO_SELECTION',
              label: '',
            );
          }
          if (selVideoIds.length == 1) {
            final id = selVideoIds.single;
            if (splitClipIds.contains(id)) {
              if (splitAtForDefault != null) {
                final descendants = [
                  for (final c in clipsNow)
                    if ((c.id == id || clipOriginMap[c.id] == id) &&
                        splitAtForDefault > c.start &&
                        splitAtForDefault < c.end)
                      c,
                ];
                if (descendants.length == 1) {
                  final d = descendants.single;
                  return (
                    clipId: d.id,
                    planRef: d.id,
                    errorCode: null,
                    errorMsg: null,
                    label: '${d.trackId} · ${d.id}',
                  );
                }
              }
              return (
                clipId: null,
                planRef: null,
                errorCode: 'AMBIGUOUS_AFTER_SPLIT',
                errorMsg: 'AMBIGUOUS_AFTER_SPLIT: $id',
                label: id,
              );
            }
            final c = clipsById[id]!;
            return (
              clipId: c.id,
              planRef: c.id,
              errorCode: null,
              errorMsg: null,
              label: '${c.trackId} · ${c.id}',
            );
          }
          final probeTime = splitAtForDefault ?? context.playhead;
          final hits = [
            for (final c in clipsNow)
              if (c.trackKind == 'video' &&
                  (splitAtForDefault != null
                      ? (probeTime > c.start && probeTime < c.end)
                      : (probeTime >= c.start && probeTime < c.end)))
                c,
          ];
          if (hits.isEmpty) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'VIDEO_CLIP_NOT_FOUND',
              errorMsg: 'VIDEO_CLIP_NOT_FOUND',
              label: '',
            );
          }
          _ClipInfo chosen;
          if (hits.length == 1) {
            chosen = hits.single;
          } else {
            final mainHits = hits.where((c) => c.isMainVideoTrack).toList();
            if (mainHits.length == 1) {
              chosen = mainHits.single;
            } else {
              return (
                clipId: null,
                planRef: null,
                errorCode: 'AMBIGUOUS_VIDEO_TARGET',
                errorMsg: 'AMBIGUOUS_VIDEO_TARGET',
                label: '',
              );
            }
          }
          if (splitClipIds.contains(chosen.id) && splitAtForDefault == null) {
            return (
              clipId: null,
              planRef: null,
              errorCode: 'AMBIGUOUS_AFTER_SPLIT',
              errorMsg: 'AMBIGUOUS_AFTER_SPLIT: ${chosen.id}',
              label: chosen.id,
            );
          }
          return (
            clipId: chosen.id,
            planRef: chosen.id,
            errorCode: null,
            errorMsg: null,
            label: '${chosen.trackId} · ${chosen.id}',
          );
      }
    }

    final stepId = 'ms${step.uid}';
    late TimelinePlanStep sandboxStep;
    late TimelinePlanStep finalStep;
    var targetLabel = '';
    List<Map<String, dynamic>>? captionsBefore;
    List<Map<String, dynamic>>? markersBefore;
    _SplitRecord? pendingSplit;
    String? deletedId;

    switch (step.action) {
      case AgentMultistepAction.split:
        final at = step.usePlayhead
            ? context.playhead
            : _secondsToQ(step.timeSeconds!);
        final resolved = resolveClip(
          target: step.target,
          wantAudio: false,
          splitAtForDefault: at,
        );
        if (resolved.errorCode != null) {
          return failAt(i, resolved.errorCode!, resolved.errorMsg!);
        }
        final clip = clipsById[resolved.clipId!]!;
        if (at <= clip.start || at >= clip.end) {
          return failAt(i, 'SPLIT_AT_BOUNDARY', 'SPLIT_AT_BOUNDARY');
        }
        if (isTrackLocked(clip.trackId) ||
            _matchesLockedField(clip.lockedFields, const ['timelineRange', 'split'])) {
          return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
        }
        final rightId = _allocateUniqueId(
          'agent-ms-$draftSeq-${step.uid}-r',
          usedIds,
        );
        targetLabel = resolved.label;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.split',
          args: {
            'clipId': clip.id,
            'at': at.toJson(),
            'rightClipId': rightId,
          },
        );
        finalStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.split',
          args: {
            'clipId': resolved.planRef!,
            'at': at.toJson(),
            'rightClipId': rightId,
          },
        );
        pendingSplit = _SplitRecord(
          uid: step.uid,
          leftClipId: clip.id,
          rightClipId: rightId,
          trackId: clip.trackId,
          splitAt: at,
          originalClipId: clipOriginMap[clip.id] ?? clip.id,
        );
        break;

      case AgentMultistepAction.delete:
        final resolved = resolveClip(target: step.target, wantAudio: false);
        if (resolved.errorCode != null) {
          return failAt(i, resolved.errorCode!, resolved.errorMsg!);
        }
        final clip = clipsById[resolved.clipId!]!;
        if (isTrackLocked(clip.trackId) ||
            _matchesLockedField(clip.lockedFields, const ['timelineRange', 'delete'])) {
          return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
        }
        final ripple = clip.isMainVideoTrack && !step.keepGap;
        if (ripple) {
          for (final other in clipsNow) {
            if (other.trackId == clip.trackId &&
                other.id != clip.id &&
                other.start >= clip.end) {
              if (_matchesLockedField(other.lockedFields, const ['timelineRange'])) {
                return failAt(
                  i,
                  'FIELD_LOCKED',
                  agentMultistepTr(locale, 'lockedError'),
                );
              }
            }
          }
        }
        targetLabel = resolved.label;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.delete',
          args: {'clipId': clip.id, 'ripple': ripple},
        );
        finalStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.delete',
          args: {'clipId': resolved.planRef!, 'ripple': ripple},
        );
        deletedId = clip.id;
        hasDelete = true;
        deleteCount++;
        break;

      case AgentMultistepAction.setOpacity:
        final resolved = resolveClip(target: step.target, wantAudio: false);
        if (resolved.errorCode != null) {
          return failAt(i, resolved.errorCode!, resolved.errorMsg!);
        }
        final clip = clipsById[resolved.clipId!]!;
        if (isTrackLocked(clip.trackId) ||
            _matchesLockedField(clip.lockedFields, const ['opacity', 'effects'])) {
          return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
        }
        targetLabel = resolved.label;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.setOpacity',
          args: {'clipId': clip.id, 'value': step.numberValue!},
        );
        finalStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.setOpacity',
          args: {'clipId': resolved.planRef!, 'value': step.numberValue!},
        );
        break;

      case AgentMultistepAction.scale:
      case AgentMultistepAction.rotate:
      case AgentMultistepAction.resetTransform:
        final resolved = resolveClip(target: step.target, wantAudio: false);
        if (resolved.errorCode != null) {
          return failAt(i, resolved.errorCode!, resolved.errorMsg!);
        }
        final clip = clipsById[resolved.clipId!]!;
        if (isTrackLocked(clip.trackId) ||
            _matchesLockedField(
              clip.lockedFields,
              const ['transform', 'transform2d', 'scale', 'rotation', 'effects'],
            )) {
          return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
        }
        final Map<String, Object?> extraArgs;
        if (step.action == AgentMultistepAction.scale) {
          extraArgs = {
            'scaleX': step.numberValue!,
            'scaleY': step.numberValue!,
          };
        } else if (step.action == AgentMultistepAction.rotate) {
          extraArgs = {'rotationDeg': step.numberValue!};
        } else {
          extraArgs = {
            'translateX': 0.0,
            'translateY': 0.0,
            'scaleX': 1.0,
            'scaleY': 1.0,
            'rotationDeg': 0.0,
            'anchorX': 0.5,
            'anchorY': 0.5,
          };
        }
        targetLabel = resolved.label;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.setTransform',
          args: {'clipId': clip.id, ...extraArgs},
        );
        finalStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.clip.setTransform',
          args: {'clipId': resolved.planRef!, ...extraArgs},
        );
        break;

      case AgentMultistepAction.setAudioGain:
        final resolved = resolveClip(target: step.target, wantAudio: true);
        if (resolved.errorCode != null) {
          return failAt(i, resolved.errorCode!, resolved.errorMsg!);
        }
        final clip = clipsById[resolved.clipId!]!;
        if (isTrackLocked(clip.trackId) ||
            _matchesLockedField(clip.lockedFields, const ['gain', 'gainDb', 'volume'])) {
          return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
        }
        targetLabel = resolved.label;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.audio.setClipGain',
          args: {'clipId': clip.id, 'gainDb': step.numberValue!},
        );
        finalStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.audio.setClipGain',
          args: {'clipId': resolved.planRef!, 'gainDb': step.numberValue!},
        );
        break;

      case AgentMultistepAction.addDissolve:
        String? leftId = step.dissolveLeftClipId;
        String? rightId = step.dissolveRightClipId;
        String? leftRef = leftId;
        String? rightRef = rightId;
        if (leftId == null || rightId == null) {
          if (lastSplitUid != null && splitRecords.containsKey(lastSplitUid)) {
            final rec = splitRecords[lastSplitUid]!;
            final leftClip = clipsById[rec.leftClipId];
            final rightClip = clipsById[rec.rightClipId];
            if (leftClip != null &&
                rightClip != null &&
                leftClip.trackId == rightClip.trackId &&
                leftClip.end == rightClip.start) {
              leftId = leftClip.id;
              rightId = rightClip.id;
              leftRef = '\$ms${rec.uid}.leftClipId';
              rightRef = '\$ms${rec.uid}.rightClipId';
            } else if (leftClip != null && rightClip == null) {
              final adjacent = [
                for (final c in clipsNow)
                  if (c.trackId == leftClip.trackId && c.start == leftClip.end) c,
              ];
              if (adjacent.length == 1) {
                leftId = leftClip.id;
                rightId = adjacent.single.id;
                leftRef = '\$ms${rec.uid}.leftClipId';
                rightRef = rightId;
              }
            } else if (leftClip == null && rightClip != null) {
              final adjacent = [
                for (final c in clipsNow)
                  if (c.trackId == rightClip.trackId && c.end == rightClip.start) c,
              ];
              if (adjacent.length == 1) {
                leftId = adjacent.single.id;
                rightId = rightClip.id;
                leftRef = leftId;
                rightRef = '\$ms${rec.uid}.rightClipId';
              }
            }
          } else {
            final cuts = <(_ClipInfo, _ClipInfo)>[];
            for (final a in clipsNow) {
              if (a.trackKind != 'video' || a.end != context.playhead) continue;
              for (final b in clipsNow) {
                if (b.trackId == a.trackId && b.start == context.playhead) {
                  cuts.add((a, b));
                }
              }
            }
            if (cuts.length == 1) {
              leftId = cuts.single.$1.id;
              rightId = cuts.single.$2.id;
              leftRef = leftId;
              rightRef = rightId;
            }
          }
        }
        if (leftId == null || rightId == null) {
          return failAt(
            i,
            'TRANSITION_BOUNDARY_INVALID',
            '${agentMultistepTr(locale, 'opDissolve')}: TRANSITION_BOUNDARY_INVALID',
          );
        }
        final lClip = clipsById[leftId];
        final rClip = clipsById[rightId];
        if (lClip == null ||
            rClip == null ||
            lClip.trackKind != 'video' ||
            lClip.trackId != rClip.trackId ||
            lClip.end != rClip.start) {
          return failAt(
            i,
            'TRANSITION_BOUNDARY_INVALID',
            '${agentMultistepTr(locale, 'opDissolve')}: TRANSITION_BOUNDARY_INVALID',
          );
        }
        if (isTrackLocked(lClip.trackId) ||
            _matchesLockedField(lClip.lockedFields, const ['transition', 'timelineRange']) ||
            _matchesLockedField(rClip.lockedFields, const ['transition', 'timelineRange'])) {
          return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
        }
        final fr = _sequenceFrameRate(docNow);
        final totalFrames = (step.numberValue! * fr.n / fr.d).round().clamp(2, 10000);
        final beforeFrames = totalFrames ~/ 2;
        final afterFrames = totalFrames - beforeFrames;
        final beforeQ = Q(BigInt.from(beforeFrames * fr.d), BigInt.from(fr.n));
        final afterQ = Q(BigInt.from(afterFrames * fr.d), BigInt.from(fr.n));
        targetLabel = '${lClip.trackId} · $leftId → $rightId';
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.transition.setDissolve',
          args: {
            'leftClipId': leftId,
            'rightClipId': rightId,
            'before': beforeQ.toJson(),
            'after': afterQ.toJson(),
          },
        );
        finalStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.transition.setDissolve',
          args: {
            'leftClipId': leftRef!,
            'rightClipId': rightRef!,
            'before': beforeQ.toJson(),
            'after': afterQ.toJson(),
          },
        );
        break;

      case AgentMultistepAction.addCaption:
        for (final t in tracksNow) {
          if (t.kind == 'caption' && isTrackLocked(t.id)) {
            return failAt(i, 'FIELD_LOCKED', agentMultistepTr(locale, 'lockedError'));
          }
        }
        final rawCaps = (docNow.toJson()['captions'] as List? ?? const []).cast<Map>();
        captionsBefore = [for (final c in rawCaps) Map<String, dynamic>.from(c)];
        const allowedCapKeys = {
          'id',
          'version',
          'trackId',
          'range',
          'timelineRange',
          'text',
          'language',
          'manualFields',
          'anchor',
          'styleEffectId',
          'words',
          'speakerId',
        };
        for (final c in captionsBefore) {
          if (c['styleEffectId'] != null) {
            return failAt(i, 'CAPTION_STYLE_PROTECTED', 'CAPTION_STYLE_PROTECTED');
          }
          for (final entry in c.entries) {
            if (!allowedCapKeys.contains(entry.key) && entry.value != null) {
              return failAt(
                i,
                'CAPTION_UNSUPPORTED_FIELD',
                'CAPTION_UNSUPPORTED_FIELD: ${entry.key}',
              );
            }
          }
        }
        final existingArgs = agentComposerCaptionArgs(docNow);
        final cueId = _allocateUniqueId(
          'agent-ms-$draftSeq-${step.uid}-c',
          usedIds,
        );
        final cueDur = Q.of(3);
        var cueStart = context.playhead;
        final occupied = <(Q, Q)>[
          for (final ex in existingArgs)
            (
              Q.fromJson(Map<String, dynamic>.from(ex['start'] as Map)),
              Q.fromJson(Map<String, dynamic>.from(ex['start'] as Map)) +
                  Q.fromJson(Map<String, dynamic>.from(ex['duration'] as Map)),
            ),
        ];
        var adjusted = true;
        while (adjusted) {
          adjusted = false;
          final cueEnd = cueStart + cueDur;
          for (final span in occupied) {
            if (cueStart < span.$2 && cueEnd > span.$1) {
              cueStart = span.$2;
              adjusted = true;
            }
          }
        }
        existingArgs.add({
          'id': cueId,
          'start': cueStart.toJson(),
          'duration': cueDur.toJson(),
          'text': step.textPayload!,
          'language': _localeToCaptionLang(locale),
        });
        targetLabel = cueId;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.caption.set',
          args: {'automatic': true, 'cues': existingArgs},
        );
        finalStep = sandboxStep;
        break;

      case AgentMultistepAction.addMarker:
        final rawMarks = (docNow.toJson()['markers'] as List? ?? const []).cast<Map>();
        markersBefore = [for (final m in rawMarks) Map<String, dynamic>.from(m)];
        final existingMarkers = agentComposerMarkerArgs(docNow);
        final seqId = ((docNow.toJson()['sequences'] as List).first as Map)['id'] as String;
        final markerId = _allocateUniqueId(
          'agent-ms-$draftSeq-${step.uid}-m',
          usedIds,
        );
        existingMarkers.add({
          'id': markerId,
          'sequenceId': seqId,
          'label': step.textPayload!,
          'time': context.playhead.toJson(),
          'duration': Q.of(0).toJson(),
        });
        targetLabel = markerId;
        sandboxStep = TimelinePlanStep(
          stepId: stepId,
          capabilityId: 'timeline.marker.set',
          args: {'markers': existingMarkers},
        );
        finalStep = sandboxStep;
        break;

      case AgentMultistepAction.invalid:
        return failAt(i, 'UNRECOGNIZED_STEP', step.rawText);
    }

    final stepPlan = TimelineEditPlan(
      planId: 'sandbox-$draftSeq-$previewSeq-${step.uid}',
      expectedRevision: sandboxPort.revision,
      mode: TimelinePlanMode.dryRun,
      steps: [sandboxStep],
      label: step.rawText,
    );
    final dryRes = await sandboxRouter.execute(stepPlan);
    if (!dryRes.ok) {
      return failAt(
        i,
        dryRes.error?.code ?? 'STEP_FAILED',
        dryRes.error?.message ?? step.rawText,
      );
    }
    final applyBase = TimelineEditPlan(
      planId: stepPlan.planId,
      expectedRevision: sandboxPort.revision,
      mode: TimelinePlanMode.apply,
      steps: stepPlan.steps,
      label: stepPlan.label,
    );
    final token = sandboxRouter.approvalTokenFor(applyBase);
    final applyRes = await sandboxRouter.execute(
      TimelineEditPlan(
        planId: applyBase.planId,
        expectedRevision: applyBase.expectedRevision,
        mode: TimelinePlanMode.apply,
        steps: applyBase.steps,
        label: applyBase.label,
        approvalToken: token,
      ),
    );
    if (!applyRes.ok) {
      return failAt(
        i,
        applyRes.error?.code ?? 'STEP_APPLY_FAILED',
        applyRes.error?.message ?? step.rawText,
      );
    }

    if (captionsBefore != null) {
      final afterCaps = (sandboxPort.current.toJson()['captions'] as List? ?? const [])
          .cast<Map>();
      final byId = {for (final c in afterCaps) c['id']: c};
      for (final oldCap in captionsBefore) {
        final after = byId[oldCap['id']];
        if (after == null || !_deepJsonEqualsIgnoringVersion(oldCap, after)) {
          return failAt(i, 'CAPTION_PRESERVATION_FAILED', 'CAPTION_PRESERVATION_FAILED');
        }
      }
    }
    if (markersBefore != null) {
      final afterMarks = (sandboxPort.current.toJson()['markers'] as List? ?? const [])
          .cast<Map>();
      final byId = {for (final m in afterMarks) m['id']: m};
      for (final oldMark in markersBefore) {
        final after = byId[oldMark['id']];
        if (after == null || !_deepJsonEqualsIgnoringVersion(oldMark, after)) {
          return failAt(i, 'MARKER_PRESERVATION_FAILED', 'MARKER_PRESERVATION_FAILED');
        }
      }
    }

    if (pendingSplit != null) {
      splitRecords[step.uid] = pendingSplit;
      splitClipIds.add(pendingSplit.leftClipId);
      lastSplitOnClipId[pendingSplit.leftClipId] = step.uid;
      clipOriginMap[pendingSplit.rightClipId] = pendingSplit.originalClipId;
      clipOriginMap[pendingSplit.leftClipId] = pendingSplit.originalClipId;
      lastSplitUid = step.uid;
    }
    if (deletedId != null) {
      deletedClipIds.add(deletedId);
    }

    compiledSteps.add(finalStep);
    final diff = applyRes.diff;
    final changed = diff != null &&
        (diff.added.isNotEmpty || diff.removed.isNotEmpty || diff.modified.isNotEmpty);
    stepResults.add(
      AgentMultistepStepResult(
        stepUid: step.uid,
        status: changed
            ? AgentMultistepStepStatus.ok
            : AgentMultistepStepStatus.noChange,
        summary: step.rawText,
        targetLabel: targetLabel,
        diff: diff,
        stepId: stepId,
      ),
    );
  }

  final planId = 'agent-ms-$draftSeq-$previewSeq';
  final planLabel = agentMultistepTr(locale, 'planLabel', {'n': compiledSteps.length});
  final combinedPlan = TimelineEditPlan(
    planId: planId,
    expectedRevision: context.revision,
    mode: TimelinePlanMode.dryRun,
    steps: compiledSteps,
    label: planLabel,
  );
  final harnessPreview = await harness.previewTimelinePlan(combinedPlan);
  if (!harnessPreview.ok) {
    return AgentMultistepPreview(
      plan: combinedPlan,
      harnessResult: harnessPreview,
      stepResults: stepResults,
      errorCode: harnessPreview.error?.code ?? 'PREVIEW_FAILED',
      errorMessage: harnessPreview.error?.message ?? 'PREVIEW_FAILED',
      hasDelete: hasDelete,
      deleteCount: deleteCount,
    );
  }

  final overallDiff = harnessPreview.diff;
  final hasChanges = overallDiff != null &&
      (overallDiff.added.isNotEmpty ||
          overallDiff.removed.isNotEmpty ||
          overallDiff.modified.isNotEmpty);

  return AgentMultistepPreview(
    plan: combinedPlan,
    harnessResult: harnessPreview,
    stepResults: stepResults,
    overallDiff: overallDiff,
    hasDelete: hasDelete,
    deleteCount: deleteCount,
    hasChanges: hasChanges,
  );
}

// ---------------------------------------------------------------------------
// Interactive multi-step composer panel widget
// ---------------------------------------------------------------------------

class AgentMultistepComposerPanel extends StatefulWidget {
  const AgentMultistepComposerPanel({
    super.key,
    required this.steps,
    required this.preview,
    required this.isBusy,
    required this.isApplied,
    required this.isUndone,
    required this.canConfirm,
    required this.canUndo,
    required this.canRedo,
    required this.canRestoreRemoved,
    required this.needsRepreview,
    required this.bannerError,
    required this.pendingReplacePrompt,
    required this.onAddSteps,
    required this.onEditStep,
    required this.onMoveStep,
    required this.onRemoveStep,
    required this.onRestoreRemoved,
    required this.onConfirm,
    required this.onDiscard,
    required this.onRepreview,
    required this.onUndo,
    required this.onRedo,
    required this.onReplaceConfirm,
    required this.onReplaceKeep,
  });

  final List<AgentMultistepStep> steps;
  final AgentMultistepPreview? preview;
  final bool isBusy;
  final bool isApplied;
  final bool isUndone;
  final bool canConfirm;
  final bool canUndo;
  final bool canRedo;
  final bool canRestoreRemoved;
  final bool needsRepreview;
  final String? bannerError;
  final String? pendingReplacePrompt;

  final void Function(String rawText) onAddSteps;
  final void Function(int uid, String newRawText) onEditStep;
  final void Function(int uid, int delta) onMoveStep;
  final void Function(int uid) onRemoveStep;
  final VoidCallback onRestoreRemoved;
  final VoidCallback onConfirm;
  final VoidCallback onDiscard;
  final VoidCallback onRepreview;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onReplaceConfirm;
  final VoidCallback onReplaceKeep;

  @override
  State<AgentMultistepComposerPanel> createState() =>
      _AgentMultistepComposerPanelState();
}

class _AgentMultistepComposerPanelState
    extends State<AgentMultistepComposerPanel> {
  final TextEditingController _addController = TextEditingController();
  final Map<int, TextEditingController> _editControllers = {};
  final Set<int> _expandedUids = {};
  int? _editingUid;

  @override
  void dispose() {
    _addController.dispose();
    for (final c in _editControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _startEdit(AgentMultistepStep step) {
    final c = _editControllers.putIfAbsent(
      step.uid,
      () => TextEditingController(text: step.rawText),
    );
    c.text = step.rawText;
    setState(() => _editingUid = step.uid);
  }

  void _saveEdit(int uid) {
    final c = _editControllers[uid];
    if (c == null) return;
    final text = c.text.trim();
    setState(() => _editingUid = null);
    if (text.isNotEmpty) {
      widget.onEditStep(uid, text);
    }
  }

  void _submitAdd() {
    final text = _addController.text.trim();
    if (text.isEmpty) return;
    widget.onAddSteps(text);
  }

  bool get _isTextInputFocused {
    final primary = FocusManager.instance.primaryFocus;
    if (primary == null) return false;
    final ctx = primary.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  @override
  Widget build(BuildContext context) {
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final locale = store.locale;
        final direction = store.chromeDirection;
        final palette = EditingBayPalette.of(context);
        final surface = Color(palette.surface);
        final surfaceRaised = Color(palette.surfaceRaised);
        final hairline = Color(palette.hairline);
        final textPrimary = Color(palette.textPrimary);
        final textSecondary = Color(palette.textSecondary);
        final accent = Color(palette.accent);
        final onAccent = Color(palette.onAccent);
        final statusOk = Color(palette.statusOk);
        final statusWarn = Color(palette.statusWarn);
        final statusError = Color(palette.statusError);
        final statusInfo = Color(palette.statusInfo);

        final resultsByUid = <int, AgentMultistepStepResult>{
          if (widget.preview != null)
            for (final r in widget.preview!.stepResults) r.stepUid: r,
        };

        final isApple = defaultTargetPlatform == TargetPlatform.macOS ||
            defaultTargetPlatform == TargetPlatform.iOS;
        final shortcuts = <ShortcutActivator, VoidCallback>{
          SingleActivator(
            LogicalKeyboardKey.keyZ,
            meta: isApple,
            control: !isApple,
          ): () {
            if (!_isTextInputFocused && widget.canUndo) widget.onUndo();
          },
          SingleActivator(
            LogicalKeyboardKey.keyZ,
            shift: true,
            meta: isApple,
            control: !isApple,
          ): () {
            if (!_isTextInputFocused && widget.canRedo) widget.onRedo();
          },
          if (!isApple)
            const SingleActivator(LogicalKeyboardKey.keyY, control: true): () {
              if (!_isTextInputFocused && widget.canRedo) widget.onRedo();
            },
        };

        String opLabel(AgentMultistepAction a) => switch (a) {
              AgentMultistepAction.split => agentMultistepTr(locale, 'opSplit'),
              AgentMultistepAction.delete => agentMultistepTr(locale, 'opDelete'),
              AgentMultistepAction.setOpacity => agentMultistepTr(locale, 'opOpacity'),
              AgentMultistepAction.scale => agentMultistepTr(locale, 'opScale'),
              AgentMultistepAction.rotate => agentMultistepTr(locale, 'opRotate'),
              AgentMultistepAction.resetTransform =>
                agentMultistepTr(locale, 'opResetTransform'),
              AgentMultistepAction.setAudioGain =>
                agentMultistepTr(locale, 'opAudioGain'),
              AgentMultistepAction.addDissolve =>
                agentMultistepTr(locale, 'opDissolve'),
              AgentMultistepAction.addCaption =>
                agentMultistepTr(locale, 'opCaption'),
              AgentMultistepAction.addMarker =>
                agentMultistepTr(locale, 'opMarker'),
              AgentMultistepAction.invalid =>
                agentMultistepTr(locale, 'opInvalid'),
            };

        Widget touchBtn({
          required Key key,
          required VoidCallback? onPressed,
          required Widget child,
          bool primary = false,
        }) {
          return ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: primary
                ? ElevatedButton(
                    key: key,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: onAccent,
                    ),
                    onPressed: onPressed,
                    child: child,
                  )
                : OutlinedButton(
                    key: key,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: hairline),
                    ),
                    onPressed: onPressed,
                    child: child,
                  ),
          );
        }

        final overall = widget.preview?.overallDiff;
        final confirmLabel = (widget.preview?.hasDelete ?? false)
            ? agentMultistepTr(
                locale,
                'confirmDelete',
                {'n': widget.preview!.deleteCount},
              )
            : agentMultistepTr(locale, 'confirm');

        return Directionality(
          textDirection: direction,
          child: CallbackShortcuts(
            bindings: shortcuts,
            child: Focus(
              child: Container(
                key: const Key('agent-multistep-panel'),
                padding: const EdgeInsetsDirectional.all(12),
                decoration: BoxDecoration(
                  color: surface,
                  border: Border.all(color: hairline),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.playlist_play, size: 20, color: accent),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '${agentMultistepTr(locale, 'title')} · ${agentMultistepTr(locale, 'stepsRatio', {'n': widget.steps.length})}',
                                style: TextStyle(
                                  color: textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (widget.isApplied && !widget.isUndone)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle, size: 16, color: statusOk),
                              const SizedBox(width: 4),
                              Text(
                                agentMultistepTr(locale, 'appliedBadge'),
                                style: TextStyle(color: statusOk, fontSize: 12),
                              ),
                            ],
                          ),
                        if (widget.isUndone)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.undo, size: 16, color: statusInfo),
                              const SizedBox(width: 4),
                              Text(
                                agentMultistepTr(locale, 'undoneBadge'),
                                style: TextStyle(color: statusInfo, fontSize: 12),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (widget.pendingReplacePrompt != null) ...[
                      Container(
                        padding: const EdgeInsetsDirectional.all(8),
                        decoration: BoxDecoration(
                          color: surfaceRaised,
                          border: Border.all(color: statusWarn),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              agentMultistepTr(locale, 'replaceBanner'),
                              style: TextStyle(color: textPrimary, fontSize: 13),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                touchBtn(
                                  key: const Key('agent-multistep-replace-confirm'),
                                  onPressed: widget.onReplaceConfirm,
                                  child: Text(agentMultistepTr(locale, 'replaceBtn')),
                                ),
                                touchBtn(
                                  key: const Key('agent-multistep-replace-keep'),
                                  onPressed: widget.onReplaceKeep,
                                  child: Text(agentMultistepTr(locale, 'keepBtn')),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    if (widget.bannerError != null ||
                        widget.preview?.errorMessage != null) ...[
                      Semantics(
                        liveRegion: true,
                        child: Container(
                          padding: const EdgeInsetsDirectional.all(8),
                          decoration: BoxDecoration(
                            color: surfaceRaised,
                            border: Border.all(color: statusError),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.error_outline, size: 18, color: statusError),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  widget.bannerError ?? widget.preview!.errorMessage!,
                                  style: TextStyle(color: textPrimary, fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    if (widget.steps.isEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.symmetric(vertical: 12),
                        child: Text(
                          agentMultistepTr(locale, 'emptyState'),
                          style: TextStyle(color: textSecondary, fontSize: 13),
                        ),
                      )
                    else
                      for (var i = 0; i < widget.steps.length; i++) ...[
                        _buildStepRow(
                          index: i,
                          step: widget.steps[i],
                          result: resultsByUid[widget.steps[i].uid],
                          locale: locale,
                          opName: opLabel(widget.steps[i].action),
                          surfaceRaised: surfaceRaised,
                          hairline: hairline,
                          textPrimary: textPrimary,
                          textSecondary: textSecondary,
                          statusOk: statusOk,
                          statusWarn: statusWarn,
                          statusError: statusError,
                          statusInfo: statusInfo,
                          touchBtn: touchBtn,
                        ),
                        const SizedBox(height: 6),
                      ],

                    if (widget.canRestoreRemoved) ...[
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: touchBtn(
                          key: const Key('agent-multistep-restore'),
                          onPressed: widget.isBusy ? null : widget.onRestoreRemoved,
                          child: Text(agentMultistepTr(locale, 'restore')),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    if (overall != null) ...[
                      WorkbenchLtrMedia(
                        child: Text(
                          agentMultistepTr(locale, 'diffSummary', {
                            'a': overall.added.length,
                            'm': overall.modified.length,
                            'r': overall.removed.length,
                          }),
                          style: TextStyle(color: textSecondary, fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ] else if (widget.preview != null &&
                        widget.preview!.errorCode == null &&
                        !widget.preview!.hasChanges &&
                        widget.steps.isNotEmpty) ...[
                      Text(
                        agentMultistepTr(locale, 'noTimelineChange'),
                        style: TextStyle(color: statusWarn, fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                    ],

                    if (!widget.isApplied) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final sampleKey in const [
                            'sampleSplit',
                            'sampleGain',
                            'sampleDissolve',
                            'sampleCaption',
                          ])
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: textSecondary,
                                  side: BorderSide(color: hairline),
                                ),
                                onPressed: widget.isBusy
                                    ? null
                                    : () {
                                        _addController.text =
                                            agentMultistepTr(locale, sampleKey);
                                      },
                                child: Text(agentMultistepTr(locale, sampleKey)),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('agent-multistep-add-input'),
                        controller: _addController,
                        style: TextStyle(color: textPrimary),
                        decoration: InputDecoration(
                          hintText: agentMultistepTr(locale, 'addHint'),
                          hintStyle: TextStyle(color: textSecondary),
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                        minLines: 1,
                        maxLines: 2,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          touchBtn(
                            key: const Key('agent-multistep-add'),
                            onPressed: widget.isBusy ? null : _submitAdd,
                            child: Text(agentMultistepTr(locale, 'addBtn')),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        touchBtn(
                          key: const Key('agent-multistep-confirm'),
                          primary: true,
                          onPressed: widget.canConfirm && !widget.isBusy
                              ? widget.onConfirm
                              : null,
                          child: Text(confirmLabel),
                        ),
                        if (widget.needsRepreview)
                          touchBtn(
                            key: const Key('agent-multistep-repreview'),
                            onPressed: widget.isBusy ? null : widget.onRepreview,
                            child: Text(agentMultistepTr(locale, 'repreview')),
                          ),
                        if (widget.isApplied)
                          touchBtn(
                            key: const Key('agent-multistep-undo'),
                            onPressed: widget.canUndo && !widget.isBusy
                                ? widget.onUndo
                                : null,
                            child: Text(agentMultistepTr(locale, 'undo')),
                          ),
                        if (widget.isApplied && widget.isUndone)
                          touchBtn(
                            key: const Key('agent-multistep-redo'),
                            onPressed: widget.canRedo && !widget.isBusy
                                ? widget.onRedo
                                : null,
                            child: Text(agentMultistepTr(locale, 'redo')),
                          ),
                        touchBtn(
                          key: const Key('agent-multistep-discard'),
                          onPressed: widget.isBusy ? null : widget.onDiscard,
                          child: Text(agentMultistepTr(locale, 'discard')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepRow({
    required int index,
    required AgentMultistepStep step,
    required AgentMultistepStepResult? result,
    required StudioUiLocale locale,
    required String opName,
    required Color surfaceRaised,
    required Color hairline,
    required Color textPrimary,
    required Color textSecondary,
    required Color statusOk,
    required Color statusWarn,
    required Color statusError,
    required Color statusInfo,
    required Widget Function({
      required Key key,
      required VoidCallback? onPressed,
      required Widget child,
      bool primary,
    }) touchBtn,
  }) {
    final status = result?.status ?? AgentMultistepStepStatus.unchecked;
    final (IconData icon, Color color, String statusText) = switch (status) {
      AgentMultistepStepStatus.ok => (
          Icons.check_circle_outline,
          statusOk,
          agentMultistepTr(locale, 'statusOk'),
        ),
      AgentMultistepStepStatus.noChange => (
          Icons.remove_circle_outline,
          statusWarn,
          agentMultistepTr(locale, 'statusNoChange'),
        ),
      AgentMultistepStepStatus.error => (
          Icons.error_outline,
          statusError,
          agentMultistepTr(locale, 'statusError'),
        ),
      AgentMultistepStepStatus.unchecked => (
          Icons.hourglass_empty,
          statusInfo,
          agentMultistepTr(locale, 'statusUnchecked'),
        ),
    };

    final isEditing = _editingUid == step.uid;
    final isExpanded = _expandedUids.contains(step.uid);

    return Container(
      key: Key('agent-multistep-row-${step.uid}'),
      padding: const EdgeInsetsDirectional.all(8),
      decoration: BoxDecoration(
        color: surfaceRaised,
        border: Border.all(
          color: status == AgentMultistepStepStatus.error ? statusError : hairline,
        ),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              Text(
                '${index + 1}. $opName',
                style: TextStyle(
                  color: textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              Text(
                statusText,
                style: TextStyle(color: color, fontSize: 12),
              ),
              if (result != null && result.targetLabel.isNotEmpty)
                WorkbenchLtrMedia(
                  child: Text(
                    result.targetLabel,
                    style: TextStyle(color: textSecondary, fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            step.rawText,
            style: TextStyle(color: textPrimary, fontSize: 13),
          ),
          if (result?.errorMessage != null) ...[
            const SizedBox(height: 4),
            Text(
              result!.errorMessage!,
              style: TextStyle(color: statusError, fontSize: 12),
            ),
          ],
          if (isEditing) ...[
            const SizedBox(height: 6),
            TextField(
              key: Key('agent-multistep-edit-field-${step.uid}'),
              controller: _editControllers[step.uid],
              style: TextStyle(color: textPrimary),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                touchBtn(
                  key: Key('agent-multistep-edit-save-${step.uid}'),
                  onPressed: () => _saveEdit(step.uid),
                  child: Text(agentMultistepTr(locale, 'save')),
                ),
                touchBtn(
                  key: Key('agent-multistep-edit-cancel-${step.uid}'),
                  onPressed: () => setState(() => _editingUid = null),
                  child: Text(agentMultistepTr(locale, 'cancel')),
                ),
              ],
            ),
          ] else if (!widget.isApplied) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                touchBtn(
                  key: Key('agent-multistep-edit-${step.uid}'),
                  onPressed: widget.isBusy ? null : () => _startEdit(step),
                  child: Text(agentMultistepTr(locale, 'edit')),
                ),
                touchBtn(
                  key: Key('agent-multistep-up-${step.uid}'),
                  onPressed: widget.isBusy || index == 0
                      ? null
                      : () => widget.onMoveStep(step.uid, -1),
                  child: Text(agentMultistepTr(locale, 'moveUp')),
                ),
                touchBtn(
                  key: Key('agent-multistep-down-${step.uid}'),
                  onPressed: widget.isBusy || index == widget.steps.length - 1
                      ? null
                      : () => widget.onMoveStep(step.uid, 1),
                  child: Text(agentMultistepTr(locale, 'moveDown')),
                ),
                touchBtn(
                  key: Key('agent-multistep-remove-${step.uid}'),
                  onPressed: widget.isBusy
                      ? null
                      : () => widget.onRemoveStep(step.uid),
                  child: Text(agentMultistepTr(locale, 'remove')),
                ),
                if (result?.diff != null)
                  touchBtn(
                    key: Key('agent-multistep-expand-${step.uid}'),
                    onPressed: () => setState(() {
                      if (isExpanded) {
                        _expandedUids.remove(step.uid);
                      } else {
                        _expandedUids.add(step.uid);
                      }
                    }),
                    child: Text(agentMultistepTr(locale, 'details')),
                  ),
              ],
            ),
          ],
          if (isExpanded && result?.diff != null) ...[
            const SizedBox(height: 6),
            WorkbenchLtrMedia(
              child: Text(
                '+${result!.diff!.added.length} / ~${result.diff!.modified.length} / -${result.diff!.removed.length}',
                style: TextStyle(color: textSecondary, fontSize: 12),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
