/// 5-locale (zh-CN / en / ja / es / ar) display-layer catalog for the 4
/// caption sidecar delivery & export readiness strips (Slice C46).
///
/// Web-safe pure Dart + BuildContext lookup reusing
/// [WorkbenchLocaleScope.maybeOf]. Default `zh-CN` preserves 100% of existing
/// Chinese copy, keys, and honesty locks.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

export 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

import 'workbench_locale.dart';

final class CaptionDeliveryExportStripsStrings {
  const CaptionDeliveryExportStripsStrings._(this.locale);

  final StudioUiLocale locale;

  static CaptionDeliveryExportStripsStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return CaptionDeliveryExportStripsStrings._(
      store?.locale ?? StudioUiLocale.zhHans,
    );
  }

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

  // --- Shared verdicts & honesty badges ---
  String get verdictDeliverable => _pick(
    zh: '可交付',
    en: 'Deliverable',
    ja: '納品可能',
    es: 'Entregable',
    ar: 'جاهز للتسليم',
  );

  String get verdictDeliverableWithWarnings => _pick(
    zh: '含警告可交付',
    en: 'Deliverable with Warnings',
    ja: '警告付きで納品可能',
    es: 'Entregable con advertencias',
    ar: 'جاهز للتسليم مع تحذيرات',
  );

  String get verdictBlocked => _pick(
    zh: '已阻塞',
    en: 'Blocked',
    ja: 'ブロック済み',
    es: 'Bloqueado',
    ar: 'محجوب',
  );

  String get verdictExportable => _pick(
    zh: '可导出',
    en: 'Exportable',
    ja: '書き出し可能',
    es: 'Exportable',
    ar: 'قابل للتصدير',
  );

  String get verdictExportableWithWarnings => _pick(
    zh: '含警告可导出',
    en: 'Exportable with Warnings',
    ja: '警告付きで書き出し可能',
    es: 'Exportable con advertencias',
    ar: 'قابل للتصدير مع تحذيرات',
  );

  String get honestyNoBurnInLong => _pick(
    zh: '永不烧录字幕进 MP4 或预览',
    en: 'Never burns captions into MP4 or preview',
    ja: 'MP4・プレビューへの字幕焼き込みなし',
    es: 'Nunca quema subtítulos en MP4 ni vista previa',
    ar: 'لا يحرق الترجمة أبداً في MP4 أو المعاينة',
  );

  String get honestyNoAssLosslessLong => _pick(
    zh: '不宣称任意 ASS 无损往返',
    en: 'No arbitrary ASS lossless roundtrip claim',
    ja: '任意 ASS の無損失往復は主張しません',
    es: 'Sin promesa de ida y vuelta ASS sin pérdida',
    ar: 'لا يدّعي جولة ASS بلا فقدان',
  );

  String get honestyAsrManualLong => _pick(
    zh: 'ASR 永不覆盖人工字幕修改',
    en: 'ASR never overwrites manual caption edits',
    ja: 'ASR が手動字幕編集を上書きしません',
    es: 'ASR nunca sobrescribe ediciones manuales',
    ar: 'ASR لا يستبدل تعديلات الترجمة اليدوية أبداً',
  );

  String get honestyLinuxOnlyLong => _pick(
    zh: '仅云端 Linux 验证，不宣称六端真机验收',
    en: 'Cloud Linux verified only; no 6-platform device claim',
    ja: 'クラウド Linux 検証のみ（6 端末実機検証ではありません）',
    es: 'Verificado solo en Linux en la nube; sin validación en 6 dispositivos',
    ar: 'تحقق Linux السحابي فقط؛ بلا ادعاء اختبار 6 منصات فعلية',
  );

  String get honestyNoBurnInShort => _pick(
    zh: '绝不烧录字幕',
    en: 'Zero Caption Burn-In',
    ja: '字幕焼き込みゼロ',
    es: 'Cero quemado de subtítulos',
    ar: 'دون حرق الترجمة',
  );

  String get honestyNoAssLosslessShort => _pick(
    zh: '不宣称任意 ASS 无损',
    en: 'No Arbitrary ASS Lossless',
    ja: '任意 ASS 無損失は非主張',
    es: 'Sin ASS sin pérdida arbitrario',
    ar: 'لا ادعاء لـ ASS بلا فقدان',
  );

  String get honestyAsrManualShort => _pick(
    zh: 'ASR 绝不覆盖手改',
    en: 'ASR Protects Manual Edits',
    ja: 'ASR は手動編集を保護',
    es: 'ASR protege ediciones manuales',
    ar: 'ASR يحمي التعديلات اليدوية',
  );

  String get honestyLinuxOnlyShort => _pick(
    zh: '仅云端 Linux 验证',
    en: 'Cloud Linux Verified Only',
    ja: 'クラウド Linux 検証のみ',
    es: 'Solo verificado en Linux nube',
    ar: 'تحقق Linux السحابي فقط',
  );

  // --- 1. CaptionSidecarDeliveryPackageStrip ---
  String get pkgTitle => _pick(
    zh: '字幕外挂交付包与完整性校验',
    en: 'Caption Sidecar Delivery Package & Integrity Check',
    ja: '字幕サイドカー納品パッケージ・整合性検証',
    es: 'Paquete de entrega sidecar de subtítulos y verificación de integridad',
    ar: 'حزمة تسليم الترجمة الجانبية وفحص السلامة',
  );

  String get pkgSubtitle => _pick(
    zh: '严格只读视图：仅展示已通过清单门控的外挂字幕文件与 SHA-256 完整性结果，不写盘、不烧录。',
    en: 'Strictly read-only view: shows manifest-gated sidecar caption files and SHA-256 verification without disk writes or burn-in.',
    ja: '厳格な読み取り専用ビュー：マニフェスト通過済みのサイドカー字幕と SHA-256 検証結果のみ表示し、書込・焼き込みを行いません。',
    es: 'Vista de solo lectura: muestra archivos sidecar aprobados y verificación SHA-256 sin escribir en disco ni quemar.',
    ar: 'عرض للقراءة فقط: يعرض ملفات الترجمة الجانبية المجتازة ونتائج SHA-256 دون كتابة أو حرق.',
  );

  String get pkgAssembleFailClosed => _pick(
    zh: '交付包组装已 fail-closed 拦截',
    en: 'Package assembly blocked (fail-closed)',
    ja: 'パッケージ組み立てを fail-closed で遮断しました',
    es: 'Ensamblado de paquete bloqueado (fail-closed)',
    ar: 'تم حجب تجميع الحزمة (fail-closed)',
  );

  String get pkgUnknownAssembleError => _pick(
    zh: '未知组装错误',
    en: 'Unknown assembly error',
    ja: '不明な組み立てエラー',
    es: 'Error de ensamblado desconocido',
    ar: 'خطأ تجميع غير معروف',
  );

  String pkgIntegrityBadge(bool valid) => valid
      ? _pick(
          zh: '完整性校验通过',
          en: 'Integrity Verified',
          ja: '整合性検証合格',
          es: 'Integridad verificada',
          ar: 'تم التحقق من السلامة',
        )
      : _pick(
          zh: '完整性校验失败',
          en: 'Integrity Failed',
          ja: '整合性検証失敗',
          es: 'Integridad fallida',
          ar: 'فشل فحص السلامة',
        );

  String get pkgCopySummary => _pick(
    zh: '复制校验摘要',
    en: 'Copy Verification Summary',
    ja: '検証サマリーをコピー',
    es: 'Copiar resumen de verificación',
    ar: 'نسخ ملخص التحقق',
  );

  String get pkgCopiedSummary => _pick(
    zh: '已复制校验摘要',
    en: 'Verification Summary Copied',
    ja: '検証サマリーをコピー済み',
    es: 'Resumen de verificación copiado',
    ar: 'تم نسخ ملخص التحقق',
  );

  String get pkgStatIncluded => _pick(
    zh: '已打包文件',
    en: 'Included Files',
    ja: '同梱ファイル',
    es: 'Archivos incluidos',
    ar: 'الملفات المضمنة',
  );

  String get pkgStatExcluded => _pick(
    zh: '已排除格式',
    en: 'Excluded Formats',
    ja: '除外形式',
    es: 'Formatos excluidos',
    ar: 'الصيغ المستبعدة',
  );

  String get pkgStatTotalBytes => _pick(
    zh: '总 UTF-8 字节',
    en: 'Total UTF-8 Bytes',
    ja: '合計 UTF-8 バイト',
    es: 'Total bytes UTF-8',
    ar: 'إجمالي بايتات UTF-8',
  );

  String get pkgIntegrityAlert => _pick(
    zh: '检测到交付包完整性失配（fail-closed 告警）',
    en: 'Package integrity mismatch detected (fail-closed alert)',
    ja: '納品パッケージの整合性不一致を検出（fail-closed 警告）',
    es: 'Discrepancia de integridad detectada (alerta fail-closed)',
    ar: 'تم رصد عدم تطابق في سلامة الحزمة (تنبيه fail-closed)',
  );

  String pkgFilterAll(int count) => _pick(
    zh: '全部 ($count)',
    en: 'All ($count)',
    ja: 'すべて ($count)',
    es: 'Todos ($count)',
    ar: 'الكل ($count)',
  );

  String pkgFilterIncluded(int count) => _pick(
    zh: '已打包文件 ($count)',
    en: 'Included ($count)',
    ja: '同梱 ($count)',
    es: 'Incluidos ($count)',
    ar: 'المضمنة ($count)',
  );

  String pkgFilterExcluded(int count) => _pick(
    zh: '已排除格式 ($count)',
    en: 'Excluded ($count)',
    ja: '除外 ($count)',
    es: 'Excluidos ($count)',
    ar: 'المستبعدة ($count)',
  );

  String get pkgFilterEmpty => _pick(
    zh: '当前筛选条件下无匹配文件或格式',
    en: 'No matching files or formats for this filter',
    ja: '現在のフィルターに一致するファイル・形式はありません',
    es: 'No hay archivos o formatos que coincidan con este filtro',
    ar: 'لا توجد ملفات أو صيغ مطابقة لهذا المرشح',
  );

  String pkgUtf8Bytes(int bytes) => _pick(
    zh: 'UTF-8 字节数：$bytes bytes',
    en: 'UTF-8 Size: $bytes bytes',
    ja: 'UTF-8 バイト数：$bytes bytes',
    es: 'Tamaño UTF-8: $bytes bytes',
    ar: 'حجم UTF-8: $bytes بايت',
  );

  String pkgPreviewToggle(bool expanded) => expanded
      ? _pick(
          zh: '收起只读预览',
          en: 'Hide Read-Only Preview',
          ja: '読み取り専用プレビューを閉じる',
          es: 'Ocultar vista previa',
          ar: 'إخفاء المعاينة',
        )
      : _pick(
          zh: '展开只读预览',
          en: 'Show Read-Only Preview',
          ja: '読み取り専用プレビューを開く',
          es: 'Mostrar vista previa',
          ar: 'عرض المعاينة للقراءة فقط',
        );

  String get pkgExcludedBadge => _pick(
    zh: '已排除（未打包）',
    en: 'Excluded (Not Packaged)',
    ja: '除外済み（未同梱）',
    es: 'Excluido (no empaquetado)',
    ar: 'مستبعد (غير مضمن)',
  );

  String get pkgExcludedNoDetails => _pick(
    zh: '未提供阻断明细（按清单门控排除，不输出正文）。',
    en: 'No blocking details provided (excluded by manifest gate; payload omitted).',
    ja: 'ブロック詳細なし（マニフェストゲートにより除外、本文未出力）。',
    es: 'Sin detalles de bloqueo (excluido por la puerta del manifiesto).',
    ar: 'لا توجد تفاصيل حجب (مستبعد بواسطة بوابة البيان).',
  );

  // --- 2. CaptionSidecarDeliveryManifestStrip ---
  String manifestTitle(String label) => _pick(
    zh: '外挂字幕交付清单 (只读) · $label',
    en: 'Caption Sidecar Delivery Manifest (Read-Only) · $label',
    ja: 'サイドカー字幕納品マニフェスト (読み取り専用) · $label',
    es: 'Manifiesto de entrega sidecar (solo lectura) · $label',
    ar: 'بيان تسليم الترجمة الجانبية (للقراءة فقط) · $label',
  );

  String get manifestStatusValidationBlocked => _pick(
    zh: '校验阻断',
    en: 'Validation Blocked',
    ja: '検証ブロック',
    es: 'Validación bloqueada',
    ar: 'التحقق محجوب',
  );

  String get manifestStatusSomeBlocked => _pick(
    zh: '部分/全部阻塞',
    en: 'Partially/Fully Blocked',
    ja: '一部/すべてブロック',
    es: 'Parcial/totalmente bloqueado',
    ar: 'محجوب جزئياً/كلياً',
  );

  String get manifestStatusAllReady => _pick(
    zh: '全格式可交付',
    en: 'All Formats Deliverable',
    ja: '全形式納品可能',
    es: 'Todos los formatos entregables',
    ar: 'جميع الصيغ جاهزة للتسليم',
  );

  String get manifestCopySummary => _pick(
    zh: '复制交付摘要',
    en: 'Copy Delivery Summary',
    ja: '納品サマリーをコピー',
    es: 'Copiar resumen de entrega',
    ar: 'نسخ ملخص التسليم',
  );

  String get manifestCopiedSummary => _pick(
    zh: '已复制交付摘要',
    en: 'Delivery Summary Copied',
    ja: '納品サマリーをコピー済み',
    es: 'Resumen de entrega copiado',
    ar: 'تم نسخ ملخص التسليم',
  );

  String manifestFailClosed(String error) => _pick(
    zh: '校验失败 (fail-closed): $error',
    en: 'Validation failed (fail-closed): $error',
    ja: '検証失敗 (fail-closed): $error',
    es: 'Validación fallida (fail-closed): $error',
    ar: 'فشل التحقق (fail-closed): $error',
  );

  String manifestCountsLine(int deliverable, int blocked) => _pick(
    zh: '可交付 $deliverable · 已阻塞 $blocked',
    en: 'Deliverable $deliverable · Blocked $blocked',
    ja: '納品可能 $deliverable · ブロック $blocked',
    es: 'Entregables $deliverable · Bloqueados $blocked',
    ar: 'جاهز للتسليم $deliverable · محجوب $blocked',
  );

  String manifestShaLine(String? sha) => _pick(
    zh: 'manifestSha256: ${sha ?? "未签发 (null)"}',
    en: 'manifestSha256: ${sha ?? "unissued (null)"}',
    ja: 'manifestSha256: ${sha ?? "未発行 (null)"}',
    es: 'manifestSha256: ${sha ?? "no emitido (null)"}',
    ar: 'manifestSha256: ${sha ?? "غير صادر (null)"}',
  );

  String manifestFilterDeliverable(int count) => _pick(
    zh: '可交付 ($count)',
    en: 'Deliverable ($count)',
    ja: '納品可能 ($count)',
    es: 'Entregable ($count)',
    ar: 'جاهز ($count)',
  );

  String manifestFilterWarning(int count) => _pick(
    zh: '含警告 ($count)',
    en: 'Warnings ($count)',
    ja: '警告あり ($count)',
    es: 'Con advertencias ($count)',
    ar: 'بتحذيرات ($count)',
  );

  String manifestFilterBlocked(int count) => _pick(
    zh: '已阻塞 ($count)',
    en: 'Blocked ($count)',
    ja: 'ブロック ($count)',
    es: 'Bloqueado ($count)',
    ar: 'محجوب ($count)',
  );

  String get filterEmptyFormats => _pick(
    zh: '当前筛选条件下无匹配格式',
    en: 'No matching formats for this filter',
    ja: '現在のフィルターに一致する形式はありません',
    es: 'No hay formatos que coincidan con este filtro',
    ar: 'لا توجد صيغ مطابقة لهذا المرشح',
  );

  String manifestBilingualChip(bool audited) => audited
      ? _pick(
          zh: '双语审计: 已审',
          en: 'Bilingual Audit: Audited',
          ja: '二言語監査: 済',
          es: 'Auditoría bilingüe: Auditada',
          ar: 'تدقيق ثنائي اللغة: مُدقّق',
        )
      : _pick(
          zh: '双语审计: 未附加',
          en: 'Bilingual Audit: Not Attached',
          ja: '二言語監査: 未添付',
          es: 'Auditoría bilingüe: No adjunta',
          ar: 'تدقيق ثنائي اللغة: غير مرفق',
        );

  String get manifestRtlYes => _pick(
    zh: 'RTL: 是',
    en: 'RTL: Yes',
    ja: 'RTL: あり',
    es: 'RTL: Sí',
    ar: 'RTL: نعم',
  );

  String get manifestEmojiYes => _pick(
    zh: 'Emoji: 是',
    en: 'Emoji: Yes',
    ja: 'Emoji: あり',
    es: 'Emoji: Sí',
    ar: 'Emoji: نعم',
  );

  String get manifestFallbackUsed => _pick(
    zh: '回退字体: 已启用',
    en: 'Fallback Font: Active',
    ja: 'フォールバックフォント: 使用中',
    es: 'Fuente de respaldo: Activa',
    ar: 'الخط البديل: مُفعّل',
  );

  String manifestAsrProtection(bool applied) => applied
      ? _pick(
          zh: 'ASR 保护: 已应用',
          en: 'ASR Protection: Applied',
          ja: 'ASR 保護: 適用済',
          es: 'Protección ASR: Aplicada',
          ar: 'حماية ASR: مُطبّقة',
        )
      : _pick(
          zh: 'ASR 保护: 未附加',
          en: 'ASR Protection: Not Attached',
          ja: 'ASR 保護: 未添付',
          es: 'Protección ASR: No adjunta',
          ar: 'حماية ASR: غير مرفقة',
        );

  String manifestAsrFieldCount(int count) => _pick(
    zh: 'ASR 保护字段: $count',
    en: 'ASR Protected Fields: $count',
    ja: 'ASR 保護フィールド: $count',
    es: 'Campos ASR protegidos: $count',
    ar: 'حقول ASR المحمية: $count',
  );

  String manifestWarningsLine(int count, String joined) => _pick(
    zh: '警告码 ($count): $joined',
    en: 'Warnings ($count): $joined',
    ja: '警告コード ($count): $joined',
    es: 'Advertencias ($count): $joined',
    ar: 'التحذيرات ($count): $joined',
  );

  String manifestBlockingLine(int count, String joined) => _pick(
    zh: '阻塞项 ($count): $joined',
    en: 'Blocking ($count): $joined',
    ja: 'ブロック項目 ($count): $joined',
    es: 'Bloqueos ($count): $joined',
    ar: 'عناصر الحجب ($count): $joined',
  );

  // --- 3. CaptionSidecarBundleExportStrip ---
  String get bundleTitle => _pick(
    zh: '多格式字幕边车打包导出与字体审计',
    en: 'Multi-Format Caption Sidecar Bundle Export & Font Audit',
    ja: 'マルチ形式字幕サイドカー一括書き出し・フォント監査',
    es: 'Exportación de paquete sidecar multiformato y auditoría de fuentes',
    ar: 'تصدير حزمة الترجمة متعددة الصيغ وتدقيق الخطوط',
  );

  String get bundleStatusNone => _pick(
    zh: '未选格式',
    en: 'No Format Selected',
    ja: '形式未選択',
    es: 'Sin formato seleccionado',
    ar: 'لم تُختر صيغة',
  );

  String bundleStatusAllReady(int ready, int total) => _pick(
    zh: '全就绪 $ready/$total',
    en: 'All Ready $ready/$total',
    ja: '全準備完了 $ready/$total',
    es: 'Todo listo $ready/$total',
    ar: 'الكل جاهز $ready/$total',
  );

  String bundleStatusAllBlocked(int total) => _pick(
    zh: '全部阻断 0/$total',
    en: 'All Blocked 0/$total',
    ja: '全ブロック 0/$total',
    es: 'Todo bloqueado 0/$total',
    ar: 'الكل محجوب 0/$total',
  );

  String bundleStatusPartial(int ready, int total) => _pick(
    zh: '部分就绪 $ready/$total',
    en: 'Partial Ready $ready/$total',
    ja: '一部準備完了 $ready/$total',
    es: 'Listo parcialmente $ready/$total',
    ar: 'جاهز جزئياً $ready/$total',
  );

  String get bundlePreviewBtn => _pick(
    zh: '生成打包预览',
    en: 'Preview Bundle',
    ja: 'パッケージプレビュー生成',
    es: 'Vista previa de paquete',
    ar: 'معاينة الحزمة',
  );

  String get bundleExportBtn => _pick(
    zh: '导出就绪边车',
    en: 'Export Ready Sidecars',
    ja: '準備済みサイドカーを書き出し',
    es: 'Exportar sidecars listos',
    ar: 'تصدير الملفات الجاهزة',
  );

  String get bundleCopySummaryBtn => _pick(
    zh: '复制打包审计摘要',
    en: 'Copy Bundle Audit Summary',
    ja: 'パッケージ監査サマリーをコピー',
    es: 'Copiar resumen del paquete',
    ar: 'نسخ ملخص تدقيق الحزمة',
  );

  String get bundleCopiedSummaryNotice => _pick(
    zh: '已复制打包审计摘要',
    en: 'Bundle Audit Summary Copied',
    ja: 'パッケージ監査サマリーをコピー済み',
    es: 'Resumen del paquete copiado',
    ar: 'تم نسخ ملخص الحزمة',
  );

  String get bundleSelectFormatHint => _pick(
    zh: '请至少选择一种边车格式（SRT / WebVTT / ASS）。',
    en: 'Select at least one sidecar format (SRT / WebVTT / ASS).',
    ja: 'サイドカー形式を少なくとも 1 つ選択してください（SRT / WebVTT / ASS）。',
    es: 'Selecciona al menos un formato sidecar (SRT / WebVTT / ASS).',
    ar: 'اختر صيغة جانبية واحدة على الأقل (SRT / WebVTT / ASS).',
  );

  String get bundleSidecarOnlyNotice => _pick(
    zh: '仅导出独立字幕边车文件，绝不烧录字幕进 MP4 或预览帧。',
    en: 'Exports standalone sidecar caption files only; never burns captions into MP4 or preview frames.',
    ja: '独立したサイドカー字幕ファイルのみを書き出し、MP4・プレビューフレームには焼き込みません。',
    es: 'Exporta solo archivos sidecar independientes; nunca quema subtítulos en MP4 ni vista previa.',
    ar: 'يصدر ملفات ترجمة جانبية مستقلة فقط؛ لا يحرق الترجمة أبداً في MP4 أو المعاينة.',
  );

  String bundleEntryStatus(bool ready) => ready
      ? verdictExportable
      : _pick(
          zh: '已阻断',
          en: 'Blocked',
          ja: 'ブロック済み',
          es: 'Bloqueado',
          ar: 'محجوب',
        );

  String bundleScriptsOverlaps(int scripts, int overlaps) => _pick(
    zh: '脚本数：$scripts · 重叠：$overlaps',
    en: 'Scripts: $scripts · Overlaps: $overlaps',
    ja: 'スクリプト数：$scripts · 重複：$overlaps',
    es: 'Escrituras: $scripts · Solapamientos: $overlaps',
    ar: 'الخطوط: $scripts · التداخلات: $overlaps',
  );

  String bundleBlockingLine(String code, String desc) => _pick(
    zh: '阻断：$code · $desc',
    en: 'Blocked: $code · $desc',
    ja: 'ブロック：$code · $desc',
    es: 'Bloqueo: $code · $desc',
    ar: 'محجوب: $code · $desc',
  );

  String localizePreflightWarning(String desc) {
    if (locale == StudioUiLocale.zhHans) return desc;
    final match = RegExp(
      r'CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:([a-z0-9]+)',
      caseSensitive: false,
    ).firstMatch(desc);
    if (match != null) {
      final fmt = match.group(1)!.toUpperCase();
      return _pick(
        zh: desc,
        en: 'Format $fmt does not support ASS font/style policy; downgraded (CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:${match.group(1)})',
        ja: '形式 $fmt は ASS フォント/スタイル方針に非対応のため省略されました (CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:${match.group(1)})',
        es: 'El formato $fmt no admite políticas de fuente/estilo ASS; degradado (CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:${match.group(1)})',
        ar: 'الصيغة $fmt لا تدعم سياسة خط/نمط ASS؛ تم التبسيط (CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:${match.group(1)})',
      );
    }
    return desc;
  }

  String bundleWarningLine(String desc) {
    final text = localizePreflightWarning(desc);
    return _pick(
      zh: '告警：$text',
      en: 'Warning: $text',
      ja: '警告：$text',
      es: 'Advertencia: $text',
      ar: 'تحذير: $text',
    );
  }

  String bundleCopyEntryBtn(String formatLabel) => _pick(
    zh: '复制 $formatLabel 边车',
    en: 'Copy $formatLabel Sidecar',
    ja: '$formatLabel サイドカーをコピー',
    es: 'Copiar sidecar $formatLabel',
    ar: 'نسخ ملف $formatLabel',
  );

  String bundleCopiedEntryNotice(String formatLabel) => _pick(
    zh: '已复制 $formatLabel 边车',
    en: 'Copied $formatLabel Sidecar',
    ja: '$formatLabel サイドカーをコピー済み',
    es: 'Sidecar $formatLabel copiado',
    ar: 'تم نسخ ملف $formatLabel',
  );

  String get bundleAssAuditTitle => _pick(
    zh: 'ASS 字体回退覆盖审计',
    en: 'ASS Font Fallback Coverage Audit',
    ja: 'ASS フォントフォールバック網羅性監査',
    es: 'Auditoría de cobertura de respaldo de fuentes ASS',
    ar: 'تدقيق تغطية بدائل خطوط ASS',
  );

  String get bundleFallbackTriggered => _pick(
    zh: '已触发回退',
    en: 'Fallback Triggered',
    ja: 'フォールバック発動',
    es: 'Respaldo activado',
    ar: 'تم تفعيل البديل',
  );

  String bundleAssFontResolution(String? requested, String? resolved) {
    final req = requested ??
        _pick(
          zh: '未提供',
          en: 'Not provided',
          ja: '未指定',
          es: 'No especificada',
          ar: 'غير محدد',
        );
    final res = resolved ??
        _pick(
          zh: '未解析',
          en: 'Unresolved',
          ja: '未解決',
          es: 'Sin resolver',
          ar: 'غير محلول',
        );
    return _pick(
      zh: '请求字体：$req → 实际解析：$res',
      en: 'Requested Font: $req -> Resolved: $res',
      ja: '要求フォント：$req → 実解決：$res',
      es: 'Fuente solicitada: $req -> Resuelta: $res',
      ar: 'الخط المطلوب: $req -> الخط المحلول: $res',
    );
  }

  String bundleScriptTag(String script) => _pick(
    zh: '脚本 $script',
    en: 'Script $script',
    ja: 'スクリプト $script',
    es: 'Escritura $script',
    ar: 'نص $script',
  );

  String bundleMissingScripts(String joined) => _pick(
    zh: '缺失脚本：$joined',
    en: 'Missing Scripts: $joined',
    ja: '不足スクリプト：$joined',
    es: 'Escrituras faltantes: $joined',
    ar: 'نصوص مفقودة: $joined',
  );

  // --- 4. CaptionExportReadinessGateStrip ---
  String gateTitle(String label) => _pick(
    zh: '外挂字幕导出准入门禁 · $label',
    en: 'Caption Sidecar Export Readiness Gate · $label',
    ja: 'サイドカー字幕書き出し準備ゲート · $label',
    es: 'Puerta de preparación de exportación sidecar · $label',
    ar: 'بوابة جاهزية تصدير الترجمة الجانبية · $label',
  );

  String get gateStatusFailClosed => _pick(
    zh: '校验失败（Fail-Closed）',
    en: 'Validation Failed (Fail-Closed)',
    ja: '検証失敗（Fail-Closed）',
    es: 'Validación fallida (Fail-Closed)',
    ar: 'فشل التحقق (Fail-Closed)',
  );

  String get gateStatusBlocked => _pick(
    zh: '存在阻塞格式',
    en: 'Blocked Formats Present',
    ja: 'ブロック形式あり',
    es: 'Formatos bloqueados',
    ar: 'توجد صيغ محجوبة',
  );

  String get gateStatusEmpty => _pick(
    zh: '空载（无待导出格式）',
    en: 'Empty (No Formats to Export)',
    ja: '空（書き出し対象形式なし）',
    es: 'Vacío (sin formatos para exportar)',
    ar: 'فارغ (لا توجد صيغ للتصدير)',
  );

  String get gateStatusAllExportable => _pick(
    zh: '全格式可导出',
    en: 'All Formats Exportable',
    ja: '全形式書き出し可能',
    es: 'Todos los formatos exportables',
    ar: 'جميع الصيغ قابلة للتصدير',
  );

  String get gateStatusWithWarningsSuffix => _pick(
    zh: ' · 含警告',
    en: ' · Warnings',
    ja: ' · 警告あり',
    es: ' · Con advertencias',
    ar: ' · بتحذيرات',
  );

  String get gateStatusAllWithWarningsSemantic => _pick(
    zh: '全格式可导出（含警告）',
    en: 'All Formats Exportable (With Warnings)',
    ja: '全形式書き出し可能（警告あり）',
    es: 'Todos los formatos exportables (con advertencias)',
    ar: 'جميع الصيغ قابلة للتصدير (مع تحذيرات)',
  );

  String get gateCopiedSummary => _pick(
    zh: '已复制门禁摘要',
    en: 'Gate Summary Copied',
    ja: 'ゲートサマリーをコピー済み',
    es: 'Resumen de puerta copiado',
    ar: 'تم نسخ ملخص البوابة',
  );

  String get gateCopySummary => _pick(
    zh: '复制门禁摘要',
    en: 'Copy Gate Summary',
    ja: 'ゲートサマリーをコピー',
    es: 'Copiar resumen de puerta',
    ar: 'نسخ ملخص البوابة',
  );

  String gateOverlapToggleLabel(bool enabled) {
    final state = enabled
        ? _pick(zh: '开启', en: 'On', ja: 'オン', es: 'Activado', ar: 'مفعل')
        : _pick(zh: '关闭', en: 'Off', ja: 'オフ', es: 'Desactivado', ar: 'معطل');
    return _pick(
      zh: '重叠冲突阻塞导出 (blockOnOverlapConflicts): $state',
      en: 'Block Export on Overlap Conflicts (blockOnOverlapConflicts): $state',
      ja: '重複競合で書き出しブロック (blockOnOverlapConflicts): $state',
      es: 'Bloquear exportación por solapamientos (blockOnOverlapConflicts): $state',
      ar: 'حجب التصدير عند التداخل (blockOnOverlapConflicts): $state',
    );
  }

  String gateCountsLine(int ready, int warning, int blocked) => _pick(
    zh: '就绪 $ready · 含警告 $warning · 已阻塞 $blocked',
    en: 'Ready $ready · Warnings $warning · Blocked $blocked',
    ja: '準備完了 $ready · 警告 $warning · ブロック $blocked',
    es: 'Listos $ready · Advertencias $warning · Bloqueados $blocked',
    ar: 'جاهز $ready · تحذيرات $warning · محجوب $blocked',
  );

  String get gateFilterAll => _pick(
    zh: '全部',
    en: 'All',
    ja: 'すべて',
    es: 'Todos',
    ar: 'الكل',
  );

  String get gateFilterWarning => _pick(
    zh: '含警告',
    en: 'Warnings',
    ja: '警告あり',
    es: 'Advertencias',
    ar: 'بتحذيرات',
  );

  String gateExportFormatBtn(String formatLabel) => _pick(
    zh: '导出 $formatLabel',
    en: 'Export $formatLabel',
    ja: '$formatLabel を書き出し',
    es: 'Exportar $formatLabel',
    ar: 'تصدير $formatLabel',
  );

  String gateCanExportChip(bool canExport) => canExport
      ? _pick(
          zh: 'canExport: 是',
          en: 'canExport: Yes',
          ja: 'canExport: 可',
          es: 'canExport: Sí',
          ar: 'canExport: نعم',
        )
      : _pick(
          zh: 'canExport: 否',
          en: 'canExport: No',
          ja: 'canExport: 不可',
          es: 'canExport: No',
          ar: 'canExport: لا',
        );

  String gateStyleChip(bool ready) => ready
      ? _pick(
          zh: '样式子集: 通过',
          en: 'Style Subset: Pass',
          ja: 'スタイル部分集合: 合格',
          es: 'Subconjunto de estilo: OK',
          ar: 'مجموعة الأنماط: ناجح',
        )
      : _pick(
          zh: '样式子集: 受阻',
          en: 'Style Subset: Blocked',
          ja: 'スタイル部分集合: ブロック',
          es: 'Subconjunto de estilo: Bloqueado',
          ar: 'مجموعة الأنماط: محجوب',
        );

  String gateQuantChip(bool ready) => ready
      ? _pick(
          zh: '帧率量化: 通过',
          en: 'FPS Quantization: Pass',
          ja: 'フレーム量子化: 合格',
          es: 'Cuantización FPS: OK',
          ar: 'تكميم الإطارات: ناجح',
        )
      : _pick(
          zh: '帧率量化: 受阻',
          en: 'FPS Quantization: Blocked',
          ja: 'フレーム量子化: ブロック',
          es: 'Cuantización FPS: Bloqueada',
          ar: 'تكميم الإطارات: محجوب',
        );

  String gateOverlapChip(bool clean) => clean
      ? _pick(
          zh: '重叠冲突: 无冲突',
          en: 'Overlap Conflicts: Clean',
          ja: '重複競合: なし',
          es: 'Solapamientos: Sin conflictos',
          ar: 'تعارض التداخل: سليم',
        )
      : _pick(
          zh: '重叠冲突: 有冲突',
          en: 'Overlap Conflicts: Conflict',
          ja: '重複競合: あり',
          es: 'Solapamientos: Conflicto',
          ar: 'تعارض التداخل: يوجد تعارض',
        );

  String gateWarningsLine(int count, String joined) => _pick(
    zh: '警告 ($count): $joined',
    en: 'Warnings ($count): $joined',
    ja: '警告 ($count): $joined',
    es: 'Advertencias ($count): $joined',
    ar: 'التحذيرات ($count): $joined',
  );

  String gateBlockingLine(int count, String joined) => _pick(
    zh: '阻塞 ($count): $joined',
    en: 'Blocking ($count): $joined',
    ja: 'ブロック ($count): $joined',
    es: 'Bloqueos ($count): $joined',
    ar: 'عناصر الحجب ($count): $joined',
  );
}
