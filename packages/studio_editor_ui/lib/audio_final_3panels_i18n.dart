import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

/// 5-locale strongly-typed catalog for the final 3 audio UI panels (Slice A49):
/// - `audio_envelope_loudness_strip.dart`
/// - `audio_i023_underrun_phase_strip.dart`
/// - `audio_v024_parity_diagnostics_strip.dart`
///
/// Defaults to Simplified Chinese (`StudioUiLocale.zhHans`) when no
/// [WorkbenchLocaleScope] is mounted to preserve 100% legacy test compatibility.
@immutable
class AudioFinal3PanelsI18n {
  const AudioFinal3PanelsI18n(this.locale);

  final StudioUiLocale locale;

  static AudioFinal3PanelsI18n of(BuildContext context) {
    final loc =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return AudioFinal3PanelsI18n(loc);
  }

  static AudioFinal3PanelsI18n forLocale(StudioUiLocale locale) =>
      AudioFinal3PanelsI18n(locale);

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) =>
      switch (locale) {
        StudioUiLocale.zhHans => zh,
        StudioUiLocale.en => en,
        StudioUiLocale.ja => ja,
        StudioUiLocale.es => es,
        StudioUiLocale.ar => ar,
      };

  // --- AudioEnvelopeLoudnessStrip ---

  String fadeUnsupportedTrack(String kind) => _pick(
        zh: 'FEATURE_NOT_IMPLEMENTED：非音频轨（$kind）不支持淡入淡出包络，未写入文档',
        en: 'FEATURE_NOT_IMPLEMENTED: Non-audio track ($kind) does not support fade envelopes; nothing written.',
        ja: 'FEATURE_NOT_IMPLEMENTED：非オーディオトラック（$kind）はフェード非対応のため未保存です',
        es: 'FEATURE_NOT_IMPLEMENTED: La pista no de audio ($kind) no admite fundidos; sin cambios.',
        ar: 'FEATURE_NOT_IMPLEMENTED: المسار غير الصوتي ($kind) لا يدعم التلاشي؛ لم يُكتب شيء.',
      );

  String fadeAmbiguous(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选 1 条音频片段后再应用淡入淡出，未写入文档',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select 1 clip before applying fade.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION：$count 件のオーディオクリップが選択中です。1件に絞ってから適用してください',
        es: 'AMBIGUOUS_AUDIO_SELECTION: Hay $count clips de audio seleccionados; elige 1 antes de aplicar el fundido.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ اختر مقطعاً واحداً قبل التلاشي.',
      );

  String get fadeTrackLocked => _pick(
        zh: 'FIELD_LOCKED：音频轨已锁定，拒绝写入淡入淡出关键帧',
        en: 'FIELD_LOCKED: Audio track is locked; fade keyframes refused.',
        ja: 'FIELD_LOCKED：オーディオトラックがロック中のためフェードを書き込めません',
        es: 'FIELD_LOCKED: La pista de audio está bloqueada; fundido rechazado.',
        ar: 'FIELD_LOCKED: المسار الصوتي مقفل؛ تم رفض إطارات التلاشي.',
      );

  String get fadeNoClip => _pick(
        zh: '当前音频轨无片段，无法写入淡入淡出关键帧',
        en: 'No clip on the target audio track; cannot write fade keyframes.',
        ja: '対象オーディオトラックにクリップがありません',
        es: 'No hay clips en la pista de audio; no se pueden escribir fundidos.',
        ar: 'لا يوجد مقطع على المسار الصوتي لكتابة التلاشي.',
      );

  String get fadeClipGainLocked => _pick(
        zh: 'FIELD_LOCKED：当前音频片段增益字段已锁定，拒绝写入淡入淡出关键帧',
        en: 'FIELD_LOCKED: Clip gain field is locked; fade keyframes refused.',
        ja: 'FIELD_LOCKED：クリップのゲイン項目がロック中のためフェードを書き込めません',
        es: 'FIELD_LOCKED: La ganancia del clip está bloqueada; fundido rechazado.',
        ar: 'FIELD_LOCKED: حقل كسب المقطع مقفل؛ تم رفض التلاشي.',
      );

  String fadeLabel({required bool isFadeIn, required String secText}) => _pick(
        zh: isFadeIn ? '音频淡入 ${secText}s' : '音频淡出 ${secText}s',
        en: isFadeIn ? 'Audio fade-in ${secText}s' : 'Audio fade-out ${secText}s',
        ja: isFadeIn ? 'オーディオフェードイン ${secText}s' : 'オーディオフェードアウト ${secText}s',
        es: isFadeIn ? 'Fundido de entrada ${secText}s' : 'Fundido de salida ${secText}s',
        ar: isFadeIn ? 'تلاشي دخول ${secText}s' : 'تلاشي خروج ${secText}s',
      );

  String fadeAlreadyApplied(String label) => _pick(
        zh: '当前片段已应用$label，无需重复写入（保留 Redo 历史）',
        en: '$label is already applied; skipped to preserve Redo history.',
        ja: '$label は既に適用済みのため重複書き込みを省略しました（Redo 保持）',
        es: '$label ya está aplicado; omitido para conservar el historial de rehacer.',
        ar: 'تم تطبيق $label مسبقاً؛ تم التخطي للحفاظ على سجل الإعادة.',
      );

  String fadeAppliedOk(String label) => _pick(
        zh: '已应用$label（1 步可撤销）',
        en: 'Applied $label (1-step undoable).',
        ja: '$label を適用しました（1ステップ取消可能）',
        es: 'Se aplicó $label (deshacer en 1 paso).',
        ar: 'تم تطبيق $label (قابل للتراجع بخطوة واحدة).',
      );

  String fadeDurationBound({required bool isMin}) => _pick(
        zh: isMin ? '已达最短淡入淡出时长 0.1s' : '已达最长淡入淡出时长 10.0s',
        en: isMin
            ? 'Reached minimum fade duration 0.1s.'
            : 'Reached maximum fade duration 10.0s.',
        ja: isMin ? '最短フェード長 0.1s に達しました' : '最長フェード長 10.0s に達しました',
        es: isMin
            ? 'Duración mínima de fundido alcanzada: 0.1s.'
            : 'Duración máxima de fundido alcanzada: 10.0s.',
        ar: isMin
            ? 'تم بلوغ أقل مدة تلاشي 0.1s.'
            : 'تم بلوغ أقصى مدة تلاشي 10.0s.',
      );

  String symFadeUnsupportedTrack(String kind) => _pick(
        zh: 'FEATURE_NOT_IMPLEMENTED：非音频轨（$kind）不支持双端对称淡入淡出，未写入文档',
        en: 'FEATURE_NOT_IMPLEMENTED: Non-audio track ($kind) does not support symmetric fade; nothing written.',
        ja: 'FEATURE_NOT_IMPLEMENTED：非オーディオトラック（$kind）は両端フェード非対応です',
        es: 'FEATURE_NOT_IMPLEMENTED: La pista no de audio ($kind) no admite fundido simétrico.',
        ar: 'FEATURE_NOT_IMPLEMENTED: المسار غير الصوتي ($kind) لا يدعم التلاشي المتماثل.',
      );

  String symFadeAmbiguous(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选 1 条音频片段后再应用双端对称淡入淡出，未写入文档',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select 1 clip before symmetric fade.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION：$count 件のオーディオクリップが選択中です。1件に絞ってください',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; elige 1 antes del fundido simétrico.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع؛ اختر مقطعاً واحداً للتلاشي المتماثل.',
      );

  String get symFadeTrackLocked => _pick(
        zh: 'FIELD_LOCKED：音频轨已锁定，拒绝写入双端对称淡入淡出关键帧',
        en: 'FIELD_LOCKED: Audio track is locked; symmetric fade refused.',
        ja: 'FIELD_LOCKED：オーディオトラックがロック中のため両端フェードを書き込めません',
        es: 'FIELD_LOCKED: Pista de audio bloqueada; fundido simétrico rechazado.',
        ar: 'FIELD_LOCKED: المسار الصوتي مقفل؛ تم رفض التلاشي المتماثل.',
      );

  String get symFadeNoClip => _pick(
        zh: '当前音频轨无片段，无法写入双端对称淡入淡出关键帧',
        en: 'No clip on target audio track; cannot write symmetric fade.',
        ja: '対象オーディオトラックにクリップがありません',
        es: 'No hay clips en la pista de audio para el fundido simétrico.',
        ar: 'لا يوجد مقطع صوتي لكتابة التلاشي المتماثل.',
      );

  String get symFadeClipGainLocked => _pick(
        zh: 'FIELD_LOCKED：当前音频片段增益字段已锁定，拒绝写入双端对称淡入淡出关键帧',
        en: 'FIELD_LOCKED: Clip gain field is locked; symmetric fade refused.',
        ja: 'FIELD_LOCKED：クリップのゲイン項目がロック中のため両端フェードを書き込めません',
        es: 'FIELD_LOCKED: Ganancia del clip bloqueada; fundido simétrico rechazado.',
        ar: 'FIELD_LOCKED: حقل كسب المقطع مقفل؛ تم رفض التلاشي المتماثل.',
      );

  String get symFadeClipTooShort => _pick(
        zh: '当前音频片段时长不足，无法写入双端对称淡入淡出关键帧',
        en: 'Audio clip is too short for symmetric fade keyframes.',
        ja: 'クリップ長が不足しているため両端フェードを書き込めません',
        es: 'El clip es demasiado corto para aplicar fundido simétrico.',
        ar: 'مدة المقطع الصوتي قصيرة جداً للتلاشي المتماثل.',
      );

  String get symFadeClampNote => _pick(
        zh: '（已按片段时长防重叠缩放）',
        en: ' (scaled to clip length to prevent overlap)',
        ja: '（クリップ長に合わせて重複防止調整済み）',
        es: ' (ajustado a la duración del clip para evitar solapamiento)',
        ar: ' (تم القياس حسب طول المقطع لمنع التداخل)',
      );

  String symFadeLabel(String secLabel) => _pick(
        zh: '双端对称淡入淡出 $secLabel',
        en: 'Symmetric fade $secLabel',
        ja: '両端対称フェード $secLabel',
        es: 'Fundido simétrico $secLabel',
        ar: 'تلاشي متماثل $secLabel',
      );

  String symFadeAppliedOk(String label, String clampNote) => _pick(
        zh: '已应用$label$clampNote（1 步可撤销）',
        en: 'Applied $label$clampNote (1-step undoable).',
        ja: '$label$clampNote を適用しました（1ステップ取消可能）',
        es: 'Se aplicó $label$clampNote (deshacer en 1 paso).',
        ar: 'تم تطبيق $label$clampNote (قابل للتراجع بخطوة واحدة).',
      );

  String clearUnsupportedTrack(String kind) => _pick(
        zh: 'FEATURE_NOT_IMPLEMENTED：非音频轨（$kind）不支持音量包络清除，未写入文档',
        en: 'FEATURE_NOT_IMPLEMENTED: Non-audio track ($kind) does not support clearing volume envelopes.',
        ja: 'FEATURE_NOT_IMPLEMENTED：非オーディオトラック（$kind）は音量エンベロープ消去非対応です',
        es: 'FEATURE_NOT_IMPLEMENTED: La pista no de audio ($kind) no admite borrar envolventes.',
        ar: 'FEATURE_NOT_IMPLEMENTED: المسار غير الصوتي ($kind) لا يدعم مسح مغلف الصوت.',
      );

  String clearAmbiguous(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选 1 条音频片段后再清除包络，未写入文档',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select 1 clip before clearing envelope.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION：$count 件選択中です。1件に絞ってから消去してください',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; elige 1 antes de borrar la envolvente.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع؛ اختر مقطعاً واحداً قبل المسح.',
      );

  String get clearTrackLocked => _pick(
        zh: 'FIELD_LOCKED：音频轨已锁定，拒绝清除音量关键帧',
        en: 'FIELD_LOCKED: Audio track is locked; clearing keyframes refused.',
        ja: 'FIELD_LOCKED：オーディオトラックがロック中のため消去できません',
        es: 'FIELD_LOCKED: Pista de audio bloqueada; borrado rechazado.',
        ar: 'FIELD_LOCKED: المسار الصوتي مقفل؛ تم رفض مسح الإطارات.',
      );

  String get clearNoClip => _pick(
        zh: '当前音频轨无片段，无需清除',
        en: 'No clip on target audio track; nothing to clear.',
        ja: '対象オーディオトラックにクリップがないため消去不要です',
        es: 'No hay clips en la pista de audio; nada que borrar.',
        ar: 'لا يوجد مقطع صوتي؛ لا شيء للمسح.',
      );

  String get clearNoKeyframes => _pick(
        zh: '当前片段无音量包络关键帧',
        en: 'No volume envelope keyframes on the selected clip.',
        ja: '選択クリップに音量エンベロープキーフレームはありません',
        es: 'El clip seleccionado no tiene fotogramas de envolvente.',
        ar: 'لا توجد إطارات مغلف صوت على المقطع المحدد.',
      );

  String get clearOpLabel => _pick(
        zh: '清除边界音量关键帧',
        en: 'Clear boundary gain keyframes',
        ja: '境界音量キーフレームを消去',
        es: 'Borrar fotogramas de límite de volumen',
        ar: 'مسح إطارات كسب الحدود',
      );

  String clearOk(int count) => _pick(
        zh: '已清除 $count 个音量包络关键帧（1 步可撤销）',
        en: 'Cleared $count volume envelope keyframes (1-step undoable).',
        ja: '$count 件の音量エンベロープキーフレームを消去しました（1ステップ取消可能）',
        es: 'Se borraron $count fotogramas de envolvente (deshacer en 1 paso).',
        ar: 'تم مسح $count إطارات مغلف صوت (قابل للتراجع بخطوة واحدة).',
      );

  String get masterBusMissing => _pick(
        zh: 'AUDIO_MASTER_INVALID：未找到主总线',
        en: 'AUDIO_MASTER_INVALID: Master audio bus not found.',
        ja: 'AUDIO_MASTER_INVALID：マスターバスが見つかりません',
        es: 'AUDIO_MASTER_INVALID: No se encontró el bus maestro.',
        ar: 'AUDIO_MASTER_INVALID: لم يتم العثور على الناقل الرئيسي.',
      );

  String masterGainAdjusted(String dbText) => _pick(
        zh: '主总线增益已调至 $dbText dB',
        en: 'Master bus gain set to $dbText dB.',
        ja: 'マスターバスゲインを $dbText dB に設定しました',
        es: 'Ganancia del bus maestro ajustada a $dbText dB.',
        ar: 'تم ضبط كسب الناقل الرئيسي إلى $dbText dB.',
      );

  String get masterGainResetZero => _pick(
        zh: '主总线增益已归零 0.0 dB',
        en: 'Master bus gain reset to 0.0 dB.',
        ja: 'マスターバスゲインを 0.0 dB にリセットしました',
        es: 'Ganancia del bus maestro restablecida a 0.0 dB.',
        ar: 'تمت إعادة كسب الناقل الرئيسي إلى 0.0 dB.',
      );

  String get masterPanLeft => _pick(
        zh: '主总线声像已设为 L (-0.5)',
        en: 'Master bus pan set to L (-0.5).',
        ja: 'マスターバスパンを L (-0.5) に設定しました',
        es: 'Panorama del bus maestro en L (-0.5).',
        ar: 'تم ضبط توازن الناقل الرئيسي إلى L (-0.5).',
      );

  String get masterPanCenter => _pick(
        zh: '主总线声像已居中 C (0.0)',
        en: 'Master bus pan centered at C (0.0).',
        ja: 'マスターバスパンを中央 C (0.0) に設定しました',
        es: 'Panorama del bus maestro centrado en C (0.0).',
        ar: 'تم توسيط الناقل الرئيسي عند C (0.0).',
      );

  String get masterPanRight => _pick(
        zh: '主总线声像已设为 R (+0.5)',
        en: 'Master bus pan set to R (+0.5).',
        ja: 'マスターバスパンを R (+0.5) に設定しました',
        es: 'Panorama del bus maestro en R (+0.5).',
        ar: 'تم ضبط توازن الناقل الرئيسي إلى R (+0.5).',
      );

  String masterMuteToggled({required bool muted}) => _pick(
        zh: muted ? '主总线已静音' : '主总线已取消静音',
        en: muted ? 'Master bus muted.' : 'Master bus unmuted.',
        ja: muted ? 'マスターバスをミュートしました' : 'マスターバスのミュートを解除しました',
        es: muted ? 'Bus maestro silenciado.' : 'Silencio del bus maestro desactivado.',
        ar: muted ? 'تم كتم الناقل الرئيسي.' : 'تم إلغاء كتم الناقل الرئيسي.',
      );

  String masterSoloToggled({required bool solo}) => _pick(
        zh: solo ? '主总线已独奏' : '主总线已取消独奏',
        en: solo ? 'Master bus soloed.' : 'Master bus unsoloed.',
        ja: solo ? 'マスターバスをソロにしました' : 'マスターバスのソロを解除しました',
        es: solo ? 'Solo del bus maestro activado.' : 'Solo del bus maestro desactivado.',
        ar: solo ? 'تم تفعيل الانفراد للناقل الرئيسي.' : 'تم إلغاء الانفراد للناقل الرئيسي.',
      );

  // --- AudioI023UnderrunPhaseStrip ---

  String i023SampleValidationRejected(String detail) => _pick(
        zh: '样本校验已拒绝：$detail',
        en: 'Sample validation rejected: $detail',
        ja: 'サンプル検証が拒否されました：$detail',
        es: 'Validación de muestra rechazada: $detail',
        ar: 'تم رفض التحقق من العينة: $detail',
      );

  String i023SampleStateRejected(String detail) => _pick(
        zh: '样本状态已拒绝：$detail',
        en: 'Sample state rejected: $detail',
        ja: 'サンプル状態が拒否されました：$detail',
        es: 'Estado de muestra rechazado: $detail',
        ar: 'تم رفض حالة العينة: $detail',
      );

  // --- AudioV024ParityDiagnosticsStrip ---

  String v024LocalDiagnosticsFailed(String detail) => _pick(
        zh: '本地纯 Dart 诊断运行失败：$detail',
        en: 'Local pure-Dart diagnostics failed: $detail',
        ja: 'ローカル純 Dart 診断に失敗しました：$detail',
        es: 'Error en el diagnóstico local en Dart puro: $detail',
        ar: 'فشل التشخيص المحلي بلغة Dart: $detail',
      );

  static bool isBackendNoChange(String message) => message.contains('（无变化）');

  String get noChangeSuffix => _pick(
        zh: '（无变化）',
        en: ' (no change)',
        ja: '（変更なし）',
        es: ' (sin cambios)',
        ar: ' (بدون تغيير)',
      );

  String normalizeOutcomeMessage(String raw) {
    if (locale == StudioUiLocale.zhHans) return raw;
    final noChange = _pick(
      zh: '（无变化）',
      en: ' (no change)',
      ja: '（変更なし）',
      es: ' (sin cambios)',
      ar: ' (بدون تغيير)',
    );
    return raw.replaceAll('（无变化）', noChange);
  }
}
