/// Pure Dart Web-safe 5-locale (`zh-CN`/`en`/`ja`/`es`/`ar`) catalog for
/// `AudioEnvelopeLoudnessStrip` and `AudioV024ParityDiagnosticsStrip` (Slice A42).
///
/// Reuses `WorkbenchLocaleScope.maybeOf(context)` without touching any shared
/// barrel file. Preserves default `zh-CN` legacy copy, static
/// `permanentHonestyLocks`, and deterministic clipboard summaries verbatim.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

class AudioEnvelopeV024Strings {
  const AudioEnvelopeV024Strings._({
    required this.locale,
    required this.envelopeTitle,
    required this.loudnessCardTitle,
    required this.loudnessUnmeasured,
    required this.loudnessMeasuredPrefix,
    required this.copyAudioSummary,
    required this.copiedAudioSummary,
    required this.statusAmbiguous,
    required this.statusMasterMuted,
    required this.statusMasterLevelWarn,
    required this.statusNoClip,
    required this.statusEnvelopeReadyPrefix,
    required this.statusEnvelopeReadySuffix,
    required this.statusPendingEnvelope,
    required this.noAvailableTrack,
    required this.trackLockedSuffix,
    required this.noneWord,
    required this.noClipWord,
    required this.fadeInLabel,
    required this.fadeOutLabel,
    required this.clearBoundaryKeyframes,
    required this.masterBusLabel,
    required this.panLabel,
    required this.mutedWord,
    required this.normalWord,
    required this.soloWord,
    required this.masterMinus3,
    required this.masterZero,
    required this.masterPlus3,
    required this.panLeft,
    required this.panCenter,
    required this.panRight,
    required this.unmuteM,
    required this.muteM,
    required this.unsoloS,
    required this.soloS,
    required this.customFadeDurationPrefix,
    required this.applyCustomFadeIn,
    required this.applyCustomFadeOut,
    required this.applySymmetricFade,
    required this.v024Title,
    required this.v024HonestyBannerTitle,
    required this.v024I023StillOpen,
    required this.v024RunButton,
    required this.v024CopySummaryButton,
    required this.v024CopiedBadge,
    required this.v024AllPassed,
    required this.v024HasFailed,
    required this.v024FilterAll,
    required this.v024FilterFailed,
    required this.v024FilterPassed,
    required this.v024FilterEmpty,
    required this.v024Passed,
    required this.v024Failed,
    required this.v024Ceiling,
    required this.v024MeasuredTruePeak,
    required this.v024Preview512Diff,
    required this.v024Preview1024Diff,
    required this.v024DefaultBypassDiff,
    required this.v024ManualGainPreserved,
    required this.yesWord,
    required this.noWord,
    required this.v024ScenarioCountPrefix,
    required this.v024ScenarioCountSuffix,
    required this.v024RunFailedPrefix,
  });

  final StudioUiLocale locale;

  final String envelopeTitle;
  final String loudnessCardTitle;
  final String loudnessUnmeasured;
  final String loudnessMeasuredPrefix;
  final String copyAudioSummary;
  final String copiedAudioSummary;
  final String statusAmbiguous;
  final String statusMasterMuted;
  final String statusMasterLevelWarn;
  final String statusNoClip;
  final String statusEnvelopeReadyPrefix;
  final String statusEnvelopeReadySuffix;
  final String statusPendingEnvelope;
  final String noAvailableTrack;
  final String trackLockedSuffix;
  final String noneWord;
  final String noClipWord;
  final String fadeInLabel;
  final String fadeOutLabel;
  final String clearBoundaryKeyframes;
  final String masterBusLabel;
  final String panLabel;
  final String mutedWord;
  final String normalWord;
  final String soloWord;
  final String masterMinus3;
  final String masterZero;
  final String masterPlus3;
  final String panLeft;
  final String panCenter;
  final String panRight;
  final String unmuteM;
  final String muteM;
  final String unsoloS;
  final String soloS;
  final String customFadeDurationPrefix;
  final String applyCustomFadeIn;
  final String applyCustomFadeOut;
  final String applySymmetricFade;

  final String v024Title;
  final String v024HonestyBannerTitle;
  final String v024I023StillOpen;
  final String v024RunButton;
  final String v024CopySummaryButton;
  final String v024CopiedBadge;
  final String v024AllPassed;
  final String v024HasFailed;
  final String v024FilterAll;
  final String v024FilterFailed;
  final String v024FilterPassed;
  final String v024FilterEmpty;
  final String v024Passed;
  final String v024Failed;
  final String v024Ceiling;
  final String v024MeasuredTruePeak;
  final String v024Preview512Diff;
  final String v024Preview1024Diff;
  final String v024DefaultBypassDiff;
  final String v024ManualGainPreserved;
  final String yesWord;
  final String noWord;
  final String v024ScenarioCountPrefix;
  final String v024ScenarioCountSuffix;
  final String v024RunFailedPrefix;

  static AudioEnvelopeV024Strings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return forLocale(store?.locale ?? StudioUiLocale.zhHans);
  }

  static AudioEnvelopeV024Strings forLocale(StudioUiLocale locale) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return _zhHans;
      case StudioUiLocale.en:
        return _en;
      case StudioUiLocale.ja:
        return _ja;
      case StudioUiLocale.es:
        return _es;
      case StudioUiLocale.ar:
        return _ar;
    }
  }

  String statusEnvelopeReady(int count) =>
      '$statusEnvelopeReadyPrefix$count$statusEnvelopeReadySuffix';

  String targetBadge({
    required bool ambiguous,
    required int selectedCount,
    required String? clipName,
    required int keyframeCount,
    required double masterGainDb,
  }) {
    final db = masterGainDb.toStringAsFixed(1);
    switch (locale) {
      case StudioUiLocale.zhHans:
        return ambiguous
            ? '多选歧义（$selectedCount 条音频片段）· 请单选 · 主总线 $db dB'
            : '目标片段：${clipName ?? noneWord} · $keyframeCount 个关键帧 · 主总线 $db dB';
      case StudioUiLocale.en:
        return ambiguous
            ? 'Ambiguous ($selectedCount audio clips) · Select 1 · Master $db dB'
            : 'Target: ${clipName ?? noneWord} · $keyframeCount KFs · Master $db dB';
      case StudioUiLocale.ja:
        return ambiguous
            ? '複数選択（$selectedCount クリップ）· 単一選択が必要 · マスター $db dB'
            : '対象：${clipName ?? noneWord} · $keyframeCount キーフレーム · マスター $db dB';
      case StudioUiLocale.es:
        return ambiguous
            ? 'Selección ambigua ($selectedCount clips) · Elige 1 · Master $db dB'
            : 'Objetivo: ${clipName ?? noneWord} · $keyframeCount KF · Master $db dB';
      case StudioUiLocale.ar:
        return ambiguous
            ? 'تحديد ملتبس ($selectedCount مقاطع صوتية) · اختر واحداً · الرئيسي $db dB'
            : 'الهدف: ${clipName ?? noneWord} · $keyframeCount إطار مفتاحي · الرئيسي $db dB';
    }
  }

  String targetSummaryLine({
    required String trackName,
    required String? clipName,
    required bool ambiguous,
    required int selectedCount,
    required int keyframeCount,
    required Object? syncLock,
  }) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return ambiguous
            ? '包络目标：AMBIGUOUS_AUDIO_SELECTION（多选了 $selectedCount 条音频片段）· syncLock=$syncLock（只读不改写）'
            : '包络目标：$trackName / ${clipName ?? noClipWord} · 音量关键帧数：$keyframeCount · syncLock=$syncLock（只读不改写）';
      case StudioUiLocale.en:
        return ambiguous
            ? 'Envelope Target: AMBIGUOUS_AUDIO_SELECTION ($selectedCount audio clips) · syncLock=$syncLock (read-only)'
            : 'Envelope Target: $trackName / ${clipName ?? noClipWord} · Gain KFs: $keyframeCount · syncLock=$syncLock (read-only)';
      case StudioUiLocale.ja:
        return ambiguous
            ? 'エンベロープ対象：AMBIGUOUS_AUDIO_SELECTION（$selectedCount クリップ）· syncLock=$syncLock（読取専用）'
            : 'エンベロープ対象：$trackName / ${clipName ?? noClipWord} · ゲインKF数：$keyframeCount · syncLock=$syncLock（読取専用）';
      case StudioUiLocale.es:
        return ambiguous
            ? 'Objetivo envolvente: AMBIGUOUS_AUDIO_SELECTION ($selectedCount clips) · syncLock=$syncLock (solo lectura)'
            : 'Objetivo envolvente: $trackName / ${clipName ?? noClipWord} · KF ganancia: $keyframeCount · syncLock=$syncLock (solo lectura)';
      case StudioUiLocale.ar:
        return ambiguous
            ? 'هدف الغلاف: AMBIGUOUS_AUDIO_SELECTION ($selectedCount مقاطع) · syncLock=$syncLock (للقراءة فقط)'
            : 'هدف الغلاف: $trackName / ${clipName ?? noClipWord} · إطارات الكسب: $keyframeCount · syncLock=$syncLock (للقراءة فقط)';
    }
  }

  String masterBusSummary({
    required double gainDb,
    required double pan,
    required bool muted,
    required bool solo,
  }) {
    final g = gainDb.toStringAsFixed(1);
    final p = pan.toStringAsFixed(1);
    final muteStr = muted ? mutedWord : normalWord;
    final soloStr = solo ? ' · $soloWord' : '';
    return '$masterBusLabel$g dB · $panLabel $p · $muteStr$soloStr';
  }

  String v024ReportMeta(int sampleRate, double durationSeconds, int count) =>
      '$sampleRate Hz · ${durationSeconds.toStringAsFixed(2)}s · $v024ScenarioCountPrefix$count$v024ScenarioCountSuffix';

  String filterAllLabel(int count) => '$v024FilterAll ($count)';
  String filterFailedLabel(int count) => '$v024FilterFailed ($count)';
  String filterPassedLabel(int count) => '$v024FilterPassed ($count)';

  String localizeV024Error(String raw) {
    if (locale == StudioUiLocale.zhHans) {
      return raw;
    }
    const prefix = '本地纯 Dart 诊断运行失败：';
    if (raw.startsWith(prefix)) {
      return '$v024RunFailedPrefix${raw.substring(prefix.length)}';
    }
    return raw;
  }

  /// Translates live feedback banners in the display layer while keeping
  /// canonical machine error codes (`FEATURE_NOT_IMPLEMENTED`, `FIELD_LOCKED`,
  /// `AMBIGUOUS_AUDIO_SELECTION`, `AUDIO_MASTER_INVALID`) intact.
  String localizeEnvelopeFeedback(String raw) {
    if (locale == StudioUiLocale.zhHans) {
      return raw;
    }
    final bool noChange = raw.endsWith('（无变化）');
    final String base = noChange ? raw.substring(0, raw.length - '（无变化）'.length) : raw;
    final String translated = _localizeEnvelopeFeedbackCore(base);
    if (!noChange) {
      return translated;
    }
    return '$translated (${_fb('no_change')})';
  }

  String _localizeEnvelopeFeedbackCore(String raw) {
    if (raw.startsWith('FEATURE_NOT_IMPLEMENTED：')) {
      return 'FEATURE_NOT_IMPLEMENTED: ${_fb('feature_not_implemented')}';
    }
    if (raw.startsWith('AMBIGUOUS_AUDIO_SELECTION：')) {
      return 'AMBIGUOUS_AUDIO_SELECTION: ${_fb('ambiguous_selection')}';
    }
    if (raw.startsWith('FIELD_LOCKED：')) {
      return 'FIELD_LOCKED: ${_fb('field_locked')}';
    }
    if (raw.startsWith('AUDIO_MASTER_INVALID：')) {
      return 'AUDIO_MASTER_INVALID: ${_fb('master_invalid')}';
    }
    if (raw == '主总线增益已归零 0.0 dB') {
      return _fb('master_reset');
    }
    if (raw.startsWith('主总线增益已调至 ')) {
      final db = raw.substring('主总线增益已调至 '.length);
      return '${_fb('master_gain_set')} $db';
    }
    if (raw.startsWith('主总线声像已')) {
      if (raw.contains('(-0.5)')) return _fb('pan_left');
      if (raw.contains('(0.0)')) return _fb('pan_center');
      if (raw.contains('(+0.5)')) return _fb('pan_right');
    }
    if (raw == '主总线已静音') return _fb('master_muted');
    if (raw == '主总线已取消静音') return _fb('master_unmuted');
    if (raw == '主总线已独奏') return _fb('master_solo');
    if (raw == '主总线已取消独奏') return _fb('master_unsolo');
    if (raw.contains('无需重复写入')) return _fb('noop_redo_preserved');
    if (raw.startsWith('已应用')) return _fb('fade_applied');
    if (raw.startsWith('已清除 ')) return _fb('cleared_kfs');
    if (raw.contains('0.1s')) return _fb('min_fade_reached');
    if (raw.contains('10.0s')) return _fb('max_fade_reached');
    if (raw.contains('无片段')) return _fb('no_clip');
    if (raw.contains('无音量包络关键帧')) return _fb('no_kfs');
    if (raw.contains('时长不足')) return _fb('clip_too_short');
    return raw;
  }

  String _fb(String key) {
    final map = _feedbackMaps[locale] ?? _feedbackMaps[StudioUiLocale.en]!;
    return map[key] ?? key;
  }

  static const Map<StudioUiLocale, Map<String, String>> _feedbackMaps = {
    StudioUiLocale.en: {
      'feature_not_implemented': 'Non-audio track does not support envelope edits (document unchanged).',
      'ambiguous_selection': 'Multiple audio clips selected; select 1 audio clip first (document unchanged).',
      'field_locked': 'Audio track or gain field is locked; edit refused.',
      'master_invalid': 'Master bus not found.',
      'master_reset': 'Master bus gain reset to 0.0 dB.',
      'master_gain_set': 'Master bus gain set to',
      'pan_left': 'Master bus pan set to L (-0.5).',
      'pan_center': 'Master bus pan centered C (0.0).',
      'pan_right': 'Master bus pan set to R (+0.5).',
      'master_muted': 'Master bus muted.',
      'master_unmuted': 'Master bus unmuted.',
      'master_solo': 'Master bus solo enabled.',
      'master_unsolo': 'Master bus solo disabled.',
      'noop_redo_preserved': 'Fade already matches current clip (no-op, Redo history preserved).',
      'fade_applied': 'Fade envelope applied (1-step undoable).',
      'cleared_kfs': 'Boundary gain keyframes cleared (1-step undoable).',
      'min_fade_reached': 'Reached minimum fade duration 0.1s.',
      'max_fade_reached': 'Reached maximum fade duration 10.0s.',
      'no_clip': 'No audio clip on current track.',
      'no_kfs': 'Current clip has no gain keyframes.',
      'clip_too_short': 'Audio clip duration is too short for symmetric fade.',
      'no_change': 'no change',
    },
    StudioUiLocale.ja: {
      'feature_not_implemented': '非音声トラックはエンベロープ編集に未対応です（未書込）。',
      'ambiguous_selection': '複数の音声クリップが選択されています。1件のみ選択してください。',
      'field_locked': 'トラックまたはゲイン項目がロックされているため拒否されました。',
      'master_invalid': 'マスターバスが見つかりません。',
      'master_reset': 'マスターバスゲインを 0.0 dB に戻しました。',
      'master_gain_set': 'マスターバスゲインを設定：',
      'pan_left': 'マスターバスパンを L (-0.5) に設定しました。',
      'pan_center': 'マスターバスパンを中央 C (0.0) に設定しました。',
      'pan_right': 'マスターバスパンを R (+0.5) に設定しました。',
      'master_muted': 'マスターバスをミュートしました。',
      'master_unmuted': 'マスターバスのミュートを解除しました。',
      'master_solo': 'マスターバスをソロにしました。',
      'master_unsolo': 'マスターバスのソロを解除しました。',
      'noop_redo_preserved': '同一フェード適用済みのため再書込を省略しました（Redo履歴保持）。',
      'fade_applied': 'フェードを適用しました（1ステップ取消可）。',
      'cleared_kfs': '境界キーフレームを消去しました（1ステップ取消可）。',
      'min_fade_reached': '最小フェード時間 0.1s に達しました。',
      'max_fade_reached': '最大フェード時間 10.0s に達しました。',
      'no_clip': '現在の音声トラックにクリップがありません。',
      'no_kfs': '現在のクリップにゲインキーフレームがありません。',
      'clip_too_short': 'クリップ長が不足しているため対称フェード不可。',
      'no_change': '変更なし',
    },
    StudioUiLocale.es: {
      'feature_not_implemented': 'La pista no de audio no admite envolventes (sin cambios).',
      'ambiguous_selection': 'Hay varios clips de audio seleccionados; elige solo 1.',
      'field_locked': 'La pista o el campo de ganancia están bloqueados.',
      'master_invalid': 'No se encontró el bus maestro.',
      'master_reset': 'Ganancia del bus maestro restablecida a 0.0 dB.',
      'master_gain_set': 'Ganancia del bus maestro ajustada a',
      'pan_left': 'Panorama maestro en L (-0.5).',
      'pan_center': 'Panorama maestro centrado C (0.0).',
      'pan_right': 'Panorama maestro en R (+0.5).',
      'master_muted': 'Bus maestro silenciado.',
      'master_unmuted': 'Silencio del bus maestro desactivado.',
      'master_solo': 'Solo del bus maestro activado.',
      'master_unsolo': 'Solo del bus maestro desactivado.',
      'noop_redo_preserved': 'Fundido ya aplicado (sin escritura; historial Redo preservado).',
      'fade_applied': 'Envolvente aplicada (deshacer en 1 paso).',
      'cleared_kfs': 'Keyframes de borde eliminados (deshacer en 1 paso).',
      'min_fade_reached': 'Duración mínima de fundido alcanzada: 0.1s.',
      'max_fade_reached': 'Duración máxima de fundido alcanzada: 10.0s.',
      'no_clip': 'No hay clips en la pista de audio actual.',
      'no_kfs': 'El clip actual no tiene keyframes de ganancia.',
      'clip_too_short': 'Duración del clip insuficiente para fundido simétrico.',
      'no_change': 'sin cambios',
    },
    StudioUiLocale.ar: {
      'feature_not_implemented': 'المسار غير الصوتي لا يدعم تعديل الغلاف (لم يُعدّل المستند).',
      'ambiguous_selection': 'تم تحديد عدة مقاطع صوتية؛ اختر مقطعاً واحداً أولاً.',
      'field_locked': 'المسار الصوتي أو حقل الكسب مقفل؛ رُفض التعديل.',
      'master_invalid': 'لم يتم العثور على الناقل الرئيسي.',
      'master_reset': 'أُعيد كسب الناقل الرئيسي إلى 0.0 dB.',
      'master_gain_set': 'تم ضبط كسب الناقل الرئيسي إلى',
      'pan_left': 'تم ضبط التوزيع الرئيسي إلى L (-0.5).',
      'pan_center': 'تم توسيط التوزيع الرئيسي C (0.0).',
      'pan_right': 'تم ضبط التوزيع الرئيسي إلى R (+0.5).',
      'master_muted': 'تم كتم الناقل الرئيسي.',
      'master_unmuted': 'تم إلغاء كتم الناقل الرئيسي.',
      'master_solo': 'تم تفعيل الانفراد للناقل الرئيسي.',
      'master_unsolo': 'تم إلغاء الانفراد للناقل الرئيسي.',
      'noop_redo_preserved': 'التلاشي مطبّق بالفعل (بدون إعادة كتابة؛ محفوظ في Redo).',
      'fade_applied': 'تم تطبيق غلاف التلاشي (تراجع بخطوة واحدة).',
      'cleared_kfs': 'تم مسح الإطارات المفتاحية الحدية (تراجع بخطوة واحدة).',
      'min_fade_reached': 'تم بلوغ الحد الأدنى لمدة التلاشي 0.1s.',
      'max_fade_reached': 'تم بلوغ الحد الأقصى لمدة التلاشي 10.0s.',
      'no_clip': 'لا يوجد مقطع صوتي في المسار الحالي.',
      'no_kfs': 'لا توجد إطارات كسب مفتاحية في المقطع الحالي.',
      'clip_too_short': 'مدة المقطع الصوتي قصيرة جداً للتلاشي المتماثل.',
      'no_change': 'دون تغيير',
    },
  };

  static const _zhHans = AudioEnvelopeV024Strings._(
    locale: StudioUiLocale.zhHans,
    envelopeTitle: '音频淡入淡出包络 · 主总线混音 · 只读响度诊断（Slice A6/A15）',
    loudnessCardTitle: '只读响度诊断与诚实锁（云端 Linux 本机口径，非真机/导出门禁）',
    loudnessUnmeasured: '只读响度诊断：尚未执行本地 DSP 测量（默认导出不启用 limiter）',
    loudnessMeasuredPrefix: '只读响度诊断：',
    copyAudioSummary: '复制音频摘要',
    copiedAudioSummary: '已复制确定性音频摘要',
    statusAmbiguous: '状态：多选歧义（请单选音频片段）',
    statusMasterMuted: '状态：主总线已静音',
    statusMasterLevelWarn: '状态：主总线电平告警',
    statusNoClip: '状态：无可用音频片段',
    statusEnvelopeReadyPrefix: '状态：已设包络 ',
    statusEnvelopeReadySuffix: ' 点（就绪）',
    statusPendingEnvelope: '状态：待设包络（就绪）',
    noAvailableTrack: '当前无可用轨道',
    trackLockedSuffix: '·已锁',
    noneWord: '无',
    noClipWord: '无片段',
    fadeInLabel: '淡入',
    fadeOutLabel: '淡出',
    clearBoundaryKeyframes: '清除边界关键帧',
    masterBusLabel: '主总线 Master Bus：',
    panLabel: '声像',
    mutedWord: '已静音',
    normalWord: '正常',
    soloWord: '独奏',
    masterMinus3: '主总线 -3 dB',
    masterZero: '主总线 0 dB',
    masterPlus3: '主总线 +3 dB',
    panLeft: '声像 L',
    panCenter: '声像 C',
    panRight: '声像 R',
    unmuteM: '取消静音 M',
    muteM: '主总线静音 M',
    unsoloS: '取消独奏 S',
    soloS: '主总线独奏 S',
    customFadeDurationPrefix: '自定义淡入淡出时长：',
    applyCustomFadeIn: '应用自定义淡入',
    applyCustomFadeOut: '应用自定义淡出',
    applySymmetricFade: '双端对称淡入淡出',
    v024Title: '音频 V-024 自动化与手动增益一致度只读诊断',
    v024HonestyBannerTitle: '固定诚实口径（只读，不提供 Limiter 门禁或 syncLock 开关）',
    v024I023StillOpen: 'I-023 仍开放',
    v024RunButton: '运行本地纯 Dart 诊断',
    v024CopySummaryButton: '复制只读摘要',
    v024CopiedBadge: '已复制只读摘要',
    v024AllPassed: '本地纯 Dart 场景全部通过',
    v024HasFailed: '存在未通过场景',
    v024FilterAll: '全部场景',
    v024FilterFailed: '仅未通过',
    v024FilterPassed: '仅通过',
    v024FilterEmpty: '当前筛选条件下无匹配场景。',
    v024Passed: '通过',
    v024Failed: '未通过',
    v024Ceiling: '上限',
    v024MeasuredTruePeak: '实测真峰值',
    v024Preview512Diff: 'preview512 最大差',
    v024Preview1024Diff: 'preview1024 最大差',
    v024DefaultBypassDiff: '默认导出旁路差',
    v024ManualGainPreserved: 'I-009 手动增益保留：',
    yesWord: '是',
    noWord: '否',
    v024ScenarioCountPrefix: '共 ',
    v024ScenarioCountSuffix: ' 组场景',
    v024RunFailedPrefix: '本地纯 Dart 诊断运行失败：',
  );

  static const _en = AudioEnvelopeV024Strings._(
    locale: StudioUiLocale.en,
    envelopeTitle: 'Audio Fade Envelope · Master Bus Mixer · Read-Only Loudness (Slice A6/A15)',
    loudnessCardTitle: 'Read-Only Loudness & Honesty Locks (Cloud Linux Local Only)',
    loudnessUnmeasured: 'Read-Only Loudness: Local DSP measurement not run yet (default export disables limiter)',
    loudnessMeasuredPrefix: 'Read-Only Loudness: ',
    copyAudioSummary: 'Copy Audio Summary',
    copiedAudioSummary: 'Deterministic Audio Summary Copied',
    statusAmbiguous: 'Status: Ambiguous Multi-Select (Select 1 Audio Clip)',
    statusMasterMuted: 'Status: Master Bus Muted',
    statusMasterLevelWarn: 'Status: Master Bus Level Warning',
    statusNoClip: 'Status: No Audio Clip Available',
    statusEnvelopeReadyPrefix: 'Status: Envelope ',
    statusEnvelopeReadySuffix: ' pts (Ready)',
    statusPendingEnvelope: 'Status: Pending Envelope (Ready)',
    noAvailableTrack: 'No tracks available',
    trackLockedSuffix: ' · Locked',
    noneWord: 'None',
    noClipWord: 'No clip',
    fadeInLabel: 'Fade In',
    fadeOutLabel: 'Fade Out',
    clearBoundaryKeyframes: 'Clear Boundary Keyframes',
    masterBusLabel: 'Master Bus: ',
    panLabel: 'Pan',
    mutedWord: 'Muted',
    normalWord: 'Normal',
    soloWord: 'Solo',
    masterMinus3: 'Master -3 dB',
    masterZero: 'Master 0 dB',
    masterPlus3: 'Master +3 dB',
    panLeft: 'Pan L',
    panCenter: 'Pan C',
    panRight: 'Pan R',
    unmuteM: 'Unmute M',
    muteM: 'Master Mute M',
    unsoloS: 'Unsolo S',
    soloS: 'Master Solo S',
    customFadeDurationPrefix: 'Custom Fade Duration: ',
    applyCustomFadeIn: 'Apply Custom Fade In',
    applyCustomFadeOut: 'Apply Custom Fade Out',
    applySymmetricFade: 'Symmetric Dual Fade',
    v024Title: 'Audio V-024 Automation & Manual Gain Parity Diagnostics (Read-Only)',
    v024HonestyBannerTitle: 'Fixed Honesty Locks (Read-Only, No Limiter Gate or syncLock Toggle)',
    v024I023StillOpen: 'I-023 Still Open',
    v024RunButton: 'Run Local Pure-Dart Diagnostics',
    v024CopySummaryButton: 'Copy Read-Only Summary',
    v024CopiedBadge: 'Read-Only Summary Copied',
    v024AllPassed: 'All Local Pure-Dart Scenarios Passed',
    v024HasFailed: 'Failed Scenarios Detected',
    v024FilterAll: 'All Scenarios',
    v024FilterFailed: 'Failed Only',
    v024FilterPassed: 'Passed Only',
    v024FilterEmpty: 'No matching scenarios for current filter.',
    v024Passed: 'Passed',
    v024Failed: 'Failed',
    v024Ceiling: 'Ceiling',
    v024MeasuredTruePeak: 'True Peak',
    v024Preview512Diff: 'preview512 Max Diff',
    v024Preview1024Diff: 'preview1024 Max Diff',
    v024DefaultBypassDiff: 'Default Export Bypass Diff',
    v024ManualGainPreserved: 'I-009 Manual Gain Preserved: ',
    yesWord: 'Yes',
    noWord: 'No',
    v024ScenarioCountPrefix: 'Total ',
    v024ScenarioCountSuffix: ' scenarios',
    v024RunFailedPrefix: 'Local pure-Dart diagnostics failed: ',
  );

  static const _ja = AudioEnvelopeV024Strings._(
    locale: StudioUiLocale.ja,
    envelopeTitle: '音声フェードエンベロープ · マスターバス · 読取専用ラウドネス診断 (Slice A6/A15)',
    loudnessCardTitle: '読取専用ラウドネス診断と誠実ロック（クラウド Linux ローカル限定）',
    loudnessUnmeasured: '読取専用ラウドネス：ローカル DSP 未計測（既定出力は limiter 無効）',
    loudnessMeasuredPrefix: '読取専用ラウドネス：',
    copyAudioSummary: '音声サマリーをコピー',
    copiedAudioSummary: '確定音声サマリーをコピー済',
    statusAmbiguous: '状態：複数選択（音声クリップを1件選択）',
    statusMasterMuted: '状態：マスターバスミュート中',
    statusMasterLevelWarn: '状態：マスターバスレベル警告',
    statusNoClip: '状態：利用可能な音声クリップなし',
    statusEnvelopeReadyPrefix: '状態：エンベロープ ',
    statusEnvelopeReadySuffix: ' 点（準備完了）',
    statusPendingEnvelope: '状態：エンベロープ未設定（準備完了）',
    noAvailableTrack: '利用可能なトラックがありません',
    trackLockedSuffix: '·ロック済',
    noneWord: 'なし',
    noClipWord: 'クリップなし',
    fadeInLabel: 'フェードイン',
    fadeOutLabel: 'フェードアウト',
    clearBoundaryKeyframes: '境界キーフレームを消去',
    masterBusLabel: 'マスターバス：',
    panLabel: 'パン',
    mutedWord: 'ミュート',
    normalWord: '通常',
    soloWord: 'ソロ',
    masterMinus3: 'マスター -3 dB',
    masterZero: 'マスター 0 dB',
    masterPlus3: 'マスター +3 dB',
    panLeft: 'パン L',
    panCenter: 'パン C',
    panRight: 'パン R',
    unmuteM: 'ミュート解除 M',
    muteM: 'マスターミュート M',
    unsoloS: 'ソロ解除 S',
    soloS: 'マスターソロ S',
    customFadeDurationPrefix: 'カスタムフェード長：',
    applyCustomFadeIn: 'カスタムフェードイン適用',
    applyCustomFadeOut: 'カスタムフェードアウト適用',
    applySymmetricFade: '両端対称フェード',
    v024Title: '音声 V-024 オートメーション・手動ゲイン一致度 読取専用診断',
    v024HonestyBannerTitle: '固定誠実ロック（読取専用・Limiter ゲート / syncLock 切替なし）',
    v024I023StillOpen: 'I-023 未完了',
    v024RunButton: 'ローカル Pure-Dart 診断を実行',
    v024CopySummaryButton: '読取専用サマリーをコピー',
    v024CopiedBadge: '読取専用サマリーをコピー済',
    v024AllPassed: 'ローカル Pure-Dart 全シナリオ通過',
    v024HasFailed: '未通過シナリオあり',
    v024FilterAll: '全シナリオ',
    v024FilterFailed: '未通過のみ',
    v024FilterPassed: '通過のみ',
    v024FilterEmpty: '現在のフィルタ条件に一致するシナリオはありません。',
    v024Passed: '通過',
    v024Failed: '未通過',
    v024Ceiling: '上限',
    v024MeasuredTruePeak: '実測トゥルーピーク',
    v024Preview512Diff: 'preview512 最大差',
    v024Preview1024Diff: 'preview1024 最大差',
    v024DefaultBypassDiff: '既定出力バイパス差',
    v024ManualGainPreserved: 'I-009 手動ゲイン保持：',
    yesWord: 'はい',
    noWord: 'いいえ',
    v024ScenarioCountPrefix: '計 ',
    v024ScenarioCountSuffix: ' シナリオ',
    v024RunFailedPrefix: 'ローカル Pure-Dart 診断に失敗：',
  );

  static const _es = AudioEnvelopeV024Strings._(
    locale: StudioUiLocale.es,
    envelopeTitle: 'Envolvente de fundido · Bus maestro · Sonoridad solo lectura (Slice A6/A15)',
    loudnessCardTitle: 'Sonoridad solo lectura y bloqueos de honestidad (solo Linux local)',
    loudnessUnmeasured: 'Sonoridad solo lectura: sin medición DSP local (exportación sin limiter)',
    loudnessMeasuredPrefix: 'Sonoridad solo lectura: ',
    copyAudioSummary: 'Copiar resumen de audio',
    copiedAudioSummary: 'Resumen determinista copiado',
    statusAmbiguous: 'Estado: Selección múltiple ambigua (elige 1 clip)',
    statusMasterMuted: 'Estado: Bus maestro silenciado',
    statusMasterLevelWarn: 'Estado: Alerta de nivel del bus maestro',
    statusNoClip: 'Estado: Sin clip de audio disponible',
    statusEnvelopeReadyPrefix: 'Estado: Envolvente ',
    statusEnvelopeReadySuffix: ' pts (Listo)',
    statusPendingEnvelope: 'Estado: Envolvente pendiente (Listo)',
    noAvailableTrack: 'No hay pistas disponibles',
    trackLockedSuffix: ' · Bloqueada',
    noneWord: 'Ninguno',
    noClipWord: 'Sin clip',
    fadeInLabel: 'Entrada',
    fadeOutLabel: 'Salida',
    clearBoundaryKeyframes: 'Borrar keyframes de borde',
    masterBusLabel: 'Bus maestro: ',
    panLabel: 'Pan',
    mutedWord: 'Silenciado',
    normalWord: 'Normal',
    soloWord: 'Solo',
    masterMinus3: 'Master -3 dB',
    masterZero: 'Master 0 dB',
    masterPlus3: 'Master +3 dB',
    panLeft: 'Pan L',
    panCenter: 'Pan C',
    panRight: 'Pan R',
    unmuteM: 'Quitar silencio M',
    muteM: 'Silenciar Master M',
    unsoloS: 'Quitar solo S',
    soloS: 'Solo Master S',
    customFadeDurationPrefix: 'Duración de fundido: ',
    applyCustomFadeIn: 'Aplicar entrada',
    applyCustomFadeOut: 'Aplicar salida',
    applySymmetricFade: 'Fundido simétrico dual',
    v024Title: 'Diagnóstico solo lectura V-024 de automatización y ganancia manual',
    v024HonestyBannerTitle: 'Bloqueos de honestidad (solo lectura, sin interruptor de Limiter ni syncLock)',
    v024I023StillOpen: 'I-023 aún abierto',
    v024RunButton: 'Ejecutar diagnóstico local en Dart puro',
    v024CopySummaryButton: 'Copiar resumen solo lectura',
    v024CopiedBadge: 'Resumen solo lectura copiado',
    v024AllPassed: 'Todos los escenarios locales en Dart puro pasaron',
    v024HasFailed: 'Se detectaron escenarios fallidos',
    v024FilterAll: 'Todos',
    v024FilterFailed: 'Solo fallidos',
    v024FilterPassed: 'Solo aprobados',
    v024FilterEmpty: 'No hay escenarios que coincidan con el filtro actual.',
    v024Passed: 'Aprobado',
    v024Failed: 'Fallido',
    v024Ceiling: 'Techo',
    v024MeasuredTruePeak: 'Pico verdadero',
    v024Preview512Diff: 'Dif. máx preview512',
    v024Preview1024Diff: 'Dif. máx preview1024',
    v024DefaultBypassDiff: 'Dif. bypass exportación',
    v024ManualGainPreserved: 'Ganancia manual I-009 preservada: ',
    yesWord: 'Sí',
    noWord: 'No',
    v024ScenarioCountPrefix: 'Total ',
    v024ScenarioCountSuffix: ' escenarios',
    v024RunFailedPrefix: 'Error al ejecutar diagnóstico local: ',
  );

  static const _ar = AudioEnvelopeV024Strings._(
    locale: StudioUiLocale.ar,
    envelopeTitle: 'غلاف تلاشي الصوت · الناقل الرئيسي · تشخيص الجهارة للقراءة فقط (Slice A6/A15)',
    loudnessCardTitle: 'تشخيص الجهارة للقراءة فقط وأقفال الصدق (Linux محلي فقط)',
    loudnessUnmeasured: 'تشخيص الجهارة: لم يُنفّذ قياس DSP محلي بعد (التصدير الافتراضي بدون limiter)',
    loudnessMeasuredPrefix: 'تشخيص الجهارة: ',
    copyAudioSummary: 'نسخ ملخص الصوت',
    copiedAudioSummary: 'تم نسخ ملخص الصوت الحتمي',
    statusAmbiguous: 'الحالة: تحديد متعدد ملتبس (اختر مقطعاً واحداً)',
    statusMasterMuted: 'الحالة: الناقل الرئيسي مكتوم',
    statusMasterLevelWarn: 'الحالة: تحذير مستوى الناقل الرئيسي',
    statusNoClip: 'الحالة: لا يوجد مقطع صوتي متاح',
    statusEnvelopeReadyPrefix: 'الحالة: الغلاف ',
    statusEnvelopeReadySuffix: ' نقطة (جاهز)',
    statusPendingEnvelope: 'الحالة: بانتظار الغلاف (جاهز)',
    noAvailableTrack: 'لا توجد مسارات متاحة',
    trackLockedSuffix: ' · مقفل',
    noneWord: 'لا يوجد',
    noClipWord: 'بدون مقطع',
    fadeInLabel: 'تلاشي دخول',
    fadeOutLabel: 'تلاشي خروج',
    clearBoundaryKeyframes: 'مسح الإطارات الحدية',
    masterBusLabel: 'الناقل الرئيسي: ',
    panLabel: 'توزيع',
    mutedWord: 'مكتوم',
    normalWord: 'عادي',
    soloWord: 'منفرد',
    masterMinus3: 'الرئيسي -3 dB',
    masterZero: 'الرئيسي 0 dB',
    masterPlus3: 'الرئيسي +3 dB',
    panLeft: 'توزيع L',
    panCenter: 'توزيع C',
    panRight: 'توزيع R',
    unmuteM: 'إلغاء الكتم M',
    muteM: 'كتم الرئيسي M',
    unsoloS: 'إلغاء الانفراد S',
    soloS: 'انفراد الرئيسي S',
    customFadeDurationPrefix: 'مدة التلاشي المخصصة: ',
    applyCustomFadeIn: 'تطبيق تلاشي الدخول',
    applyCustomFadeOut: 'تطبيق تلاشي الخروج',
    applySymmetricFade: 'تلاشي متماثل مزدوج',
    v024Title: 'تشخيص تطابق أتمتة V-024 والكسب اليدوي (للقراءة فقط)',
    v024HonestyBannerTitle: 'أقفال الصدق الثابتة (للقراءة فقط، دون بوابة Limiter أو تبديل syncLock)',
    v024I023StillOpen: 'I-023 ما زال مفتوحاً',
    v024RunButton: 'تشغيل التشخيص المحلي بـ Dart الخالص',
    v024CopySummaryButton: 'نسخ الملخص للقراءة فقط',
    v024CopiedBadge: 'تم نسخ الملخص للقراءة فقط',
    v024AllPassed: 'نجحت جميع سيناريوهات Dart الخالص المحلية',
    v024HasFailed: 'توجد سيناريوهات لم تنجح',
    v024FilterAll: 'كل السيناريوهات',
    v024FilterFailed: 'الفاشلة فقط',
    v024FilterPassed: 'الناجحة فقط',
    v024FilterEmpty: 'لا توجد سيناريوهات مطابقة للتصفية الحالية.',
    v024Passed: 'نجح',
    v024Failed: 'فشل',
    v024Ceiling: 'السقف',
    v024MeasuredTruePeak: 'الذروة الحقيقية',
    v024Preview512Diff: 'أقصى فرق preview512',
    v024Preview1024Diff: 'أقصى فرق preview1024',
    v024DefaultBypassDiff: 'فرق تجاوز التصدير الافتراضي',
    v024ManualGainPreserved: 'حفظ الكسب اليدوي I-009: ',
    yesWord: 'نعم',
    noWord: 'لا',
    v024ScenarioCountPrefix: 'الإجمالي ',
    v024ScenarioCountSuffix: ' سيناريوهات',
    v024RunFailedPrefix: 'فشل تشغيل التشخيص المحلي: ',
  );
}
