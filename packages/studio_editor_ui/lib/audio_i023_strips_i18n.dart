/// Pure Dart Web-safe 5-locale (`zh-CN`/`en`/`ja`/`es`/`ar`) catalog for
/// all 4 I-023 audio diagnostic strips (Slice A44).
///
/// Reuses `WorkbenchLocaleScope.maybeOf(context)` without touching any shared
/// barrel file. Preserves default `zh-CN` legacy copy, static
/// `permanentHonestyLocks`, and deterministic clipboard summaries verbatim.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

class AudioI023StripsStrings {
  const AudioI023StripsStrings._({
    required this.locale,
    // Closure Gate Strip
    required this.gateTitle,
    required this.gateCopiedNotice,
    required this.gateCopyBtn,
    required this.gateRecheckBtn,
    required this.gateFailClosedBadge,
    required this.gateFailClosedHeader,
    required this.gateHonestyPrefix,
    required this.gateHonestySuffix,
    required this.gateFilterExternal,
    required this.gateFilterLocal,
    required this.gateFilterEmpty,
    // Multi-Run Soak Strip
    required this.soakTitle,
    required this.soakFailClosedBadge,
    required this.soakPassedBadge,
    required this.soakFailedBadge,
    required this.soakHonestyTitle,
    required this.soakRerunBtn,
    required this.soakCopyBtn,
    required this.soakCopiedNotice,
    required this.soakFailClosedHeader,
    required this.soakMetricGate,
    required this.soakMetricProgress,
    required this.soakMetricPassed,
    required this.soakMetricFailed,
    required this.soakMetricIntermittency,
    required this.soakBlockingReasonsTitle,
    required this.soakPhaseSummaryTitle,
    required this.soakFilterEmpty,
    // Soak Trend Strip
    required this.trendTitle,
    required this.trendRecheckBtn,
    required this.trendCopyBtn,
    required this.trendCopiedNotice,
    required this.trendHonestyPrefix,
    required this.trendFailClosedHeader,
    required this.trendPhaseDeltaTitle,
    required this.trendFilterEmpty,
    // Underrun Phase Strip
    required this.phaseTitle,
    required this.phaseReevaluateBtn,
    required this.phaseCopyBtn,
    required this.phaseCopiedNotice,
    required this.phaseFilterEmpty,
  });

  final StudioUiLocale locale;

  final String gateTitle;
  final String gateCopiedNotice;
  final String gateCopyBtn;
  final String gateRecheckBtn;
  final String gateFailClosedBadge;
  final String gateFailClosedHeader;
  final String gateHonestyPrefix;
  final String gateHonestySuffix;
  final String gateFilterExternal;
  final String gateFilterLocal;
  final String gateFilterEmpty;

  final String soakTitle;
  final String soakFailClosedBadge;
  final String soakPassedBadge;
  final String soakFailedBadge;
  final String soakHonestyTitle;
  final String soakRerunBtn;
  final String soakCopyBtn;
  final String soakCopiedNotice;
  final String soakFailClosedHeader;
  final String soakMetricGate;
  final String soakMetricProgress;
  final String soakMetricPassed;
  final String soakMetricFailed;
  final String soakMetricIntermittency;
  final String soakBlockingReasonsTitle;
  final String soakPhaseSummaryTitle;
  final String soakFilterEmpty;

  final String trendTitle;
  final String trendRecheckBtn;
  final String trendCopyBtn;
  final String trendCopiedNotice;
  final String trendHonestyPrefix;
  final String trendFailClosedHeader;
  final String trendPhaseDeltaTitle;
  final String trendFilterEmpty;

  final String phaseTitle;
  final String phaseReevaluateBtn;
  final String phaseCopyBtn;
  final String phaseCopiedNotice;
  final String phaseFilterEmpty;

  static AudioI023StripsStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return forLocale(store?.locale ?? StudioUiLocale.zhHans);
  }

  static AudioI023StripsStrings forLocale(StudioUiLocale locale) {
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

  // ---- Closure Gate Strip dynamic formatters ----
  String gateBlockingBadge(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return 'I-023 不可关闭 · 阻断 $count 项';
      case StudioUiLocale.en:
        return 'I-023 Not Closable · $count blocking';
      case StudioUiLocale.ja:
        return 'I-023 クローズ不可 · ブロッカー $count 件';
      case StudioUiLocale.es:
        return 'I-023 no cerrable · $count bloqueos';
      case StudioUiLocale.ar:
        return 'I-023 غير قابل للإغلاق · $count عوائق';
    }
  }

  String gateCandidatePrefix(String label) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '候选版本：$label · ';
      case StudioUiLocale.en:
        return 'Candidate: $label · ';
      case StudioUiLocale.ja:
        return '候補版: $label · ';
      case StudioUiLocale.es:
        return 'Candidato: $label · ';
      case StudioUiLocale.ar:
        return 'الإصدار المرشح: $label · ';
    }
  }

  String gateSoakRunsLine(int passed, int total, int failed, String pct) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return 'Soak 轮次：通过 $passed / 总计 $total （失败 $failed，间歇率 $pct%）';
      case StudioUiLocale.en:
        return 'Soak runs: $passed passed / $total total ($failed failed, intermittency $pct%)';
      case StudioUiLocale.ja:
        return 'Soak 実行: 合格 $passed / 合計 $total（失敗 $failed、間欠率 $pct%）';
      case StudioUiLocale.es:
        return 'Ejecuciones Soak: $passed aprobadas / $total total ($failed fallidas, intermitencia $pct%)';
      case StudioUiLocale.ar:
        return 'جولات Soak: نجح $passed / الإجمالي $total (فشل $failed، التقطع $pct%)';
    }
  }

  String gateRemainingGatesHeader(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '剩余外部与本地阻断门禁（$count 项，禁止跳过）：';
      case StudioUiLocale.en:
        return 'Remaining external & local blocking gates ($count, non-skippable):';
      case StudioUiLocale.ja:
        return '残余の外部・ローカルブロッカーゲート（$count 件、スキップ不可）：';
      case StudioUiLocale.es:
        return 'Puertas de bloqueo externas y locales restantes ($count, obligatorias):';
      case StudioUiLocale.ar:
        return 'بوابات الحظر الخارجية والمحلية المتبقية ($count، غير قابلة للتخطي):';
    }
  }

  String gateFilterAll(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '全部 ($count)';
      case StudioUiLocale.en:
        return 'All ($count)';
      case StudioUiLocale.ja:
        return 'すべて ($count)';
      case StudioUiLocale.es:
        return 'Todas ($count)';
      case StudioUiLocale.ar:
        return 'الكل ($count)';
    }
  }

  // ---- Multi-Run Soak Strip dynamic formatters ----
  String soakPhaseLabel(I023PulseLifecyclePhase phase) {
    if (locale == StudioUiLocale.zhHans) {
      switch (phase) {
        case I023PulseLifecyclePhase.startup:
          return 'startup（启动）';
        case I023PulseLifecyclePhase.resume:
          return 'resume（恢复）';
        case I023PulseLifecyclePhase.seek:
          return 'seek（定位）';
        case I023PulseLifecyclePhase.deviceRebind:
          return 'deviceRebind（设备重绑）';
        case I023PulseLifecyclePhase.steadyState:
          return 'steadyState（稳态）';
      }
    }
    return phase.name;
  }

  String soakFilterAll(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '全部阶段 ($count)';
      case StudioUiLocale.en:
        return 'All phases ($count)';
      case StudioUiLocale.ja:
        return '全フェーズ ($count)';
      case StudioUiLocale.es:
        return 'Todas las fases ($count)';
      case StudioUiLocale.ar:
        return 'كل المراحل ($count)';
    }
  }

  String soakFilterIssues(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅告警阶段 ($count)';
      case StudioUiLocale.en:
        return 'Issues only ($count)';
      case StudioUiLocale.ja:
        return '警告のみ ($count)';
      case StudioUiLocale.es:
        return 'Solo alertas ($count)';
      case StudioUiLocale.ar:
        return 'التنبيهات فقط ($count)';
    }
  }

  String soakFilterClean(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅无欠载 ($count)';
      case StudioUiLocale.en:
        return 'Clean only ($count)';
      case StudioUiLocale.ja:
        return '欠載なしのみ ($count)';
      case StudioUiLocale.es:
        return 'Solo limpias ($count)';
      case StudioUiLocale.ar:
        return 'السليمة فقط ($count)';
    }
  }

  String soakPhaseMetricsLine(
    int affectedRuns,
    int totalUnderruns,
    int maxSingleRun,
  ) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '受影响轮次: $affectedRuns · 总欠载: $totalUnderruns · 单轮峰值: $maxSingleRun';
      case StudioUiLocale.en:
        return 'Affected runs: $affectedRuns · Total underruns: $totalUnderruns · Single-run peak: $maxSingleRun';
      case StudioUiLocale.ja:
        return '影響実行: $affectedRuns · 総欠載: $totalUnderruns · 単回ピーク: $maxSingleRun';
      case StudioUiLocale.es:
        return 'Ejecuciones afectadas: $affectedRuns · Underruns totales: $totalUnderruns · Pico por ejecución: $maxSingleRun';
      case StudioUiLocale.ar:
        return 'الجولات المتأثرة: $affectedRuns · إجمالي النقص: $totalUnderruns · ذروة الجولة: $maxSingleRun';
    }
  }

  // ---- Soak Trend Strip dynamic formatters ----
  String trendRunComparisonLine(
    String baseLabel,
    int baseRuns,
    String basePct,
    String candLabel,
    int candRuns,
    String candPct,
  ) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '$baseLabel ($baseRuns runs, 间歇率 $basePct%) → $candLabel ($candRuns runs, 间歇率 $candPct%)';
      case StudioUiLocale.en:
        return '$baseLabel ($baseRuns runs, intermittency $basePct%) → $candLabel ($candRuns runs, intermittency $candPct%)';
      case StudioUiLocale.ja:
        return '$baseLabel ($baseRuns runs, 間欠率 $basePct%) → $candLabel ($candRuns runs, 間欠率 $candPct%)';
      case StudioUiLocale.es:
        return '$baseLabel ($baseRuns runs, intermitencia $basePct%) → $candLabel ($candRuns runs, intermitencia $candPct%)';
      case StudioUiLocale.ar:
        return '$baseLabel ($baseRuns runs, التقطع $basePct%) → $candLabel ($candRuns runs, التقطع $candPct%)';
    }
  }

  String trendRegressedLine(String phases) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '退化阶段（不可被总和掩盖）：$phases';
      case StudioUiLocale.en:
        return 'Regressed phases (cannot be masked by totals): $phases';
      case StudioUiLocale.ja:
        return '劣化フェーズ（合計で隠蔽不可）：$phases';
      case StudioUiLocale.es:
        return 'Fases degradadas (no ocultables por totales): $phases';
      case StudioUiLocale.ar:
        return 'المراحل المتدهورة (لا يمكن إخفاؤها بالمجموع): $phases';
    }
  }

  String trendImprovedLine(String phases) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '改善阶段：$phases';
      case StudioUiLocale.en:
        return 'Improved phases: $phases';
      case StudioUiLocale.ja:
        return '改善フェーズ：$phases';
      case StudioUiLocale.es:
        return 'Fases mejoradas: $phases';
      case StudioUiLocale.ar:
        return 'المراحل المحسّنة: $phases';
    }
  }

  String trendBlockingLine(String reasons) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '阻断原因：$reasons';
      case StudioUiLocale.en:
        return 'Blocking reasons: $reasons';
      case StudioUiLocale.ja:
        return 'ブロック理由：$reasons';
      case StudioUiLocale.es:
        return 'Motivos de bloqueo: $reasons';
      case StudioUiLocale.ar:
        return 'أسباب الحظر: $reasons';
    }
  }

  String trendFilterAll(int count) => soakFilterAll(count);

  String trendFilterRegressed(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅退化 ($count)';
      case StudioUiLocale.en:
        return 'Regressed ($count)';
      case StudioUiLocale.ja:
        return '劣化のみ ($count)';
      case StudioUiLocale.es:
        return 'Degradadas ($count)';
      case StudioUiLocale.ar:
        return 'المتدهورة فقط ($count)';
    }
  }

  String trendFilterImproved(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅改善 ($count)';
      case StudioUiLocale.en:
        return 'Improved ($count)';
      case StudioUiLocale.ja:
        return '改善のみ ($count)';
      case StudioUiLocale.es:
        return 'Mejoradas ($count)';
      case StudioUiLocale.ar:
        return 'المحسّنة فقط ($count)';
    }
  }

  String trendFilterUnchanged(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅持平 ($count)';
      case StudioUiLocale.en:
        return 'Unchanged ($count)';
      case StudioUiLocale.ja:
        return '変化なし ($count)';
      case StudioUiLocale.es:
        return 'Sin cambios ($count)';
      case StudioUiLocale.ar:
        return 'دون تغيير ($count)';
    }
  }

  String trendDeltaLine(
    int baseAff,
    int candAff,
    int baseTotal,
    int candTotal,
    int basePeak,
    int candPeak,
  ) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '受影响轮次 $baseAff→$candAff · 总 underrun $baseTotal→$candTotal · 单轮峰值 $basePeak→$candPeak';
      case StudioUiLocale.en:
        return 'Affected runs $baseAff→$candAff · Total underruns $baseTotal→$candTotal · Single-run peak $basePeak→$candPeak';
      case StudioUiLocale.ja:
        return '影響実行 $baseAff→$candAff · 総 underrun $baseTotal→$candTotal · 単回ピーク $basePeak→$candPeak';
      case StudioUiLocale.es:
        return 'Ejecuciones $baseAff→$candAff · Underruns totales $baseTotal→$candTotal · Pico $basePeak→$candPeak';
      case StudioUiLocale.ar:
        return 'الجولات المتأثرة $baseAff→$candAff · إجمالي النقص $baseTotal→$candTotal · ذروة الجولة $basePeak→$candPeak';
    }
  }

  // ---- Underrun Phase Strip dynamic formatters ----
  String phaseLabel(I023PulseLifecyclePhase phase) {
    if (locale == StudioUiLocale.zhHans) {
      switch (phase) {
        case I023PulseLifecyclePhase.startup:
          return 'startup · 启动';
        case I023PulseLifecyclePhase.resume:
          return 'resume · 恢复';
        case I023PulseLifecyclePhase.seek:
          return 'seek · 跳转';
        case I023PulseLifecyclePhase.deviceRebind:
          return 'deviceRebind · 设备重绑';
        case I023PulseLifecyclePhase.steadyState:
          return 'steadyState · 稳态';
      }
    }
    return phase.name;
  }

  String phaseRejectionArg(String detail) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '样本校验已拒绝：$detail';
      case StudioUiLocale.en:
        return 'Sample validation rejected: $detail';
      case StudioUiLocale.ja:
        return 'サンプル検証が拒否されました：$detail';
      case StudioUiLocale.es:
        return 'Validación de muestras rechazada: $detail';
      case StudioUiLocale.ar:
        return 'تم رفض التحقق من العينات: $detail';
    }
  }

  String phaseRejectionState(String detail) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '样本状态已拒绝：$detail';
      case StudioUiLocale.en:
        return 'Sample state rejected: $detail';
      case StudioUiLocale.ja:
        return 'サンプル状態が拒否されました：$detail';
      case StudioUiLocale.es:
        return 'Estado de muestras rechazado: $detail';
      case StudioUiLocale.ar:
        return 'تم رفض حالة العينات: $detail';
    }
  }

  String phaseStatusBadge(bool passed, int totalSamples, int totalNewUnderruns) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return passed
            ? '样本评估通过（共 $totalSamples 条，新增 underrun $totalNewUnderruns）'
            : '检测到未恢复卡顿或超窗（新增 underrun $totalNewUnderruns）';
      case StudioUiLocale.en:
        return passed
            ? 'Samples passed ($totalSamples samples, new underruns $totalNewUnderruns)'
            : 'Unrecovered stall or window breach (new underruns $totalNewUnderruns)';
      case StudioUiLocale.ja:
        return passed
            ? 'サンプル評価合格（計 $totalSamples 件、新規 underrun $totalNewUnderruns）'
            : '未回復ストールまたは上限超過を検出（新規 underrun $totalNewUnderruns）';
      case StudioUiLocale.es:
        return passed
            ? 'Muestras aprobadas ($totalSamples muestras, nuevos underruns $totalNewUnderruns)'
            : 'Bloqueo no recuperado o fuera de ventana (nuevos underruns $totalNewUnderruns)';
      case StudioUiLocale.ar:
        return passed
            ? 'نجح تقييم العينات ($totalSamples عينات، نقص جديد $totalNewUnderruns)'
            : 'تم رصد توقف غير مستعاد أو تجاوز النافذة (نقص جديد $totalNewUnderruns)';
    }
  }

  String phaseFilterAll(int count) => soakFilterAll(count);

  String phaseFilterIssues(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅告警 ($count)';
      case StudioUiLocale.en:
        return 'Issues ($count)';
      case StudioUiLocale.ja:
        return '警告 ($count)';
      case StudioUiLocale.es:
        return 'Alertas ($count)';
      case StudioUiLocale.ar:
        return 'تنبيهات ($count)';
    }
  }

  String phaseFilterClean(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '仅洁净 ($count)';
      case StudioUiLocale.en:
        return 'Clean ($count)';
      case StudioUiLocale.ja:
        return '正常 ($count)';
      case StudioUiLocale.es:
        return 'Limpias ($count)';
      case StudioUiLocale.ar:
        return 'سليمة ($count)';
    }
  }

  String phaseSampleCount(int count) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '样本数：$count';
      case StudioUiLocale.en:
        return 'Samples: $count';
      case StudioUiLocale.ja:
        return 'サンプル数：$count';
      case StudioUiLocale.es:
        return 'Muestras: $count';
      case StudioUiLocale.ar:
        return 'العينات: $count';
    }
  }

  String phaseMaxRecovery(int ms) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '最大恢复：$ms ms';
      case StudioUiLocale.en:
        return 'Max recovery: $ms ms';
      case StudioUiLocale.ja:
        return '最大回復：$ms ms';
      case StudioUiLocale.es:
        return 'Recuperación máx.: $ms ms';
      case StudioUiLocale.ar:
        return 'أقصى استعادة: $ms ms';
    }
  }

  String phaseUnrecoveredStalls(int stalls) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return '未恢复卡顿：$stalls';
      case StudioUiLocale.en:
        return 'Unrecovered stalls: $stalls';
      case StudioUiLocale.ja:
        return '未回復ストール：$stalls';
      case StudioUiLocale.es:
        return 'Bloqueos sin recuperar: $stalls';
      case StudioUiLocale.ar:
        return 'توقفات غير مستعادة: $stalls';
    }
  }

  static const AudioI023StripsStrings _zhHans = AudioI023StripsStrings._(
    locale: StudioUiLocale.zhHans,
    gateTitle: 'I-023 关闭证据门禁与外部签核阻断审计（只读）',
    gateCopiedNotice: '已复制确定性关闭证据摘要',
    gateCopyBtn: '复制证据摘要',
    gateRecheckBtn: '重新校验关闭证据',
    gateFailClosedBadge: 'Fail-Closed 拦截',
    gateFailClosedHeader: 'Fail-Closed 拦截：关闭证据输入未通过完整性校验',
    gateHonestyPrefix: '永久诚实锁：',
    gateHonestySuffix:
        'Linux null-sink 证据包仅用于发布前门槛审计，绝不能代替真实物理音频硬件验收或关闭 I-023。',
    gateFilterExternal: '外部/真机阻断',
    gateFilterLocal: '本地 Soak/趋势阻断',
    gateFilterEmpty: '当前筛选分类下暂无阻断门禁（仍不可关闭 I-023，请检查其他阻断分类）。',
    soakTitle: 'I-023 多轮 PulseAudio 启动/恢复 Underrun Soak 门禁诊断',
    soakFailClosedBadge: 'Fail-Closed 输入阻断',
    soakPassedBadge: '多轮 Soak 门禁通过（仅 Linux 虚拟槽）',
    soakFailedBadge: '多轮 Soak 门禁未通过',
    soakHonestyTitle: '固定只读诚实口径声明（不可关闭）',
    soakRerunBtn: '重新评估多轮 Soak',
    soakCopyBtn: '复制 Soak 证据摘要',
    soakCopiedNotice: '已复制证据摘要',
    soakFailClosedHeader: 'Fail-Closed 评估阻断（ArgumentError）',
    soakMetricGate: '门禁结果',
    soakMetricProgress: '轮次进度',
    soakMetricPassed: '通过轮次',
    soakMetricFailed: '失败轮次',
    soakMetricIntermittency: '间歇失败率',
    soakBlockingReasonsTitle: '失败与反粉饰阻断原因',
    soakPhaseSummaryTitle: '五阶段多轮 Underrun 汇总',
    soakFilterEmpty: '当前筛选条件下无匹配生命周期阶段。',
    trendTitle: 'I-023 多轮 Pulse Soak 趋势对比审计（只读）',
    trendRecheckBtn: '重新对比趋势',
    trendCopyBtn: '复制趋势证据摘要',
    trendCopiedNotice: '已复制趋势摘要',
    trendHonestyPrefix: '不可关闭诚实口径（仅云端 Linux null-sink 趋势对比，绝非真机硬件修复或 I-023 关闭）：',
    trendFailClosedHeader: 'Fail-Closed 拦截：趋势对比输入未通过完整性校验',
    trendPhaseDeltaTitle: '五阶段增量对照（I023PulseLifecyclePhase）',
    trendFilterEmpty: '当前筛选条件下无匹配阶段',
    phaseTitle: '音频 I-023 Underrun 分阶段只读诊断',
    phaseReevaluateBtn: '重新评估分阶段样本',
    phaseCopyBtn: '复制阶段摘要',
    phaseCopiedNotice: '已复制阶段摘要',
    phaseFilterEmpty: '当前筛选条件下暂无匹配的生命周期阶段',
  );

  static const AudioI023StripsStrings _en = AudioI023StripsStrings._(
    locale: StudioUiLocale.en,
    gateTitle: 'I-023 Closure Evidence Gate & External Sign-off Audit (Read-Only)',
    gateCopiedNotice: 'Deterministic closure evidence summary copied',
    gateCopyBtn: 'Copy Evidence Summary',
    gateRecheckBtn: 'Recheck Closure Evidence',
    gateFailClosedBadge: 'Fail-Closed Blocked',
    gateFailClosedHeader:
        'Fail-Closed: Closure evidence input failed integrity validation',
    gateHonestyPrefix: 'Permanent Honesty Locks: ',
    gateHonestySuffix:
        'Linux null-sink evidence bundles are pre-release gate audits only and never replace physical audio hardware sign-off or close I-023.',
    gateFilterExternal: 'External/Hardware Gates',
    gateFilterLocal: 'Local Soak/Trend Gates',
    gateFilterEmpty:
        'No blocking gates in this category (I-023 remains unclosable; check other categories).',
    soakTitle: 'I-023 Multi-Run PulseAudio Startup/Resume Underrun Soak Gate',
    soakFailClosedBadge: 'Fail-Closed Input Blocked',
    soakPassedBadge: 'Multi-Run Soak Gate Passed (Linux Null-Sink Only)',
    soakFailedBadge: 'Multi-Run Soak Gate Failed',
    soakHonestyTitle: 'Permanent Read-Only Honesty Statement (Non-Dismissible)',
    soakRerunBtn: 'Re-evaluate Multi-Run Soak',
    soakCopyBtn: 'Copy Soak Summary',
    soakCopiedNotice: 'Soak summary copied',
    soakFailClosedHeader: 'Fail-Closed Evaluation Blocked (ArgumentError)',
    soakMetricGate: 'Gate Result',
    soakMetricProgress: 'Run Progress',
    soakMetricPassed: 'Passed Runs',
    soakMetricFailed: 'Failed Runs',
    soakMetricIntermittency: 'Intermittency',
    soakBlockingReasonsTitle: 'Failure & Anti-Sugarcoat Blocking Reasons',
    soakPhaseSummaryTitle: '5-Phase Multi-Run Underrun Summary',
    soakFilterEmpty: 'No matching lifecycle phases for this filter.',
    trendTitle: 'I-023 Multi-Run Pulse Soak Trend Comparison Audit (Read-Only)',
    trendRecheckBtn: 'Recompare Trend',
    trendCopyBtn: 'Copy Trend Summary',
    trendCopiedNotice: 'Trend summary copied',
    trendHonestyPrefix:
        'Non-dismissible honesty scope (cloud Linux null-sink trend comparison only, never physical hardware fix or I-023 closure): ',
    trendFailClosedHeader:
        'Fail-Closed: Trend comparison input failed integrity validation',
    trendPhaseDeltaTitle: '5-Phase Delta Comparison (I023PulseLifecyclePhase)',
    trendFilterEmpty: 'No matching phases for this filter',
    phaseTitle: 'Audio I-023 Underrun Lifecycle-Phase Diagnostics (Read-Only)',
    phaseReevaluateBtn: 'Re-evaluate Phase Samples',
    phaseCopyBtn: 'Copy Phase Summary',
    phaseCopiedNotice: 'Phase summary copied',
    phaseFilterEmpty: 'No matching lifecycle phases for this filter',
  );

  static const AudioI023StripsStrings _ja = AudioI023StripsStrings._(
    locale: StudioUiLocale.ja,
    gateTitle: 'I-023 クローズ証跡ゲート・外部承認監査（読み取り専用）',
    gateCopiedNotice: '決定論的クローズ証跡サマリーをコピーしました',
    gateCopyBtn: '証跡サマリーをコピー',
    gateRecheckBtn: 'クローズ証跡を再検証',
    gateFailClosedBadge: 'Fail-Closed 遮断',
    gateFailClosedHeader: 'Fail-Closed：クローズ証跡入力の整合性検証に失敗しました',
    gateHonestyPrefix: '恒久誠実ロック：',
    gateHonestySuffix:
        'Linux null-sink 証跡はリリース前ゲート監査専用であり、物理オーディオ実機検証や I-023 クローズの代替にはなりません。',
    gateFilterExternal: '外部・実機ブロッカー',
    gateFilterLocal: 'ローカル Soak/傾向',
    gateFilterEmpty: 'この分類に該当するブロッカーはありません（I-023 は未クローズのままです）。',
    soakTitle: 'I-023 複数回 PulseAudio 起動/復帰 Underrun Soak 診断',
    soakFailClosedBadge: 'Fail-Closed 入力遮断',
    soakPassedBadge: '複数回 Soak ゲート合格（Linux null-sink 限定）',
    soakFailedBadge: '複数回 Soak ゲート不合格',
    soakHonestyTitle: '恒久読み取り専用誠実宣言（閉じられません）',
    soakRerunBtn: '複数回 Soak を再評価',
    soakCopyBtn: 'Soak サマリーをコピー',
    soakCopiedNotice: '証跡サマリーをコピーしました',
    soakFailClosedHeader: 'Fail-Closed 評価遮断（ArgumentError）',
    soakMetricGate: 'ゲート結果',
    soakMetricProgress: '実行進捗',
    soakMetricPassed: '合格回数',
    soakMetricFailed: '失敗回数',
    soakMetricIntermittency: '間欠失敗率',
    soakBlockingReasonsTitle: '失敗および粉飾防止ブロック理由',
    soakPhaseSummaryTitle: '5 フェーズ複数回 Underrun 集計',
    soakFilterEmpty: '現在のフィルターに一致するフェーズはありません。',
    trendTitle: 'I-023 複数回 Pulse Soak 傾向比較監査（読み取り専用）',
    trendRecheckBtn: '傾向を再比較',
    trendCopyBtn: '傾向サマリーをコピー',
    trendCopiedNotice: '傾向サマリーをコピーしました',
    trendHonestyPrefix:
        '非表示不可の誠実境界（Linux null-sink 傾向比較のみ、実機修復や I-023 クローズではありません）：',
    trendFailClosedHeader: 'Fail-Closed：傾向比較入力の整合性検証に失敗しました',
    trendPhaseDeltaTitle: '5 フェーズ差分比較（I023PulseLifecyclePhase）',
    trendFilterEmpty: '現在のフィルターに一致するフェーズはありません',
    phaseTitle: 'オーディオ I-023 Underrun フェーズ別読み取り専用診断',
    phaseReevaluateBtn: 'フェーズサンプルを再評価',
    phaseCopyBtn: 'フェーズサマリーをコピー',
    phaseCopiedNotice: 'フェーズサマリーをコピーしました',
    phaseFilterEmpty: '現在のフィルターに一致するフェーズはありません',
  );

  static const AudioI023StripsStrings _es = AudioI023StripsStrings._(
    locale: StudioUiLocale.es,
    gateTitle: 'Auditoría de cierre I-023 y bloqueos externos (Solo lectura)',
    gateCopiedNotice: 'Resumen determinista de evidencia copiado',
    gateCopyBtn: 'Copiar resumen',
    gateRecheckBtn: 'Revalidar evidencia',
    gateFailClosedBadge: 'Bloqueo Fail-Closed',
    gateFailClosedHeader:
        'Fail-Closed: La entrada de evidencia no superó la validación',
    gateHonestyPrefix: 'Bloqueos permanentes de honestidad: ',
    gateHonestySuffix:
        'Los paquetes Linux null-sink son solo auditorías previas y nunca sustituyen hardware físico ni cierran I-023.',
    gateFilterExternal: 'Bloqueos externos/hardware',
    gateFilterLocal: 'Bloqueos locales Soak/tendencia',
    gateFilterEmpty:
        'No hay bloqueos en esta categoría (I-023 sigue sin poder cerrarse).',
    soakTitle: 'Diagnóstico Soak multiejecc. PulseAudio I-023',
    soakFailClosedBadge: 'Entrada Fail-Closed bloqueada',
    soakPassedBadge: 'Puerta Soak aprobada (solo Linux null-sink)',
    soakFailedBadge: 'Puerta Soak fallida',
    soakHonestyTitle: 'Declaración permanente de honestidad (solo lectura)',
    soakRerunBtn: 'Reevaluar Soak',
    soakCopyBtn: 'Copiar resumen Soak',
    soakCopiedNotice: 'Resumen copiado',
    soakFailClosedHeader: 'Evaluación Fail-Closed bloqueada (ArgumentError)',
    soakMetricGate: 'Resultado',
    soakMetricProgress: 'Progreso',
    soakMetricPassed: 'Aprobadas',
    soakMetricFailed: 'Fallidas',
    soakMetricIntermittency: 'Intermitencia',
    soakBlockingReasonsTitle: 'Motivos de fallo y bloqueo',
    soakPhaseSummaryTitle: 'Resumen de Underrun en 5 fases',
    soakFilterEmpty: 'No hay fases que coincidan con este filtro.',
    trendTitle: 'Auditoría de tendencia Soak Pulse I-023 (Solo lectura)',
    trendRecheckBtn: 'Recomparar tendencia',
    trendCopyBtn: 'Copiar resumen de tendencia',
    trendCopiedNotice: 'Resumen de tendencia copiado',
    trendHonestyPrefix:
        'Alcance de honestidad permanente (solo tendencia Linux null-sink, nunca reparación física ni cierre I-023): ',
    trendFailClosedHeader:
        'Fail-Closed: La entrada de tendencia no superó la validación',
    trendPhaseDeltaTitle: 'Comparación delta de 5 fases (I023PulseLifecyclePhase)',
    trendFilterEmpty: 'No hay fases que coincidan con este filtro',
    phaseTitle: 'Diagnóstico de fases Underrun I-023 (Solo lectura)',
    phaseReevaluateBtn: 'Reevaluar muestras de fase',
    phaseCopyBtn: 'Copiar resumen de fase',
    phaseCopiedNotice: 'Resumen de fase copiado',
    phaseFilterEmpty: 'No hay fases que coincidan con este filtro',
  );

  static const AudioI023StripsStrings _ar = AudioI023StripsStrings._(
    locale: StudioUiLocale.ar,
    gateTitle: 'تدقيق بوابة أدلة إغلاق I-023 والعوائق الخارجية (للقراءة فقط)',
    gateCopiedNotice: 'تم نسخ ملخص أدلة الإغلاق الحتمي',
    gateCopyBtn: 'نسخ ملخص الأدلة',
    gateRecheckBtn: 'إعادة التحقق من الأدلة',
    gateFailClosedBadge: 'حظر Fail-Closed',
    gateFailClosedHeader: 'حظر Fail-Closed: فشلت مدخلات أدلة الإغلاق في التحقق',
    gateHonestyPrefix: 'أقفال الشفافية الدائمة: ',
    gateHonestySuffix:
        'حزم Linux null-sink للتدقيق المسبق فقط ولا تغني عن العتاد الصوتي الفعلي أو إغلاق I-023.',
    gateFilterExternal: 'عوائق خارجية/عتادية',
    gateFilterLocal: 'عوائق Soak/الاتجاه المحلية',
    gateFilterEmpty:
        'لا توجد عوائق في هذا التصنيف (لا يزال I-023 غير قابل للإغلاق).',
    soakTitle: 'تشخيص بوابة Soak متعددة الجولات لـ PulseAudio I-023',
    soakFailClosedBadge: 'حظر إدخال Fail-Closed',
    soakPassedBadge: 'نجحت بوابة Soak (Linux null-sink فقط)',
    soakFailedBadge: 'فشلت بوابة Soak متعددة الجولات',
    soakHonestyTitle: 'بيان الشفافية الدائم للقراءة فقط (غير قابل للإغلاق)',
    soakRerunBtn: 'إعادة تقييم Soak',
    soakCopyBtn: 'نسخ ملخص Soak',
    soakCopiedNotice: 'تم نسخ ملخص الأدلة',
    soakFailClosedHeader: 'حظر التقييم Fail-Closed (ArgumentError)',
    soakMetricGate: 'نتيجة البوابة',
    soakMetricProgress: 'التقدم',
    soakMetricPassed: 'الجولات الناجحة',
    soakMetricFailed: 'الجولات الفاشلة',
    soakMetricIntermittency: 'معدل التقطع',
    soakBlockingReasonsTitle: 'أسباب الفشل والحظر',
    soakPhaseSummaryTitle: 'ملخص النقص عبر 5 مراحل',
    soakFilterEmpty: 'لا توجد مراحل مطابقة لهذا المرشح.',
    trendTitle: 'تدقيق مقارنة اتجاه Soak لـ Pulse I-023 (للقراءة فقط)',
    trendRecheckBtn: 'إعادة مقارنة الاتجاه',
    trendCopyBtn: 'نسخ ملخص الاتجاه',
    trendCopiedNotice: 'تم نسخ ملخص الاتجاه',
    trendHonestyPrefix:
        'نطاق شفافية دائم (مقارنة اتجاه Linux null-sink فقط، وليس إصلاح عتاد فعلي أو إغلاق I-023): ',
    trendFailClosedHeader: 'حظر Fail-Closed: فشلت مدخلات مقارنة الاتجاه في التحقق',
    trendPhaseDeltaTitle: 'مقارنة فروق 5 مراحل (I023PulseLifecyclePhase)',
    trendFilterEmpty: 'لا توجد مراحل مطابقة لهذا المرشح',
    phaseTitle: 'تشخيص مراحل نقص I-023 الصوتي (للقراءة فقط)',
    phaseReevaluateBtn: 'إعادة تقييم عينات المراحل',
    phaseCopyBtn: 'نسخ ملخص المراحل',
    phaseCopiedNotice: 'تم نسخ ملخص المراحل',
    phaseFilterEmpty: 'لا توجد مراحل مطابقة لهذا المرشح',
  );
}
