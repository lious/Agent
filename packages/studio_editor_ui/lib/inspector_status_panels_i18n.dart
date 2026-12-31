/// Slice A45 (2027-01-01): 5-locale (zh-CN / en / ja / es / ar) localization
/// helper for InspectorEffectEnabledControls, MotionFxInspectorPanel,
/// HdrColorCapabilityPanel, and DraftSaveStatusPill.
///
/// Web-safe pure Flutter/Dart: no `dart:io`, no `dart:ffi`, no `dart:isolate`,
/// no `dart:html`, no `flutter/material.dart`, no barrel imports.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

final class InspectorStatusPanelsI18n {
  const InspectorStatusPanelsI18n(
    this.locale, {
    required this.hasLocaleScope,
  });

  final StudioUiLocale locale;
  final bool hasLocaleScope;

  static InspectorStatusPanelsI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return InspectorStatusPanelsI18n(
      store?.locale ?? StudioUiLocale.zhHans,
      hasLocaleScope: store != null,
    );
  }

  StudioUiLocale get _hdrLocale => hasLocaleScope ? locale : StudioUiLocale.en;

  // --- InspectorEffectEnabledControls ---
  String effectHeaderLabel() => switch (locale) {
    StudioUiLocale.zhHans => '文档效果开关',
    StudioUiLocale.en => 'Document Effects',
    StudioUiLocale.ja => 'ドキュメント効果スイッチ',
    StudioUiLocale.es => 'Efectos del documento',
    StudioUiLocale.ar => 'مفاتيح مؤثرات المستند',
  };

  String effectCountBadge(int count) => switch (locale) {
    StudioUiLocale.zhHans => '（共 $count 项）',
    StudioUiLocale.en => ' ($count)',
    StudioUiLocale.ja => '（全 $count 件）',
    StudioUiLocale.es => ' ($count)',
    StudioUiLocale.ar => ' ($count)',
  };

  String effectEmpty() => switch (locale) {
    StudioUiLocale.zhHans => '当前工程暂无可切换的文档效果。',
    StudioUiLocale.en => 'No toggleable document effects in this project.',
    StudioUiLocale.ja => '切り替え可能なドキュメント効果はありません。',
    StudioUiLocale.es => 'No hay efectos de documento conmutables.',
    StudioUiLocale.ar => 'لا توجد مؤثرات مستند قابلة للتبديل في هذا المشروع.',
  };

  String effectState(bool enabled) => switch (locale) {
    StudioUiLocale.zhHans => enabled ? '已启用' : '已停用',
    StudioUiLocale.en => enabled ? 'Enabled' : 'Disabled',
    StudioUiLocale.ja => enabled ? '有効' : '無効',
    StudioUiLocale.es => enabled ? 'Activado' : 'Desactivado',
    StudioUiLocale.ar => enabled ? 'مفعّل' : 'معطّل',
  };

  String effectToggleAction(bool enabled) => switch (locale) {
    StudioUiLocale.zhHans => enabled ? '停用' : '启用',
    StudioUiLocale.en => enabled ? 'Disable' : 'Enable',
    StudioUiLocale.ja => enabled ? '無効化' : '有効化',
    StudioUiLocale.es => enabled ? 'Desactivar' : 'Activar',
    StudioUiLocale.ar => enabled ? 'تعطيل' : 'تفعيل',
  };

  String effectToggleOutcome(String effectId, bool nextEnabled) =>
      switch (locale) {
        StudioUiLocale.zhHans =>
          nextEnabled ? '已启用效果 $effectId' : '已停用效果 $effectId',
        StudioUiLocale.en =>
          nextEnabled ? 'Enabled effect $effectId' : 'Disabled effect $effectId',
        StudioUiLocale.ja =>
          nextEnabled ? '効果を有効化: $effectId' : '効果を無効化: $effectId',
        StudioUiLocale.es =>
          nextEnabled ? 'Efecto activado: $effectId' : 'Efecto desactivado: $effectId',
        StudioUiLocale.ar =>
          nextEnabled ? 'تم تفعيل المؤثر $effectId' : 'تم تعطيل المؤثر $effectId',
      };

  // --- MotionFxInspectorPanel ---
  String speedRampTitle() => switch (locale) {
    StudioUiLocale.zhHans => '曲线变速',
    StudioUiLocale.en => 'Speed Ramp',
    StudioUiLocale.ja => '速度カーブ',
    StudioUiLocale.es => 'Curva de velocidad',
    StudioUiLocale.ar => 'منحنى السرعة',
  };

  String mountedStatus(bool mounted) => switch (locale) {
    StudioUiLocale.zhHans => mounted ? '已挂载' : '未挂载',
    StudioUiLocale.en => mounted ? 'Attached' : 'Not attached',
    StudioUiLocale.ja => mounted ? '適用済み' : '未適用',
    StudioUiLocale.es => mounted ? 'Adjunto' : 'Sin adjuntar',
    StudioUiLocale.ar => mounted ? 'مُرفق' : 'غير مُرفق',
  };

  String speedRampUnmountedBody() => switch (locale) {
    StudioUiLocale.zhHans => '变速：未挂载曲线',
    StudioUiLocale.en => 'Speed: no ramp attached',
    StudioUiLocale.ja => '変速：カーブ未適用',
    StudioUiLocale.es => 'Velocidad: sin curva adjunta',
    StudioUiLocale.ar => 'السرعة: لا يوجد منحنى مُرفق',
  };

  String speedRampBody({
    required int points,
    required bool reverse,
    required String durationSeconds,
    required int freezes,
    required bool preservePitch,
  }) => switch (locale) {
    StudioUiLocale.zhHans =>
      '变速：$points 个关键点 · ${reverse ? "倒放" : "正放"} · 重算时长 ${durationSeconds}s\n'
          '定格 $freezes 段 · 保调请求 ${preservePitch ? "开启（需音频处理后端）" : "关闭"}',
    StudioUiLocale.en =>
      'Speed: $points pts · ${reverse ? "Reverse" : "Forward"} · Duration ${durationSeconds}s\n'
          'Freezes $freezes · Preserve pitch ${preservePitch ? "On (audio backend)" : "Off"}',
    StudioUiLocale.ja =>
      '変速：$points 点 · ${reverse ? "逆再生" : "通常再生"} · 再計算長 ${durationSeconds}s\n'
          'フリーズ $freezes 件 · ピッチ維持 ${preservePitch ? "オン（音声処理要）" : "オフ"}',
    StudioUiLocale.es =>
      'Velocidad: $points pts · ${reverse ? "Reversa" : "Normal"} · Duración ${durationSeconds}s\n'
          'Congelados $freezes · Tono ${preservePitch ? "Sí (backend audio)" : "No"}',
    StudioUiLocale.ar =>
      'السرعة: $points نقطة · ${reverse ? "عكسي" : "أمامي"} · المدة ${durationSeconds}s\n'
          'تجميد $freezes · حفظ النغمة ${preservePitch ? "مفعّل" : "معطّل"}',
  };

  String maskTitle() => switch (locale) {
    StudioUiLocale.zhHans => '蒙版栈',
    StudioUiLocale.en => 'Mask Stack',
    StudioUiLocale.ja => 'マスクスタック',
    StudioUiLocale.es => 'Pila de máscaras',
    StudioUiLocale.ar => 'مكدس الأقنعة',
  };

  String maskStatus(int count) => count > 0
      ? switch (locale) {
          StudioUiLocale.zhHans => '$count 层',
          StudioUiLocale.en => '$count layers',
          StudioUiLocale.ja => '$count 層',
          StudioUiLocale.es => '$count capas',
          StudioUiLocale.ar => '$count طبقات',
        }
      : mountedStatus(false);

  String maskBody(int count, String? shapes) {
    final shapeText = shapes ??
        switch (locale) {
          StudioUiLocale.zhHans => '无',
          StudioUiLocale.en => 'None',
          StudioUiLocale.ja => 'なし',
          StudioUiLocale.es => 'Ninguna',
          StudioUiLocale.ar => 'لا يوجد',
        };
    return switch (locale) {
      StudioUiLocale.zhHans =>
        '蒙版：$count 层 · $shapeText\n跟踪仅为手工路径/本地 CPU patch；未执行实时光流或 AI 分割。',
      StudioUiLocale.en =>
        'Masks: $count layers · $shapeText\nTracking is manual path/local CPU patch only; no live optical flow or AI matting.',
      StudioUiLocale.ja =>
        'マスク：$count 層 · $shapeText\nトラッキングは手動パス／ローカルCPUパッチのみ（リアルタイム光流・AI分割なし）。',
      StudioUiLocale.es =>
        'Máscaras: $count capas · $shapeText\nSeguimiento solo manual/CPU local; sin flujo óptico en vivo ni segmentación IA.',
      StudioUiLocale.ar =>
        'الأقنعة: $count طبقات · $shapeText\nالتتبع يدوي/معالج محلي فقط؛ لا يوجد تدفق بصري فوري أو فصل بالذكاء الاصطناعي.',
    };
  }

  String adjustmentTitle() => switch (locale) {
    StudioUiLocale.zhHans => '调节图层',
    StudioUiLocale.en => 'Adjustment Layers',
    StudioUiLocale.ja => '調整レイヤー',
    StudioUiLocale.es => 'Capas de ajuste',
    StudioUiLocale.ar => 'طبقات الضبط',
  };

  String adjustmentStatus(int activeCount) => activeCount > 0
      ? switch (locale) {
          StudioUiLocale.zhHans => '$activeCount 生效',
          StudioUiLocale.en => '$activeCount active',
          StudioUiLocale.ja => '$activeCount 有効',
          StudioUiLocale.es => '$activeCount activas',
          StudioUiLocale.ar => '$activeCount نشطة',
        }
      : switch (locale) {
          StudioUiLocale.zhHans => '未生效',
          StudioUiLocale.en => 'Inactive',
          StudioUiLocale.ja => '無効',
          StudioUiLocale.es => 'Inactiva',
          StudioUiLocale.ar => 'غير نشطة',
        };

  String adjustmentMaskPendingSuffix() => switch (locale) {
    StudioUiLocale.zhHans => ' · 待蒙版采样',
    StudioUiLocale.en => ' · pending mask sample',
    StudioUiLocale.ja => ' · マスクサンプリング待ち',
    StudioUiLocale.es => ' · muestreo de máscara pendiente',
    StudioUiLocale.ar => ' · بانتظار أخذ عينة القناع',
  };

  String adjustmentBody(int activeCount, String details) => switch (locale) {
    StudioUiLocale.zhHans => '调节图层：$activeCount 个生效（仅下方视频轨）\n$details',
    StudioUiLocale.en =>
      'Adjustment layers: $activeCount active (video tracks below only)\n$details',
    StudioUiLocale.ja => '調整レイヤー：$activeCount 件有効（下位ビデオトラックのみ）\n$details',
    StudioUiLocale.es =>
      'Capas de ajuste: $activeCount activas (solo pistas de video inferiores)\n$details',
    StudioUiLocale.ar =>
      'طبقات الضبط: $activeCount نشطة (مسارات الفيديو السفلية فقط)\n$details',
  };

  String motionFxHonestyBadge() => switch (locale) {
    StudioUiLocale.zhHans =>
      '纯 Dart CPU 求值：12 项视觉动效曲线、形状蒙版与调节图层（color.exposure 与完整调色栈）已接入节目监视器与桌面导出；视频片段倒放/定格已接入节目监视器与桌面导出（画面与该片段节目音频：倒放按采样帧倒序，定格静音；恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频）；未接 GPU、未接 Web 导出，AI 分割未接线。',
    StudioUiLocale.en =>
      'Pure Dart CPU evaluation: 12 motion curves, shape masks, and adjustment layers (color.exposure and full grading stack) are wired into Program Monitor and desktop export; clip reverse/freeze and constant/timeMap/studio.fx/speedCurve pitch-preserving audio are wired for that clip; no GPU, no Web export, and no AI matting.',
    StudioUiLocale.ja =>
      '純 Dart CPU 評価：12 種のモーションカーブ・シェイプマスク・調整レイヤー（color.exposure および調色スタック）をプログラムモニターとデスクトップ書き出しに接続済み。クリップ逆再生／フリーズおよび変速ピッチ維持音声も接続済み。GPU・Web 書き出し・AI 分割は未接続です。',
    StudioUiLocale.es =>
      'Evaluación pura en Dart CPU: 12 curvas de movimiento, máscaras y capas de ajuste (color.exposure y pila de color) conectadas al monitor de programa y exportación de escritorio; reversa/congelado y audio con preservación de tono conectados; sin GPU, sin exportación Web ni segmentación IA.',
    StudioUiLocale.ar =>
      'تقييم Dart CPU خالص: 12 منحنى حركة وأقنعة وطبقات ضبط (color.exposure ومكدس الألوان) متصلة بمراقب البرنامج وتصدير سطح المكتب؛ كما تم ربط العكس/التجميد وصوت الحفاظ على النغمة؛ بدون GPU أو تصدير Web أو فصل AI.',
  };

  String outHandleMinus() => switch (locale) {
    StudioUiLocale.zhHans => '出柄 −',
    StudioUiLocale.en => 'Out −',
    StudioUiLocale.ja => '出ハンドル −',
    StudioUiLocale.es => 'Salida −',
    StudioUiLocale.ar => 'مقبض الخروج −',
  };

  String outHandlePlus() => switch (locale) {
    StudioUiLocale.zhHans => '出柄 +',
    StudioUiLocale.en => 'Out +',
    StudioUiLocale.ja => '出ハンドル +',
    StudioUiLocale.es => 'Salida +',
    StudioUiLocale.ar => 'مقبض الخروج +',
  };

  // --- HdrColorCapabilityPanel ---
  String hdrTitle() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => 'HDR / 色彩能力',
    StudioUiLocale.en => 'HDR / color capability',
    StudioUiLocale.ja => 'HDR／カラー機能',
    StudioUiLocale.es => 'HDR / capacidad de color',
    StudioUiLocale.ar => 'إمكانات HDR والألوان',
  };

  String hdrHonestyTitle() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '代码层数值 HDR / I-059 仍处于规划态',
    StudioUiLocale.en => 'code-layer numerical HDR / I-059 remains planned',
    StudioUiLocale.ja => 'コード層数値 HDR / I-059 は計画中',
    StudioUiLocale.es => 'HDR numérico en capa de código / I-059 sigue planificado',
    StudioUiLocale.ar => 'وضع HDR الرقمي في طبقة الكود / I-059 ما زال مخططًا',
  };

  String hdrHonestySubtitle() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '仅数值计算。当前主机未验证 HDR 显示器，外观未获验收。',
    StudioUiLocale.en =>
      'Numerical only. No HDR display is verified on this host, and appearance is not qualified.',
    StudioUiLocale.ja => '数値処理のみ。本機では HDR ディスプレイ未検証であり外観評価も未実施です。',
    StudioUiLocale.es =>
      'Solo numérico. No hay pantalla HDR verificada en este equipo y la apariencia no está calificada.',
    StudioUiLocale.ar =>
      'رقمي فقط. لم يتم التحقق من شاشة HDR على هذا الجهاز والمظهر غير معتمد.',
  };

  String hdrConfirmState(bool confirmed) => switch (_hdrLocale) {
    StudioUiLocale.zhHans => confirmed ? '已确认' : '未确认',
    StudioUiLocale.en => confirmed ? 'Confirmed' : 'Unconfirmed',
    StudioUiLocale.ja => confirmed ? '確認済み' : '未確認',
    StudioUiLocale.es => confirmed ? 'Confirmado' : 'Sin confirmar',
    StudioUiLocale.ar => confirmed ? 'مؤكد' : 'غير مؤكد',
  };

  String hdrSourcePrefix() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '片源：',
    StudioUiLocale.en => 'Source: ',
    StudioUiLocale.ja => 'ソース：',
    StudioUiLocale.es => 'Fuente: ',
    StudioUiLocale.ar => 'المصدر: ',
  };

  String hdrHostPrefix() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '主机显示：',
    StudioUiLocale.en => 'Host display: ',
    StudioUiLocale.ja => 'ホスト表示：',
    StudioUiLocale.es => 'Pantalla host: ',
    StudioUiLocale.ar => 'شاشة المضيف: ',
  };

  String hdrHostSubtitle() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '广色域与 10-bit 管线未验证，V-006=advanced-color 未满足。',
    StudioUiLocale.en =>
      'Wide-gamut and 10-bit pipeline are unverified. V-006=advanced-color is unmet.',
    StudioUiLocale.ja => '広色域・10-bit パイプラインは未検証（V-006=advanced-color 未達成）。',
    StudioUiLocale.es =>
      'Gama amplia y canal de 10-bit sin verificar. V-006=advanced-color sin cumplir.',
    StudioUiLocale.ar =>
      'النطاق اللوني الواسع ومسار 10-bit غير متحقق منهما (V-006=advanced-color غير مستوفى).',
  };

  String hdrTargetNits(int nits) => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '目标 $nits nits',
    StudioUiLocale.en => 'Target $nits nits',
    StudioUiLocale.ja => '目標 $nits nits',
    StudioUiLocale.es => 'Objetivo $nits nits',
    StudioUiLocale.ar => 'الهدف $nits nits',
  };

  String hdrConfirmSwitch() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '我确认该 HDR 到 SDR 色调映射算子与目标峰值亮度',
    StudioUiLocale.en =>
      'I confirm this HDR-to-SDR tone-map operator and target peak',
    StudioUiLocale.ja => 'この HDR→SDR トーンマップ演算子と目標ピーク輝度を確認しました',
    StudioUiLocale.es =>
      'Confirmo este operador de mapeo tonal HDR a SDR y el pico objetivo',
    StudioUiLocale.ar =>
      'أؤكد معامل تحويل النغمة من HDR إلى SDR والذروة المستهدفة',
  };

  String hdrPreviewSdr() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '预览 SDR 色调映射',
    StudioUiLocale.en => 'Preview tone-map to SDR',
    StudioUiLocale.ja => 'SDR トーンマップをプレビュー',
    StudioUiLocale.es => 'Previsualizar mapeo a SDR',
    StudioUiLocale.ar => 'معاينة التحويل إلى SDR',
  };

  String hdrExportSdr() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '导出 SDR 色调映射',
    StudioUiLocale.en => 'Export tone-map to SDR',
    StudioUiLocale.ja => 'SDR トーンマップを書き出し',
    StudioUiLocale.es => 'Exportar mapeo a SDR',
    StudioUiLocale.ar => 'تصدير التحويل إلى SDR',
  };

  String hdrEetfPreviewTitle() => switch (_hdrLocale) {
    StudioUiLocale.zhHans => '数值 EETF 预览',
    StudioUiLocale.en => 'Numerical EETF preview',
    StudioUiLocale.ja => '数値 EETF プレビュー',
    StudioUiLocale.es => 'Vista previa numérica EETF',
    StudioUiLocale.ar => 'معاينة EETF الرقمية',
  };

  // --- DraftSaveStatusPill ---
  String draftPillIdle() => switch (locale) {
    StudioUiLocale.zhHans => '尚未保存',
    StudioUiLocale.en => 'Not saved yet',
    StudioUiLocale.ja => '未保存',
    StudioUiLocale.es => 'Sin guardar',
    StudioUiLocale.ar => 'لم يُحفظ بعد',
  };

  String draftPillPending() => switch (locale) {
    StudioUiLocale.zhHans => '待保存',
    StudioUiLocale.en => 'Pending save',
    StudioUiLocale.ja => '保存待ち',
    StudioUiLocale.es => 'Pendiente de guardar',
    StudioUiLocale.ar => 'بانتظار الحفظ',
  };

  String draftPillSaving() => switch (locale) {
    StudioUiLocale.zhHans => '保存中',
    StudioUiLocale.en => 'Saving',
    StudioUiLocale.ja => '保存中',
    StudioUiLocale.es => 'Guardando',
    StudioUiLocale.ar => 'جارٍ الحفظ',
  };

  String draftPillSaved() => switch (locale) {
    StudioUiLocale.zhHans => '已保存',
    StudioUiLocale.en => 'Saved',
    StudioUiLocale.ja => '保存済み',
    StudioUiLocale.es => 'Guardado',
    StudioUiLocale.ar => 'تم الحفظ',
  };

  String draftPillMemoryOnly() => switch (locale) {
    StudioUiLocale.zhHans => '仅保存在内存',
    StudioUiLocale.en => 'In memory only',
    StudioUiLocale.ja => 'メモリ内のみ保存',
    StudioUiLocale.es => 'Solo en memoria',
    StudioUiLocale.ar => 'في الذاكرة فقط',
  };

  String draftPillError() => switch (locale) {
    StudioUiLocale.zhHans => '保存失败',
    StudioUiLocale.en => 'Save failed',
    StudioUiLocale.ja => '保存失敗',
    StudioUiLocale.es => 'Error al guardar',
    StudioUiLocale.ar => 'فشل الحفظ',
  };

  String draftLastSavedPrefix() => switch (locale) {
    StudioUiLocale.zhHans => '上次保存',
    StudioUiLocale.en => 'Last saved',
    StudioUiLocale.ja => '最終保存',
    StudioUiLocale.es => 'Último guardado',
    StudioUiLocale.ar => 'آخر حفظ',
  };

  String draftRetrySave() => switch (locale) {
    StudioUiLocale.zhHans => '重试保存',
    StudioUiLocale.en => 'Retry save',
    StudioUiLocale.ja => '保存を再試行',
    StudioUiLocale.es => 'Reintentar guardado',
    StudioUiLocale.ar => 'إعادة محاولة الحفظ',
  };
}
