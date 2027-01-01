/// Slice A53: Strongly-typed 5-locale + Arabic RTL copy table for
/// `offline_media_relink_panel.dart` and `cross_device_project_handoff_panel.dart`.
/// Pure Flutter Web-safe; Dart Web minify-safe.
library;

import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

enum A53RelinkHandoffJobKind {
  relink,
  replace,
  batchDirectoryRelink,
  adoptUnpackedArchive,
}

final class WorkbenchRelinkHandoffI18n {
  const WorkbenchRelinkHandoffI18n._();

  static StudioUiLocale localeOf(BuildContext context) {
    return WorkbenchLocaleScope.maybeOf(context)?.locale ??
        StudioUiLocale.zhHans;
  }

  static String jobTitle(
    A53RelinkHandoffJobKind kind, {
    StudioUiLocale locale = StudioUiLocale.zhHans,
  }) {
    return switch (locale) {
      StudioUiLocale.zhHans => switch (kind) {
        A53RelinkHandoffJobKind.relink => '重新链接素材',
        A53RelinkHandoffJobKind.replace => '替换素材',
        A53RelinkHandoffJobKind.batchDirectoryRelink => '批量同目录重链',
        A53RelinkHandoffJobKind.adoptUnpackedArchive => '收纳解包归档到工程目录',
      },
      StudioUiLocale.en => switch (kind) {
        A53RelinkHandoffJobKind.relink => 'Relink media',
        A53RelinkHandoffJobKind.replace => 'Replace media',
        A53RelinkHandoffJobKind.batchDirectoryRelink =>
          'Batch relink directory',
        A53RelinkHandoffJobKind.adoptUnpackedArchive =>
          'Adopt unpacked archive into project folder',
      },
      StudioUiLocale.ja => switch (kind) {
        A53RelinkHandoffJobKind.relink => 'メディアを再リンク',
        A53RelinkHandoffJobKind.replace => 'メディアを置換',
        A53RelinkHandoffJobKind.batchDirectoryRelink => '同一フォルダを一括再リンク',
        A53RelinkHandoffJobKind.adoptUnpackedArchive =>
          '展開済みアーカイブをプロジェクトへ取り込み',
      },
      StudioUiLocale.es => switch (kind) {
        A53RelinkHandoffJobKind.relink => 'Revincular medio',
        A53RelinkHandoffJobKind.replace => 'Reemplazar medio',
        A53RelinkHandoffJobKind.batchDirectoryRelink =>
          'Revincular directorio por lotes',
        A53RelinkHandoffJobKind.adoptUnpackedArchive =>
          'Incorporar archivo descomprimido al proyecto',
      },
      StudioUiLocale.ar => switch (kind) {
        A53RelinkHandoffJobKind.relink => 'إعادة ربط الوسائط',
        A53RelinkHandoffJobKind.replace => 'استبدال الوسائط',
        A53RelinkHandoffJobKind.batchDirectoryRelink =>
          'إعادة ربط المجلد دفعة واحدة',
        A53RelinkHandoffJobKind.adoptUnpackedArchive =>
          'ضم الأرشيف المفكوك إلى مجلد المشروع',
      },
    };
  }

  static String stepLabelZh(int stepIndex) => stepLabel(stepIndex, StudioUiLocale.zhHans);

  static const List<String> honestyLocksZh = <String>[
    'directRtcAvailable == false（直连 RTC 受托管网络策略不可用）',
    'sixPlatformVerified == false（仅云端 Linux 口径，非六端/真机验收）',
    'previewExportConsistent == false（预览与导出整体尚未一致）',
  ];

  static String? localizeJobTitleZh(String rawTitleZh, StudioUiLocale locale) {
    for (final kind in A53RelinkHandoffJobKind.values) {
      if (rawTitleZh == jobTitle(kind, locale: StudioUiLocale.zhHans)) {
        return jobTitle(kind, locale: locale);
      }
    }
    return null;
  }

  static String stepLabel(int stepIndex, StudioUiLocale locale) {
    return switch (locale) {
      StudioUiLocale.zhHans => switch (stepIndex) {
        0 => '1. 同会话算力',
        1 => '2. 路径与重连',
        _ => '3. 归档与校验',
      },
      StudioUiLocale.en => switch (stepIndex) {
        0 => '1. Session Compute',
        1 => '2. Paths & Relink',
        _ => '3. Archive & Verify',
      },
      StudioUiLocale.ja => switch (stepIndex) {
        0 => '1. 同一セッション計算',
        1 => '2. パスと再リンク',
        _ => '3. アーカイブと検証',
      },
      StudioUiLocale.es => switch (stepIndex) {
        0 => '1. Cómputo de sesión',
        1 => '2. Rutas y revinculación',
        _ => '3. Archivo y verificación',
      },
      StudioUiLocale.ar => switch (stepIndex) {
        0 => '1. حوسبة الجلسة',
        1 => '2. المسارات وإعادة الربط',
        _ => '3. الأرشفة والتحقق',
      },
    };
  }

  static List<String> honestyLocks(StudioUiLocale locale) {
    return switch (locale) {
      StudioUiLocale.zhHans => honestyLocksZh,
      StudioUiLocale.en => const <String>[
        'directRtcAvailable == false (Direct RTC unavailable under hosted network policy)',
        'sixPlatformVerified == false (Cloud Linux scope only; not 6-platform/physical device sign-off)',
        'previewExportConsistent == false (Preview and export are not yet fully consistent)',
      ],
      StudioUiLocale.ja => const <String>[
        'directRtcAvailable == false（ホストネットワーク方針により直接 RTC 利用不可）',
        'sixPlatformVerified == false（クラウド Linux 検証のみ、6 プラットフォーム/実機検証ではない）',
        'previewExportConsistent == false（プレビューと書き出しの完全一致は未達成）',
      ],
      StudioUiLocale.es => const <String>[
        'directRtcAvailable == false (RTC directo no disponible por política de red)',
        'sixPlatformVerified == false (Solo alcance Linux en nube; sin validación en 6 plataformas ni dispositivo físico)',
        'previewExportConsistent == false (Vista previa y exportación aún no son totalmente consistentes)',
      ],
      StudioUiLocale.ar => const <String>[
        'directRtcAvailable == false (اتصال RTC المباشر غير متاح وفق سياسة الشبكة المستضافة)',
        'sixPlatformVerified == false (نطاق Linux السحابي فقط؛ ليس اعتماداً للأنظمة الستة أو الأجهزة الفعلية)',
        'previewExportConsistent == false (المعاينة والتصدير غير متطابقين بالكامل بعد)',
      ],
    };
  }
}
