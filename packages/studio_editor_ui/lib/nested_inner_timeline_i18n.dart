import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

/// Fixed localization keys for PEC ②-c2-b1 nested inner multi-track timeline.
enum NestedInnerTimelineTextKey {
  title,
  split,
  delete,
  rippleDelete,
  duplicate,
  snap,
  zoomIn,
  zoomOut,
  nudgePrev,
  nudgeNext,
  start,
  inPoint,
  outPoint,
  apply,
  moveHandle,
  leftHandle,
  rightHandle,
  shortClips,
  hiddenByParent,
  locked,
  disabled,
  errPlayhead,
  errNoClip,
  errSplit,
  errContainerBounds,
  errOverlap,
  errSourceStart,
  errSourceEnd,
  errMinDuration,
  errInvalidInput,
  errStale,
  errHistorical,
  errAnimation,
  errSpeed,
  errLinked,
  errAnchored,
  errProfessional,
  errCaption,
  errTrackItem,
  errNoSelection,
  errNoRoomForDuplicate,
}

/// Five-locale catalog (zh-CN / en / ja / es / ar) for [NestedInnerTimeline].
/// Reads [WorkbenchLocaleScope.maybeOf] directly with no runtimeType usage.
final class NestedInnerTimelineI18n {
  const NestedInnerTimelineI18n._();

  static StudioUiLocale localeOf(BuildContext context) {
    return WorkbenchLocaleScope.maybeOf(context)?.locale ??
        StudioUiLocale.zhHans;
  }

  static String tr(
    BuildContext context,
    NestedInnerTimelineTextKey key, [
    Map<String, String> args = const {},
  ]) {
    return message(key, localeOf(context), args);
  }

  static String message(
    NestedInnerTimelineTextKey key,
    StudioUiLocale locale, [
    Map<String, String> args = const {},
  ]) {
    final table = _tables[locale] ?? _zhHans;
    var text = table[key] ?? _zhHans[key]!;
    if (args.isNotEmpty) {
      for (final e in args.entries) {
        text = text.replaceAll('{${e.key}}', e.value);
      }
    }
    return text;
  }

  static NestedInnerTimelineTextKey? errorKeyForCode(String code) {
    switch (code) {
      case 'errPlayhead':
        return NestedInnerTimelineTextKey.errPlayhead;
      case 'errNoClip':
        return NestedInnerTimelineTextKey.errNoClip;
      case 'errSplit':
        return NestedInnerTimelineTextKey.errSplit;
      case 'errContainerBounds':
        return NestedInnerTimelineTextKey.errContainerBounds;
      case 'errOverlap':
      case 'COLLISION':
        return NestedInnerTimelineTextKey.errOverlap;
      case 'errSourceStart':
        return NestedInnerTimelineTextKey.errSourceStart;
      case 'errSourceEnd':
      case 'SOURCE_OUT_OF_RANGE':
        return NestedInnerTimelineTextKey.errSourceEnd;
      case 'errMinDuration':
        return NestedInnerTimelineTextKey.errMinDuration;
      case 'errInvalidInput':
        return NestedInnerTimelineTextKey.errInvalidInput;
      case 'errStale':
        return NestedInnerTimelineTextKey.errStale;
      case 'errHistorical':
        return NestedInnerTimelineTextKey.errHistorical;
      case 'errAnimation':
      case 'UNSUPPORTED_EDIT_TECHNIQUE':
        return NestedInnerTimelineTextKey.errAnimation;
      case 'errSpeed':
        return NestedInnerTimelineTextKey.errSpeed;
      case 'errLinked':
        return NestedInnerTimelineTextKey.errLinked;
      case 'errAnchored':
        return NestedInnerTimelineTextKey.errAnchored;
      case 'errProfessional':
        return NestedInnerTimelineTextKey.errProfessional;
      case 'errCaption':
        return NestedInnerTimelineTextKey.errCaption;
      case 'errTrackItem':
        return NestedInnerTimelineTextKey.errTrackItem;
      case 'errNoSelection':
        return NestedInnerTimelineTextKey.errNoSelection;
      case 'errNoRoomForDuplicate':
        return NestedInnerTimelineTextKey.errNoRoomForDuplicate;
      default:
        return null;
    }
  }

  static const Map<StudioUiLocale, Map<NestedInnerTimelineTextKey, String>>
      _tables = {
    StudioUiLocale.zhHans: _zhHans,
    StudioUiLocale.en: _en,
    StudioUiLocale.ja: _ja,
    StudioUiLocale.es: _es,
    StudioUiLocale.ar: _ar,
  };

  static const Map<NestedInnerTimelineTextKey, String> _zhHans = {
    NestedInnerTimelineTextKey.title: '内层多轨时间线',
    NestedInnerTimelineTextKey.split: '分割',
    NestedInnerTimelineTextKey.delete: '删除',
    NestedInnerTimelineTextKey.rippleDelete: '波纹删除',
    NestedInnerTimelineTextKey.duplicate: '复制',
    NestedInnerTimelineTextKey.snap: '吸附',
    NestedInnerTimelineTextKey.zoomIn: '放大',
    NestedInnerTimelineTextKey.zoomOut: '缩小',
    NestedInnerTimelineTextKey.nudgePrev: '前移一帧',
    NestedInnerTimelineTextKey.nudgeNext: '后移一帧',
    NestedInnerTimelineTextKey.start: '起点(秒)',
    NestedInnerTimelineTextKey.inPoint: '入点(秒)',
    NestedInnerTimelineTextKey.outPoint: '出点(秒)',
    NestedInnerTimelineTextKey.apply: '应用',
    NestedInnerTimelineTextKey.moveHandle: '拖动移动',
    NestedInnerTimelineTextKey.leftHandle: '左修剪',
    NestedInnerTimelineTextKey.rightHandle: '右修剪',
    NestedInnerTimelineTextKey.shortClips: '短片段选择',
    NestedInnerTimelineTextKey.hiddenByParent: '父级不可见',
    NestedInnerTimelineTextKey.locked: '已锁定',
    NestedInnerTimelineTextKey.disabled: '已停用',
    NestedInnerTimelineTextKey.errPlayhead: '请将播放头移到当前复合片段内',
    NestedInnerTimelineTextKey.errNoClip: '播放头处没有可分割的片段',
    NestedInnerTimelineTextKey.errSplit: '分割位置必须位于片段内部，且两侧至少保留一帧',
    NestedInnerTimelineTextKey.errContainerBounds:
        '超出当前复合片段的时长范围。请缩短片段或调整位置。',
    NestedInnerTimelineTextKey.errOverlap: '与同一轨道上的片段重叠，未做修改。',
    NestedInnerTimelineTextKey.errSourceStart: '已到达素材起点，无法继续扩展。',
    NestedInnerTimelineTextKey.errSourceEnd: '已到达素材或子片段的终点，无法继续扩展。',
    NestedInnerTimelineTextKey.errMinDuration: '片段至少需要保留一帧。',
    NestedInnerTimelineTextKey.errInvalidInput: '请输入有效的非负秒数（最多 6 位小数）。',
    NestedInnerTimelineTextKey.errStale: '内容已变化，请重新操作',
    NestedInnerTimelineTextKey.errHistorical: '该片段引用历史版本，暂不支持在内层分割或修剪。',
    NestedInnerTimelineTextKey.errAnimation: '此片段的动画暂不支持在内层分割或修剪。',
    NestedInnerTimelineTextKey.errSpeed: '含变速或定格的片段暂不支持在内层分割或修剪。',
    NestedInnerTimelineTextKey.errLinked: '已链接的音视频片段暂不支持在内层移动、分割或修剪。',
    NestedInnerTimelineTextKey.errAnchored: '存在字幕或标记锚点的片段暂不支持在内层移动、分割或修剪。',
    NestedInnerTimelineTextKey.errProfessional: '含专业数据或调节层的片段暂不支持在内层分割或修剪。',
    NestedInnerTimelineTextKey.errCaption: '字幕轨道上的片段暂不支持在内层编辑。',
    NestedInnerTimelineTextKey.errTrackItem: '此轨道包含暂不支持编辑的内容',
    NestedInnerTimelineTextKey.errNoSelection: '请先在内层时间线选中一个片段。',
    NestedInnerTimelineTextKey.errNoRoomForDuplicate: '当前轨道右侧没有可容纳副本的空隙。',
  };

  static const Map<NestedInnerTimelineTextKey, String> _en = {
    NestedInnerTimelineTextKey.title: 'Inner Multi-Track Timeline',
    NestedInnerTimelineTextKey.split: 'Split',
    NestedInnerTimelineTextKey.delete: 'Delete',
    NestedInnerTimelineTextKey.rippleDelete: 'Ripple Delete',
    NestedInnerTimelineTextKey.duplicate: 'Duplicate',
    NestedInnerTimelineTextKey.snap: 'Snap',
    NestedInnerTimelineTextKey.zoomIn: 'Zoom In',
    NestedInnerTimelineTextKey.zoomOut: 'Zoom Out',
    NestedInnerTimelineTextKey.nudgePrev: 'Nudge -1f',
    NestedInnerTimelineTextKey.nudgeNext: 'Nudge +1f',
    NestedInnerTimelineTextKey.start: 'Start (s)',
    NestedInnerTimelineTextKey.inPoint: 'In (s)',
    NestedInnerTimelineTextKey.outPoint: 'Out (s)',
    NestedInnerTimelineTextKey.apply: 'Apply',
    NestedInnerTimelineTextKey.moveHandle: 'Move',
    NestedInnerTimelineTextKey.leftHandle: 'Trim In',
    NestedInnerTimelineTextKey.rightHandle: 'Trim Out',
    NestedInnerTimelineTextKey.shortClips: 'Short Clips',
    NestedInnerTimelineTextKey.hiddenByParent: 'Hidden by parent',
    NestedInnerTimelineTextKey.locked: 'Locked',
    NestedInnerTimelineTextKey.disabled: 'Disabled',
    NestedInnerTimelineTextKey.errPlayhead:
        'Move the playhead inside the current compound clip.',
    NestedInnerTimelineTextKey.errNoClip: 'No splittable clip at the playhead.',
    NestedInnerTimelineTextKey.errSplit:
        'Split point must be inside the clip with at least one frame on each side.',
    NestedInnerTimelineTextKey.errContainerBounds:
        'Exceeds the current compound clip duration. Shorten or reposition the clip.',
    NestedInnerTimelineTextKey.errOverlap:
        'Overlaps another clip on the same track. No changes were made.',
    NestedInnerTimelineTextKey.errSourceStart:
        'Reached the start of the source media.',
    NestedInnerTimelineTextKey.errSourceEnd:
        'Reached the end of the source media or child sequence.',
    NestedInnerTimelineTextKey.errMinDuration:
        'A clip must keep at least one frame.',
    NestedInnerTimelineTextKey.errInvalidInput:
        'Enter a valid non-negative number of seconds (up to 6 decimals).',
    NestedInnerTimelineTextKey.errStale:
        'Content changed during editing. Please try again.',
    NestedInnerTimelineTextKey.errHistorical:
        'Clips referencing a historical version cannot be split or trimmed here.',
    NestedInnerTimelineTextKey.errAnimation:
        'Animation on this clip is not yet supported for inner split or trim.',
    NestedInnerTimelineTextKey.errSpeed:
        'Speed-ramped or frozen clips cannot be split or trimmed here yet.',
    NestedInnerTimelineTextKey.errLinked:
        'Linked clips cannot be moved, split, or trimmed here yet.',
    NestedInnerTimelineTextKey.errAnchored:
        'Clips with caption or marker anchors cannot be edited here yet.',
    NestedInnerTimelineTextKey.errProfessional:
        'Clips with professional data or adjustment layers cannot be split or trimmed here.',
    NestedInnerTimelineTextKey.errCaption:
        'Caption track items cannot be edited here.',
    NestedInnerTimelineTextKey.errTrackItem:
        'This track contains unsupported items.',
    NestedInnerTimelineTextKey.errNoSelection:
        'Select a clip in the inner timeline first.',
    NestedInnerTimelineTextKey.errNoRoomForDuplicate:
        'No available gap on this track to place the duplicate.',
  };

  static const Map<NestedInnerTimelineTextKey, String> _ja = {
    NestedInnerTimelineTextKey.title: '内側マルチトラックタイムライン',
    NestedInnerTimelineTextKey.split: '分割',
    NestedInnerTimelineTextKey.delete: '削除',
    NestedInnerTimelineTextKey.rippleDelete: 'リップル削除',
    NestedInnerTimelineTextKey.duplicate: '複製',
    NestedInnerTimelineTextKey.snap: 'スナップ',
    NestedInnerTimelineTextKey.zoomIn: '拡大',
    NestedInnerTimelineTextKey.zoomOut: '縮小',
    NestedInnerTimelineTextKey.nudgePrev: '1フレーム前へ',
    NestedInnerTimelineTextKey.nudgeNext: '1フレーム後へ',
    NestedInnerTimelineTextKey.start: '開始(秒)',
    NestedInnerTimelineTextKey.inPoint: 'イン点(秒)',
    NestedInnerTimelineTextKey.outPoint: 'アウト点(秒)',
    NestedInnerTimelineTextKey.apply: '適用',
    NestedInnerTimelineTextKey.moveHandle: '移動',
    NestedInnerTimelineTextKey.leftHandle: '左トリム',
    NestedInnerTimelineTextKey.rightHandle: '右トリム',
    NestedInnerTimelineTextKey.shortClips: '短いクリップ',
    NestedInnerTimelineTextKey.hiddenByParent: '親範囲外',
    NestedInnerTimelineTextKey.locked: 'ロック済み',
    NestedInnerTimelineTextKey.disabled: '無効',
    NestedInnerTimelineTextKey.errPlayhead: '再生ヘッドを現在の複合クリップ内に移動してください。',
    NestedInnerTimelineTextKey.errNoClip: '再生ヘッド位置に分割可能なクリップがありません。',
    NestedInnerTimelineTextKey.errSplit: '分割位置はクリップ内部で両側に1フレーム以上必要です。',
    NestedInnerTimelineTextKey.errContainerBounds:
        '現在の複合クリップの長さを超えています。クリップを短くするか位置を調整してください。',
    NestedInnerTimelineTextKey.errOverlap: '同じトラック上の別クリップと重なるため変更しませんでした。',
    NestedInnerTimelineTextKey.errSourceStart: '素材の先頭に達したためこれ以上拡張できません。',
    NestedInnerTimelineTextKey.errSourceEnd: '素材または子シーケンスの終端に達しました。',
    NestedInnerTimelineTextKey.errMinDuration: 'クリップには最低1フレーム必要です。',
    NestedInnerTimelineTextKey.errInvalidInput: '0以上の有効な秒数（小数第6位まで）を入力してください。',
    NestedInnerTimelineTextKey.errStale: '内容が変更されました。もう一度操作してください。',
    NestedInnerTimelineTextKey.errHistorical: '履歴バージョン参照のクリップは分割・トリムできません。',
    NestedInnerTimelineTextKey.errAnimation: 'このクリップのアニメーションは内側での分割・トリムに未対応です。',
    NestedInnerTimelineTextKey.errSpeed: '変速またはフリーズ付きクリップは分割・トリムできません。',
    NestedInnerTimelineTextKey.errLinked: 'リンク済みクリップは移動・分割・トリムできません。',
    NestedInnerTimelineTextKey.errAnchored: '字幕やマーカーが固定されたクリップは編集できません。',
    NestedInnerTimelineTextKey.errProfessional: '専門データまたは調整レイヤー付きクリップは分割・トリムできません。',
    NestedInnerTimelineTextKey.errCaption: '字幕トラックの項目はここで編集できません。',
    NestedInnerTimelineTextKey.errTrackItem: 'このトラックには編集未対応の項目が含まれています。',
    NestedInnerTimelineTextKey.errNoSelection:
        '先に内側タイムラインでクリップを選択してください。',
    NestedInnerTimelineTextKey.errNoRoomForDuplicate:
        'このトラックに複製を配置できる空きがありません。',
  };

  static const Map<NestedInnerTimelineTextKey, String> _es = {
    NestedInnerTimelineTextKey.title: 'Línea de tiempo multipista interna',
    NestedInnerTimelineTextKey.split: 'Dividir',
    NestedInnerTimelineTextKey.delete: 'Eliminar',
    NestedInnerTimelineTextKey.rippleDelete: 'Eliminar con rizo',
    NestedInnerTimelineTextKey.duplicate: 'Duplicar',
    NestedInnerTimelineTextKey.snap: 'Ajustar',
    NestedInnerTimelineTextKey.zoomIn: 'Acercar',
    NestedInnerTimelineTextKey.zoomOut: 'Alejar',
    NestedInnerTimelineTextKey.nudgePrev: '-1 fotograma',
    NestedInnerTimelineTextKey.nudgeNext: '+1 fotograma',
    NestedInnerTimelineTextKey.start: 'Inicio (s)',
    NestedInnerTimelineTextKey.inPoint: 'Entrada (s)',
    NestedInnerTimelineTextKey.outPoint: 'Salida (s)',
    NestedInnerTimelineTextKey.apply: 'Aplicar',
    NestedInnerTimelineTextKey.moveHandle: 'Mover',
    NestedInnerTimelineTextKey.leftHandle: 'Recorte izq.',
    NestedInnerTimelineTextKey.rightHandle: 'Recorte der.',
    NestedInnerTimelineTextKey.shortClips: 'Clips cortos',
    NestedInnerTimelineTextKey.hiddenByParent: 'Fuera del padre',
    NestedInnerTimelineTextKey.locked: 'Bloqueado',
    NestedInnerTimelineTextKey.disabled: 'Desactivado',
    NestedInnerTimelineTextKey.errPlayhead:
        'Mueva el cabezal dentro del clip compuesto actual.',
    NestedInnerTimelineTextKey.errNoClip:
        'No hay ningún clip divisible en el cabezal.',
    NestedInnerTimelineTextKey.errSplit:
        'El punto de división debe dejar al menos un fotograma a cada lado.',
    NestedInnerTimelineTextKey.errContainerBounds:
        'Excede la duración del clip compuesto actual. Acorte o reposicione el clip.',
    NestedInnerTimelineTextKey.errOverlap:
        'Se superpone con otro clip en la misma pista. Sin cambios.',
    NestedInnerTimelineTextKey.errSourceStart:
        'Se alcanzó el inicio del material fuente.',
    NestedInnerTimelineTextKey.errSourceEnd:
        'Se alcanzó el final del material fuente o subsecuencia.',
    NestedInnerTimelineTextKey.errMinDuration:
        'El clip debe conservar al menos un fotograma.',
    NestedInnerTimelineTextKey.errInvalidInput:
        'Introduzca segundos válidos no negativos (hasta 6 decimales).',
    NestedInnerTimelineTextKey.errStale:
        'El contenido cambió. Vuelva a intentarlo.',
    NestedInnerTimelineTextKey.errHistorical:
        'Los clips con versión histórica no se pueden dividir ni recortar aquí.',
    NestedInnerTimelineTextKey.errAnimation:
        'La animación de este clip aún no admite división o recorte interno.',
    NestedInnerTimelineTextKey.errSpeed:
        'Los clips con cambio de velocidad o congelado no se pueden dividir ni recortar aquí.',
    NestedInnerTimelineTextKey.errLinked:
        'Los clips vinculados no se pueden mover, dividir ni recortar aquí.',
    NestedInnerTimelineTextKey.errAnchored:
        'Los clips con anclas de subtítulos o marcadores no se pueden editar aquí.',
    NestedInnerTimelineTextKey.errProfessional:
        'Los clips con datos profesionales o capas de ajuste no se pueden dividir ni recortar aquí.',
    NestedInnerTimelineTextKey.errCaption:
        'Los elementos de pista de subtítulos no se pueden editar aquí.',
    NestedInnerTimelineTextKey.errTrackItem:
        'Esta pista contiene elementos no compatibles.',
    NestedInnerTimelineTextKey.errNoSelection:
        'Selecciona primero un clip en la línea de tiempo interna.',
    NestedInnerTimelineTextKey.errNoRoomForDuplicate:
        'No hay espacio disponible en esta pista para el duplicado.',
  };

  static const Map<NestedInnerTimelineTextKey, String> _ar = {
    NestedInnerTimelineTextKey.title: 'الخط الزمني الداخلي متعدد المسارات',
    NestedInnerTimelineTextKey.split: 'تقسيم',
    NestedInnerTimelineTextKey.delete: 'حذف',
    NestedInnerTimelineTextKey.rippleDelete: 'حذف متتابع',
    NestedInnerTimelineTextKey.duplicate: 'تكرار',
    NestedInnerTimelineTextKey.snap: 'محاذاة',
    NestedInnerTimelineTextKey.zoomIn: 'تكبير',
    NestedInnerTimelineTextKey.zoomOut: 'تصغير',
    NestedInnerTimelineTextKey.nudgePrev: 'إطار سابق',
    NestedInnerTimelineTextKey.nudgeNext: 'إطار تالٍ',
    NestedInnerTimelineTextKey.start: 'البداية (ث)',
    NestedInnerTimelineTextKey.inPoint: 'نقطة الدخول (ث)',
    NestedInnerTimelineTextKey.outPoint: 'نقطة الخروج (ث)',
    NestedInnerTimelineTextKey.apply: 'تطبيق',
    NestedInnerTimelineTextKey.moveHandle: 'تحريك',
    NestedInnerTimelineTextKey.leftHandle: 'قص يسار',
    NestedInnerTimelineTextKey.rightHandle: 'قص يمين',
    NestedInnerTimelineTextKey.shortClips: 'مقاطع قصيرة',
    NestedInnerTimelineTextKey.hiddenByParent: 'خارج نطاق الأب',
    NestedInnerTimelineTextKey.locked: 'مقفل',
    NestedInnerTimelineTextKey.disabled: 'معطل',
    NestedInnerTimelineTextKey.errPlayhead:
        'يرجى نقل مؤشر التشغيل داخل المقطع المركب الحالي.',
    NestedInnerTimelineTextKey.errNoClip: 'لا يوجد مقطع قابل للتقسيم عند المؤشر.',
    NestedInnerTimelineTextKey.errSplit:
        'يجب أن يكون موضع التقسيم داخل المقطع مع إبقاء إطار واحد على الأقل في كل جانب.',
    NestedInnerTimelineTextKey.errContainerBounds:
        'يتجاوز مدة المقطع المركب الحالي. يرجى تقصير المقطع أو تعديل موضعه.',
    NestedInnerTimelineTextKey.errOverlap:
        'يتداخل مع مقطع آخر على نفس المسار. لم يتم إجراء أي تعديل.',
    NestedInnerTimelineTextKey.errSourceStart:
        'تم الوصول إلى بداية الوسائط المصدرية.',
    NestedInnerTimelineTextKey.errSourceEnd:
        'تم الوصول إلى نهاية الوسائط المصدرية أو التسلسل الفرعي.',
    NestedInnerTimelineTextKey.errMinDuration:
        'يجب أن يحتفظ المقطع بإطار واحد على الأقل.',
    NestedInnerTimelineTextKey.errInvalidInput:
        'أدخل عدد ثوانٍ غير سالب صالح (حتى 6 منازل عشرية).',
    NestedInnerTimelineTextKey.errStale:
        'تغير المحتوى أثناء التحرير. يرجى المحاولة مرة أخرى.',
    NestedInnerTimelineTextKey.errHistorical:
        'المقاطع التي تشير إلى إصدار تاريخي لا تدعم التقسيم أو القص هنا.',
    NestedInnerTimelineTextKey.errAnimation:
        'الحركة على هذا المقطع غير مدعومة حالياً للتقسيم أو القص الداخلي.',
    NestedInnerTimelineTextKey.errSpeed:
        'المقاطع ذات تغيير السرعة أو التجميد لا تدعم التقسيم أو القص هنا حالياً.',
    NestedInnerTimelineTextKey.errLinked:
        'المقاطع المرتبطة لا تدعم التحريك أو التقسيم أو القص هنا حالياً.',
    NestedInnerTimelineTextKey.errAnchored:
        'المقاطع المرتبطة بترجمة أو علامات لا تدعم التحرير هنا حالياً.',
    NestedInnerTimelineTextKey.errProfessional:
        'المقاطع ذات البيانات الاحترافية أو طبقات الضبط لا تدعم التقسيم أو القص هنا.',
    NestedInnerTimelineTextKey.errCaption:
        'عناصر مسار الترجمة لا تدعم التحرير هنا.',
    NestedInnerTimelineTextKey.errTrackItem:
        'يحتوي هذا المسار على عناصر غير مدعومة.',
    NestedInnerTimelineTextKey.errNoSelection:
        'يرجى تحديد مقطع في الخط الزمني الداخلي أولاً.',
    NestedInnerTimelineTextKey.errNoRoomForDuplicate:
        'لا توجد مساحة فارغة كافية على هذا المسار لوضع النسخة.',
  };
}
