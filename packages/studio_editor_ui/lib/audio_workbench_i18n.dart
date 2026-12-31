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
}
