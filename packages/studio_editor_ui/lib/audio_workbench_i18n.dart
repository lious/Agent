/// Pure-Dart Web-safe 5-locale UI strings for audio workbench panels:
/// [AudioMixerKeyframesStrip] and [InspectorAudioGainKeyframeControls].
///
/// Reuses [WorkbenchLocaleScope.maybeOf] without touching shared barrels.
/// Default (no scope or [StudioUiLocale.zhHans]) matches legacy Chinese copy
/// verbatim.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

final class AudioWorkbenchStrings {
  const AudioWorkbenchStrings({
    required this.locale,
    required this.copyMixSummary,
    required this.copiedMixSummary,
    required this.filterAll,
    required this.filterAudio,
    required this.filterVisual,
    required this.muteActive,
    required this.muteIdle,
    required this.soloActive,
    required this.soloIdle,
    required this.prevKeyframe,
    required this.nextKeyframe,
    required this.alignPlayhead,
    required this.resetZeroDb,
    required this.timeMinusHalfSec,
    required this.timePlusHalfSec,
    required this.gainMinus3Db,
    required this.gainPlus3Db,
    required this.interpLinearChip,
    required this.interpHoldChip,
    required this.addOrUpdateKeyframe,
    required this.removeCurrentKeyframe,
    required this.unmuteAll,
    required this.unsoloAll,
    required this.shiftAllMinus3Db,
    required this.shiftAllPlus3Db,
    required this.allLinear,
    required this.allHold,
    required this.allZeroDb,
    required this.clearAllKeyframes,
    required this.copySummary,
    required this.copiedSummary,
    required this.interpLinearShort,
    required this.interpHoldShort,
    required this.writeGainKeyframe,
    required this.removeGainKeyframe,
    required this.copyEnvelope,
    required this.pasteEnvelope,
  });

  final StudioUiLocale locale;
  final String copyMixSummary;
  final String copiedMixSummary;
  final String filterAll;
  final String filterAudio;
  final String filterVisual;
  final String muteActive;
  final String muteIdle;
  final String soloActive;
  final String soloIdle;
  final String prevKeyframe;
  final String nextKeyframe;
  final String alignPlayhead;
  final String resetZeroDb;
  final String timeMinusHalfSec;
  final String timePlusHalfSec;
  final String gainMinus3Db;
  final String gainPlus3Db;
  final String interpLinearChip;
  final String interpHoldChip;
  final String addOrUpdateKeyframe;
  final String removeCurrentKeyframe;
  final String unmuteAll;
  final String unsoloAll;
  final String shiftAllMinus3Db;
  final String shiftAllPlus3Db;
  final String allLinear;
  final String allHold;
  final String allZeroDb;
  final String clearAllKeyframes;
  final String copySummary;
  final String copiedSummary;
  final String interpLinearShort;
  final String interpHoldShort;
  final String writeGainKeyframe;
  final String removeGainKeyframe;
  final String copyEnvelope;
  final String pasteEnvelope;

  static AudioWorkbenchStrings of(BuildContext context) {
    final locale =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return forLocale(locale);
  }

  static AudioWorkbenchStrings forLocale(StudioUiLocale locale) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return zhHans;
      case StudioUiLocale.en:
        return en;
      case StudioUiLocale.ja:
        return ja;
      case StudioUiLocale.es:
        return es;
      case StudioUiLocale.ar:
        return ar;
    }
  }

  static const AudioWorkbenchStrings zhHans = AudioWorkbenchStrings(
    locale: StudioUiLocale.zhHans,
    copyMixSummary: '复制混音摘要',
    copiedMixSummary: '已复制混音摘要',
    filterAll: '全部',
    filterAudio: '音频轨',
    filterVisual: '视频与字幕轨',
    muteActive: 'M 静音中',
    muteIdle: 'M 静音',
    soloActive: 'S 独奏中',
    soloIdle: 'S 独奏',
    prevKeyframe: '‹ 上一个关键帧',
    nextKeyframe: '下一个关键帧 ›',
    alignPlayhead: '对齐播放头',
    resetZeroDb: '0 dB 复位',
    timeMinusHalfSec: '时间 -0.5s',
    timePlusHalfSec: '时间 +0.5s',
    gainMinus3Db: '音量 -3 dB',
    gainPlus3Db: '音量 +3 dB',
    interpLinearChip: '线性 linear',
    interpHoldChip: '保持 hold',
    addOrUpdateKeyframe: '◆ 添加/更新关键帧',
    removeCurrentKeyframe: '移除当前关键帧',
    unmuteAll: '取消全部静音',
    unsoloAll: '取消全部独奏',
    shiftAllMinus3Db: '关键帧整体 -3.0 dB',
    shiftAllPlus3Db: '关键帧整体 +3.0 dB',
    allLinear: '全部线性',
    allHold: '全部保持',
    allZeroDb: '全部归零 0 dB',
    clearAllKeyframes: '清空全部关键帧',
    copySummary: '复制摘要',
    copiedSummary: '已复制摘要',
    interpLinearShort: '线性',
    interpHoldShort: '定格',
    writeGainKeyframe: '写入音量关键帧',
    removeGainKeyframe: '移除音量关键帧',
    copyEnvelope: '复制包络',
    pasteEnvelope: '粘贴包络',
  );

  static const AudioWorkbenchStrings en = AudioWorkbenchStrings(
    locale: StudioUiLocale.en,
    copyMixSummary: 'Copy Mix Summary',
    copiedMixSummary: 'Mix Summary Copied',
    filterAll: 'All',
    filterAudio: 'Audio Tracks',
    filterVisual: 'Video & Caption Tracks',
    muteActive: 'M Muted',
    muteIdle: 'M Mute',
    soloActive: 'S Soloed',
    soloIdle: 'S Solo',
    prevKeyframe: '‹ Prev Keyframe',
    nextKeyframe: 'Next Keyframe ›',
    alignPlayhead: 'Align Playhead',
    resetZeroDb: 'Reset 0 dB',
    timeMinusHalfSec: 'Time -0.5s',
    timePlusHalfSec: 'Time +0.5s',
    gainMinus3Db: 'Gain -3 dB',
    gainPlus3Db: 'Gain +3 dB',
    interpLinearChip: 'Linear',
    interpHoldChip: 'Hold',
    addOrUpdateKeyframe: '◆ Add/Update Keyframe',
    removeCurrentKeyframe: 'Remove Keyframe',
    unmuteAll: 'Unmute All',
    unsoloAll: 'Unsolo All',
    shiftAllMinus3Db: 'Shift All -3.0 dB',
    shiftAllPlus3Db: 'Shift All +3.0 dB',
    allLinear: 'All Linear',
    allHold: 'All Hold',
    allZeroDb: 'Reset All 0 dB',
    clearAllKeyframes: 'Clear All Keyframes',
    copySummary: 'Copy Summary',
    copiedSummary: 'Summary Copied',
    interpLinearShort: 'Linear',
    interpHoldShort: 'Hold',
    writeGainKeyframe: 'Set Gain Keyframe',
    removeGainKeyframe: 'Remove Gain Keyframe',
    copyEnvelope: 'Copy Envelope',
    pasteEnvelope: 'Paste Envelope',
  );

  static const AudioWorkbenchStrings ja = AudioWorkbenchStrings(
    locale: StudioUiLocale.ja,
    copyMixSummary: 'ミキサー要約をコピー',
    copiedMixSummary: 'ミキサー要約をコピー済み',
    filterAll: 'すべて',
    filterAudio: 'オーディオトラック',
    filterVisual: '映像・字幕トラック',
    muteActive: 'M ミュート中',
    muteIdle: 'M ミュート',
    soloActive: 'S ソロ中',
    soloIdle: 'S ソロ',
    prevKeyframe: '‹ 前のキーフレーム',
    nextKeyframe: '次のキーフレーム ›',
    alignPlayhead: '再生ヘッドに合わせる',
    resetZeroDb: '0 dB リセット',
    timeMinusHalfSec: '時間 -0.5s',
    timePlusHalfSec: '時間 +0.5s',
    gainMinus3Db: '音量 -3 dB',
    gainPlus3Db: '音量 +3 dB',
    interpLinearChip: 'リニア',
    interpHoldChip: 'ホールド',
    addOrUpdateKeyframe: '◆ キーフレーム追加/更新',
    removeCurrentKeyframe: '現在のキーフレームを削除',
    unmuteAll: 'すべてミュート解除',
    unsoloAll: 'すべてソロ解除',
    shiftAllMinus3Db: '全体 -3.0 dB',
    shiftAllPlus3Db: '全体 +3.0 dB',
    allLinear: 'すべてリニア',
    allHold: 'すべてホールド',
    allZeroDb: 'すべて 0 dB',
    clearAllKeyframes: '全キーフレーム削除',
    copySummary: '要約をコピー',
    copiedSummary: '要約をコピー済み',
    interpLinearShort: 'リニア',
    interpHoldShort: 'ホールド',
    writeGainKeyframe: '音量キーフレームを設定',
    removeGainKeyframe: '音量キーフレームを削除',
    copyEnvelope: 'エンベロープをコピー',
    pasteEnvelope: 'エンベロープを貼付',
  );

  static const AudioWorkbenchStrings es = AudioWorkbenchStrings(
    locale: StudioUiLocale.es,
    copyMixSummary: 'Copiar resumen de mezcla',
    copiedMixSummary: 'Resumen copiado',
    filterAll: 'Todos',
    filterAudio: 'Pistas de audio',
    filterVisual: 'Video y subtítulos',
    muteActive: 'M Silenciada',
    muteIdle: 'M Silenciar',
    soloActive: 'S En solo',
    soloIdle: 'S Solo',
    prevKeyframe: '‹ Fotograma anterior',
    nextKeyframe: 'Siguiente fotograma ›',
    alignPlayhead: 'Alinear cabezal',
    resetZeroDb: 'Restablecer 0 dB',
    timeMinusHalfSec: 'Tiempo -0.5s',
    timePlusHalfSec: 'Tiempo +0.5s',
    gainMinus3Db: 'Ganancia -3 dB',
    gainPlus3Db: 'Ganancia +3 dB',
    interpLinearChip: 'Lineal',
    interpHoldChip: 'Fijo',
    addOrUpdateKeyframe: '◆ Añadir/Actualizar',
    removeCurrentKeyframe: 'Quitar fotograma',
    unmuteAll: 'Activar todo audio',
    unsoloAll: 'Quitar todos solo',
    shiftAllMinus3Db: 'Desplazar todo -3.0 dB',
    shiftAllPlus3Db: 'Desplazar todo +3.0 dB',
    allLinear: 'Todo lineal',
    allHold: 'Todo fijo',
    allZeroDb: 'Todo a 0 dB',
    clearAllKeyframes: 'Borrar fotogramas',
    copySummary: 'Copiar resumen',
    copiedSummary: 'Resumen copiado',
    interpLinearShort: 'Lineal',
    interpHoldShort: 'Fijo',
    writeGainKeyframe: 'Guardar fotograma',
    removeGainKeyframe: 'Quitar fotograma',
    copyEnvelope: 'Copiar envolvente',
    pasteEnvelope: 'Pegar envolvente',
  );

  static const AudioWorkbenchStrings ar = AudioWorkbenchStrings(
    locale: StudioUiLocale.ar,
    copyMixSummary: 'نسخ ملخص المزج',
    copiedMixSummary: 'تم نسخ ملخص المزج',
    filterAll: 'الكل',
    filterAudio: 'مسارات الصوت',
    filterVisual: 'مسارات الفيديو والترجمة',
    muteActive: 'M مكتوم',
    muteIdle: 'M كتم',
    soloActive: 'S منفرد',
    soloIdle: 'S إفراد',
    prevKeyframe: '‹ الإطار السابق',
    nextKeyframe: 'الإطار التالي ›',
    alignPlayhead: 'محاذاة مؤشر التشغيل',
    resetZeroDb: 'إعادة ضبط 0 dB',
    timeMinusHalfSec: 'الوقت -0.5s',
    timePlusHalfSec: 'الوقت +0.5s',
    gainMinus3Db: 'الكسب -3 dB',
    gainPlus3Db: 'الكسب +3 dB',
    interpLinearChip: 'خطي',
    interpHoldChip: 'ثابت',
    addOrUpdateKeyframe: '◆ إضافة/تحديث إطار',
    removeCurrentKeyframe: 'حذف الإطار الحالي',
    unmuteAll: 'إلغاء كتم الكل',
    unsoloAll: 'إلغاء إفراد الكل',
    shiftAllMinus3Db: 'إزاحة الكل -3.0 dB',
    shiftAllPlus3Db: 'إزاحة الكل +3.0 dB',
    allLinear: 'الكل خطي',
    allHold: 'الكل ثابت',
    allZeroDb: 'تصفير الكل 0 dB',
    clearAllKeyframes: 'مسح كل الإطارات',
    copySummary: 'نسخ الملخص',
    copiedSummary: 'تم نسخ الملخص',
    interpLinearShort: 'خطي',
    interpHoldShort: 'ثابت',
    writeGainKeyframe: 'حفظ إطار الصوت',
    removeGainKeyframe: 'حذف إطار الصوت',
    copyEnvelope: 'نسخ المغلف',
    pasteEnvelope: 'لصق المغلف',
  );
  String emptyFilterState(String filterLabel) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '当前筛选「$filterLabel」下暂无轨道。';
      case StudioUiLocale.en:
        return 'No tracks under filter "$filterLabel".';
      case StudioUiLocale.ja:
        return 'フィルター「$filterLabel」に該当するトラックはありません。';
      case StudioUiLocale.es:
        return 'No hay pistas para el filtro "$filterLabel".';
      case StudioUiLocale.ar:
        return 'لا توجد مسارات ضمن التصفية "$filterLabel".';
    }
  }

  String localizePresetLabel(String zhLabel) {
    if (locale == StudioUiLocale.zhHans) return zhLabel;
    if (zhLabel == '0 dB 复原') {
      return switch (locale) {
        StudioUiLocale.zhHans => zhLabel,
        StudioUiLocale.en => '0 dB Reset',
        StudioUiLocale.ja => '0 dB リセット',
        StudioUiLocale.es => '0 dB Restablecer',
        StudioUiLocale.ar => '0 dB إعادة ضبط',
      };
    }
    if (zhLabel == '-96 dB 静音') {
      return switch (locale) {
        StudioUiLocale.zhHans => zhLabel,
        StudioUiLocale.en => '-96 dB Mute',
        StudioUiLocale.ja => '-96 dB ミュート',
        StudioUiLocale.es => '-96 dB Silencio',
        StudioUiLocale.ar => '-96 dB كتم',
      };
    }
    return zhLabel;
  }

  String localizeStatusBadge(String zhLabel) {
    if (locale == StudioUiLocale.zhHans) return zhLabel;
    if (zhLabel.contains('多选歧义')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhLabel,
        StudioUiLocale.en => 'Status: Multi-select ambiguity (pick 1 audio clip)',
        StudioUiLocale.ja => '状態：複数選択の競合（オーディオクリップを1つ選択）',
        StudioUiLocale.es => 'Estado: Selección múltiple ambigua (elige 1 clip)',
        StudioUiLocale.ar => 'الحالة: تعارض التحديد المتعدد (اختر مقطع صوت واحد)',
      };
    }
    if (zhLabel.contains('无可用音频片段')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhLabel,
        StudioUiLocale.en => 'Status: No audio clip available',
        StudioUiLocale.ja => '状態：利用可能なオーディオクリップなし',
        StudioUiLocale.es => 'Estado: Sin clip de audio disponible',
        StudioUiLocale.ar => 'الحالة: لا يوجد مقطع صوتي متاح',
      };
    }
    if (zhLabel.contains('播放头超出片段范围')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhLabel,
        StudioUiLocale.en => 'Status: Playhead outside clip range',
        StudioUiLocale.ja => '状態：再生ヘッドがクリップ範囲外',
        StudioUiLocale.es => 'Estado: Cabezal fuera del rango del clip',
        StudioUiLocale.ar => 'الحالة: مؤشر التشغيل خارج نطاق المقطع',
      };
    }
    final kfMatch = RegExp(r'已打点\s+(\d+)\s+个').firstMatch(zhLabel);
    if (kfMatch != null) {
      final n = kfMatch.group(1)!;
      return switch (locale) {
        StudioUiLocale.zhHans => zhLabel,
        StudioUiLocale.en => 'Status: $n keyframes (Ready)',
        StudioUiLocale.ja => '状態：キーフレーム $n 件（準備完了）',
        StudioUiLocale.es => 'Estado: $n fotogramas (Listo)',
        StudioUiLocale.ar => 'الحالة: $n إطارات مفتاحية (جاهز)',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => zhLabel,
      StudioUiLocale.en => 'Status: Ready (0 keyframes)',
      StudioUiLocale.ja => '状態：待機中（キーフレームなし）',
      StudioUiLocale.es => 'Estado: Listo (sin fotogramas)',
      StudioUiLocale.ar => 'الحالة: جاهز (بلا إطارات)',
    };
  }

  String localizeFeedback(String zhFeedback) {
    if (locale == StudioUiLocale.zhHans) return zhFeedback;
    if (zhFeedback.contains('AMBIGUOUS_AUDIO_SELECTION')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'AMBIGUOUS_AUDIO_SELECTION: Select a single audio clip before editing.',
        StudioUiLocale.ja =>
          'AMBIGUOUS_AUDIO_SELECTION：編集前にオーディオクリップを1つ選択してください。',
        StudioUiLocale.es =>
          'AMBIGUOUS_AUDIO_SELECTION: Selecciona un solo clip de audio antes de editar.',
        StudioUiLocale.ar =>
          'AMBIGUOUS_AUDIO_SELECTION: حدد مقطع صوت واحد قبل التعديل.',
      };
    }
    if (zhFeedback.contains('FIELD_LOCKED')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'FIELD_LOCKED: Target audio track or gain field is locked.',
        StudioUiLocale.ja =>
          'FIELD_LOCKED：対象のオーディオトラックまたは音量フィールドがロックされています。',
        StudioUiLocale.es =>
          'FIELD_LOCKED: La pista de audio o el campo de ganancia está bloqueado.',
        StudioUiLocale.ar =>
          'FIELD_LOCKED: مسار الصوت أو حقل الكسب مقفل.',
      };
    }
    if (zhFeedback.contains('FEATURE_NOT_IMPLEMENTED')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'FEATURE_NOT_IMPLEMENTED: Action not supported on non-audio tracks.',
        StudioUiLocale.ja =>
          'FEATURE_NOT_IMPLEMENTED：非オーディオトラックでは未対応です。',
        StudioUiLocale.es =>
          'FEATURE_NOT_IMPLEMENTED: Acción no compatible en pistas no de audio.',
        StudioUiLocale.ar =>
          'FEATURE_NOT_IMPLEMENTED: الإجراء غير مدعوم على المسارات غير الصوتية.',
      };
    }
    if (zhFeedback.contains('CLIP_NOT_FOUND')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'CLIP_NOT_FOUND: No audio clip available in the active sequence.',
        StudioUiLocale.ja =>
          'CLIP_NOT_FOUND：アクティブなシーケンスにオーディオクリップがありません。',
        StudioUiLocale.es =>
          'CLIP_NOT_FOUND: No hay clips de audio en la secuencia activa.',
        StudioUiLocale.ar =>
          'CLIP_NOT_FOUND: لا يوجد مقطع صوت في التسلسل النشط.',
      };
    }
    if (zhFeedback.contains('PLAYHEAD_OUT_OF_CLIP')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'PLAYHEAD_OUT_OF_CLIP: Move the playhead inside the target audio clip.',
        StudioUiLocale.ja =>
          'PLAYHEAD_OUT_OF_CLIP：再生ヘッドを対象オーディオクリップ内に移動してください。',
        StudioUiLocale.es =>
          'PLAYHEAD_OUT_OF_CLIP: Mueve el cabezal dentro del clip de audio.',
        StudioUiLocale.ar =>
          'PLAYHEAD_OUT_OF_CLIP: حرّك مؤشر التشغيل داخل مقطع الصوت.',
      };
    }
    if (zhFeedback.contains('SELECTION_REQUIRED')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'SELECTION_REQUIRED: Select a target audio clip on the timeline first.',
        StudioUiLocale.ja =>
          'SELECTION_REQUIRED：タイムラインで対象オーディオクリップを選択してください。',
        StudioUiLocale.es =>
          'SELECTION_REQUIRED: Selecciona primero un clip de audio en la línea de tiempo.',
        StudioUiLocale.ar =>
          'SELECTION_REQUIRED: حدد مقطع صوت على الخط الزمني أولاً.',
      };
    }
    if (zhFeedback.contains('包络剪贴板为空')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en =>
          'Envelope clipboard is empty. Copy an audio clip envelope first.',
        StudioUiLocale.ja =>
          'エンベロープクリップボードが空です。先にコピーしてください。',
        StudioUiLocale.es =>
          'El portapapeles de envolvente está vacío. Copia una envolvente primero.',
        StudioUiLocale.ar =>
          'حافظة المغلف فارغة. انسخ مغلف مقطع صوتي أولاً.',
      };
    }
    if (zhFeedback.contains('暂无音量关键帧') || zhFeedback.contains('暂无可清空的音量关键帧')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en => 'No gain keyframes on the target audio clip.',
        StudioUiLocale.ja => '対象オーディオクリップに音量キーフレームがありません。',
        StudioUiLocale.es => 'No hay fotogramas de ganancia en el clip.',
        StudioUiLocale.ar => 'لا توجد إطارات كسب في مقطع الصوت.',
      };
    }
    if (zhFeedback.contains('无需重复')) {
      return switch (locale) {
        StudioUiLocale.zhHans => zhFeedback,
        StudioUiLocale.en => 'Already matches target state; no change recorded.',
        StudioUiLocale.ja => '既に一致しているため変更は記録されませんでした。',
        StudioUiLocale.es => 'Ya coincide con el estado destino; sin cambios.',
        StudioUiLocale.ar => 'متطابق بالفعل؛ لم يتم تسجيل أي تغيير.',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => zhFeedback,
      StudioUiLocale.en => 'Audio edit updated.',
      StudioUiLocale.ja => 'オーディオ編集を更新しました。',
      StudioUiLocale.es => 'Edición de audio actualizada.',
      StudioUiLocale.ar => 'تم تحديث تعديل الصوت.',
    };
  }

}
