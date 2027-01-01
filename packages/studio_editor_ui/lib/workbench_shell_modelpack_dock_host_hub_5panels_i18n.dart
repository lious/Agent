/// Slice M68: 5-locale (zh-CN / en / ja / es / ar+RTL) localized strings for:
/// 1. `desktop_workbench_shell.dart`
/// 2. `model_pack_manager.dart`
/// 3. `cross_device_dispatch_diagnostics_dock.dart`
/// 4. `shell_panel_host.dart`
/// 5. `creation_hub.dart`
///
/// Pure Flutter/Dart, Web-safe (no `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`,
/// no `package:flutter/material.dart`, no runtime type stringification).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

/// Resolves the active locale from [WorkbenchLocaleScope], defaulting to
/// [StudioUiLocale.zhHans] when no scope is mounted so legacy callers remain
/// 100% backward-compatible.
StudioUiLocale m68LocaleOf(BuildContext context) {
  return WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
}

String _pick(
  StudioUiLocale locale, {
  required String zh,
  required String en,
  required String ja,
  required String es,
  required String ar,
}) {
  return switch (locale) {
    StudioUiLocale.zhHans => zh,
    StudioUiLocale.en => en,
    StudioUiLocale.ja => ja,
    StudioUiLocale.es => es,
    StudioUiLocale.ar => ar,
  };
}

// ---------------------------------------------------------------------------
// 1. desktop_workbench_shell.dart & creation_hub.dart
// ---------------------------------------------------------------------------

/// Stable legacy inspector tab routing keys used by
/// `ProfessionalWorkbenchController.selectInspector(...)` and
/// `workbenchInspectorTabLabel(context, key)`.
const String m68InspectorTabBasic = '基础';
const String m68InspectorTabMotion = '动效';
const String m68InspectorTabColor = '调色';
const String m68InspectorTabMix = '混音';
const String m68InspectorTabDynamicCaptions = '动态字幕';
const String m68InspectorTabBrand = '品牌';

const List<String> m68InspectorDrawerTabs = <String>[
  m68InspectorTabBasic,
  m68InspectorTabMotion,
  m68InspectorTabColor,
  m68InspectorTabMix,
  m68InspectorTabDynamicCaptions,
  m68InspectorTabBrand,
];

String m68AppearanceThemeLabel(StudioUiLocale locale) => _pick(
  locale,
  zh: '外观主题',
  en: 'Appearance & theme',
  ja: '外観とテーマ',
  es: 'Apariencia y tema',
  ar: 'المظهر والسمة',
);

String m68NewAssetLabel(StudioUiLocale locale) => _pick(
  locale,
  zh: '新素材',
  en: 'New asset',
  ja: '新規素材',
  es: 'Nuevo recurso',
  ar: 'وسائط جديدة',
);

// ---------------------------------------------------------------------------
// 2. model_pack_manager.dart
// ---------------------------------------------------------------------------

const String m68OfficialV017RemainingAcceptanceZh =
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。';

String m68ModelPackStatusError(StudioUiLocale locale, String errCode) => _pick(
  locale,
  zh: '异常 · $errCode',
  en: 'Error · $errCode',
  ja: 'エラー・$errCode',
  es: 'Error · $errCode',
  ar: 'خطأ · $errCode',
);

String m68ModelPackStatusTransferring(StudioUiLocale locale) => _pick(
  locale,
  zh: '传输中 · 本地模型包',
  en: 'Transferring · Local model pack',
  ja: '転送中・ローカルモデルパック',
  es: 'Transfiriendo · Paquete local',
  ar: 'جارٍ النقل · حزمة نموذج محلية',
);

String m68ModelPackStatusReady(
  StudioUiLocale locale,
  int readyCount,
  int totalCount,
) => _pick(
  locale,
  zh: '已就绪 · $readyCount/$totalCount',
  en: 'Ready · $readyCount/$totalCount',
  ja: '準備完了・$readyCount/$totalCount',
  es: 'Listo · $readyCount/$totalCount',
  ar: 'جاهز · $readyCount/$totalCount',
);

String m68ModelPackStatusNotInstalled(StudioUiLocale locale) => _pick(
  locale,
  zh: '未安装 · 手动剪辑可用',
  en: 'Not installed · Manual editing available',
  ja: '未インストール・手動編集可',
  es: 'No instalado · Edición manual disponible',
  ar: 'غير مثبت · التحرير اليدوي متاح',
);

String m68ModelPackCopySummaryLabel(StudioUiLocale locale) => _pick(
  locale,
  zh: '复制目录摘要',
  en: 'Copy catalog summary',
  ja: 'カタログ概要をコピー',
  es: 'Copiar resumen del catálogo',
  ar: 'نسخ ملخص الدليل',
);

String m68ModelPackCopiedNotice(StudioUiLocale locale) => _pick(
  locale,
  zh: '已复制确定性目录摘要',
  en: 'Deterministic catalog summary copied',
  ja: '決定論的カタログ概要をコピーしました',
  es: 'Resumen determinista del catálogo copiado',
  ar: 'تم نسخ ملخص الدليل الحتمي',
);

// ---------------------------------------------------------------------------
// 3. cross_device_dispatch_diagnostics_dock.dart
// ---------------------------------------------------------------------------

const List<String> m68DispatchDockHonestyLocksZh = <String>[
  '直接 RTC 不可用（托管网络策略）',
  '仅限云端 Linux 本机验证',
  '未完成六端真机验收',
];

// ---------------------------------------------------------------------------
// 4. shell_panel_host.dart
// ---------------------------------------------------------------------------

String m68ShellPanelHostX2Title(StudioUiLocale locale) => _pick(
  locale,
  zh: '同会话跨端算力与工程打包交接（X2）',
  en: 'In-session cross-device compute & project handoff (X2)',
  ja: '同一セッション クロスデバイス演算・プロジェクト引き継ぎ（X2）',
  es: 'Cómputo multidispositivo en sesión y entrega de proyecto (X2)',
  ar: 'الحوسبة عبر الأجهزة وتسليم المشروع داخل الجلسة (X2)',
);

String m68ModelPackPanelTitleOf(BuildContext context) {
  final scope = WorkbenchLocaleScope.maybeOf(context);
  if (scope == null) {
    return 'Model packs and AI capability readiness';
  }
  return _pick(
    scope.locale,
    zh: '模型包与本地 AI 能力就绪',
    en: 'Model packs and AI capability readiness',
    ja: 'モデルパックとローカル AI 準備状況',
    es: 'Paquetes de modelos y preparación de IA local',
    ar: 'حزم النماذج وجاهزية قدرات الذكاء الاصطناعي المحلي',
  );
}
