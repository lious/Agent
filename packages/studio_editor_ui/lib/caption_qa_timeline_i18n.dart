/// 5-locale (zh-CN / en / ja / es / ar) display-layer catalog for
/// [CaptionQaAutoFixPanel] and [CaptionTimelineDeliveryPanel] (Slice C45).
///
/// Web-safe pure Dart + BuildContext lookup reusing
/// [WorkbenchLocaleScope.maybeOf]. Default `zh-CN` preserves 100% of existing
/// Chinese copy, keys, and honesty locks.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

final class CaptionQaTimelineStrings {
  const CaptionQaTimelineStrings._(this.locale);

  final StudioUiLocale locale;

  static CaptionQaTimelineStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return CaptionQaTimelineStrings._(store?.locale ?? StudioUiLocale.zhHans);
  }

  static CaptionQaTimelineStrings forLocale(StudioUiLocale locale) =>
      CaptionQaTimelineStrings._(locale);

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) => switch (locale) {
    StudioUiLocale.zhHans => zh,
    StudioUiLocale.en => en,
    StudioUiLocale.ja => ja,
    StudioUiLocale.es => es,
    StudioUiLocale.ar => ar,
  };

  // --- Shared ---
  String get undo => _pick(
    zh: '撤销',
    en: 'Undo',
    ja: '元に戻す',
    es: 'Deshacer',
    ar: 'تراجع',
  );

  String get redo => _pick(
    zh: '重做',
    en: 'Redo',
    ja: 'やり直す',
    es: 'Rehacer',
    ar: 'إعادة',
  );

  // --- CaptionQaAutoFixPanel ---
  String get qaTitle => _pick(
    zh: '字幕规范体检与安全自动修复',
    en: 'Caption QA Audit & Safe Auto-Fix',
    ja: '字幕品質チェック・安全自動修正',
    es: 'Auditoría de calidad de subtítulos y autocorrección segura',
    ar: 'تدقيق جودة الترجمة والإصلاح التلقائي الآمن',
  );

  String qaPresetLabel(String presetId) => switch (presetId) {
    'netflix' => _pick(
      zh: 'Netflix 规范',
      en: 'Netflix Spec',
      ja: 'Netflix 基準',
      es: 'Norma Netflix',
      ar: 'معيار Netflix',
    ),
    'youtube' => _pick(
      zh: 'YouTube 规范',
      en: 'YouTube Spec',
      ja: 'YouTube 基準',
      es: 'Norma YouTube',
      ar: 'معيار YouTube',
    ),
    'short_video_vertical' => _pick(
      zh: '竖屏短视频',
      en: 'Vertical Short Video',
      ja: '縦型ショート動画',
      es: 'Video corto vertical',
      ar: 'فيديو عمودي قصير',
    ),
    _ => presetId,
  };

  String get qaStatusEmpty => _pick(
    zh: '状态：无字幕',
    en: 'Status: No Captions',
    ja: '状態：字幕なし',
    es: 'Estado: Sin subtítulos',
    ar: 'الحالة: لا توجد ترجمات',
  );

  String get qaStatusError => _pick(
    zh: '状态：发现错误',
    en: 'Status: Errors Found',
    ja: '状態：エラーあり',
    es: 'Estado: Errores detectados',
    ar: 'الحالة: توجد أخطاء',
  );

  String get qaStatusWarn => _pick(
    zh: '状态：存在警告',
    en: 'Status: Warnings',
    ja: '状態：警告あり',
    es: 'Estado: Con advertencias',
    ar: 'الحالة: توجد تحذيرات',
  );

  String get qaStatusPassed => _pick(
    zh: '状态：体检通过',
    en: 'Status: QA Passed',
    ja: '状態：チェック合格',
    es: 'Estado: Auditoría aprobada',
    ar: 'الحالة: اجتاز التدقيق',
  );

  String get copyQaSummaryButton => _pick(
    zh: '复制体检摘要',
    en: 'Copy QA Summary',
    ja: 'チェックサマリーをコピー',
    es: 'Copiar resumen QA',
    ar: 'نسخ ملخص التدقيق',
  );

  String get copiedQaSummaryBadge => _pick(
    zh: '已复制体检摘要',
    en: 'QA Summary Copied',
    ja: 'サマリーをコピー済み',
    es: 'Resumen QA copiado',
    ar: 'تم نسخ ملخص التدقيق',
  );

  String get runQaInspectButton => _pick(
    zh: '运行字幕体检',
    en: 'Run Caption QA',
    ja: '字幕チェック実行',
    es: 'Ejecutar auditoría QA',
    ar: 'تشغيل تدقيق الترجمة',
  );

  String get runAutoFixButton => _pick(
    zh: '一键安全修复',
    en: 'Safe Auto-Fix',
    ja: 'ワンクリック安全修正',
    es: 'Autocorrección segura',
    ar: 'إصلاح تلقائي آمن',
  );

  String get qaEmptyHint => _pick(
    zh: '当前时间线暂无字幕轨或字幕条；请先在时间线添加字幕后再运行规范体检。',
    en: 'No caption track or cues on the timeline yet. Add captions before running QA.',
    ja: 'タイムラインに字幕トラックまたは字幕がありません。字幕を追加してからチェックを実行してください。',
    es: 'No hay pistas ni subtítulos en la línea de tiempo. Agrega subtítulos antes de auditar.',
    ar: 'لا يوجد مسار ترجمة أو عبارات على الخط الزمني بعد. أضف ترجمات قبل تشغيل التدقيق.',
  );

  String qaSummaryLine({
    required String presetId,
    required int cueCount,
    required int protectedCount,
    required int errorCount,
    required int warningCount,
    required int affectedCount,
  }) => _pick(
    zh: '预设 $presetId · 总计 $cueCount 条（手改保护 $protectedCount 条） · 错误 $errorCount / 警告 $warningCount · 受影响字幕 $affectedCount 条',
    en: 'Preset $presetId · Total $cueCount (Manual Protected: $protectedCount) · Errors $errorCount / Warnings $warningCount · Affected $affectedCount',
    ja: 'プリセット $presetId · 合計 $cueCount 件（手動保護 $protectedCount 件） · エラー $errorCount / 警告 $warningCount · 影響 $affectedCount 件',
    es: 'Preajuste $presetId · Total $cueCount (Protegidos: $protectedCount) · Errores $errorCount / Advertencias $warningCount · Afectados $affectedCount',
    ar: 'القالب $presetId · الإجمالي $cueCount (محمي يدوياً: $protectedCount) · أخطاء $errorCount / تحذيرات $warningCount · المتأثرة $affectedCount',
  );

  String qaInspectCleanStatus(String presetId) => _pick(
    zh: '体检通过（$presetId）：未发现超长行、阅读速率或时长违规',
    en: 'QA passed ($presetId): no line-length, reading-speed, or duration violations found',
    ja: 'チェック合格（$presetId）：行長・読書速度・表示時間の違反はありません',
    es: 'QA aprobada ($presetId): sin infracciones de longitud, velocidad de lectura ni duración',
    ar: 'اجتاز التدقيق ($presetId): لم تُرصد مخالفات في طول السطر أو سرعة القراءة أو المدة',
  );

  String qaInspectIssuesStatus(String presetId, int errors, int warnings) => _pick(
    zh: '体检完成（$presetId）：$errors 项错误，$warnings 项警告',
    en: 'QA complete ($presetId): $errors errors, $warnings warnings',
    ja: 'チェック完了（$presetId）：エラー $errors 件、警告 $warnings 件',
    es: 'QA completada ($presetId): $errors errores, $warnings advertencias',
    ar: 'اكتمل التدقيق ($presetId): $errors أخطاء، $warnings تحذيرات',
  );

  String qaMultiTrackRefusedStatus(int trackCount) => _pick(
    zh: 'MULTIPLE_CAPTION_TRACKS_UNSUPPORTED: 检测到 $trackCount 条字幕轨，当前安全写回仅支持单字幕轨，已保持原文档不变',
    en: 'MULTIPLE_CAPTION_TRACKS_UNSUPPORTED: detected $trackCount caption tracks; safe write-back supports a single track only, document unchanged',
    ja: 'MULTIPLE_CAPTION_TRACKS_UNSUPPORTED: $trackCount 本の字幕トラックを検出。安全な書き戻しは単一トラックのみ対応のため変更なし',
    es: 'MULTIPLE_CAPTION_TRACKS_UNSUPPORTED: se detectaron $trackCount pistas de subtítulos; la escritura segura solo admite una pista, documento sin cambios',
    ar: 'MULTIPLE_CAPTION_TRACKS_UNSUPPORTED: تم رصد $trackCount مسارات ترجمة؛ الكتابة الآمنة تدعم مساراً واحداً فقط، بقي المستند دون تغيير',
  );

  String get qaNoCuesFixStatus => _pick(
    zh: '当前时间线无字幕，无需自动修复',
    en: 'No captions on the timeline; no auto-fix needed',
    ja: 'タイムラインに字幕がないため自動修正は不要です',
    es: 'No hay subtítulos en la línea de tiempo; no se requiere autocorrección',
    ar: 'لا توجد ترجمات على الخط الزمني؛ لا حاجة للإصلاح التلقائي',
  );

  String qaNothingToFixStatus(int skippedManual) => _pick(
    zh: '无需自动修复（已保护手改字幕 $skippedManual 条，未产生空撤销项）',
    en: 'No auto-fix needed ($skippedManual manual captions protected, no empty undo entry created)',
    ja: '自動修正不要（手動編集字幕 $skippedManual 件を保護、空の元に戻す履歴なし）',
    es: 'Sin cambios necesarios ($skippedManual subtítulos manuales protegidos, sin entrada de deshacer vacía)',
    ar: 'لا يلزم إصلاح تلقائي (تمت حماية $skippedManual ترجمات معدلة يدوياً دون إنشاء سجل تراجع فارغ)',
  );

  String qaInvalidFixedRangeStatus(String code) => _pick(
    zh: '$code: 自动修复后的字幕区间无效或冲突，已保持原文档不变',
    en: '$code: auto-fixed caption ranges are invalid or conflicting; document unchanged',
    ja: '$code: 自動修正後の字幕区間が無効または競合しているため原ドキュメントを保持しました',
    es: '$code: los rangos autocorregidos son inválidos o entran en conflicto; documento sin cambios',
    ar: '$code: نطاقات الترجمة بعد الإصلاح غير صالحة أو متعارضة؛ بقي المستند دون تغيير',
  );

  String qaAutoFixDoneStatus(int updated, int skippedManual) => _pick(
    zh: '已完成自动修复：更新 $updated 条，已保护手改字幕 $skippedManual 条（支持单步撤销）',
    en: 'Auto-fix complete: updated $updated, protected $skippedManual manual captions (1-step Undo supported)',
    ja: '自動修正完了：$updated 件を更新、手動編集 $skippedManual 件を保護（1ステップで元に戻せます）',
    es: 'Autocorrección completada: $updated actualizados, $skippedManual manuales protegidos (admite deshacer en 1 paso)',
    ar: 'اكتمل الإصلاح التلقائي: تم تحديث $updated وحماية $skippedManual ترجمات يدوية (يدعم التراجع بخطوة واحدة)',
  );

  String get qaUndoStatus => _pick(
    zh: '已撤销上一步字幕修改',
    en: 'Undid last caption edit',
    ja: '直前の字幕変更を元に戻しました',
    es: 'Se deshizo la última edición de subtítulos',
    ar: 'تم التراجع عن آخر تعديل للترجمة',
  );

  String get qaRedoStatus => _pick(
    zh: '已重做字幕修改',
    en: 'Redid caption edit',
    ja: '字幕変更をやり直しました',
    es: 'Se rehizo la edición de subtítulos',
    ar: 'تمت إعادة تعديل الترجمة',
  );

  String get qaHonestyLocksLine => _pick(
    zh: '诚实锁定：previewExportConsistent: false · styleEffectId: null（零 MP4/预览烧录） · arbitraryAssLosslessRoundtrip: false · 仅云端 Linux 纯 Dart/Widget 验证',
    en: 'Honesty Locks: previewExportConsistent: false · styleEffectId: null (zero MP4/preview burn-in) · arbitraryAssLosslessRoundtrip: false · cloud Linux pure Dart/Widget verification only',
    ja: '誠実ロック：previewExportConsistent: false · styleEffectId: null（MP4/プレビュー焼き込みゼロ） · arbitraryAssLosslessRoundtrip: false · クラウド Linux 純 Dart/Widget 検証のみ',
    es: 'Bloqueos de honestidad: previewExportConsistent: false · styleEffectId: null (cero quemado en MP4/vista previa) · arbitraryAssLosslessRoundtrip: false · solo verificación Dart/Widget en Linux en la nube',
    ar: 'أقفال الصدق: previewExportConsistent: false · styleEffectId: null (دون حرق في MP4/المعاينة) · arbitraryAssLosslessRoundtrip: false · تحقق Linux السحابي فقط',
  );

  // --- CaptionTimelineDeliveryPanel ---
  String get deliveryTitle => _pick(
    zh: '字幕时间轴编辑与多格式交付门禁（C4）',
    en: 'Caption Timeline Editor & Multi-Format Delivery Gate (C4)',
    ja: '字幕タイムライン編集・マルチ形式納品ゲート（C4）',
    es: 'Editor de línea de tiempo de subtítulos y puerta de entrega multiformato (C4)',
    ar: 'محرر الخط الزمني للترجمة وبوابة التسليم متعدد الصيغ (C4)',
  );

  String fontPresetLabel(String name) => switch (name) {
    'strictNone' => _pick(
      zh: '无回退（严格拦截）',
      en: 'No Fallback (Strict Block)',
      ja: 'フォールバックなし（厳格ブロック）',
      es: 'Sin respaldo (bloqueo estricto)',
      ar: 'بلا بديل (حجب صارم)',
    ),
    'crossScriptFallback' => _pick(
      zh: '跨脚本回退链',
      en: 'Cross-Script Fallback Chain',
      ja: '多スクリプトフォールバックチェーン',
      es: 'Cadena de respaldo multiescritura',
      ar: 'سلسلة بدائل متعددة الخطوط',
    ),
    'missingRequested' => _pick(
      zh: '缺失主字体（无回退）',
      en: 'Missing Primary Font (No Fallback)',
      ja: '主フォント欠落（フォールバックなし）',
      es: 'Fuente principal faltante (sin respaldo)',
      ar: 'الخط الأساسي مفقود (بلا بديل)',
    ),
    _ => name,
  };

  String get deliveryStatusEmpty => qaStatusEmpty;

  String get deliveryStatusReady => _pick(
    zh: '状态：放行就绪',
    en: 'Status: Release Ready',
    ja: '状態：リリース準備完了',
    es: 'Estado: Listo para entrega',
    ar: 'الحالة: جاهز للإصدار',
  );

  String get deliveryStatusBlocked => _pick(
    zh: '状态：门禁阻断',
    en: 'Status: Gate Blocked',
    ja: '状態：ゲートブロック',
    es: 'Estado: Puerta bloqueada',
    ar: 'الحالة: البوابة محجوبة',
  );

  String get deliveryStatusPolicyBlocked => _pick(
    zh: '状态：策略拦截',
    en: 'Status: Policy Blocked',
    ja: '状態：ポリシーブロック',
    es: 'Estado: Bloqueado por política',
    ar: 'الحالة: محجوب بالسياسة',
  );

  String get copyDeliverySummaryButton => _pick(
    zh: '复制交付摘要',
    en: 'Copy Delivery Summary',
    ja: '納品サマリーをコピー',
    es: 'Copiar resumen de entrega',
    ar: 'نسخ ملخص التسليم',
  );

  String get copiedDeliverySummaryBadge => _pick(
    zh: '已复制交付摘要',
    en: 'Delivery Summary Copied',
    ja: '納品サマリーをコピー済み',
    es: 'Resumen de entrega copiado',
    ar: 'تم نسخ ملخص التسليم',
  );

  String get deliveryEmptyHint => _pick(
    zh: '当前无字幕条目，点击「新建字幕」在播放头插入。',
    en: 'No captions yet. Tap "New Caption" to insert at the playhead.',
    ja: '字幕がありません。「新規字幕」を押して再生ヘッド位置に挿入します。',
    es: 'Sin subtítulos aún. Pulsa "Nuevo subtítulo" para insertar en el cabezal.',
    ar: 'لا توجد ترجمات بعد. اضغط «ترجمة جديدة» للإدراج عند مؤشر التشغيل.',
  );

  String get addCueButton => _pick(
    zh: '新建字幕',
    en: 'New Caption',
    ja: '新規字幕',
    es: 'Nuevo subtítulo',
    ar: 'ترجمة جديدة',
  );

  String get deleteSelectedButton => _pick(
    zh: '删除选中',
    en: 'Delete Selected',
    ja: '選択を削除',
    es: 'Eliminar selección',
    ar: 'حذف المحدد',
  );

  String get splitCueButton => _pick(
    zh: '分割字幕',
    en: 'Split Caption',
    ja: '字幕を分割',
    es: 'Dividir subtítulo',
    ar: 'تقسيم الترجمة',
  );

  String get mergeNextButton => _pick(
    zh: '合并下一条',
    en: 'Merge Next',
    ja: '次と結合',
    es: 'Combinar con siguiente',
    ar: 'دمج مع التالي',
  );

  String get startMinus100 => _pick(
    zh: '入点 -100ms',
    en: 'In -100ms',
    ja: 'イン点 -100ms',
    es: 'Entrada -100ms',
    ar: 'البداية -100ms',
  );

  String get startPlus100 => _pick(
    zh: '入点 +100ms',
    en: 'In +100ms',
    ja: 'イン点 +100ms',
    es: 'Entrada +100ms',
    ar: 'البداية +100ms',
  );

  String get endMinus100 => _pick(
    zh: '出点 -100ms',
    en: 'Out -100ms',
    ja: 'アウト点 -100ms',
    es: 'Salida -100ms',
    ar: 'النهاية -100ms',
  );

  String get endPlus100 => _pick(
    zh: '出点 +100ms',
    en: 'Out +100ms',
    ja: 'アウト点 +100ms',
    es: 'Salida +100ms',
    ar: 'النهاية +100ms',
  );

  String get deliverySectionHeading => _pick(
    zh: 'ASS 字体回退策略与 SRT/VTT/ASS 交付门禁',
    en: 'ASS Font Fallback Policy & SRT/VTT/ASS Delivery Gate',
    ja: 'ASS フォントフォールバック方針・SRT/VTT/ASS 納品ゲート',
    es: 'Política de respaldo de fuentes ASS y puerta de entrega SRT/VTT/ASS',
    ar: 'سياسة بدائل خطوط ASS وبوابة تسليم SRT/VTT/ASS',
  );

  String get fontPolicyMissingSummary => _pick(
    zh: '策略：未指定（ASS_EXPORT_FONT_POLICY_REQUIRED，严格拦截 ASS 导出）',
    en: 'Policy: Unspecified (ASS_EXPORT_FONT_POLICY_REQUIRED, ASS export strictly blocked)',
    ja: '方針：未指定（ASS_EXPORT_FONT_POLICY_REQUIRED、ASS 書き出しを厳格ブロック）',
    es: 'Política: No especificada (ASS_EXPORT_FONT_POLICY_REQUIRED, exportación ASS bloqueada)',
    ar: 'السياسة: غير محددة (ASS_EXPORT_FONT_POLICY_REQUIRED، تصدير ASS محجوب بصرامة)',
  );

  String fontPolicyResolvedSummary({
    required String requested,
    required String used,
    required int warningCount,
  }) {
    final warnText = warningCount == 0
        ? _pick(
            zh: '0 告警',
            en: '0 warnings',
            ja: '警告 0 件',
            es: '0 advertencias',
            ar: '0 تحذيرات',
          )
        : _pick(
            zh: '$warningCount 条回退/脚本告警',
            en: '$warningCount fallback/script warnings',
            ja: 'フォールバック/スクリプト警告 $warningCount 件',
            es: '$warningCount advertencias de respaldo/escritura',
            ar: '$warningCount تحذيرات بديل/خط',
          );
    return _pick(
      zh: '请求 $requested → 生效 $used（$warnText）',
      en: 'Requested $requested -> Active $used ($warnText)',
      ja: '要求 $requested → 適用 $used（$warnText）',
      es: 'Solicitada $requested -> Activa $used ($warnText)',
      ar: 'المطلوب $requested -> المفعل $used ($warnText)',
    );
  }

  String fontPolicyBlockedSummary(String requested, String code) => _pick(
    zh: '请求 $requested → $code（回退字体不可用，诚实拦截）',
    en: 'Requested $requested -> $code (fallback font unavailable, honestly blocked)',
    ja: '要求 $requested → $code（フォールバックフォント利用不可、誠実にブロック）',
    es: 'Solicitada $requested -> $code (fuente de respaldo no disponible, bloqueado)',
    ar: 'المطلوب $requested -> $code (الخط البديل غير متاح، محجوب بصدق)',
  );

  String get deliverySummaryEmpty => _pick(
    zh: '当前无字幕条目，暂无可校验的 SRT/VTT/ASS 侧车交付包。',
    en: 'No captions yet; no SRT/VTT/ASS sidecar delivery package to verify.',
    ja: '字幕がないため検証可能な SRT/VTT/ASS サイドカー納品パッケージがありません。',
    es: 'Sin subtítulos aún; no hay paquete sidecar SRT/VTT/ASS para verificar.',
    ar: 'لا توجد ترجمات بعد؛ لا توجد حزمة تسليم جانبية SRT/VTT/ASS للتحقق.',
  );

  String get gateSummaryWaiting => _pick(
    zh: '放行门禁：等待字幕条目 · 零烧录（styleEffectId: null）· previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
    en: 'Release Gate: Waiting for captions · zero burn-in (styleEffectId: null) · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
    ja: 'リリースゲート：字幕待機中 · 焼き込みゼロ（styleEffectId: null） · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
    es: 'Puerta de entrega: esperando subtítulos · cero quemado (styleEffectId: null) · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
    ar: 'بوابة الإصدار: بانتظار الترجمات · دون حرق (styleEffectId: null) · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
  );

  String deliveryPackageSummary({
    required String included,
    required String shortHash,
    required bool valid,
    required String excluded,
  }) {
    final verifyLabel = valid
        ? _pick(
            zh: '校验通过',
            en: 'Verified',
            ja: '検証合格',
            es: 'Verificado',
            ar: 'تم التحقق',
          )
        : _pick(
            zh: '校验失败',
            en: 'Verification Failed',
            ja: '検証失敗',
            es: 'Verificación fallida',
            ar: 'فشل التحقق',
          );
    final exclPart = excluded.isEmpty
        ? ''
        : _pick(
            zh: ' · 排除: $excluded',
            en: ' · Excluded: $excluded',
            ja: ' · 除外: $excluded',
            es: ' · Excluidos: $excluded',
            ar: ' · مستبعد: $excluded',
          );
    return _pick(
      zh: '交付包 $included · SHA-256: $shortHash… · $verifyLabel$exclPart',
      en: 'Package $included · SHA-256: $shortHash… · $verifyLabel$exclPart',
      ja: '納品パッケージ $included · SHA-256: $shortHash… · $verifyLabel$exclPart',
      es: 'Paquete $included · SHA-256: $shortHash… · $verifyLabel$exclPart',
      ar: 'الحزمة $included · SHA-256: $shortHash… · $verifyLabel$exclPart',
    );
  }

  String gateEvaluatedSummary({
    required bool canRelease,
    required int violationCount,
  }) {
    final state = canRelease
        ? _pick(zh: '通过', en: 'Passed', ja: '合格', es: 'Aprobada', ar: 'مجتازة')
        : _pick(
            zh: '阻断（$violationCount 项）',
            en: 'Blocked ($violationCount issues)',
            ja: 'ブロック（$violationCount 件）',
            es: 'Bloqueada ($violationCount problemas)',
            ar: 'محجوبة ($violationCount مخالفات)',
          );
    return _pick(
      zh: '放行门禁：$state · 零烧录（styleEffectId: null） · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
      en: 'Release Gate: $state · zero burn-in (styleEffectId: null) · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
      ja: 'リリースゲート：$state · 焼き込みゼロ（styleEffectId: null） · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
      es: 'Puerta de entrega: $state · cero quemado (styleEffectId: null) · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
      ar: 'بوابة الإصدار: $state · دون حرق (styleEffectId: null) · previewExportConsistent: false · arbitraryAssLosslessRoundtrip: false',
    );
  }

  String deliveryPolicyBlockedSummary(String blocked) {
    final detail = blocked.isEmpty
        ? _pick(
            zh: '无可用交付包',
            en: 'no available delivery package',
            ja: '利用可能な納品パッケージなし',
            es: 'sin paquete de entrega disponible',
            ar: 'لا توجد حزمة تسليم متاحة',
          )
        : blocked;
    return _pick(
      zh: '部分格式受策略拦截（$detail）',
      en: 'Some formats blocked by policy ($detail)',
      ja: '一部形式がポリシーによりブロックされました（$detail）',
      es: 'Algunos formatos bloqueados por política ($detail)',
      ar: 'بعض الصيغ محجوبة بالسياسة ($detail)',
    );
  }

  String deliveryInvalidRangeStatus(String code) => _pick(
    zh: '$code: 字幕区间冲突或无效，已保持原文档不变',
    en: '$code: caption range invalid or conflicting; document unchanged',
    ja: '$code: 字幕区間が競合または無効なため原ドキュメントを保持しました',
    es: '$code: rango de subtítulos inválido o en conflicto; documento sin cambios',
    ar: '$code: نطاق الترجمة غير صالح أو متعارض؛ بقي المستند دون تغيير',
  );

  String deliveryAddedStatus(String id) => _pick(
    zh: '已新建字幕（$id）',
    en: 'Created caption ($id)',
    ja: '字幕を作成しました（$id）',
    es: 'Subtítulo creado ($id)',
    ar: 'تم إنشاء الترجمة ($id)',
  );

  String deliveryDeletedStatus(String id) => _pick(
    zh: '已删除字幕（$id）',
    en: 'Deleted caption ($id)',
    ja: '字幕を削除しました（$id）',
    es: 'Subtítulo eliminado ($id)',
    ar: 'تم حذف الترجمة ($id)',
  );

  String get deliverySplitTooShortStatus => _pick(
    zh: 'CAPTION_SPLIT_TOO_SHORT: 选中字幕过短（<200ms），无法分割',
    en: 'CAPTION_SPLIT_TOO_SHORT: selected caption is too short (<200ms) to split',
    ja: 'CAPTION_SPLIT_TOO_SHORT: 選択中の字幕が短すぎるため（<200ms）分割できません',
    es: 'CAPTION_SPLIT_TOO_SHORT: el subtítulo seleccionado es demasiado corto (<200ms) para dividir',
    ar: 'CAPTION_SPLIT_TOO_SHORT: الترجمة المحددة قصيرة جداً (<200ms) للتقسيم',
  );

  String deliverySplitStatus(String leftId, String rightId) => _pick(
    zh: '已分割字幕（$leftId → $leftId / $rightId）',
    en: 'Split caption ($leftId -> $leftId / $rightId)',
    ja: '字幕を分割しました（$leftId → $leftId / $rightId）',
    es: 'Subtítulo dividido ($leftId -> $leftId / $rightId)',
    ar: 'تم تقسيم الترجمة ($leftId -> $leftId / $rightId)',
  );

  String get deliveryNoNextToMergeStatus => _pick(
    zh: '无下一条相邻字幕可合并',
    en: 'No adjacent next caption to merge',
    ja: '結合できる次の隣接字幕がありません',
    es: 'No hay subtítulo siguiente adyacente para combinar',
    ar: 'لا توجد ترجمة مجاورة تالية للدمج',
  );

  String deliveryMergedStatus(String firstId, String secondId) => _pick(
    zh: '已合并字幕（$firstId + $secondId）',
    en: 'Merged captions ($firstId + $secondId)',
    ja: '字幕を結合しました（$firstId + $secondId）',
    es: 'Subtítulos combinados ($firstId + $secondId)',
    ar: 'تم دمج الترجمتين ($firstId + $secondId)',
  );

  String get deliveryRangeInvalidStatus => _pick(
    zh: 'CAPTION_RANGE_INVALID: 起止时间不合法，已保持原区间不变',
    en: 'CAPTION_RANGE_INVALID: start/end timing invalid; original range kept',
    ja: 'CAPTION_RANGE_INVALID: 開始・終了時刻が無効のため元の区間を保持しました',
    es: 'CAPTION_RANGE_INVALID: tiempo de inicio/fin inválido; se mantiene el rango original',
    ar: 'CAPTION_RANGE_INVALID: توقيت البداية/النهاية غير صالح؛ تم الاحتفاظ بالنطاق الأصلي',
  );

  String deliveryNudgedStatus(String id) => _pick(
    zh: '已微调字幕区间（$id）',
    en: 'Nudged caption timing ($id)',
    ja: '字幕タイミングを微調整しました（$id）',
    es: 'Tiempo del subtítulo ajustado ($id)',
    ar: 'تم ضبط توقيت الترجمة ($id)',
  );

  String get deliveryUndoStatus => _pick(
    zh: '已撤销一步',
    en: 'Undid one step',
    ja: '1ステップ元に戻しました',
    es: 'Se deshizo un paso',
    ar: 'تم التراجع خطوة واحدة',
  );

  String get deliveryRedoStatus => _pick(
    zh: '已重做一步',
    en: 'Redid one step',
    ja: '1ステップやり直しました',
    es: 'Se rehizo un paso',
    ar: 'تمت الإعادة خطوة واحدة',
  );
}
