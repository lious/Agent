/// 5-locale strongly-typed catalog for PEC ②-c2-a nested compound editing UI.
/// Web-safe strongly-typed 5-locale catalog with no hardcoded colors.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

enum NestedCompoundEditorTextKey {
  mainTimeline,
  compoundClip,
  enterCompound,
  backToParent,
  returnToMainTimeline,
  localTime,
  mainTime,
  apply,
  cancel,
  nameLabel,
  enable,
  disable,
  enabledStatus,
  disabledStatus,
  undo,
  redo,
  adjustmentLayer,
  outOfParentRange,
  emptySequence,
  positionedToStart,
  playheadOutOfRange,
  jumpToCompoundStart,
  disabledAncestorNotice,
  sharedInstanceNotice,
  inspectorRedirectNotice,
  shortcutReturnMainNotice,
  prevFrame,
  nextFrame,
  currentContainerToggle,
  errNotFound,
  errCycle,
  errDepth,
  errHistoricalVersion,
  errSpeedUnsupported,
  errInvalidRange,
  errLegacyActive,
  errNewEditorActive,
  errLocked,
  errDuplicateId,
  errStalePath,
  errReadOnly,
  errActivePanelOrTx,
  errTransitionConflict,
  errDurationSideEffect,
  errInvalidName,
  errInvalidTime,
  errWriteFailed,
}

final class NestedCompoundEditorI18n {
  const NestedCompoundEditorI18n._();

  static StudioUiLocale localeOf(BuildContext context) {
    return WorkbenchLocaleScope.maybeOf(context)?.locale ??
        StudioUiLocale.zhHans;
  }

  static TextDirection chromeDirectionOf(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    if (store != null) return store.chromeDirection;
    return TextDirection.ltr;
  }

  static String tr(
    BuildContext context,
    NestedCompoundEditorTextKey key, [
    Map<String, String> args = const {},
  ]) => message(key, localeOf(context), args);

  static String message(
    NestedCompoundEditorTextKey key,
    StudioUiLocale locale, [
    Map<String, String> args = const {},
  ]) {
    final table = switch (locale) {
      StudioUiLocale.zhHans => _zhHans,
      StudioUiLocale.en => _en,
      StudioUiLocale.ja => _ja,
      StudioUiLocale.es => _es,
      StudioUiLocale.ar => _ar,
    };
    var text = table[key] ?? _zhHans[key]!;
    for (final entry in args.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value);
    }
    return text;
  }

  static const Map<NestedCompoundEditorTextKey, String> _zhHans = {
    NestedCompoundEditorTextKey.mainTimeline: '主时间线',
    NestedCompoundEditorTextKey.compoundClip: '复合片段',
    NestedCompoundEditorTextKey.enterCompound: '进入复合片段',
    NestedCompoundEditorTextKey.backToParent: '返回上一层',
    NestedCompoundEditorTextKey.returnToMainTimeline: '返回主时间线',
    NestedCompoundEditorTextKey.localTime: '本层时间：{time}',
    NestedCompoundEditorTextKey.mainTime: '主时间线时间：{time}',
    NestedCompoundEditorTextKey.apply: '应用',
    NestedCompoundEditorTextKey.cancel: '取消',
    NestedCompoundEditorTextKey.nameLabel: '片段名称',
    NestedCompoundEditorTextKey.enable: '启用',
    NestedCompoundEditorTextKey.disable: '停用',
    NestedCompoundEditorTextKey.enabledStatus: '已启用',
    NestedCompoundEditorTextKey.disabledStatus: '已停用',
    NestedCompoundEditorTextKey.undo: '撤销',
    NestedCompoundEditorTextKey.redo: '重做',
    NestedCompoundEditorTextKey.adjustmentLayer: '调节层',
    NestedCompoundEditorTextKey.outOfParentRange: '当前父级范围外',
    NestedCompoundEditorTextKey.emptySequence: '当前复合片段内没有可编辑片段',
    NestedCompoundEditorTextKey.positionedToStart: '已定位到复合片段起点',
    NestedCompoundEditorTextKey.playheadOutOfRange: '主时间线游标已超出当前复合片段',
    NestedCompoundEditorTextKey.jumpToCompoundStart: '定位到当前复合片段起点',
    NestedCompoundEditorTextKey.disabledAncestorNotice:
        '此复合片段或其上层已停用，节目画面中不可见',
    NestedCompoundEditorTextKey.sharedInstanceNotice:
        '其他实例保持各自固定版本，本次修改沿当前路径生效',
    NestedCompoundEditorTextKey.inspectorRedirectNotice:
        '当前正在编辑复合片段，请使用下方时间线；修改外层属性请返回主时间线',
    NestedCompoundEditorTextKey.shortcutReturnMainNotice:
        '请返回主时间线后再执行此操作',
    NestedCompoundEditorTextKey.prevFrame: '前一帧',
    NestedCompoundEditorTextKey.nextFrame: '后一帧',
    NestedCompoundEditorTextKey.currentContainerToggle: '当前复合片段',
    NestedCompoundEditorTextKey.errNotFound: '未在当前层找到目标复合片段',
    NestedCompoundEditorTextKey.errCycle: '检测到循环嵌套，已拒绝进入',
    NestedCompoundEditorTextKey.errDepth: '嵌套深度超过上限（最多 8 层）',
    NestedCompoundEditorTextKey.errHistoricalVersion:
        '此复合片段引用历史固定版本，请使用只读入口查看',
    NestedCompoundEditorTextKey.errSpeedUnsupported:
        '当前版本暂不支持编辑变速复合片段',
    NestedCompoundEditorTextKey.errInvalidRange: '复合片段可见时间范围无效',
    NestedCompoundEditorTextKey.errLegacyActive: '请先退出旧嵌套视图再进入复合片段编辑',
    NestedCompoundEditorTextKey.errNewEditorActive: '请先退出当前复合片段编辑界面',
    NestedCompoundEditorTextKey.errLocked: '轨道或字段已锁定，已拒绝修改',
    NestedCompoundEditorTextKey.errDuplicateId: '文档存在重复片段标识，已拒绝写回',
    NestedCompoundEditorTextKey.errStalePath: '嵌套路径已变更或版本过期，未写回',
    NestedCompoundEditorTextKey.errReadOnly: '当前工程为只读，无法写回修改',
    NestedCompoundEditorTextKey.errActivePanelOrTx:
        '请先完成或取消当前面板编辑后再修改复合片段',
    NestedCompoundEditorTextKey.errTransitionConflict:
        '工程存在转场冲突，当前写回被拒绝',
    NestedCompoundEditorTextKey.errDurationSideEffect:
        '检测到意外时长或位置变化，已放弃本次写回',
    NestedCompoundEditorTextKey.errInvalidName:
        '名称去除空白后须为 1 至 120 个字符且不含换行或控制字符',
    NestedCompoundEditorTextKey.errInvalidTime:
        '请输入当前可见范围内的非负秒数（最多 6 位小数）',
    NestedCompoundEditorTextKey.errWriteFailed: '写回失败，请检查工程状态',
  };

  static const Map<NestedCompoundEditorTextKey, String> _en = {
    NestedCompoundEditorTextKey.mainTimeline: 'Main Timeline',
    NestedCompoundEditorTextKey.compoundClip: 'Compound Clip',
    NestedCompoundEditorTextKey.enterCompound: 'Enter Compound Clip',
    NestedCompoundEditorTextKey.backToParent: 'Back to Parent',
    NestedCompoundEditorTextKey.returnToMainTimeline: 'Return to Main Timeline',
    NestedCompoundEditorTextKey.localTime: 'Layer Time: {time}',
    NestedCompoundEditorTextKey.mainTime: 'Main Timeline: {time}',
    NestedCompoundEditorTextKey.apply: 'Apply',
    NestedCompoundEditorTextKey.cancel: 'Cancel',
    NestedCompoundEditorTextKey.nameLabel: 'Clip Name',
    NestedCompoundEditorTextKey.enable: 'Enable',
    NestedCompoundEditorTextKey.disable: 'Disable',
    NestedCompoundEditorTextKey.enabledStatus: 'Enabled',
    NestedCompoundEditorTextKey.disabledStatus: 'Disabled',
    NestedCompoundEditorTextKey.undo: 'Undo',
    NestedCompoundEditorTextKey.redo: 'Redo',
    NestedCompoundEditorTextKey.adjustmentLayer: 'Adjustment Layer',
    NestedCompoundEditorTextKey.outOfParentRange: 'Outside Parent Range',
    NestedCompoundEditorTextKey.emptySequence:
        'No editable clips in this compound clip',
    NestedCompoundEditorTextKey.positionedToStart:
        'Moved playhead to compound clip start',
    NestedCompoundEditorTextKey.playheadOutOfRange:
        'Main timeline playhead is outside this compound clip',
    NestedCompoundEditorTextKey.jumpToCompoundStart:
        'Jump to Compound Clip Start',
    NestedCompoundEditorTextKey.disabledAncestorNotice:
        'This compound clip or an ancestor is disabled and hidden from program output',
    NestedCompoundEditorTextKey.sharedInstanceNotice:
        'Other instances keep their pinned versions; changes apply along this path only',
    NestedCompoundEditorTextKey.inspectorRedirectNotice:
        'Editing a compound clip; use the timeline below or return to the main timeline for outer properties',
    NestedCompoundEditorTextKey.shortcutReturnMainNotice:
        'Return to the main timeline before running this action',
    NestedCompoundEditorTextKey.prevFrame: 'Prev Frame',
    NestedCompoundEditorTextKey.nextFrame: 'Next Frame',
    NestedCompoundEditorTextKey.currentContainerToggle: 'Current Compound',
    NestedCompoundEditorTextKey.errNotFound:
        'Target compound clip was not found in the current layer',
    NestedCompoundEditorTextKey.errCycle:
        'Cyclic nesting detected; entry refused',
    NestedCompoundEditorTextKey.errDepth:
        'Maximum nesting depth exceeded (up to 8 levels)',
    NestedCompoundEditorTextKey.errHistoricalVersion:
        'This compound clip pins a historical version; use the read-only viewer',
    NestedCompoundEditorTextKey.errSpeedUnsupported:
        'Editing speed-ramped compound clips is not supported yet',
    NestedCompoundEditorTextKey.errInvalidRange:
        'Compound clip visible time range is invalid',
    NestedCompoundEditorTextKey.errLegacyActive:
        'Exit the legacy nested view before opening compound editing',
    NestedCompoundEditorTextKey.errNewEditorActive:
        'Exit the active compound editor first',
    NestedCompoundEditorTextKey.errLocked:
        'Track or field is locked; edit refused',
    NestedCompoundEditorTextKey.errDuplicateId:
        'Duplicate clip ID detected; writeback refused',
    NestedCompoundEditorTextKey.errStalePath:
        'Nested path changed or pinned version is stale',
    NestedCompoundEditorTextKey.errReadOnly:
        'Project is read-only; cannot write back changes',
    NestedCompoundEditorTextKey.errActivePanelOrTx:
        'Finish or cancel the active panel edit before editing compound clips',
    NestedCompoundEditorTextKey.errTransitionConflict:
        'Transition conflict prevented nested writeback',
    NestedCompoundEditorTextKey.errDurationSideEffect:
        'Unexpected duration or position change detected; writeback aborted',
    NestedCompoundEditorTextKey.errInvalidName:
        'Name must be 1 to 120 characters after trimming with no newlines or control characters',
    NestedCompoundEditorTextKey.errInvalidTime:
        'Enter a non-negative seconds value within the visible range (up to 6 decimals)',
    NestedCompoundEditorTextKey.errWriteFailed:
        'Writeback failed; check project state',
  };

  static const Map<NestedCompoundEditorTextKey, String> _ja = {
    NestedCompoundEditorTextKey.mainTimeline: 'メインタイムライン',
    NestedCompoundEditorTextKey.compoundClip: '複合クリップ',
    NestedCompoundEditorTextKey.enterCompound: '複合クリップに入る',
    NestedCompoundEditorTextKey.backToParent: '前の階層へ戻る',
    NestedCompoundEditorTextKey.returnToMainTimeline: 'メインタイムラインへ戻る',
    NestedCompoundEditorTextKey.localTime: '現在階層の時間：{time}',
    NestedCompoundEditorTextKey.mainTime: 'メインタイムライン：{time}',
    NestedCompoundEditorTextKey.apply: '適用',
    NestedCompoundEditorTextKey.cancel: 'キャンセル',
    NestedCompoundEditorTextKey.nameLabel: 'クリップ名',
    NestedCompoundEditorTextKey.enable: '有効化',
    NestedCompoundEditorTextKey.disable: '無効化',
    NestedCompoundEditorTextKey.enabledStatus: '有効',
    NestedCompoundEditorTextKey.disabledStatus: '無効',
    NestedCompoundEditorTextKey.undo: '元に戻す',
    NestedCompoundEditorTextKey.redo: 'やり直し',
    NestedCompoundEditorTextKey.adjustmentLayer: '調整レイヤー',
    NestedCompoundEditorTextKey.outOfParentRange: '親の可視範囲外',
    NestedCompoundEditorTextKey.emptySequence: '編集可能なクリップがありません',
    NestedCompoundEditorTextKey.positionedToStart:
        '複合クリップの開始位置へ移動しました',
    NestedCompoundEditorTextKey.playheadOutOfRange:
        'メインタイムラインの再生ヘッドが範囲外です',
    NestedCompoundEditorTextKey.jumpToCompoundStart: '複合クリップの開始へ移動',
    NestedCompoundEditorTextKey.disabledAncestorNotice:
        'この複合クリップまたは上位階層が無効のため出力に表示されません',
    NestedCompoundEditorTextKey.sharedInstanceNotice:
        '他のインスタンスは固定版を維持し、この経路のみ更新されます',
    NestedCompoundEditorTextKey.inspectorRedirectNotice:
        '複合クリップを編集中です。下のタイムラインを使うかメインタイムラインへ戻ってください',
    NestedCompoundEditorTextKey.shortcutReturnMainNotice:
        'この操作はメインタイムラインへ戻ってから実行してください',
    NestedCompoundEditorTextKey.prevFrame: '前のフレーム',
    NestedCompoundEditorTextKey.nextFrame: '次のフレーム',
    NestedCompoundEditorTextKey.currentContainerToggle: '現在の複合クリップ',
    NestedCompoundEditorTextKey.errNotFound:
        '現在の階層に対象の複合クリップが見つかりません',
    NestedCompoundEditorTextKey.errCycle: '循環ネストを検出したため拒否しました',
    NestedCompoundEditorTextKey.errDepth: 'ネスト深度の上限（最大 8 階層）を超えています',
    NestedCompoundEditorTextKey.errHistoricalVersion:
        '履歴固定版を参照しています。読み取り専用ビューで確認してください',
    NestedCompoundEditorTextKey.errSpeedUnsupported:
        '現在のバージョンでは可変速度の複合クリップ編集に未対応です',
    NestedCompoundEditorTextKey.errInvalidRange: '可視時間範囲が無効です',
    NestedCompoundEditorTextKey.errLegacyActive:
        '旧ネストビューを閉じてから入ってください',
    NestedCompoundEditorTextKey.errNewEditorActive:
        '現在の複合クリップ編集を終了してください',
    NestedCompoundEditorTextKey.errLocked:
        'トラックまたは項目がロックされているため拒否しました',
    NestedCompoundEditorTextKey.errDuplicateId:
        '重複したクリップ ID があるため書き戻しを拒否しました',
    NestedCompoundEditorTextKey.errStalePath:
        'ネスト経路またはバージョンが古いため書き戻せません',
    NestedCompoundEditorTextKey.errReadOnly:
        '読み取り専用プロジェクトのため書き戻せません',
    NestedCompoundEditorTextKey.errActivePanelOrTx:
        '現在のパネル編集を確定またはキャンセルしてください',
    NestedCompoundEditorTextKey.errTransitionConflict:
        'トランジション競合により書き戻しが拒否されました',
    NestedCompoundEditorTextKey.errDurationSideEffect:
        '予期しない尺または位置の変化を検出したため中止しました',
    NestedCompoundEditorTextKey.errInvalidName:
        '名前は空白除去後 1〜120 文字で改行・制御文字を含めないでください',
    NestedCompoundEditorTextKey.errInvalidTime:
        '可視範囲内の非負の秒数（小数 6 桁以内）を入力してください',
    NestedCompoundEditorTextKey.errWriteFailed: '書き戻しに失敗しました',
  };

  static const Map<NestedCompoundEditorTextKey, String> _es = {
    NestedCompoundEditorTextKey.mainTimeline: 'Línea de tiempo principal',
    NestedCompoundEditorTextKey.compoundClip: 'Clip compuesto',
    NestedCompoundEditorTextKey.enterCompound: 'Entrar al clip compuesto',
    NestedCompoundEditorTextKey.backToParent: 'Volver al nivel anterior',
    NestedCompoundEditorTextKey.returnToMainTimeline:
        'Volver a la línea de tiempo principal',
    NestedCompoundEditorTextKey.localTime: 'Tiempo del nivel: {time}',
    NestedCompoundEditorTextKey.mainTime: 'Tiempo principal: {time}',
    NestedCompoundEditorTextKey.apply: 'Aplicar',
    NestedCompoundEditorTextKey.cancel: 'Cancelar',
    NestedCompoundEditorTextKey.nameLabel: 'Nombre del clip',
    NestedCompoundEditorTextKey.enable: 'Activar',
    NestedCompoundEditorTextKey.disable: 'Desactivar',
    NestedCompoundEditorTextKey.enabledStatus: 'Activo',
    NestedCompoundEditorTextKey.disabledStatus: 'Desactivado',
    NestedCompoundEditorTextKey.undo: 'Deshacer',
    NestedCompoundEditorTextKey.redo: 'Rehacer',
    NestedCompoundEditorTextKey.adjustmentLayer: 'Capa de ajuste',
    NestedCompoundEditorTextKey.outOfParentRange: 'Fuera del rango padre',
    NestedCompoundEditorTextKey.emptySequence:
        'No hay clips editables en este clip compuesto',
    NestedCompoundEditorTextKey.positionedToStart:
        'Cabezal movido al inicio del clip compuesto',
    NestedCompoundEditorTextKey.playheadOutOfRange:
        'El cabezal principal está fuera de este clip compuesto',
    NestedCompoundEditorTextKey.jumpToCompoundStart:
        'Ir al inicio del clip compuesto',
    NestedCompoundEditorTextKey.disabledAncestorNotice:
        'Este clip compuesto o un ancestro está desactivado y no se muestra en la salida',
    NestedCompoundEditorTextKey.sharedInstanceNotice:
        'Las demás instancias conservan su versión fija; este cambio solo aplica a esta ruta',
    NestedCompoundEditorTextKey.inspectorRedirectNotice:
        'Editando un clip compuesto; usa la línea de tiempo inferior o vuelve a la principal para propiedades externas',
    NestedCompoundEditorTextKey.shortcutReturnMainNotice:
        'Vuelve a la línea de tiempo principal para ejecutar esta acción',
    NestedCompoundEditorTextKey.prevFrame: 'Fotograma anterior',
    NestedCompoundEditorTextKey.nextFrame: 'Fotograma siguiente',
    NestedCompoundEditorTextKey.currentContainerToggle: 'Clip compuesto actual',
    NestedCompoundEditorTextKey.errNotFound:
        'No se encontró el clip compuesto en el nivel actual',
    NestedCompoundEditorTextKey.errCycle:
        'Se detectó anidación cíclica; entrada rechazada',
    NestedCompoundEditorTextKey.errDepth:
        'Se superó la profundidad máxima de anidación (8 niveles)',
    NestedCompoundEditorTextKey.errHistoricalVersion:
        'Este clip compuesto fija una versión histórica; usa el visor de solo lectura',
    NestedCompoundEditorTextKey.errSpeedUnsupported:
        'La edición de clips compuestos con cambio de velocidad aún no está admitida',
    NestedCompoundEditorTextKey.errInvalidRange:
        'El rango visible del clip compuesto no es válido',
    NestedCompoundEditorTextKey.errLegacyActive:
        'Sal primero de la vista anidada anterior',
    NestedCompoundEditorTextKey.errNewEditorActive:
        'Sal primero del editor de clips compuestos actual',
    NestedCompoundEditorTextKey.errLocked:
        'La pista o el campo está bloqueado; cambio rechazado',
    NestedCompoundEditorTextKey.errDuplicateId:
        'ID de clip duplicado; escritura rechazada',
    NestedCompoundEditorTextKey.errStalePath:
        'La ruta anidada cambió o la versión fijada está desactualizada',
    NestedCompoundEditorTextKey.errReadOnly:
        'El proyecto es de solo lectura',
    NestedCompoundEditorTextKey.errActivePanelOrTx:
        'Finaliza o cancela la edición de panel activa primero',
    NestedCompoundEditorTextKey.errTransitionConflict:
        'Conflicto de transición impidió la escritura',
    NestedCompoundEditorTextKey.errDurationSideEffect:
        'Se detectó un cambio inesperado de duración o posición; escritura cancelada',
    NestedCompoundEditorTextKey.errInvalidName:
        'El nombre debe tener entre 1 y 120 caracteres sin saltos de línea ni caracteres de control',
    NestedCompoundEditorTextKey.errInvalidTime:
        'Introduce segundos no negativos dentro del rango visible (hasta 6 decimales)',
    NestedCompoundEditorTextKey.errWriteFailed: 'Error al escribir cambios',
  };

  static const Map<NestedCompoundEditorTextKey, String> _ar = {
    NestedCompoundEditorTextKey.mainTimeline: 'الخط الزمني الرئيسي',
    NestedCompoundEditorTextKey.compoundClip: 'مقطع مركّب',
    NestedCompoundEditorTextKey.enterCompound: 'فتح المقطع المركّب',
    NestedCompoundEditorTextKey.backToParent: 'العودة للمستوى السابق',
    NestedCompoundEditorTextKey.returnToMainTimeline:
        'العودة إلى الخط الزمني الرئيسي',
    NestedCompoundEditorTextKey.localTime: 'وقت المستوى: {time}',
    NestedCompoundEditorTextKey.mainTime: 'الوقت الرئيسي: {time}',
    NestedCompoundEditorTextKey.apply: 'تطبيق',
    NestedCompoundEditorTextKey.cancel: 'إلغاء',
    NestedCompoundEditorTextKey.nameLabel: 'اسم المقطع',
    NestedCompoundEditorTextKey.enable: 'تفعيل',
    NestedCompoundEditorTextKey.disable: 'تعطيل',
    NestedCompoundEditorTextKey.enabledStatus: 'مفعّل',
    NestedCompoundEditorTextKey.disabledStatus: 'معطّل',
    NestedCompoundEditorTextKey.undo: 'تراجع',
    NestedCompoundEditorTextKey.redo: 'إعادة',
    NestedCompoundEditorTextKey.adjustmentLayer: 'طبقة تعديل',
    NestedCompoundEditorTextKey.outOfParentRange: 'خارج نطاق المستوى الأب',
    NestedCompoundEditorTextKey.emptySequence:
        'لا توجد مقاطع قابلة للتحرير في هذا المقطع المركّب',
    NestedCompoundEditorTextKey.positionedToStart:
        'تم نقل مؤشر التشغيل إلى بداية المقطع المركّب',
    NestedCompoundEditorTextKey.playheadOutOfRange:
        'مؤشر التشغيل الرئيسي خارج نطاق هذا المقطع المركّب',
    NestedCompoundEditorTextKey.jumpToCompoundStart:
        'الانتقال إلى بداية المقطع المركّب',
    NestedCompoundEditorTextKey.disabledAncestorNotice:
        'هذا المقطع المركّب أو أحد مستوياته العليا معطّل ولا يظهر في العرض',
    NestedCompoundEditorTextKey.sharedInstanceNotice:
        'تحتفظ النسخ الأخرى بإصدارها المثبّت؛ يسري التعديل على هذا المسار فقط',
    NestedCompoundEditorTextKey.inspectorRedirectNotice:
        'جارٍ تحرير مقطع مركّب؛ استخدم الخط الزمني أدناه أو عد للخط الزمني الرئيسي لتعديل الخصائص الخارجية',
    NestedCompoundEditorTextKey.shortcutReturnMainNotice:
        'عد إلى الخط الزمني الرئيسي قبل تنفيذ هذا الإجراء',
    NestedCompoundEditorTextKey.prevFrame: 'الإطار السابق',
    NestedCompoundEditorTextKey.nextFrame: 'الإطار التالي',
    NestedCompoundEditorTextKey.currentContainerToggle: 'المقطع المركّب الحالي',
    NestedCompoundEditorTextKey.errNotFound:
        'لم يتم العثور على المقطع المركّب في المستوى الحالي',
    NestedCompoundEditorTextKey.errCycle:
        'تم اكتشاف تداخل دائري؛ تم رفض الدخول',
    NestedCompoundEditorTextKey.errDepth:
        'تم تجاوز الحد الأقصى لعمق التداخل (8 مستويات)',
    NestedCompoundEditorTextKey.errHistoricalVersion:
        'هذا المقطع يثبّت إصداراً تاريخياً؛ استخدم عارض القراءة فقط',
    NestedCompoundEditorTextKey.errSpeedUnsupported:
        'تحرير المقاطع المركّبة متغيرة السرعة غير مدعوم حالياً',
    NestedCompoundEditorTextKey.errInvalidRange:
        'النطاق الزمني المرئي للمقطع المركّب غير صالح',
    NestedCompoundEditorTextKey.errLegacyActive:
        'أغلق عرض التداخل القديم أولاً',
    NestedCompoundEditorTextKey.errNewEditorActive:
        'أغلق محرر المقاطع المركّبة الحالي أولاً',
    NestedCompoundEditorTextKey.errLocked:
        'المسار أو الحقل مقفل؛ تم رفض التعديل',
    NestedCompoundEditorTextKey.errDuplicateId:
        'تم اكتشاف معرّف مقطع مكرر؛ تم رفض الحفظ',
    NestedCompoundEditorTextKey.errStalePath:
        'تغيّر المسار أو أصبح الإصدار المثبّت قديماً',
    NestedCompoundEditorTextKey.errReadOnly:
        'المشروع للقراءة فقط ولا يمكن حفظ التعديلات',
    NestedCompoundEditorTextKey.errActivePanelOrTx:
        'أنهِ أو ألغِ تحرير اللوحة النشطة أولاً',
    NestedCompoundEditorTextKey.errTransitionConflict:
        'تعارض الانتقالات منع حفظ التعديل',
    NestedCompoundEditorTextKey.errDurationSideEffect:
        'تم اكتشاف تغيّر غير متوقع في المدة أو الموضع؛ تم إلغاء الحفظ',
    NestedCompoundEditorTextKey.errInvalidName:
        'يجب أن يكون الاسم بين 1 و120 حرفاً دون أسطر جديدة أو رموز تحكم',
    NestedCompoundEditorTextKey.errInvalidTime:
        'أدخل ثواني غير سالبة ضمن النطاق المرئي (حتى 6 خانات عشرية)',
    NestedCompoundEditorTextKey.errWriteFailed: 'تعذّر حفظ التعديلات',
  };
}
