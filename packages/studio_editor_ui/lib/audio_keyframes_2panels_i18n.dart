/// Slice A48: Complete 5-locale (zh-CN / en / ja / es / ar) strongly-typed
/// string catalog for [AudioMixerKeyframesStrip] and
/// [InspectorAudioGainKeyframeControls].
///
/// Pure Web-safe library (zero dart:io / dart:ffi / dart:html /
/// package:flutter/material.dart / DateTime.now / Timer / runtimeType.toString).
/// When no [WorkbenchLocaleScope] is present, defaults to
/// [StudioUiLocale.zhHans] and preserves 100% legacy Chinese copy & Keys.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final class AudioKeyframes2PanelsI18n {
  const AudioKeyframes2PanelsI18n._(this.locale);

  final StudioUiLocale locale;

  static AudioKeyframes2PanelsI18n of(BuildContext context) {
    final loc =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return AudioKeyframes2PanelsI18n._(loc);
  }

  static AudioKeyframes2PanelsI18n forLocale(StudioUiLocale locale) =>
      AudioKeyframes2PanelsI18n._(locale);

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

  // --- Shared / Track kinds ---
  String get audioTrackFallback => _pick(
        zh: '音频轨',
        en: 'Audio Track',
        ja: 'オーディオトラック',
        es: 'Pista de audio',
        ar: 'مسار صوتي',
      );

  String kindLabel(String kind) => switch (kind) {
        'audio' => audioTrackFallback,
        'video' => _pick(
            zh: '视频轨',
            en: 'Video Track',
            ja: 'ビデオトラック',
            es: 'Pista de video',
            ar: 'مسار فيديو',
          ),
        'caption' => _pick(
            zh: '字幕轨',
            en: 'Caption Track',
            ja: '字幕トラック',
            es: 'Pista de subtítulos',
            ar: 'مسار الترجمة',
          ),
        _ => kind,
      };

  // --- AudioMixerKeyframesStrip ---
  String get mixerHeaderTitle => _pick(
        zh: '多轨混音与音量关键帧',
        en: 'Multi-Track Mixer & Volume Keyframes',
        ja: 'マルチトラックミキサーと音量キーフレーム',
        es: 'Mezclador multipista y fotogramas de volumen',
        ar: 'مازج المسارات المتعددة وإطارات الصوت المفتاحية',
      );

  String get mixerHonestyNote => _pick(
        zh: '音频轨走 SetAudioTrackState / I-009 关键帧（1 步撤销）；视频/字幕轨静音独奏与轨道头使用同一命令，锁定轨道拒绝修改；本混音面板不改写 syncLock（可在专业时间线轨道头的「同步锁（SL）」切换）；导出默认不启用限幅器。',
        en: 'Audio tracks use SetAudioTrackState / I-009 keyframes (1-step undo); video/caption mute & solo follow the same track-header admission, and locked tracks reject edits. This mixer never modifies syncLock (toggle SL in the timeline track header); export limiter is off by default.',
        ja: 'オーディオトラックは SetAudioTrackState / I-009 キーフレーム（1ステップUndo）を使用します。映像・字幕のミュート/ソロはトラックヘッダーと同一経路で、ロック済みトラックは変更拒否されます。syncLock は変更せず、書き出しリミッターは既定でオフです。',
        es: 'Las pistas de audio usan SetAudioTrackState / fotogramas I-009 (deshacer en 1 paso); silencio/solo de video y subtítulos siguen la misma admisión y las pistas bloqueadas rechazan cambios. Este mezclador no modifica syncLock y el limitador de exportación está desactivado por defecto.',
        ar: 'تستخدم مسارات الصوت SetAudioTrackState وإطارات I-009 المفتاحية (تراجع بخطوة واحدة)؛ ترفض المسارات المقفلة التعديل، ولا يعدّل هذا المازج syncLock، ومحدّد التصدير معطّل افتراضيًا.',
      );

  String get mixerTrackSectionTitle => _pick(
        zh: '轨道混音（M 静音 / S 独奏）',
        en: 'Track Mixing (M Mute / S Solo)',
        ja: 'トラックミキシング（M ミュート / S ソロ）',
        es: 'Mezcla de pistas (M Silencio / S Solo)',
        ar: 'مزج المسارات (M كتم / S منفرد)',
      );

  String get lockedBadge => _pick(
        zh: '已锁定',
        en: 'Locked',
        ja: 'ロック済み',
        es: 'Bloqueada',
        ar: 'مقفل',
      );

  String get clipGainSectionTitle => _pick(
        zh: '音频片段增益与 I-009 音量关键帧',
        en: 'Audio Clip Gain & I-009 Volume Keyframes',
        ja: 'オーディオクリップゲインと I-009 音量キーフレーム',
        es: 'Ganancia de clip de audio y fotogramas I-009',
        ar: 'كسب مقطع الصوت وإطارات الحجم I-009',
      );

  String get noAudioClipEmpty => _pick(
        zh: '当前时间线暂无音频片段，请先添加音频素材。',
        en: 'No audio clips on this timeline yet. Add audio media first.',
        ja: 'タイムラインにオーディオクリップがありません。先に音声素材を追加してください。',
        es: 'No hay clips de audio en esta línea de tiempo. Agrega audio primero.',
        ar: 'لا توجد مقاطع صوتية في الجدول الزمني بعد. أضف ملفًا صوتيًا أولاً.',
      );

  String get noKeyframesEmpty => _pick(
        zh: '当前片段暂无音量关键帧。',
        en: 'No volume keyframes on this clip yet.',
        ja: 'このクリップに音量キーフレームはまだありません。',
        es: 'Este clip aún no tiene fotogramas de volumen.',
        ar: 'لا توجد إطارات مفتاحية للصوت في هذا المقطع بعد.',
      );

  String get hitExistingKeyframe => _pick(
        zh: '已命中既有关键帧（保存将更新）',
        en: 'Existing keyframe matched (saving updates it)',
        ja: '既存キーフレームに一致（保存で更新）',
        es: 'Fotograma existente detectado (guardar lo actualiza)',
        ar: 'تمت مطابقة إطار مفتاحي موجود (الحفظ سيحدّثه)',
      );

  String get newKeyframeSlot => _pick(
        zh: '新关键帧位置',
        en: 'New keyframe position',
        ja: '新規キーフレーム位置',
        es: 'Nueva posición de fotograma',
        ar: 'موضع إطار مفتاحي جديد',
      );

  String get updatedTrackMuteSolo => _pick(
        zh: '已更新轨道静音或独奏',
        en: 'Updated track mute/solo state',
        ja: 'トラックのミュート/ソロを更新しました',
        es: 'Estado de silencio/solo actualizado',
        ar: 'تم تحديث حالة الكتم أو الانفراد للمسار',
      );

  String ambiguousSelectOrChip(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选或在下方点选唯一目标片段。',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select a single clip or pick one below.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件のオーディオクリップが選択中です。1件に絞るか下で選択してください。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips de audio seleccionados; elige un solo clip abajo.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ اختر مقطعًا واحدًا فقط أدناه.',
      );

  String ambiguousSelectSingle(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选目标片段。',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select a single target clip first.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件のオーディオクリップが選択中です。対象を1件選択してください。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips de audio seleccionados; selecciona un solo objetivo.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ حدد مقطعًا واحدًا أولاً.',
      );

  String ambiguousCannotAlignPlayhead(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，无法对齐播放头。',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; cannot align to playhead.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件のオーディオクリップが選択中のため再生ヘッドに合わせられません。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; no se puede alinear al cabezal.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ تعذرت المحاذاة مع مؤشر التشغيل.',
      );

  String ambiguousRefuseWriteKf(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，拒绝静默写入关键帧。',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; refused silent keyframe write.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件選択中のためキーフレームの暗黙書き込みを拒否しました。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; escritura silenciosa rechazada.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ تم رفض الكتابة الصامتة للإطار المفتاحي.',
      );

  String ambiguousRefuseDeleteKf(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，拒绝静默删除关键帧。',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; refused silent keyframe delete.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件選択中のためキーフレームの暗黙削除を拒否しました。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; eliminación silenciosa rechazada.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ تم رفض الحذف الصامت للإطار المفتاحي.',
      );

  String ambiguousSelectChipAbove(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：已多选 $count 条音频片段，请单选或点击上方片段芯片指定目标。',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select one or tap a clip chip above.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件選択中です。単一選択するか上のチップから指定してください。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; elige uno arriba.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع صوتية؛ اختر مقطعًا واحدًا أعلاه.',
      );

  String ambiguousBeforeOffset(int count) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选 1 条音频片段后再整体偏移关键帧，未写入文档',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select 1 clip before offsetting keyframes (no document write).',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件選択中です。1件に絞ってからオフセットしてください（未書き込み）。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; elige 1 clip antes de desplazar (sin escribir).',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع؛ حدد مقطعًا واحدًا قبل الإزاحة (لم يُكتب).',
      );

  String ambiguousBeforeAction(int count, String actionName) => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：当前多选了 $count 条音频片段，请先单选 1 条音频片段后再$actionName，未写入文档',
        en: 'AMBIGUOUS_AUDIO_SELECTION: $count audio clips selected; select 1 clip before "$actionName" (no document write).',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: $count 件選択中です。1件に絞ってから「$actionName」を実行してください（未書き込み）。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: $count clips seleccionados; elige 1 clip antes de "$actionName" (sin escribir).',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد $count مقاطع؛ حدد مقطعًا واحدًا قبل "$actionName" (لم يُكتب).',
      );

  String setClipGainOk(String db) => _pick(
        zh: '已设置片段增益 $db dB',
        en: 'Set clip gain to $db dB',
        ja: 'クリップゲインを $db dB に設定しました',
        es: 'Ganancia del clip ajustada a $db dB',
        ar: 'تم ضبط كسب المقطع على $db dB',
      );

  String jumpedToKf(String time, String db, String interp) => _pick(
        zh: '已跳转至关键帧 @ $time ($db dB, $interp)',
        en: 'Jumped to keyframe @ $time ($db dB, $interp)',
        ja: 'キーフレームへ移動 @ $time ($db dB, $interp)',
        es: 'Saltado al fotograma @ $time ($db dB, $interp)',
        ar: 'تم الانتقال إلى الإطار المفتاحي @ $time ($db dB, $interp)',
      );

  String get playheadClampedStart => _pick(
        zh: '播放头早于片段起点，已安全夹紧至 0.00s',
        en: 'Playhead precedes clip start; safely clamped to 0.00s',
        ja: '再生ヘッドがクリップ開始前のため 0.00s にクランプしました',
        es: 'El cabezal precede al clip; fijado en 0.00s',
        ar: 'مؤشر التشغيل قبل بداية المقطع؛ تم تقييده بأمان إلى 0.00s',
      );

  String playheadClampedEnd(String time) => _pick(
        zh: '播放头晚于片段终点，已安全夹紧至 $time',
        en: 'Playhead passes clip end; safely clamped to $time',
        ja: '再生ヘッドがクリップ終端後のため $time にクランプしました',
        es: 'El cabezal supera el fin del clip; fijado en $time',
        ar: 'مؤشر التشغيل بعد نهاية المقطع؛ تم تقييده إلى $time',
      );

  String alignedLoadedKf(String time, String db) => _pick(
        zh: '已对齐播放头并载入既有关键帧 @ $time ($db dB)',
        en: 'Aligned to playhead & loaded keyframe @ $time ($db dB)',
        ja: '再生ヘッドに合わせ既存キーフレームを読込 @ $time ($db dB)',
        es: 'Alineado al cabezal y fotograma cargado @ $time ($db dB)',
        ar: 'تمت المحاذاة وتحميل الإطار المفتاحي @ $time ($db dB)',
      );

  String alignedPlayhead(String time) => _pick(
        zh: '已对齐当前播放头 @ $time',
        en: 'Aligned to current playhead @ $time',
        ja: '現在の再生ヘッドに合わせました @ $time',
        es: 'Alineado al cabezal actual @ $time',
        ar: 'تمت المحاذاة مع مؤشر التشغيل الحالي @ $time',
      );

  String wroteVolumeKf(String time, String db, String interp) => _pick(
        zh: '已写入音量关键帧 @ $time ($db dB, $interp)',
        en: 'Saved volume keyframe @ $time ($db dB, $interp)',
        ja: '音量キーフレームを保存 @ $time ($db dB, $interp)',
        es: 'Fotograma de volumen guardado @ $time ($db dB, $interp)',
        ar: 'تم حفظ إطار الصوت المفتاحي @ $time ($db dB, $interp)',
      );

  String deletedVolumeKf(String time) => _pick(
        zh: '已删除音量关键帧 @ $time',
        en: 'Deleted volume keyframe @ $time',
        ja: '音量キーフレームを削除しました @ $time',
        es: 'Fotograma de volumen eliminado @ $time',
        ar: 'تم حذف إطار الصوت المفتاحي @ $time',
      );

  String clearMuteSoloAction(bool clearMute) => clearMute
      ? _pick(
          zh: '取消全部静音',
          en: 'Unmute All',
          ja: 'すべてミュート解除',
          es: 'Quitar silencio a todo',
          ar: 'إلغاء كتم الكل',
        )
      : _pick(
          zh: '取消全部独奏',
          en: 'Unsolo All',
          ja: 'すべてソロ解除',
          es: 'Quitar solo a todo',
          ar: 'إلغاء انفراد الكل',
        );

  String lockedOnlyMuteSolo(bool clearMute) => _pick(
        zh: 'FIELD_LOCKED：仅锁定音频轨处于${clearMute ? '静音' : '独奏'}状态，拒绝改写',
        en: 'FIELD_LOCKED: Only locked audio tracks are ${clearMute ? 'muted' : 'soloed'}; edit refused.',
        ja: 'FIELD_LOCKED: ロック済みトラックのみ${clearMute ? 'ミュート' : 'ソロ'}中のため変更を拒否しました。',
        es: 'FIELD_LOCKED: Solo hay pistas bloqueadas en ${clearMute ? 'silencio' : 'solo'}; cambio rechazado.',
        ar: 'FIELD_LOCKED: المسارات المقفلة فقط في حالة ${clearMute ? 'كتم' : 'انفراد'}؛ تم رفض التعديل.',
      );

  String noneActiveMuteSolo(bool clearMute) => _pick(
        zh: '当前无${clearMute ? '静音' : '独奏'}中的音频轨，无需重置',
        en: 'No audio tracks are currently ${clearMute ? 'muted' : 'soloed'}.',
        ja: '${clearMute ? 'ミュート' : 'ソロ'}中のオーディオトラックはありません。',
        es: 'No hay pistas de audio en ${clearMute ? 'silencio' : 'solo'}.',
        ar: 'لا توجد مسارات صوتية في حالة ${clearMute ? 'كتم' : 'انفراد'} حاليًا.',
      );

  String skippedLockedTracksNote(int count) => count == 0
      ? ''
      : _pick(
          zh: '（已跳过 $count 条锁定音频轨）',
          en: ' (skipped $count locked audio tracks)',
          ja: '（ロック済み $count トラックをスキップ）',
          es: ' (se omitieron $count pistas bloqueadas)',
          ar: ' (تم تخطي $count مسارات مقفلة)',
        );

  String appliedBulkMuteSolo(int count, String action, String skipped) => _pick(
        zh: '已对 $count 条音频轨$action$skipped（1 步可撤销）',
        en: 'Applied "$action" to $count audio tracks$skipped (1-step undo)',
        ja: '$count 件のオーディオトラックに「$action」を適用しました$skipped（1ステップUndo）',
        es: 'Aplicado "$action" a $count pistas$skipped (deshacer en 1 paso)',
        ar: 'تم تطبيق "$action" على $count مسارات صوتية$skipped (تراجع بخطوة واحدة)',
      );

  String get noClipOffsetError => _pick(
        zh: '当前无可用音频片段，未写入关键帧偏移',
        en: 'No audio clip available; keyframe offset not written.',
        ja: '対象のオーディオクリップがなくオフセットを書き込めません。',
        es: 'No hay clip de audio disponible; desplazamiento no guardado.',
        ar: 'لا يوجد مقطع صوتي متاح؛ لم تُكتب إزاحة الإطارات.',
      );

  String get fieldLockedOffsetError => _pick(
        zh: 'FIELD_LOCKED：目标音频轨或片段增益字段已锁定，拒绝整体偏移关键帧',
        en: 'FIELD_LOCKED: Target track or clip gain is locked; keyframe offset refused.',
        ja: 'FIELD_LOCKED: トラックまたはクリップゲインがロック中のためオフセットを拒否しました。',
        es: 'FIELD_LOCKED: Pista o ganancia bloqueada; desplazamiento rechazado.',
        ar: 'FIELD_LOCKED: المسار أو كسب المقطع مقفل؛ تم رفض الإزاحة.',
      );

  String get noKfToOffset => _pick(
        zh: '当前片段暂无音量关键帧，无需整体偏移',
        en: 'No volume keyframes to offset on this clip.',
        ja: 'オフセット対象の音量キーフレームがありません。',
        es: 'No hay fotogramas de volumen que desplazar.',
        ar: 'لا توجد إطارات صوتية مفتاحية للإزاحة.',
      );

  String get kfAtGainBoundary => _pick(
        zh: '关键帧已达增益边界，无净变化，未写入撤销栈',
        en: 'Keyframes already at gain bounds; no net change (undo stack untouched).',
        ja: 'キーフレームはゲイン上限・下限に達しており変化なし（Undo 未記録）。',
        es: 'Fotogramas en el límite de ganancia; sin cambios netos.',
        ar: 'الإطارات عند حدود الكسب بالفعل؛ لا تغيير صافٍ.',
      );

  String offsetLabel(String sign, String delta) => _pick(
        zh: '关键帧整体偏移 $sign$delta dB',
        en: 'Keyframe offset $sign$delta dB',
        ja: 'キーフレーム一括オフセット $sign$delta dB',
        es: 'Desplazamiento de fotogramas $sign$delta dB',
        ar: 'إزاحة الإطارات $sign$delta dB',
      );

  String offsetClampNotice(int clamped, String minDb, String maxDb) => clamped == 0
      ? ''
      : _pick(
          zh: '（其中 $clamped 枚已触及边界 $minDb..+$maxDb dB 并被钳制）',
          en: ' ($clamped clamped to $minDb..+$maxDb dB)',
          ja: '（$clamped 件を $minDb..+$maxDb dB にクランプ）',
          es: ' ($clamped ajustados a $minDb..+$maxDb dB)',
          ar: ' (تم تقييد $clamped ضمن $minDb..+$maxDb dB)',
        );

  String offsetOk(int count, String label, String clampNotice) => _pick(
        zh: '已对 $count 枚关键帧应用$label（1 步可撤销）$clampNotice',
        en: 'Applied $label to $count keyframes (1-step undo)$clampNotice',
        ja: '$count 件のキーフレームに$labelを適用しました（1ステップUndo）$clampNotice',
        es: 'Aplicado $label a $count fotogramas (deshacer en 1 paso)$clampNotice',
        ar: 'تم تطبيق $label على $count إطارات (تراجع بخطوة واحدة)$clampNotice',
      );

  String selectClipBeforeAction(String action) => _pick(
        zh: '请先选中目标音频片段后再执行$action，未写入文档',
        en: 'Select a target audio clip before "$action" (no document write).',
        ja: '「$action」の前にオーディオクリップを選択してください（未書き込み）。',
        es: 'Selecciona un clip antes de "$action" (sin escribir).',
        ar: 'حدد مقطعًا صوتيًا قبل "$action" (لم يُكتب).',
      );

  String fieldLockedAction(String action) => _pick(
        zh: 'FIELD_LOCKED：目标音频轨或片段增益字段已锁定，拒绝$action',
        en: 'FIELD_LOCKED: Target track or clip gain is locked; refused "$action".',
        ja: 'FIELD_LOCKED: ロック中のため「$action」を拒否しました。',
        es: 'FIELD_LOCKED: Campo bloqueado; "$action" rechazado.',
        ar: 'FIELD_LOCKED: الحقل مقفل؛ تم رفض "$action".',
      );

  String noKfForAction(String action) => _pick(
        zh: '当前音频片段暂无音量关键帧，无需$action',
        en: 'No volume keyframes on this clip; skipped "$action".',
        ja: '音量キーフレームがないため「$action」は不要です。',
        es: 'Sin fotogramas de volumen; "$action" no es necesario.',
        ar: 'لا توجد إطارات صوتية؛ لا حاجة إلى "$action".',
      );

  String interpolationModeLabel(String interp) => interp == 'hold'
      ? _pick(zh: '保持', en: 'Hold', ja: 'ホールド', es: 'Sostener', ar: 'ثابت')
      : _pick(zh: '线性', en: 'Linear', ja: 'リニア', es: 'Lineal', ar: 'خطي');

  String setAllInterpAction(String mode) => _pick(
        zh: '全部设为$mode',
        en: 'Set All $mode',
        ja: 'すべて$modeに設定',
        es: 'Poner todo en $mode',
        ar: 'تعيين الكل إلى $mode',
      );

  String allAlreadyInterp(String mode) => _pick(
        zh: '全部关键帧均已为$mode模式，无需重复修改',
        en: 'All keyframes are already $mode.',
        ja: 'すべてのキーフレームは既に$modeモードです。',
        es: 'Todos los fotogramas ya están en modo $mode.',
        ar: 'جميع الإطارات بوضع $mode بالفعل.',
      );

  String opLabelSetAllInterp(String mode) => _pick(
        zh: '关键帧全部设为$mode',
        en: 'Set all keyframes to $mode',
        ja: '全キーフレームを$modeに設定',
        es: 'Poner todos los fotogramas en $mode',
        ar: 'تعيين كل الإطارات إلى $mode',
      );

  String setAllInterpOk(int count, String mode) => _pick(
        zh: '已将 $count 枚关键帧设为$mode（1 步可撤销）',
        en: 'Set $count keyframes to $mode (1-step undo)',
        ja: '$count 件のキーフレームを$modeに設定しました（1ステップUndo）',
        es: '$count fotogramas puestos en $mode (deshacer en 1 paso)',
        ar: 'تم تعيين $count إطارات إلى $mode (تراجع بخطوة واحدة)',
      );

  String get resetAllZeroAction => _pick(
        zh: '全部归零 0 dB',
        en: 'Reset All to 0 dB',
        ja: 'すべて 0 dB にリセット',
        es: 'Restablecer todo a 0 dB',
        ar: 'إعادة ضبط الكل إلى 0 dB',
      );

  String get allAlreadyZero => _pick(
        zh: '全部关键帧增益均已为 0.0 dB，无需重复归零',
        en: 'All keyframe gains are already 0.0 dB.',
        ja: 'すべてのキーフレームゲインは既に 0.0 dB です。',
        es: 'Todas las ganancias ya están en 0.0 dB.',
        ar: 'جميع إطارات الكسب عند 0.0 dB بالفعل.',
      );

  String get opLabelResetAllZero => _pick(
        zh: '关键帧全部归零 0 dB',
        en: 'Reset all keyframes to 0 dB',
        ja: '全キーフレームを 0 dB にリセット',
        es: 'Restablecer fotogramas a 0 dB',
        ar: 'إعادة ضبط كل الإطارات إلى 0 dB',
      );

  String resetAllZeroOk(int count) => _pick(
        zh: '已将 $count 枚关键帧重置为 0.0 dB（1 步可撤销）',
        en: 'Reset $count keyframes to 0.0 dB (1-step undo)',
        ja: '$count 件のキーフレームを 0.0 dB にリセットしました（1ステップUndo）',
        es: '$count fotogramas restablecidos a 0.0 dB (deshacer en 1 paso)',
        ar: 'تمت إعادة ضبط $count إطارات إلى 0.0 dB (تراجع بخطوة واحدة)',
      );

  String get clearAllKfAction => _pick(
        zh: '清空全部关键帧',
        en: 'Clear All Keyframes',
        ja: 'すべてのキーフレームを削除',
        es: 'Borrar todos los fotogramas',
        ar: 'مسح كل الإطارات المفتاحية',
      );

  String get noKfToClear => _pick(
        zh: '当前音频片段暂无音量关键帧，无需清空',
        en: 'No volume keyframes to clear on this clip.',
        ja: '削除する音量キーフレームはありません。',
        es: 'No hay fotogramas de volumen que borrar.',
        ar: 'لا توجد إطارات صوتية لمسحها.',
      );

  String get opLabelClearAllKf => _pick(
        zh: '清空全部音量关键帧',
        en: 'Clear all volume keyframes',
        ja: '全音量キーフレームを削除',
        es: 'Borrar todos los fotogramas de volumen',
        ar: 'مسح كل إطارات الصوت المفتاحية',
      );

  String clearAllKfOk(int count) => _pick(
        zh: '已清空 $count 枚音量关键帧（1 步可撤销）',
        en: 'Cleared $count volume keyframes (1-step undo)',
        ja: '$count 件の音量キーフレームを削除しました（1ステップUndo）',
        es: 'Se borraron $count fotogramas de volumen (deshacer en 1 paso)',
        ar: 'تم مسح $count إطارات صوتية (تراجع بخطوة واحدة)',
      );

  String statusSummaryAmbiguous(int m, int s, int selectedCount) => _pick(
        zh: '音频轨 M$m/S$s · 多选歧义 ($selectedCount)',
        en: 'Audio M$m/S$s · Ambiguous ($selectedCount)',
        ja: '音声 M$m/S$s · 複数選択 ($selectedCount)',
        es: 'Audio M$m/S$s · Ambiguo ($selectedCount)',
        ar: 'صوت M$m/S$s · تحديد متعدد ($selectedCount)',
      );

  String statusSummaryNoClip(int m, int s) => _pick(
        zh: '音频轨 M$m/S$s · 无音频片段',
        en: 'Audio M$m/S$s · No audio clip',
        ja: '音声 M$m/S$s · クリップなし',
        es: 'Audio M$m/S$s · Sin clip de audio',
        ar: 'صوت M$m/S$s · لا يوجد مقطع صوتي',
      );

  String statusSummarySelected(int m, int s, String clipLabel, int kfCount) => _pick(
        zh: '音频轨 M$m/S$s · $clipLabel · $kfCount 关键帧',
        en: 'Audio M$m/S$s · $clipLabel · $kfCount keyframes',
        ja: '音声 M$m/S$s · $clipLabel · $kfCount キーフレーム',
        es: 'Audio M$m/S$s · $clipLabel · $kfCount fotogramas',
        ar: 'صوت M$m/S$s · $clipLabel · $kfCount إطارات',
      );

  String staticClipGainLine(String db, String duration) => _pick(
        zh: '静态片段增益：$db dB（时长 $duration）',
        en: 'Static clip gain: $db dB (duration $duration)',
        ja: '固定クリップゲイン: $db dB（長さ $duration）',
        es: 'Ganancia estática: $db dB (duración $duration)',
        ar: 'كسب المقطع الثابت: $db dB (المدة $duration)',
      );

  String keyframeEditLine(String time, String db, String interp) => _pick(
        zh: '关键帧编辑：时间 $time · 增益 $db dB · 插值 $interp',
        en: 'Keyframe edit: time $time · gain $db dB · interp $interp',
        ja: 'キーフレーム編集: 時間 $time · ゲイン $db dB · 補間 $interp',
        es: 'Edición: tiempo $time · ganancia $db dB · interp $interp',
        ar: 'تحرير الإطار: الوقت $time · الكسب $db dB · الاستيفاء $interp',
      );

  // --- InspectorAudioGainKeyframeControls ---
  String get inspectorTitle => _pick(
        zh: '音频片段音量关键帧（SetGainKeyframe，[-96, 12] dB）',
        en: 'Audio Clip Volume Keyframes (SetGainKeyframe, [-96, 12] dB)',
        ja: '音声クリップ音量キーフレーム（SetGainKeyframe, [-96, 12] dB）',
        es: 'Fotogramas de volumen de audio (SetGainKeyframe, [-96, 12] dB)',
        ar: 'إطارات حجم مقطع الصوت (SetGainKeyframe، [-96, 12] dB)',
      );

  String get badgeAmbiguous => _pick(
        zh: '状态：多选歧义（请单选音频片段）',
        en: 'Status: Ambiguous selection (pick 1 audio clip)',
        ja: '状態: 複数選択（音声クリップを1件選択）',
        es: 'Estado: Selección ambigua (elige 1 clip)',
        ar: 'الحالة: تحديد متعدد (اختر مقطعًا صوتيًا واحدًا)',
      );

  String get badgeNoClip => _pick(
        zh: '状态：无可用音频片段',
        en: 'Status: No audio clip available',
        ja: '状態: 利用可能な音声クリップなし',
        es: 'Estado: Sin clip de audio disponible',
        ar: 'الحالة: لا يوجد مقطع صوتي متاح',
      );

  String get badgeOutOfRange => _pick(
        zh: '状态：播放头超出片段范围',
        en: 'Status: Playhead outside clip range',
        ja: '状態: 再生ヘッドがクリップ範囲外',
        es: 'Estado: Cabezal fuera del clip',
        ar: 'الحالة: مؤشر التشغيل خارج نطاق المقطع',
      );

  String badgeReadyWithCount(int count) => _pick(
        zh: '状态：已打点 $count 个（就绪）',
        en: 'Status: $count keyframes (ready)',
        ja: '状態: キーフレーム $count 件（準備完了）',
        es: 'Estado: $count fotogramas (listo)',
        ar: 'الحالة: $count إطارات مفتاحية (جاهز)',
      );

  String get badgeReadyEmpty => _pick(
        zh: '状态：待打点（就绪）',
        en: 'Status: Ready to add keyframe',
        ja: '状態: 追加待機（準備完了）',
        es: 'Estado: Listo para agregar fotograma',
        ar: 'الحالة: جاهز لإضافة إطار مفتاحي',
      );

  String get preset0Label => _pick(
        zh: '0 dB 复原',
        en: '0 dB Reset',
        ja: '0 dB リセット',
        es: '0 dB Restablecer',
        ar: '0 dB إعادة ضبط',
      );

  String get presetNeg96Label => _pick(
        zh: '-96 dB 静音',
        en: '-96 dB Mute',
        ja: '-96 dB ミュート',
        es: '-96 dB Silencio',
        ar: '-96 dB كتم',
      );

  String get errAmbiguousSingle => _pick(
        zh: 'AMBIGUOUS_AUDIO_SELECTION：已选中多个音频片段，请单选一条音频片段',
        en: 'AMBIGUOUS_AUDIO_SELECTION: Multiple audio clips selected; select a single clip.',
        ja: 'AMBIGUOUS_AUDIO_SELECTION: 複数の音声クリップが選択中です。1件選択してください。',
        es: 'AMBIGUOUS_AUDIO_SELECTION: Varios clips seleccionados; elige uno solo.',
        ar: 'AMBIGUOUS_AUDIO_SELECTION: تم تحديد عدة مقاطع صوتية؛ اختر مقطعًا واحدًا.',
      );

  String get errClipNotFound => _pick(
        zh: 'CLIP_NOT_FOUND：当前序列无可用音频片段',
        en: 'CLIP_NOT_FOUND: No audio clip available in this sequence.',
        ja: 'CLIP_NOT_FOUND: このシーケンスに音声クリップがありません。',
        es: 'CLIP_NOT_FOUND: No hay clips de audio en esta secuencia.',
        ar: 'CLIP_NOT_FOUND: لا يوجد مقطع صوتي متاح في هذا التسلسل.',
      );

  String get errPlayheadOutOfClip => _pick(
        zh: 'PLAYHEAD_OUT_OF_CLIP：播放头不在目标音频片段范围内，请先将播放头移至该片段内',
        en: 'PLAYHEAD_OUT_OF_CLIP: Move playhead inside the target audio clip first.',
        ja: 'PLAYHEAD_OUT_OF_CLIP: 再生ヘッドを対象音声クリップ内へ移動してください。',
        es: 'PLAYHEAD_OUT_OF_CLIP: Mueve el cabezal dentro del clip de audio.',
        ar: 'PLAYHEAD_OUT_OF_CLIP: حرّك مؤشر التشغيل داخل المقطع الصوتي المستهدف أولاً.',
      );

  String inspectorWroteKf(String id, String time, String db) => _pick(
        zh: '已写入音频音量关键帧（$id @ $time，$db dB）',
        en: 'Saved audio volume keyframe ($id @ $time, $db dB)',
        ja: '音量キーフレームを保存しました（$id @ $time, $db dB）',
        es: 'Fotograma de volumen guardado ($id @ $time, $db dB)',
        ar: 'تم حفظ إطار حجم الصوت ($id @ $time، $db dB)',
      );

  String inspectorRemovedKf(String id, String time) => _pick(
        zh: '已移除音频音量关键帧（$id @ $time）',
        en: 'Removed audio volume keyframe ($id @ $time)',
        ja: '音量キーフレームを削除しました（$id @ $time）',
        es: 'Fotograma de volumen eliminado ($id @ $time)',
        ar: 'تمت إزالة إطار حجم الصوت ($id @ $time)',
      );

  String inspectorLocatedKf(String id, String time, String db) => _pick(
        zh: '已定位至关键帧（$id @ $time，$db dB）',
        en: 'Located keyframe ($id @ $time, $db dB)',
        ja: 'キーフレームへ移動（$id @ $time, $db dB）',
        es: 'Fotograma ubicado ($id @ $time, $db dB)',
        ar: 'تم تحديد موضع الإطار ($id @ $time، $db dB)',
      );

  String get errSelectionRequiredClear => _pick(
        zh: 'SELECTION_REQUIRED：请先在时间线显式单选目标音频片段再清空关键帧',
        en: 'SELECTION_REQUIRED: Explicitly select one audio clip on the timeline before clearing.',
        ja: 'SELECTION_REQUIRED: クリア前にタイムラインで音声クリップを1件明示選択してください。',
        es: 'SELECTION_REQUIRED: Selecciona explícitamente un clip antes de borrar.',
        ar: 'SELECTION_REQUIRED: حدد مقطعًا صوتيًا واحدًا صراحةً قبل المسح.',
      );

  String get inspectorNoKfClear => _pick(
        zh: '当前音频片段暂无可清空的音量关键帧',
        en: 'No volume keyframes to clear on this audio clip.',
        ja: 'クリア対象の音量キーフレームがありません。',
        es: 'No hay fotogramas de volumen que borrar en este clip.',
        ar: 'لا توجد إطارات صوتية لمسحها في هذا المقطع.',
      );

  String inspectorClearedAll(String id, int count) => _pick(
        zh: '已清空 $id 全部 $count 个音量关键帧（支持单步撤销）',
        en: 'Cleared all $count volume keyframes on $id (1-step undo)',
        ja: '$id の音量キーフレーム全 $count 件を削除しました（1ステップUndo）',
        es: 'Se borraron los $count fotogramas de $id (deshacer en 1 paso)',
        ar: 'تم مسح جميع $count إطارات الصوت في $id (تراجع بخطوة واحدة)',
      );

  String get inspectorNoKfCopy => _pick(
        zh: '当前音频片段暂无音量关键帧，未写入包络剪贴板',
        en: 'No volume keyframes on this clip; envelope clipboard unchanged.',
        ja: '音量キーフレームがないためエンベロープクリップボードは未更新です。',
        es: 'Sin fotogramas de volumen; portapapeles de envolvente sin cambios.',
        ar: 'لا توجد إطارات صوتية؛ لم تتغير حافظة المغلّف.',
      );

  String inspectorCopiedEnvelope(String id, int count) => _pick(
        zh: '已复制 $id 的 $count 枚音量关键帧包络',
        en: 'Copied $count volume keyframes from $id',
        ja: '$id の音量キーフレーム $count 件をコピーしました',
        es: 'Copiados $count fotogramas de envolvente de $id',
        ar: 'تم نسخ $count إطارات من مغلّف الصوت في $id',
      );

  String get inspectorSelectPasteTarget => _pick(
        zh: '请先选中要粘贴的目标音频片段',
        en: 'Select a target audio clip to paste into first.',
        ja: '貼り付け先の音声クリップを選択してください。',
        es: 'Selecciona primero un clip de destino para pegar.',
        ar: 'حدد مقطع الصوت المستهدف للصق أولاً.',
      );

  String get inspectorFieldLockedPaste => _pick(
        zh: 'FIELD_LOCKED：目标音频轨或片段增益字段已锁定，拒绝粘贴包络',
        en: 'FIELD_LOCKED: Target track or clip gain is locked; paste refused.',
        ja: 'FIELD_LOCKED: ロック中のためエンベロープ貼り付けを拒否しました。',
        es: 'FIELD_LOCKED: Pista o ganancia bloqueada; pegado rechazado.',
        ar: 'FIELD_LOCKED: المسار أو الكسب مقفل؛ تم رفض اللصق.',
      );

  String get inspectorClipboardEmpty => _pick(
        zh: '包络剪贴板为空，请先复制一条音频片段的音量关键帧',
        en: 'Envelope clipboard is empty; copy keyframes from an audio clip first.',
        ja: 'エンベロープクリップボードが空です。先にコピーしてください。',
        es: 'Portapapeles de envolvente vacío; copia un clip primero.',
        ar: 'حافظة المغلّف فارغة؛ انسخ إطارات مقطع صوتي أولاً.',
      );

  String get inspectorClipboardNoPasteable => _pick(
        zh: '包络剪贴板无可粘贴的关键帧，未写入撤销栈',
        en: 'No pasteable keyframes in envelope clipboard; undo stack untouched.',
        ja: '貼り付け可能なキーフレームがありません（Undo 未記録）。',
        es: 'Sin fotogramas pegables en el portapapeles.',
        ar: 'لا توجد إطارات قابلة للصق في الحافظة.',
      );

  String get inspectorEnvelopeIdentical => _pick(
        zh: '目标片段包络已一致，无需重复粘贴',
        en: 'Target clip envelope already matches; no paste needed.',
        ja: '対象クリップのエンベロープは既に一致しています。',
        es: 'La envolvente del clip ya coincide; no hace falta pegar.',
        ar: 'مغلّف المقطع مطابق بالفعل؛ لا حاجة للصق.',
      );

  String pasteClampedTime(int count) => _pick(
        zh: '$count 枚超出片段时长已对齐到边界',
        en: '$count clamped to clip duration',
        ja: '$count 件をクリップ長にクランプ',
        es: '$count ajustados a la duración',
        ar: 'تم تقييد $count ضمن مدة المقطع',
      );

  String pasteDedup(int count) => _pick(
        zh: '合并重叠点 $count 枚',
        en: 'merged $count overlapping points',
        ja: '重複 $count 件を統合',
        es: '$count puntos superpuestos fusionados',
        ar: 'دمج $count نقاط متداخلة',
      );

  String pasteClampedGain(int count) => _pick(
        zh: '$count 枚增益已钳制到 -96..+12 dB',
        en: '$count gains clamped to -96..+12 dB',
        ja: '$count 件のゲインを -96..+12 dB にクランプ',
        es: '$count ganancias limitadas a -96..+12 dB',
        ar: 'تقييد كسب $count ضمن -96..+12 dB',
      );

  String pasteNoticeWrapper(List<String> notices) {
    if (notices.isEmpty) return '';
    return switch (locale) {
      StudioUiLocale.zhHans => '（其中 ${notices.join('，')}）',
      StudioUiLocale.ja => '（${notices.join('、')}）',
      _ => ' (${notices.join(', ')})',
    };
  }

  String inspectorPastedOk(int count, String id, String noticeSuffix) => _pick(
        zh: '已粘贴 $count 枚音量关键帧至 $id（1 步可撤销）$noticeSuffix',
        en: 'Pasted $count volume keyframes to $id (1-step undo)$noticeSuffix',
        ja: '$id に音量キーフレーム $count 件を貼り付けました（1ステップUndo）$noticeSuffix',
        es: 'Pegados $count fotogramas en $id (deshacer en 1 paso)$noticeSuffix',
        ar: 'تم لصق $count إطارات صوتية في $id (تراجع بخطوة واحدة)$noticeSuffix',
      );

  String get summaryAmbiguous => _pick(
        zh: '状态：已多选多个音频片段，请单选一条音频片段',
        en: 'Status: Multiple audio clips selected; select one clip.',
        ja: '状態: 複数の音声クリップが選択中（1件選択してください）',
        es: 'Estado: Varios clips seleccionados; elige uno.',
        ar: 'الحالة: تم تحديد عدة مقاطع صوتية؛ اختر مقطعًا واحدًا.',
      );

  String get summaryNoClip => _pick(
        zh: '状态：当前序列无可用音频片段',
        en: 'Status: No audio clip available in this sequence.',
        ja: '状態: シーケンスに利用可能な音声クリップなし',
        es: 'Estado: Sin clips de audio en esta secuencia.',
        ar: 'الحالة: لا يوجد مقطع صوتي متاح في التسلسل.',
      );

  String get summaryOutOfClip => _pick(
        zh: '播放头不在当前片段内',
        en: 'Playhead outside clip',
        ja: '再生ヘッドがクリップ外',
        es: 'Cabezal fuera del clip',
        ar: 'مؤشر التشغيل خارج المقطع',
      );

  String summaryLocalTime(String seconds) => _pick(
        zh: '局部时间 $seconds',
        en: 'Local time $seconds',
        ja: 'ローカル時間 $seconds',
        es: 'Tiempo local $seconds',
        ar: 'الوقت المحلي $seconds',
      );

  String summaryTargetLine(String id, String timeLabel, int count) => _pick(
        zh: '目标：$id · $timeLabel · 已打点 $count 个',
        en: 'Target: $id · $timeLabel · $count keyframes',
        ja: '対象: $id · $timeLabel · キーフレーム $count 件',
        es: 'Objetivo: $id · $timeLabel · $count fotogramas',
        ar: 'الهدف: $id · $timeLabel · $count إطارات',
      );

  String get navDisabledAmbiguous => _pick(
        zh: '关键帧定位：多选歧义已禁用',
        en: 'Keyframe nav: disabled (ambiguous selection)',
        ja: 'キーフレーム移動: 複数選択のため無効',
        es: 'Navegación: desactivada (selección ambigua)',
        ar: 'التنقل بين الإطارات: معطّل (تحديد متعدد)',
      );

  String get navEmpty => _pick(
        zh: '关键帧定位：暂无关键帧',
        en: 'Keyframe nav: no keyframes',
        ja: 'キーフレーム移動: なし',
        es: 'Navegación: sin fotogramas',
        ar: 'التنقل بين الإطارات: لا توجد إطارات',
      );

  String navMatched(int idxOneBased, int total, String db, bool isHold) {
    final interp = isHold
        ? _pick(zh: '阶梯', en: 'Hold', ja: 'ホールド', es: 'Sostener', ar: 'ثابت')
        : _pick(zh: '线性', en: 'Linear', ja: 'リニア', es: 'Lineal', ar: 'خطي');
    return _pick(
      zh: '命中第 $idxOneBased/$total 个关键帧（$db dB · $interp）',
      en: 'Matched keyframe $idxOneBased/$total ($db dB · $interp)',
      ja: 'キーフレーム $idxOneBased/$total に一致（$db dB · $interp）',
      es: 'Fotograma $idxOneBased/$total ($db dB · $interp)',
      ar: 'مطابقة الإطار $idxOneBased/$total ($db dB · $interp)',
    );
  }

  String navUnmatched(int total) => _pick(
        zh: '当前播放头未命中关键帧（共 $total 个）',
        en: 'Playhead not on a keyframe ($total total)',
        ja: '再生ヘッド位置にキーフレームなし（計 $total 件）',
        es: 'Sin fotograma en el cabezal ($total en total)',
        ar: 'لا يوجد إطار عند مؤشر التشغيل (الإجمالي $total)',
      );

  String get copiedDeterministicSummary => _pick(
        zh: '已复制音频关键帧确定性摘要（零时钟）',
        en: 'Copied deterministic audio keyframe summary (zero-clock)',
        ja: 'オーディオキーフレームの決定論的要約をコピーしました',
        es: 'Resumen determinista de fotogramas de audio copiado',
        ar: 'تم نسخ الملخص الحتمي لإطارات الصوت',
      );
}
