/// Pure Dart Web-safe 5-locale (`zh-CN`/`en`/`ja`/`es`/`ar`) catalog for
/// `AudioDiagnosticsDock`, `AudioLoudnessLimiterPanel`, and
/// `AudioV024QualificationBundleStrip` (Slice A43).
///
/// Reuses `WorkbenchLocaleScope.maybeOf(context)` without touching any shared
/// barrel. Preserves default `zh-CN` legacy copy, static
/// `permanentHonestyLocks`, and deterministic clipboard summaries verbatim.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

class AudioDiagnosticsDockStrings {
  const AudioDiagnosticsDockStrings._({
    required this.locale,
    required this.dockTitle,
    required this.dockHonestySubtitle,
    required this.dockStatusUncollected,
    required this.dockStatusAllSixCollected,
    required this.dockStatusCombined,
    required this.dockStatusI023Only,
    required this.dockStatusV024Only,
    required this.dockFilterAllPrefix,
    required this.dockCollapseJson,
    required this.dockViewJson,
    required this.dockCopyJson,
    required this.dockResetLive,
    required this.dockCopiedJsonNotice,
    required this.dockEmptyAll,
    required this.dockEmptyFilter,
    required this.loudnessStatusError,
    required this.loudnessStatusUnmeasured,
    required this.loudnessStatusMeasured,
    required this.loudnessStatusTwoPass,
    required this.loudnessStatusSinglePass,
    required this.loudnessCopySummary,
    required this.loudnessCopiedNotice,
    required this.bundleTitle,
    required this.bundleSubtitle,
    required this.bundleFailClosedBadge,
    required this.bundleReevaluateButton,
    required this.bundleCopySummaryButton,
    required this.bundleCopiedBadge,
    required this.bundleHonestyBannerTitle,
    required this.bundleFailClosedHeader,
    required this.bundleLinuxFourSlicesLabel,
    required this.bundleFourPassedValue,
    required this.bundleMissingOrFailedValue,
    required this.bundleRemainingGatesLabel,
    required this.bundleSlicesDetailHeader,
    required this.bundleFilterAll,
    required this.bundleFilterPassed,
    required this.bundleFilterPending,
    required this.bundleFilterEmpty,
    required this.bundleRemainingGatesHeader,
  });

  final StudioUiLocale locale;

  final String dockTitle;
  final String dockHonestySubtitle;
  final String dockStatusUncollected;
  final String dockStatusAllSixCollected;
  final String dockStatusCombined;
  final String dockStatusI023Only;
  final String dockStatusV024Only;
  final String dockFilterAllPrefix;
  final String dockCollapseJson;
  final String dockViewJson;
  final String dockCopyJson;
  final String dockResetLive;
  final String dockCopiedJsonNotice;
  final String dockEmptyAll;
  final String dockEmptyFilter;

  final String loudnessStatusError;
  final String loudnessStatusUnmeasured;
  final String loudnessStatusMeasured;
  final String loudnessStatusTwoPass;
  final String loudnessStatusSinglePass;
  final String loudnessCopySummary;
  final String loudnessCopiedNotice;

  final String bundleTitle;
  final String bundleSubtitle;
  final String bundleFailClosedBadge;
  final String bundleReevaluateButton;
  final String bundleCopySummaryButton;
  final String bundleCopiedBadge;
  final String bundleHonestyBannerTitle;
  final String bundleFailClosedHeader;
  final String bundleLinuxFourSlicesLabel;
  final String bundleFourPassedValue;
  final String bundleMissingOrFailedValue;
  final String bundleRemainingGatesLabel;
  final String bundleSlicesDetailHeader;
  final String bundleFilterAll;
  final String bundleFilterPassed;
  final String bundleFilterPending;
  final String bundleFilterEmpty;
  final String bundleRemainingGatesHeader;

  static AudioDiagnosticsDockStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return forLocale(store?.locale ?? StudioUiLocale.zhHans);
  }

  static AudioDiagnosticsDockStrings forLocale(StudioUiLocale locale) {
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

  String dockLiveSummary(int active, int total, int samples, int runs) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '已采集 $active/$total 项 · I-023 $samples 样本 / $runs 轮';
      case StudioUiLocale.en:
        return 'Collected $active/$total · I-023 $samples samples / $runs runs';
      case StudioUiLocale.ja:
        return '収集済 $active/$total 項目 · I-023 $samples サンプル / $runs 回';
      case StudioUiLocale.es:
        return 'Recopilado $active/$total · I-023 $samples muestras / $runs ciclos';
      case StudioUiLocale.ar:
        return 'تم جمع $active/$total · I-023 $samples عينة / $runs جولة';
    }
  }

  String dockFilterAllLabel(int active, int total) =>
      '$dockFilterAllPrefix ($active/$total)';

  String bundleBlockingBadge(int blockingCount) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '默认导出未启用 Limiter · 阻断 $blockingCount 项';
      case StudioUiLocale.en:
        return 'Default Export Limiter Off · $blockingCount Blocking';
      case StudioUiLocale.ja:
        return '既定出力 Limiter 無効 · ブロック $blockingCount 件';
      case StudioUiLocale.es:
        return 'Limiter desactivado en exportación · $blockingCount bloqueos';
      case StudioUiLocale.ar:
        return 'Limiter معطّل في التصدير الافتراضي · $blockingCount عوائق';
    }
  }

  String bundleBlockingCountValue(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '$count 项';
      case StudioUiLocale.en:
        return '$count gates';
      case StudioUiLocale.ja:
        return '$count 件';
      case StudioUiLocale.es:
        return '$count bloqueos';
      case StudioUiLocale.ar:
        return '$count بوابات';
    }
  }

  String bundleFilterAllLabel(int n) => '$bundleFilterAll ($n)';
  String bundleFilterPassedLabel(int n) => '$bundleFilterPassed ($n)';
  String bundleFilterPendingLabel(int n) => '$bundleFilterPending ($n)';

  static const _zhHans = AudioDiagnosticsDockStrings._(
    locale: StudioUiLocale.zhHans,
    dockTitle: '音频 I-023 / V-024 诊断与证据门禁（6 项）',
    dockHonestySubtitle: 'I-023 未关闭 · 默认导出未启用 Limiter · 仅限云端 Linux 本机验证',
    dockStatusUncollected: '状态：未采集样本',
    dockStatusAllSixCollected: '状态：6/6 已采集（门禁未翻转）',
    dockStatusCombined: '状态：I-023 / V-024 联合采集',
    dockStatusI023Only: '状态：仅 I-023 采集',
    dockStatusV024Only: '状态：仅 V-024 采集',
    dockFilterAllPrefix: '全部',
    dockCollapseJson: '收起 JSON 摘要',
    dockViewJson: '查看 JSON 摘要',
    dockCopyJson: '复制 JSON 摘要',
    dockResetLive: '清空实时采样',
    dockCopiedJsonNotice: '已复制确定性 JSON 证据摘要（含 I-023 / V-024 永久诚实锁）',
    dockEmptyAll: '未采集本机音频诊断样本（I-023 仍未关闭，V-024 官方门禁未翻转，不伪造通过样例）。',
    dockEmptyFilter: '当前筛选分区尚未采集本机诊断样本（保持诚实空态，不伪造通过样例）。',
    loudnessStatusError: '状态：测量/归一化报错',
    loudnessStatusUnmeasured: '状态：未测量',
    loudnessStatusMeasured: '状态：已测量（未归一化）',
    loudnessStatusTwoPass: '状态：双遍归一化预览（未接默认导出）',
    loudnessStatusSinglePass: '状态：单遍预览（未接默认导出）',
    loudnessCopySummary: '复制响度摘要',
    loudnessCopiedNotice: '已复制响度审计摘要',
    bundleTitle: 'V-024 / I-060 资质证据包只读门禁审计',
    bundleSubtitle: 'studio.audio.v024QualificationBundle.v1 · 只读聚合（绝不修改 LimiterExportAdmission）',
    bundleFailClosedBadge: 'Fail-Closed 拦截',
    bundleReevaluateButton: '重新评估证据包',
    bundleCopySummaryButton: '复制资格摘要',
    bundleCopiedBadge: '已复制资格摘要',
    bundleHonestyBannerTitle: '诚实口径硬锁（不可关闭 · 仅云端 Linux CPU 证据聚合，绝不自动开启官方 Limiter 导出门禁）',
    bundleFailClosedHeader: 'Fail-Closed 拦截：V-024 证据记录校验未通过',
    bundleLinuxFourSlicesLabel: 'Linux CPU 四切片状态',
    bundleFourPassedValue: '4/4 通过（外部真机与评审仍阻断）',
    bundleMissingOrFailedValue: '存在缺失或未通过切片',
    bundleRemainingGatesLabel: '剩余阻断门禁数',
    bundleSlicesDetailHeader: 'Slices 1–4 证据明细（只读）',
    bundleFilterAll: '全部',
    bundleFilterPassed: '已通过',
    bundleFilterPending: '缺失/未通过',
    bundleFilterEmpty: '当前筛选条件下无匹配切片。',
    bundleRemainingGatesHeader: 'remainingBlockingGates（外部与切片阻断门禁）',
  );

  static const _en = AudioDiagnosticsDockStrings._(
    locale: StudioUiLocale.en,
    dockTitle: 'Audio I-023 / V-024 Diagnostics & Evidence Gate (6 Items)',
    dockHonestySubtitle: 'I-023 Open · Default Export Limiter Off · Cloud Linux Local Only',
    dockStatusUncollected: 'Status: No Samples Collected',
    dockStatusAllSixCollected: 'Status: 6/6 Collected (Gate Unflipped)',
    dockStatusCombined: 'Status: I-023 / V-024 Combined Capture',
    dockStatusI023Only: 'Status: I-023 Capture Only',
    dockStatusV024Only: 'Status: V-024 Capture Only',
    dockFilterAllPrefix: 'All',
    dockCollapseJson: 'Collapse JSON Summary',
    dockViewJson: 'View JSON Summary',
    dockCopyJson: 'Copy JSON Summary',
    dockResetLive: 'Clear Live Samples',
    dockCopiedJsonNotice: 'Deterministic JSON Evidence Summary Copied (with I-023 / V-024 Honesty Locks)',
    dockEmptyAll: 'No local audio diagnostic samples collected (I-023 remains open; V-024 official gate unflipped).',
    dockEmptyFilter: 'No local diagnostic samples in current filter (honest empty state).',
    loudnessStatusError: 'Status: Measure / Normalize Error',
    loudnessStatusUnmeasured: 'Status: Unmeasured',
    loudnessStatusMeasured: 'Status: Measured (Not Normalized)',
    loudnessStatusTwoPass: 'Status: Two-Pass Preview (Not Default Export)',
    loudnessStatusSinglePass: 'Status: Single-Pass Preview (Not Default Export)',
    loudnessCopySummary: 'Copy Loudness Summary',
    loudnessCopiedNotice: 'Loudness Audit Summary Copied',
    bundleTitle: 'V-024 / I-060 Qualification Evidence Bundle Audit (Read-Only)',
    bundleSubtitle: 'studio.audio.v024QualificationBundle.v1 · Read-Only Aggregation (Never Mutates LimiterExportAdmission)',
    bundleFailClosedBadge: 'Fail-Closed Blocked',
    bundleReevaluateButton: 'Re-evaluate Bundle',
    bundleCopySummaryButton: 'Copy Qualification Summary',
    bundleCopiedBadge: 'Qualification Summary Copied',
    bundleHonestyBannerTitle: 'Permanent Honesty Locks (Cloud Linux CPU Aggregation Only; Never Flips Official Limiter Gate)',
    bundleFailClosedHeader: 'Fail-Closed: V-024 Evidence Record Validation Failed',
    bundleLinuxFourSlicesLabel: 'Linux CPU 4-Slice Status',
    bundleFourPassedValue: '4/4 Passed (External Hardware & Review Still Blocking)',
    bundleMissingOrFailedValue: 'Missing or Failed Slices Detected',
    bundleRemainingGatesLabel: 'Remaining Blocking Gates',
    bundleSlicesDetailHeader: 'Slices 1–4 Evidence Details (Read-Only)',
    bundleFilterAll: 'All',
    bundleFilterPassed: 'Passed',
    bundleFilterPending: 'Missing / Failed',
    bundleFilterEmpty: 'No matching slices for current filter.',
    bundleRemainingGatesHeader: 'remainingBlockingGates (External & Slice Blocking Gates)',
  );

  static const _ja = AudioDiagnosticsDockStrings._(
    locale: StudioUiLocale.ja,
    dockTitle: '音声 I-023 / V-024 診断と証跡ゲート（6 項目）',
    dockHonestySubtitle: 'I-023 未完了 · 既定出力 Limiter 無効 · クラウド Linux ローカル限定',
    dockStatusUncollected: '状態：未収集',
    dockStatusAllSixCollected: '状態：6/6 収集済（ゲート未切替）',
    dockStatusCombined: '状態：I-023 / V-024 合同収集',
    dockStatusI023Only: '状態：I-023 のみ収集',
    dockStatusV024Only: '状態：V-024 のみ収集',
    dockFilterAllPrefix: 'すべて',
    dockCollapseJson: 'JSON サマリーを閉じる',
    dockViewJson: 'JSON サマリーを表示',
    dockCopyJson: 'JSON サマリーをコピー',
    dockResetLive: 'ライブサンプルを消去',
    dockCopiedJsonNotice: '確定 JSON 証跡サマリーをコピー済（誠実ロック付）',
    dockEmptyAll: 'ローカル音声診断サンプルは未収集です（I-023 未完了、V-024 公式ゲート未切替）。',
    dockEmptyFilter: '現在のフィルタ区分にサンプルがありません。',
    loudnessStatusError: '状態：計測/正規化エラー',
    loudnessStatusUnmeasured: '状態：未計測',
    loudnessStatusMeasured: '状態：計測済（未正規化）',
    loudnessStatusTwoPass: '状態：2パスプレビュー（既定出力未接続）',
    loudnessStatusSinglePass: '状態：1パスプレビュー（既定出力未接続）',
    loudnessCopySummary: 'ラウドネスサマリーをコピー',
    loudnessCopiedNotice: 'ラウドネス監査サマリーをコピー済',
    bundleTitle: 'V-024 / I-060 資格証跡バンドル 読取専用ゲート監査',
    bundleSubtitle: 'studio.audio.v024QualificationBundle.v1 · 読取専用集約',
    bundleFailClosedBadge: 'Fail-Closed 遮断',
    bundleReevaluateButton: 'バンドルを再評価',
    bundleCopySummaryButton: '資格サマリーをコピー',
    bundleCopiedBadge: '資格サマリーをコピー済',
    bundleHonestyBannerTitle: '固定誠実ロック（クラウド Linux CPU 集約限定・公式 Limiter ゲート自動有効化なし）',
    bundleFailClosedHeader: 'Fail-Closed 遮断：V-024 証跡レコード検証失敗',
    bundleLinuxFourSlicesLabel: 'Linux CPU 4スライス状態',
    bundleFourPassedValue: '4/4 通過（外部実機・レビュー未通過）',
    bundleMissingOrFailedValue: '欠損または未通過スライスあり',
    bundleRemainingGatesLabel: '残存ブロックゲート数',
    bundleSlicesDetailHeader: 'Slices 1–4 証跡明細（読取専用）',
    bundleFilterAll: 'すべて',
    bundleFilterPassed: '通過済',
    bundleFilterPending: '欠損/未通過',
    bundleFilterEmpty: '現在のフィルタに一致するスライスはありません。',
    bundleRemainingGatesHeader: 'remainingBlockingGates（外部・スライスブロックゲート）',
  );

  static const _es = AudioDiagnosticsDockStrings._(
    locale: StudioUiLocale.es,
    dockTitle: 'Diagnóstico de audio I-023 / V-024 y puerta de evidencia (6 elementos)',
    dockHonestySubtitle: 'I-023 abierto · Exportación sin Limiter · Solo Linux local',
    dockStatusUncollected: 'Estado: Sin muestras',
    dockStatusAllSixCollected: 'Estado: 6/6 recopilados (puerta sin cambiar)',
    dockStatusCombined: 'Estado: Captura combinada I-023 / V-024',
    dockStatusI023Only: 'Estado: Solo captura I-023',
    dockStatusV024Only: 'Estado: Solo captura V-024',
    dockFilterAllPrefix: 'Todos',
    dockCollapseJson: 'Ocultar resumen JSON',
    dockViewJson: 'Ver resumen JSON',
    dockCopyJson: 'Copiar resumen JSON',
    dockResetLive: 'Limpiar muestras',
    dockCopiedJsonNotice: 'Resumen JSON determinista copiado (con bloqueos de honestidad)',
    dockEmptyAll: 'Sin muestras locales de diagnóstico (I-023 sigue abierto; puerta V-024 sin cambiar).',
    dockEmptyFilter: 'Sin muestras locales en el filtro actual.',
    loudnessStatusError: 'Estado: Error de medición / normalización',
    loudnessStatusUnmeasured: 'Estado: Sin medir',
    loudnessStatusMeasured: 'Estado: Medido (sin normalizar)',
    loudnessStatusTwoPass: 'Estado: Vista previa 2 pasos (no en exportación)',
    loudnessStatusSinglePass: 'Estado: Vista previa 1 paso (no en exportación)',
    loudnessCopySummary: 'Copiar resumen de sonoridad',
    loudnessCopiedNotice: 'Resumen de auditoría de sonoridad copiado',
    bundleTitle: 'Auditoría solo lectura del paquete de evidencia V-024 / I-060',
    bundleSubtitle: 'studio.audio.v024QualificationBundle.v1 · Agregación solo lectura',
    bundleFailClosedBadge: 'Bloqueo Fail-Closed',
    bundleReevaluateButton: 'Reevaluar paquete',
    bundleCopySummaryButton: 'Copiar resumen de calificación',
    bundleCopiedBadge: 'Resumen de calificación copiado',
    bundleHonestyBannerTitle: 'Bloqueos permanentes de honestidad (solo agregación CPU Linux; nunca activa Limiter oficial)',
    bundleFailClosedHeader: 'Fail-Closed: Falló la validación del registro V-024',
    bundleLinuxFourSlicesLabel: 'Estado de 4 cortes Linux CPU',
    bundleFourPassedValue: '4/4 aprobados (hardware externo y revisión siguen bloqueando)',
    bundleMissingOrFailedValue: 'Cortes faltantes o fallidos',
    bundleRemainingGatesLabel: 'Puertas bloqueantes restantes',
    bundleSlicesDetailHeader: 'Detalle de evidencia Slices 1–4 (solo lectura)',
    bundleFilterAll: 'Todos',
    bundleFilterPassed: 'Aprobados',
    bundleFilterPending: 'Faltantes / fallidos',
    bundleFilterEmpty: 'No hay cortes que coincidan con el filtro actual.',
    bundleRemainingGatesHeader: 'remainingBlockingGates (puertas externas y de cortes)',
  );

  static const _ar = AudioDiagnosticsDockStrings._(
    locale: StudioUiLocale.ar,
    dockTitle: 'تشخيص الصوت I-023 / V-024 وبوابة الأدلة (6 عناصر)',
    dockHonestySubtitle: 'I-023 مفتوح · التصدير الافتراضي بدون Limiter · محلي Linux فقط',
    dockStatusUncollected: 'الحالة: لم تُجمع عينات',
    dockStatusAllSixCollected: 'الحالة: تم جمع 6/6 (البوابة غير مفعّلة)',
    dockStatusCombined: 'الحالة: جمع مشترك I-023 / V-024',
    dockStatusI023Only: 'الحالة: جمع I-023 فقط',
    dockStatusV024Only: 'الحالة: جمع V-024 فقط',
    dockFilterAllPrefix: 'الكل',
    dockCollapseJson: 'طي ملخص JSON',
    dockViewJson: 'عرض ملخص JSON',
    dockCopyJson: 'نسخ ملخص JSON',
    dockResetLive: 'مسح العينات الحية',
    dockCopiedJsonNotice: 'تم نسخ ملخص أدلة JSON الحتمي (مع أقفال الصدق)',
    dockEmptyAll: 'لم تُجمع عينات تشخيص محلية بعد (I-023 ما زال مفتوحاً وبوابة V-024 غير مفعّلة).',
    dockEmptyFilter: 'لا توجد عينات تشخيص في التصفية الحالية.',
    loudnessStatusError: 'الحالة: خطأ في القياس أو التطبيع',
    loudnessStatusUnmeasured: 'الحالة: غير مقاس',
    loudnessStatusMeasured: 'الحالة: مقاس (دون تطبيع)',
    loudnessStatusTwoPass: 'الحالة: معاينة بمرورين (ليست في التصدير الافتراضي)',
    loudnessStatusSinglePass: 'الحالة: معاينة بمرور واحد (ليست في التصدير الافتراضي)',
    loudnessCopySummary: 'نسخ ملخص الجهارة',
    loudnessCopiedNotice: 'تم نسخ ملخص تدقيق الجهارة',
    bundleTitle: 'تدقيق حزمة أدلة التأهيل V-024 / I-060 (للقراءة فقط)',
    bundleSubtitle: 'studio.audio.v024QualificationBundle.v1 · تجميع للقراءة فقط',
    bundleFailClosedBadge: 'حجب Fail-Closed',
    bundleReevaluateButton: 'إعادة تقييم الحزمة',
    bundleCopySummaryButton: 'نسخ ملخص التأهيل',
    bundleCopiedBadge: 'تم نسخ ملخص التأهيل',
    bundleHonestyBannerTitle: 'أقفال الصدق الدائمة (تجميع CPU Linux محلي فقط؛ لا يفعّل بوابة Limiter الرسمية)',
    bundleFailClosedHeader: 'حجب Fail-Closed: فشل التحقق من سجل أدلة V-024',
    bundleLinuxFourSlicesLabel: 'حالة الشرائح الأربع على Linux CPU',
    bundleFourPassedValue: '4/4 ناجحة (الأجهزة الحقيقية والمراجعة ما زالت تحجب)',
    bundleMissingOrFailedValue: 'توجد شرائح مفقودة أو فاشلة',
    bundleRemainingGatesLabel: 'البوابات الحاجبة المتبقية',
    bundleSlicesDetailHeader: 'تفاصيل أدلة Slices 1–4 (للقراءة فقط)',
    bundleFilterAll: 'الكل',
    bundleFilterPassed: 'ناجح',
    bundleFilterPending: 'مفقود / فاشل',
    bundleFilterEmpty: 'لا توجد شرائح مطابقة للتصفية الحالية.',
    bundleRemainingGatesHeader: 'remainingBlockingGates (البوابات الحاجبة الخارجية وللشرائح)',
  );
}
