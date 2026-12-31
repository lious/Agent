/// Slice C50: 5-locale (`zhHans`, `en`, `ja`, `es`, `ar` + Arabic RTL) string
/// table and permanent pure-technical LTR badges for:
/// 1. `effect_dependency_cascade.dart`
/// 2. `registered_keyframe_rows.dart`
/// 3. `inspector_raster_keyframe_controls.dart`
///
/// Direct `WorkbenchLocaleScope.maybeOf(context)` reader with zero
/// runtime type string reflection (Dart Web `--minify` safe). Defaults to
/// `StudioUiLocale.zhHans` when no `WorkbenchLocaleScope` ancestor exists.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';

enum CascadeStatusKey {
  upToDate,
  stale,
  queued,
  running,
  failed,
  upstreamUnavailable,
  processorUnavailable,
}

final class CascadeKeyframeRaster3PanelsStrings {
  const CascadeKeyframeRaster3PanelsStrings._(this.locale);

  final StudioUiLocale locale;

  static CascadeKeyframeRaster3PanelsStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return forLocale(store?.locale ?? StudioUiLocale.zhHans);
  }

  static CascadeKeyframeRaster3PanelsStrings forLocale(StudioUiLocale locale) =>
      switch (locale) {
        StudioUiLocale.zhHans => _zhHans,
        StudioUiLocale.en => _en,
        StudioUiLocale.ja => _ja,
        StudioUiLocale.es => _es,
        StudioUiLocale.ar => _ar,
      };

  static const _zhHans = CascadeKeyframeRaster3PanelsStrings._(
    StudioUiLocale.zhHans,
  );
  static const _en = CascadeKeyframeRaster3PanelsStrings._(StudioUiLocale.en);
  static const _ja = CascadeKeyframeRaster3PanelsStrings._(StudioUiLocale.ja);
  static const _es = CascadeKeyframeRaster3PanelsStrings._(StudioUiLocale.es);
  static const _ar = CascadeKeyframeRaster3PanelsStrings._(StudioUiLocale.ar);

  // ---------------------------------------------------------------------------
  // 1. Effect Dependency Cascade (effect_dependency_cascade.dart)
  // ---------------------------------------------------------------------------

  String cascadeStatusLabel(CascadeStatusKey status) => switch (locale) {
    StudioUiLocale.zhHans => switch (status) {
      CascadeStatusKey.upToDate => '最新',
      CascadeStatusKey.stale => '上游已变化，待重跑',
      CascadeStatusKey.queued => '排队中',
      CascadeStatusKey.running => '运行中',
      CascadeStatusKey.failed => '失败',
      CascadeStatusKey.upstreamUnavailable => '上游产物不可用',
      CascadeStatusKey.processorUnavailable => '当前平台不可用',
    },
    StudioUiLocale.en => switch (status) {
      CascadeStatusKey.upToDate => 'Up to date',
      CascadeStatusKey.stale => 'Upstream changed, rerun pending',
      CascadeStatusKey.queued => 'Queued',
      CascadeStatusKey.running => 'Running',
      CascadeStatusKey.failed => 'Failed',
      CascadeStatusKey.upstreamUnavailable => 'Upstream artifact unavailable',
      CascadeStatusKey.processorUnavailable => 'Unavailable on this platform',
    },
    StudioUiLocale.ja => switch (status) {
      CascadeStatusKey.upToDate => '最新',
      CascadeStatusKey.stale => '上流が変更されました（再実行待ち）',
      CascadeStatusKey.queued => '待機中',
      CascadeStatusKey.running => '実行中',
      CascadeStatusKey.failed => '失敗',
      CascadeStatusKey.upstreamUnavailable => '上流の成果物が利用できません',
      CascadeStatusKey.processorUnavailable => 'このプラットフォームでは利用できません',
    },
    StudioUiLocale.es => switch (status) {
      CascadeStatusKey.upToDate => 'Actualizado',
      CascadeStatusKey.stale => 'Cambio aguas arriba, pendiente de reejecución',
      CascadeStatusKey.queued => 'En cola',
      CascadeStatusKey.running => 'En ejecución',
      CascadeStatusKey.failed => 'Error',
      CascadeStatusKey.upstreamUnavailable => 'Artefacto anterior no disponible',
      CascadeStatusKey.processorUnavailable => 'No disponible en esta plataforma',
    },
    StudioUiLocale.ar => switch (status) {
      CascadeStatusKey.upToDate => 'محدّث',
      CascadeStatusKey.stale => 'تغيّر المصدر السابق، بانتظار إعادة التشغيل',
      CascadeStatusKey.queued => 'في قائمة الانتظار',
      CascadeStatusKey.running => 'قيد التشغيل',
      CascadeStatusKey.failed => 'فشل',
      CascadeStatusKey.upstreamUnavailable => 'مخرج المرحلة السابقة غير متاح',
      CascadeStatusKey.processorUnavailable => 'غير متاح على هذه المنصة',
    },
  };

  String get cascadeAutoRerunDisabled => switch (locale) {
    StudioUiLocale.zhHans => '自动重跑已关闭，后续修改需手动更新',
    StudioUiLocale.en =>
      'Auto-rerun is off; later edits require a manual update',
    StudioUiLocale.ja => '自動再実行はオフです。以降の編集は手動更新が必要です',
    StudioUiLocale.es =>
      'La reejecución automática está desactivada; los cambios requieren actualización manual',
    StudioUiLocale.ar =>
      'تم إيقاف إعادة التشغيل التلقائي؛ التعديلات اللاحقة تتطلب تحديثاً يدوياً',
  };

  String get cascadeAdjustingDeferred => switch (locale) {
    StudioUiLocale.zhHans => '正在调整，应用后按最新效果更新',
    StudioUiLocale.en =>
      'Adjusting; effects will update to the latest values once applied',
    StudioUiLocale.ja => '調整中です。適用後に最新エフェクトで更新されます',
    StudioUiLocale.es =>
      'Ajustando; los efectos se actualizarán al aplicar los cambios',
    StudioUiLocale.ar =>
      'جارٍ التعديل؛ ستُحدَّث التأثيرات بأحدث القيم بعد التطبيق',
  };

  String get cascadeSourceMediaFallback => switch (locale) {
    StudioUiLocale.zhHans => '源媒体',
    StudioUiLocale.en => 'Source media',
    StudioUiLocale.ja => 'ソースメディア',
    StudioUiLocale.es => 'Medio original',
    StudioUiLocale.ar => 'الوسائط المصدرية',
  };

  String get cascadeUpstreamEffectFallback => switch (locale) {
    StudioUiLocale.zhHans => '上游效果',
    StudioUiLocale.en => 'Upstream effect',
    StudioUiLocale.ja => '上流エフェクト',
    StudioUiLocale.es => 'Efecto anterior',
    StudioUiLocale.ar => 'التأثير السابق',
  };

  String cascadeCycleDetected(String code) => switch (locale) {
    StudioUiLocale.zhHans => '检测到效果依赖环（$code），已拒绝级联重跑',
    StudioUiLocale.en =>
      'Effect dependency cycle detected ($code); cascade rerun rejected',
    StudioUiLocale.ja => 'エフェクト依存ループを検出しました（$code）。連動再実行を拒否しました',
    StudioUiLocale.es =>
      'Ciclo de dependencias detectado ($code); reejecución en cascada rechazada',
    StudioUiLocale.ar =>
      'تم اكتشاف حلقة اعتماد بين التأثيرات ($code)؛ تم رفض إعادة التشغيل المتسلسل',
  };

  String get cascadeSelfParamChanged => switch (locale) {
    StudioUiLocale.zhHans => '本效果参数已变化',
    StudioUiLocale.en => 'Effect parameters changed',
    StudioUiLocale.ja => 'このエフェクトのパラメータが変更されました',
    StudioUiLocale.es => 'Los parámetros del efecto cambiaron',
    StudioUiLocale.ar => 'تغيّرت معاملات هذا التأثير',
  };

  String cascadeUpstreamChanged(String triggerLabel) => switch (locale) {
    StudioUiLocale.zhHans => '因上游 $triggerLabel 变化',
    StudioUiLocale.en => 'Upstream $triggerLabel changed',
    StudioUiLocale.ja => '上流 $triggerLabel の変更による影響',
    StudioUiLocale.es => 'Por cambio en $triggerLabel anterior',
    StudioUiLocale.ar => 'بسبب تغيّر $triggerLabel السابق',
  };

  String get cascadeHistoryRestored => switch (locale) {
    StudioUiLocale.zhHans => '已恢复历史效果结果',
    StudioUiLocale.en => 'Restored historical effect result',
    StudioUiLocale.ja => '履歴のエフェクト結果を復元しました',
    StudioUiLocale.es => 'Resultado histórico del efecto restaurado',
    StudioUiLocale.ar => 'تمت استعادة نتيجة التأثير السابقة',
  };

  String cascadeDownstreamPending(int count) => switch (locale) {
    StudioUiLocale.zhHans => '上游效果已变化，$count 个下游节点待更新',
    StudioUiLocale.en =>
      'Upstream effect changed; $count downstream node(s) pending update',
    StudioUiLocale.ja => '上流エフェクトが変更されました。下流ノード $count 件が更新待ちです',
    StudioUiLocale.es =>
      'El efecto anterior cambió; $count nodo(s) dependiente(s) por actualizar',
    StudioUiLocale.ar =>
      'تغيّر التأثير السابق؛ $count عقدة تابعة بانتظار التحديث',
  };

  String get cascadeHistoryRestoreDownstreamPending => switch (locale) {
    StudioUiLocale.zhHans => '历史状态已恢复，下游需按新指纹更新',
    StudioUiLocale.en =>
      'History restored; downstream nodes need update for the new fingerprint',
    StudioUiLocale.ja => '履歴を復元しました。下流は新しいフィンガープリントで更新が必要です',
    StudioUiLocale.es =>
      'Historial restaurado; los nodos dependientes requieren actualizarse con la nueva huella',
    StudioUiLocale.ar =>
      'تمت استعادة الحالة السابقة؛ تحتاج العقد التابعة للتحديث وفق البصمة الجديدة',
  };

  String get cascadeUpdateCanceled => switch (locale) {
    StudioUiLocale.zhHans => '已取消本次更新',
    StudioUiLocale.en => 'Update canceled',
    StudioUiLocale.ja => '今回の更新をキャンセルしました',
    StudioUiLocale.es => 'Actualización cancelada',
    StudioUiLocale.ar => 'تم إلغاء هذا التحديث',
  };

  String cascadeUpstreamIncomplete(String upLabel, String nodeLabel) =>
      switch (locale) {
        StudioUiLocale.zhHans => '上游 $upLabel 未完成，$nodeLabel未更新',
        StudioUiLocale.en =>
          'Upstream $upLabel is incomplete; $nodeLabel was not updated',
        StudioUiLocale.ja => '上流 $upLabel が未完了のため、$nodeLabel は未更新です',
        StudioUiLocale.es =>
          '$upLabel anterior no finalizó; $nodeLabel no se actualizó',
        StudioUiLocale.ar =>
          'لم يكتمل $upLabel السابق؛ لم يتم تحديث $nodeLabel',
      };

  String get cascadeTrackLocked => switch (locale) {
    StudioUiLocale.zhHans => '轨道已锁定，解锁后将更新效果（FIELD_LOCKED）',
    StudioUiLocale.en =>
      'Track is locked; effects will update after unlocking (FIELD_LOCKED)',
    StudioUiLocale.ja => 'トラックがロックされています。ロック解除後に更新されます（FIELD_LOCKED）',
    StudioUiLocale.es =>
      'La pista está bloqueada; el efecto se actualizará al desbloquearla (FIELD_LOCKED)',
    StudioUiLocale.ar =>
      'المسار مقفل؛ سيُحدَّث التأثير بعد إلغاء القفل (FIELD_LOCKED)',
  };

  String cascadeUpdatingInOrder(String nodeLabel, {String? upstreamLabel}) {
    if (upstreamLabel == null) {
      return switch (locale) {
        StudioUiLocale.zhHans => '正在按顺序更新：$nodeLabel',
        StudioUiLocale.en => 'Updating in order: $nodeLabel',
        StudioUiLocale.ja => '順番に更新中：$nodeLabel',
        StudioUiLocale.es => 'Actualizando en orden: $nodeLabel',
        StudioUiLocale.ar => 'جارٍ التحديث بالترتيب: $nodeLabel',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => '因上游 $upstreamLabel 变化，正在按顺序更新：$nodeLabel',
      StudioUiLocale.en =>
        'Upstream $upstreamLabel changed; updating in order: $nodeLabel',
      StudioUiLocale.ja => '上流 $upstreamLabel の変更により順番に更新中：$nodeLabel',
      StudioUiLocale.es =>
        'Cambio en $upstreamLabel anterior; actualizando en orden: $nodeLabel',
      StudioUiLocale.ar =>
        'تغيّر $upstreamLabel السابق؛ جارٍ التحديث بالترتيب: $nodeLabel',
    };
  }

  String cascadeUpstreamPrepareFailed(String nodeLabel) => switch (locale) {
    StudioUiLocale.zhHans => '$nodeLabel 上游准备失败',
    StudioUiLocale.en => '$nodeLabel upstream preparation failed',
    StudioUiLocale.ja => '$nodeLabel の上流準備に失敗しました',
    StudioUiLocale.es => 'Falló la preparación previa de $nodeLabel',
    StudioUiLocale.ar => 'فشل تجهيز المرحلة السابقة لـ $nodeLabel',
  };

  String cascadeUpstreamSourceMediaUnavailable(String nodeLabel) =>
      switch (locale) {
        StudioUiLocale.zhHans => '上游源媒体不可用，$nodeLabel未更新',
        StudioUiLocale.en =>
          'Upstream source media unavailable; $nodeLabel was not updated',
        StudioUiLocale.ja => '上流ソースメディアが利用できないため、$nodeLabel は未更新です',
        StudioUiLocale.es =>
          'Medio original anterior no disponible; $nodeLabel no se actualizó',
        StudioUiLocale.ar =>
          'الوسائط المصدرية السابقة غير متاحة؛ لم يتم تحديث $nodeLabel',
      };

  String cascadeNodeExecutionException(String nodeLabel) => switch (locale) {
    StudioUiLocale.zhHans => '$nodeLabel 执行异常，已停止该分支',
    StudioUiLocale.en => '$nodeLabel threw an error; branch stopped',
    StudioUiLocale.ja => '$nodeLabel で実行例外が発生したためブランチを停止しました',
    StudioUiLocale.es => 'Excepción al ejecutar $nodeLabel; rama detenida',
    StudioUiLocale.ar => 'حدث خطأ أثناء تنفيذ $nodeLabel؛ تم إيقاف هذا الفرع',
  };

  String cascadeNodeIncomplete(String nodeLabel) => switch (locale) {
    StudioUiLocale.zhHans => '$nodeLabel 未完成',
    StudioUiLocale.en => '$nodeLabel did not finish',
    StudioUiLocale.ja => '$nodeLabel は未完了です',
    StudioUiLocale.es => '$nodeLabel no finalizó',
    StudioUiLocale.ar => 'لم يكتمل $nodeLabel',
  };

  String cascadeNodeNotUpdated(String nodeLabel) => switch (locale) {
    StudioUiLocale.zhHans => '$nodeLabel 未更新',
    StudioUiLocale.en => '$nodeLabel was not updated',
    StudioUiLocale.ja => '$nodeLabel は未更新です',
    StudioUiLocale.es => '$nodeLabel no se actualizó',
    StudioUiLocale.ar => 'لم يتم تحديث $nodeLabel',
  };

  String get cascadeUpdatedInOrder => switch (locale) {
    StudioUiLocale.zhHans => '效果已按依赖顺序更新',
    StudioUiLocale.en => 'Effects updated in dependency order',
    StudioUiLocale.ja => 'エフェクトを依存順に更新しました',
    StudioUiLocale.es => 'Efectos actualizados en orden de dependencia',
    StudioUiLocale.ar => 'تم تحديث التأثيرات وفق ترتيب الاعتماد',
  };

  String get cascadePortraitMatteUnavailable => switch (locale) {
    StudioUiLocale.zhHans => '上游人像抠像产物不可用，拒绝回退原始媒体',
    StudioUiLocale.en =>
      'Upstream portrait matte artifact unavailable; refusing fallback to raw media',
    StudioUiLocale.ja => '上流の人物切り抜き成果物が利用できません。元メディアへのフォールバックを拒否します',
    StudioUiLocale.es =>
      'Artefacto de recorte de retrato no disponible; se rechaza volver al medio original',
    StudioUiLocale.ar =>
      'مخرج عزل الشخصية السابق غير متاح؛ تم رفض الرجوع إلى الوسائط الأصلية',
  };

  String get cascadeProcessorUnavailableOnPlatform => switch (locale) {
    StudioUiLocale.zhHans => '当前平台不可用真实效果链处理',
    StudioUiLocale.en =>
      'Real effect-chain processing is unavailable on this platform',
    StudioUiLocale.ja => 'このプラットフォームでは実エフェクトチェーン処理を利用できません',
    StudioUiLocale.es =>
      'El procesamiento real de la cadena de efectos no está disponible en esta plataforma',
    StudioUiLocale.ar =>
      'معالجة سلسلة التأثيرات الفعلية غير متاحة على هذه المنصة',
  };

  String get cascadeSourceMediaPathUnavailable => switch (locale) {
    StudioUiLocale.zhHans => '源媒体路径不可用',
    StudioUiLocale.en => 'Source media path is unavailable',
    StudioUiLocale.ja => 'ソースメディアのパスが利用できません',
    StudioUiLocale.es => 'La ruta del medio original no está disponible',
    StudioUiLocale.ar => 'مسار الوسائط المصدرية غير متاح',
  };

  String cascadeUpstreamChainFailed(String code) => switch (locale) {
    StudioUiLocale.zhHans => '上游效果链处理失败（$code），不回退原始媒体',
    StudioUiLocale.en =>
      'Upstream effect chain failed ($code); refusing fallback to raw media',
    StudioUiLocale.ja => '上流エフェクトチェーン処理に失敗しました（$code）。元メディアにはフォールバックしません',
    StudioUiLocale.es =>
      'Falló la cadena de efectos anterior ($code); no se vuelve al medio original',
    StudioUiLocale.ar =>
      'فشلت سلسلة التأثيرات السابقة ($code)؛ لن يتم الرجوع إلى الوسائط الأصلية',
  };

  String get cascadeSpeechDenoiseUnavailable => switch (locale) {
    StudioUiLocale.zhHans => '上游语音降噪产物不可用，拒绝回退原始媒体',
    StudioUiLocale.en =>
      'Upstream speech denoise artifact unavailable; refusing fallback to raw media',
    StudioUiLocale.ja => '上流の音声ノイズ低減成果物が利用できません。元メディアへのフォールバックを拒否します',
    StudioUiLocale.es =>
      'Artefacto de reducción de ruido de voz no disponible; se rechaza volver al medio original',
    StudioUiLocale.ar =>
      'مخرج تقليل ضوضاء الصوت السابق غير متاح؛ تم رفض الرجوع إلى الوسائط الأصلية',
  };

  /// Translates any legacy zhHans cascade message or staleReason at build time
  /// while preserving unknown custom messages verbatim.
  String localizeCascadeText(String raw) {
    if (locale == StudioUiLocale.zhHans) return raw;
    if (raw == '自动重跑已关闭，后续修改需手动更新') return cascadeAutoRerunDisabled;
    if (raw == '正在调整，应用后按最新效果更新') return cascadeAdjustingDeferred;
    if (raw == '本效果参数已变化') return cascadeSelfParamChanged;
    if (raw == '已恢复历史效果结果') return cascadeHistoryRestored;
    if (raw == '历史状态已恢复，下游需按新指纹更新') {
      return cascadeHistoryRestoreDownstreamPending;
    }
    if (raw == '已取消本次更新') return cascadeUpdateCanceled;
    if (raw == '轨道已锁定，解锁后将更新效果（FIELD_LOCKED）') return cascadeTrackLocked;
    if (raw == '效果已按依赖顺序更新') return cascadeUpdatedInOrder;
    if (raw == '上游人像抠像产物不可用，拒绝回退原始媒体') {
      return cascadePortraitMatteUnavailable;
    }
    if (raw == '当前平台不可用真实效果链处理') {
      return cascadeProcessorUnavailableOnPlatform;
    }
    if (raw == '源媒体路径不可用') return cascadeSourceMediaPathUnavailable;
    if (raw == '上游语音降噪产物不可用，拒绝回退原始媒体') {
      return cascadeSpeechDenoiseUnavailable;
    }
    final cycleMatch = RegExp(r'^检测到效果依赖环（(.+)），已拒绝级联重跑$').firstMatch(raw);
    if (cycleMatch != null) {
      return cascadeCycleDetected(cycleMatch.group(1)!);
    }
    final downstreamMatch =
        RegExp(r'^上游效果已变化，(\d+) 个下游节点待更新$').firstMatch(raw);
    if (downstreamMatch != null) {
      return cascadeDownstreamPending(int.parse(downstreamMatch.group(1)!));
    }
    final chainFailMatch =
        RegExp(r'^上游效果链处理失败（(.+)），不回退原始媒体$').firstMatch(raw);
    if (chainFailMatch != null) {
      return cascadeUpstreamChainFailed(chainFailMatch.group(1)!);
    }
    final upstreamChangedMatch = RegExp(r'^因上游 (.+) 变化$').firstMatch(raw);
    if (upstreamChangedMatch != null) {
      return cascadeUpstreamChanged(upstreamChangedMatch.group(1)!);
    }
    final updatingWithUp = RegExp(r'^因上游 (.+) 变化，正在按顺序更新：(.+)$').firstMatch(raw);
    if (updatingWithUp != null) {
      return cascadeUpdatingInOrder(
        updatingWithUp.group(2)!,
        upstreamLabel: updatingWithUp.group(1)!,
      );
    }
    final updatingPlain = RegExp(r'^正在按顺序更新：(.+)$').firstMatch(raw);
    if (updatingPlain != null) {
      return cascadeUpdatingInOrder(updatingPlain.group(1)!);
    }
    final upIncomplete = RegExp(r'^上游 (.+) 未完成，(.+)未更新$').firstMatch(raw);
    if (upIncomplete != null) {
      return cascadeUpstreamIncomplete(
        upIncomplete.group(1)!,
        upIncomplete.group(2)!,
      );
    }
    final srcUnavail = RegExp(r'^上游源媒体不可用，(.+)未更新$').firstMatch(raw);
    if (srcUnavail != null) {
      return cascadeUpstreamSourceMediaUnavailable(srcUnavail.group(1)!);
    }
    final prepFail = RegExp(r'^(.+) 上游准备失败$').firstMatch(raw);
    if (prepFail != null) {
      return cascadeUpstreamPrepareFailed(prepFail.group(1)!);
    }
    final execEx = RegExp(r'^(.+) 执行异常，已停止该分支$').firstMatch(raw);
    if (execEx != null) {
      return cascadeNodeExecutionException(execEx.group(1)!);
    }
    final nodeInc = RegExp(r'^(.+) 未完成$').firstMatch(raw);
    if (nodeInc != null) {
      return cascadeNodeIncomplete(nodeInc.group(1)!);
    }
    final nodeNotUp = RegExp(r'^(.+) 未更新$').firstMatch(raw);
    if (nodeNotUp != null) {
      return cascadeNodeNotUpdated(nodeNotUp.group(1)!);
    }
    return raw;
  }

  // ---------------------------------------------------------------------------
  // 2. Registered Keyframe Rows (registered_keyframe_rows.dart)
  // ---------------------------------------------------------------------------

  String get keyframeSourceDocument => switch (locale) {
    StudioUiLocale.zhHans => '文档',
    StudioUiLocale.en => 'Doc',
    StudioUiLocale.ja => 'ドキュメント',
    StudioUiLocale.es => 'Doc',
    StudioUiLocale.ar => 'مستند',
  };

  String get keyframeSourceMotionCurve => switch (locale) {
    StudioUiLocale.zhHans => '曲线',
    StudioUiLocale.en => 'Curve',
    StudioUiLocale.ja => 'カーブ',
    StudioUiLocale.es => 'Curva',
    StudioUiLocale.ar => 'منحنى',
  };

  String get keyframeDisabledSuffix => switch (locale) {
    StudioUiLocale.zhHans => ' · 已停用',
    StudioUiLocale.en => ' · Disabled',
    StudioUiLocale.ja => ' · 無効',
    StudioUiLocale.es => ' · Desactivado',
    StudioUiLocale.ar => ' · معطل',
  };

  String docFieldDisplayName(String fieldKey, String fallbackId) {
    final localized = switch (locale) {
      StudioUiLocale.zhHans => _docFieldZh[fieldKey],
      StudioUiLocale.en => _docFieldEn[fieldKey],
      StudioUiLocale.ja => _docFieldJa[fieldKey],
      StudioUiLocale.es => _docFieldEs[fieldKey],
      StudioUiLocale.ar => _docFieldAr[fieldKey],
    };
    return localized ?? fallbackId;
  }

  String curvePropertyDisplayName(String? propertyId, String fallbackId) {
    if (propertyId == null) return fallbackId;
    final localized = switch (locale) {
      StudioUiLocale.zhHans => _curveZh[propertyId],
      StudioUiLocale.en => _curveEn[propertyId],
      StudioUiLocale.ja => _curveJa[propertyId],
      StudioUiLocale.es => _curveEs[propertyId],
      StudioUiLocale.ar => _curveAr[propertyId],
    };
    return localized ?? fallbackId;
  }

  String registeredRowLabel({
    required bool isDocumentSource,
    required String fieldId,
    required String? motionPropertyId,
    required int pointCount,
    required bool effectEnabled,
  }) {
    final base = isDocumentSource
        ? '$keyframeSourceDocument · ${docFieldDisplayName(fieldId.length > 4 ? fieldId.substring(4) : fieldId, fieldId)}'
        : '$keyframeSourceMotionCurve · ${curvePropertyDisplayName(motionPropertyId, fieldId)}';
    final disabled = effectEnabled ? '' : keyframeDisabledSuffix;
    return '$base · $pointCount$disabled';
  }

  static const _docFieldZh = <String, String>{
    'opacity.value': '不透明度 (opacity.value)',
    'transform2d.translateX': '位移 X (transform2d.translateX)',
    'transform2d.translateY': '位移 Y (transform2d.translateY)',
    'transform2d.scaleX': '缩放 X (transform2d.scaleX)',
    'transform2d.scaleY': '缩放 Y (transform2d.scaleY)',
    'transform2d.rotationDeg': '旋转 (transform2d.rotationDeg)',
    'transform2d.anchorX': '锚点 X (transform2d.anchorX)',
    'transform2d.anchorY': '锚点 Y (transform2d.anchorY)',
    'crop.left': '裁剪左 (crop.left)',
    'crop.top': '裁剪上 (crop.top)',
    'crop.right': '裁剪右 (crop.right)',
    'crop.bottom': '裁剪下 (crop.bottom)',
    'colorBasic.exposureStops': '曝光 (colorBasic.exposureStops)',
    'colorBasic.contrast': '对比度 (colorBasic.contrast)',
    'colorBasic.saturation': '饱和度 (colorBasic.saturation)',
    'mask.transform': '蒙版变换 (mask.transform)',
    'gain.gainDb': '增益 (gain.gainDb)',
  };

  static const _docFieldEn = <String, String>{
    'opacity.value': 'Opacity (opacity.value)',
    'transform2d.translateX': 'Translate X (transform2d.translateX)',
    'transform2d.translateY': 'Translate Y (transform2d.translateY)',
    'transform2d.scaleX': 'Scale X (transform2d.scaleX)',
    'transform2d.scaleY': 'Scale Y (transform2d.scaleY)',
    'transform2d.rotationDeg': 'Rotation (transform2d.rotationDeg)',
    'transform2d.anchorX': 'Anchor X (transform2d.anchorX)',
    'transform2d.anchorY': 'Anchor Y (transform2d.anchorY)',
    'crop.left': 'Crop Left (crop.left)',
    'crop.top': 'Crop Top (crop.top)',
    'crop.right': 'Crop Right (crop.right)',
    'crop.bottom': 'Crop Bottom (crop.bottom)',
    'colorBasic.exposureStops': 'Exposure (colorBasic.exposureStops)',
    'colorBasic.contrast': 'Contrast (colorBasic.contrast)',
    'colorBasic.saturation': 'Saturation (colorBasic.saturation)',
    'mask.transform': 'Mask Transform (mask.transform)',
    'gain.gainDb': 'Gain (gain.gainDb)',
  };

  static const _docFieldJa = <String, String>{
    'opacity.value': '不透明度 (opacity.value)',
    'transform2d.translateX': '移動 X (transform2d.translateX)',
    'transform2d.translateY': '移動 Y (transform2d.translateY)',
    'transform2d.scaleX': '拡大縮小 X (transform2d.scaleX)',
    'transform2d.scaleY': '拡大縮小 Y (transform2d.scaleY)',
    'transform2d.rotationDeg': '回転 (transform2d.rotationDeg)',
    'transform2d.anchorX': 'アンカー X (transform2d.anchorX)',
    'transform2d.anchorY': 'アンカー Y (transform2d.anchorY)',
    'crop.left': 'クロップ左 (crop.left)',
    'crop.top': 'クロップ上 (crop.top)',
    'crop.right': 'クロップ右 (crop.right)',
    'crop.bottom': 'クロップ下 (crop.bottom)',
    'colorBasic.exposureStops': '露出 (colorBasic.exposureStops)',
    'colorBasic.contrast': 'コントラスト (colorBasic.contrast)',
    'colorBasic.saturation': '彩度 (colorBasic.saturation)',
    'mask.transform': 'マスク変形 (mask.transform)',
    'gain.gainDb': 'ゲイン (gain.gainDb)',
  };

  static const _docFieldEs = <String, String>{
    'opacity.value': 'Opacidad (opacity.value)',
    'transform2d.translateX': 'Traslación X (transform2d.translateX)',
    'transform2d.translateY': 'Traslación Y (transform2d.translateY)',
    'transform2d.scaleX': 'Escala X (transform2d.scaleX)',
    'transform2d.scaleY': 'Escala Y (transform2d.scaleY)',
    'transform2d.rotationDeg': 'Rotación (transform2d.rotationDeg)',
    'transform2d.anchorX': 'Ancla X (transform2d.anchorX)',
    'transform2d.anchorY': 'Ancla Y (transform2d.anchorY)',
    'crop.left': 'Recorte izq. (crop.left)',
    'crop.top': 'Recorte sup. (crop.top)',
    'crop.right': 'Recorte der. (crop.right)',
    'crop.bottom': 'Recorte inf. (crop.bottom)',
    'colorBasic.exposureStops': 'Exposición (colorBasic.exposureStops)',
    'colorBasic.contrast': 'Contraste (colorBasic.contrast)',
    'colorBasic.saturation': 'Saturación (colorBasic.saturation)',
    'mask.transform': 'Transformación de máscara (mask.transform)',
    'gain.gainDb': 'Ganancia (gain.gainDb)',
  };

  static const _docFieldAr = <String, String>{
    'opacity.value': 'العتامة (opacity.value)',
    'transform2d.translateX': 'إزاحة X (transform2d.translateX)',
    'transform2d.translateY': 'إزاحة Y (transform2d.translateY)',
    'transform2d.scaleX': 'مقياس X (transform2d.scaleX)',
    'transform2d.scaleY': 'مقياس Y (transform2d.scaleY)',
    'transform2d.rotationDeg': 'التدوير (transform2d.rotationDeg)',
    'transform2d.anchorX': 'نقطة الارتكاز X (transform2d.anchorX)',
    'transform2d.anchorY': 'نقطة الارتكاز Y (transform2d.anchorY)',
    'crop.left': 'قص يسار (crop.left)',
    'crop.top': 'قص أعلى (crop.top)',
    'crop.right': 'قص يمين (crop.right)',
    'crop.bottom': 'قص أسفل (crop.bottom)',
    'colorBasic.exposureStops': 'التعريض (colorBasic.exposureStops)',
    'colorBasic.contrast': 'التباين (colorBasic.contrast)',
    'colorBasic.saturation': 'التشبع (colorBasic.saturation)',
    'mask.transform': 'تحويل القناع (mask.transform)',
    'gain.gainDb': 'الكسب (gain.gainDb)',
  };

  static const _curveZh = <String, String>{
    'opacity': '不透明度 (opacity)',
    'crop.left': '裁剪左 (crop.left)',
    'crop.right': '裁剪右 (crop.right)',
    'crop.top': '裁剪上 (crop.top)',
    'crop.bottom': '裁剪下 (crop.bottom)',
    'position.x': '位置 X (position.x)',
    'position.y': '位置 Y (position.y)',
    'anchor.x': '锚点 X (anchor.x)',
    'anchor.y': '锚点 Y (anchor.y)',
    'scale.x': '缩放 X (scale.x)',
    'scale.y': '缩放 Y (scale.y)',
    'rotation': '旋转 (rotation)',
    'audio.gainDb': '音频增益 (audio.gainDb)',
  };

  static const _curveEn = <String, String>{
    'opacity': 'Opacity (opacity)',
    'crop.left': 'Crop Left (crop.left)',
    'crop.right': 'Crop Right (crop.right)',
    'crop.top': 'Crop Top (crop.top)',
    'crop.bottom': 'Crop Bottom (crop.bottom)',
    'position.x': 'Position X (position.x)',
    'position.y': 'Position Y (position.y)',
    'anchor.x': 'Anchor X (anchor.x)',
    'anchor.y': 'Anchor Y (anchor.y)',
    'scale.x': 'Scale X (scale.x)',
    'scale.y': 'Scale Y (scale.y)',
    'rotation': 'Rotation (rotation)',
    'audio.gainDb': 'Audio Gain (audio.gainDb)',
  };

  static const _curveJa = <String, String>{
    'opacity': '不透明度 (opacity)',
    'crop.left': 'クロップ左 (crop.left)',
    'crop.right': 'クロップ右 (crop.right)',
    'crop.top': 'クロップ上 (crop.top)',
    'crop.bottom': 'クロップ下 (crop.bottom)',
    'position.x': '位置 X (position.x)',
    'position.y': '位置 Y (position.y)',
    'anchor.x': 'アンカー X (anchor.x)',
    'anchor.y': 'アンカー Y (anchor.y)',
    'scale.x': '拡大縮小 X (scale.x)',
    'scale.y': '拡大縮小 Y (scale.y)',
    'rotation': '回転 (rotation)',
    'audio.gainDb': '音声ゲイン (audio.gainDb)',
  };

  static const _curveEs = <String, String>{
    'opacity': 'Opacidad (opacity)',
    'crop.left': 'Recorte izq. (crop.left)',
    'crop.right': 'Recorte der. (crop.right)',
    'crop.top': 'Recorte sup. (crop.top)',
    'crop.bottom': 'Recorte inf. (crop.bottom)',
    'position.x': 'Posición X (position.x)',
    'position.y': 'Posición Y (position.y)',
    'anchor.x': 'Ancla X (anchor.x)',
    'anchor.y': 'Ancla Y (anchor.y)',
    'scale.x': 'Escala X (scale.x)',
    'scale.y': 'Escala Y (scale.y)',
    'rotation': 'Rotación (rotation)',
    'audio.gainDb': 'Ganancia de audio (audio.gainDb)',
  };

  static const _curveAr = <String, String>{
    'opacity': 'العتامة (opacity)',
    'crop.left': 'قص يسار (crop.left)',
    'crop.right': 'قص يمين (crop.right)',
    'crop.top': 'قص أعلى (crop.top)',
    'crop.bottom': 'قص أسفل (crop.bottom)',
    'position.x': 'الموضع X (position.x)',
    'position.y': 'الموضع Y (position.y)',
    'anchor.x': 'نقطة الارتكاز X (anchor.x)',
    'anchor.y': 'نقطة الارتكاز Y (anchor.y)',
    'scale.x': 'مقياس X (scale.x)',
    'scale.y': 'مقياس Y (scale.y)',
    'rotation': 'التدوير (rotation)',
    'audio.gainDb': 'كسب الصوت (audio.gainDb)',
  };

  // ---------------------------------------------------------------------------
  // 3. Inspector Raster Keyframe Controls (inspector_raster_keyframe_controls.dart)
  // ---------------------------------------------------------------------------

  String rasterPanelTitle(String effectType) {
    if (effectType == 'crop') {
      return switch (locale) {
        StudioUiLocale.zhHans => '裁剪光栅关键帧（crop）',
        StudioUiLocale.en => 'Crop Raster Keyframes (crop)',
        StudioUiLocale.ja => 'クロップラスターキーフレーム（crop）',
        StudioUiLocale.es => 'Fotogramas clave de recorte (crop)',
        StudioUiLocale.ar => 'إطارات القص النقطية (crop)',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => '基础调色光栅关键帧（colorBasic）',
      StudioUiLocale.en => 'Basic Color Raster Keyframes (colorBasic)',
      StudioUiLocale.ja => '基本カラーラスターキーフレーム（colorBasic）',
      StudioUiLocale.es => 'Fotogramas clave de color básico (colorBasic)',
      StudioUiLocale.ar => 'إطارات الألوان الأساسية النقطية (colorBasic)',
    };
  }

  String interpolationLabel(String mode) {
    if (mode == 'linear') {
      return switch (locale) {
        StudioUiLocale.zhHans => '线性',
        StudioUiLocale.en => 'Linear',
        StudioUiLocale.ja => 'リニア',
        StudioUiLocale.es => 'Lineal',
        StudioUiLocale.ar => 'خطي',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => '定格',
      StudioUiLocale.en => 'Hold',
      StudioUiLocale.ja => 'ホールド',
      StudioUiLocale.es => 'Mantener',
      StudioUiLocale.ar => 'ثابت',
    };
  }

  String get addKeyframeButton => switch (locale) {
    StudioUiLocale.zhHans => '写入关键帧',
    StudioUiLocale.en => 'Set Keyframe',
    StudioUiLocale.ja => 'キーフレームを設定',
    StudioUiLocale.es => 'Guardar fotograma',
    StudioUiLocale.ar => 'حفظ إطار مفتاحي',
  };

  String get removeKeyframeButton => switch (locale) {
    StudioUiLocale.zhHans => '移除关键帧',
    StudioUiLocale.en => 'Remove Keyframe',
    StudioUiLocale.ja => 'キーフレームを削除',
    StudioUiLocale.es => 'Eliminar fotograma',
    StudioUiLocale.ar => 'إزالة إطار مفتاحي',
  };

  String get clipNotFoundFeedback => switch (locale) {
    StudioUiLocale.zhHans => 'CLIP_NOT_FOUND：当前序列无可用视频片段',
    StudioUiLocale.en =>
      'CLIP_NOT_FOUND: No video clip available in the active sequence',
    StudioUiLocale.ja => 'CLIP_NOT_FOUND：現在のシーケンスに利用可能な動画クリップがありません',
    StudioUiLocale.es =>
      'CLIP_NOT_FOUND: No hay ningún clip de vídeo disponible en la secuencia activa',
    StudioUiLocale.ar =>
      'CLIP_NOT_FOUND: لا يوجد مقطع فيديو متاح في التسلسل الحالي',
  };

  String keyframeAddedOkMessage(String effectType, String param) =>
      switch (locale) {
        StudioUiLocale.zhHans => '已写入 $effectType.$param 关键帧',
        StudioUiLocale.en => 'Saved $effectType.$param keyframe',
        StudioUiLocale.ja => '$effectType.$param キーフレームを設定しました',
        StudioUiLocale.es => 'Fotograma clave $effectType.$param guardado',
        StudioUiLocale.ar => 'تم حفظ الإطار المفتاحي $effectType.$param',
      };

  String keyframeAddedUndoableFeedback(String effectType, String param) =>
      switch (locale) {
        StudioUiLocale.zhHans => '已写入 $effectType.$param 关键帧（可撤销）',
        StudioUiLocale.en => 'Saved $effectType.$param keyframe (undoable)',
        StudioUiLocale.ja => '$effectType.$param キーフレームを設定しました（元に戻せます）',
        StudioUiLocale.es =>
          'Fotograma clave $effectType.$param guardado (deshacible)',
        StudioUiLocale.ar =>
          'تم حفظ الإطار المفتاحي $effectType.$param (قابل للتراجع)',
      };

  String keyframeRemovedOkMessage(String effectType, String param) =>
      switch (locale) {
        StudioUiLocale.zhHans => '已移除 $effectType.$param 关键帧',
        StudioUiLocale.en => 'Removed $effectType.$param keyframe',
        StudioUiLocale.ja => '$effectType.$param キーフレームを削除しました',
        StudioUiLocale.es => 'Fotograma clave $effectType.$param eliminado',
        StudioUiLocale.ar => 'تمت إزالة الإطار المفتاحي $effectType.$param',
      };

  String keyframeRemovedUndoableFeedback(String effectType, String param) =>
      switch (locale) {
        StudioUiLocale.zhHans => '已移除 $effectType.$param 关键帧（可撤销）',
        StudioUiLocale.en => 'Removed $effectType.$param keyframe (undoable)',
        StudioUiLocale.ja => '$effectType.$param キーフレームを削除しました（元に戻せます）',
        StudioUiLocale.es =>
          'Fotograma clave $effectType.$param eliminado (deshacible)',
        StudioUiLocale.ar =>
          'تمت إزالة الإطار المفتاحي $effectType.$param (قابل للتراجع)',
      };

  static final RegExp _cjkCheck = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _techCodePattern = RegExp(r'\b[A-Z][A-Z0-9_]{2,}\b');

  String localizeEditFailure(String? errorCode, String rawMessage) {
    final trimmedRaw = rawMessage.trim();
    final extractedCode =
        (errorCode != null && errorCode.trim().isNotEmpty)
        ? errorCode.trim()
        : (_techCodePattern.firstMatch(trimmedRaw)?.group(0) ?? '');

    if (extractedCode == 'FIELD_LOCKED' ||
        trimmedRaw.contains('FIELD_LOCKED')) {
      if (locale == StudioUiLocale.zhHans && trimmedRaw.isNotEmpty) {
        return trimmedRaw.contains('FIELD_LOCKED')
            ? trimmedRaw
            : 'FIELD_LOCKED：$trimmedRaw';
      }
      return switch (locale) {
        StudioUiLocale.zhHans => 'FIELD_LOCKED：轨道或字段已锁定，工程未改动',
        StudioUiLocale.en =>
          'FIELD_LOCKED: Track or field is locked; project was not modified',
        StudioUiLocale.ja => 'FIELD_LOCKED：トラックまたは項目がロックされているため変更されませんでした',
        StudioUiLocale.es =>
          'FIELD_LOCKED: La pista o el campo está bloqueado; el proyecto no se modificó',
        StudioUiLocale.ar =>
          'FIELD_LOCKED: المسار أو الحقل مقفل؛ لم يتم تعديل المشروع',
      };
    }
    if (extractedCode == 'CLIP_NOT_FOUND' ||
        trimmedRaw.contains('CLIP_NOT_FOUND')) {
      return clipNotFoundFeedback;
    }

    // Preserve non-CJK custom/technical detail verbatim across all 5 locales,
    // ensuring any technical error code is never dropped.
    if (trimmedRaw.isNotEmpty && !_cjkCheck.hasMatch(trimmedRaw)) {
      if (extractedCode.isNotEmpty && !trimmedRaw.contains(extractedCode)) {
        return '$extractedCode: $trimmedRaw';
      }
      return trimmedRaw;
    }

    if (locale == StudioUiLocale.zhHans) {
      if (extractedCode.isNotEmpty && !trimmedRaw.contains(extractedCode)) {
        return trimmedRaw.isEmpty
            ? extractedCode
            : '$extractedCode：$trimmedRaw';
      }
      return trimmedRaw;
    }

    if (extractedCode.isNotEmpty) {
      return switch (locale) {
        StudioUiLocale.zhHans => trimmedRaw,
        StudioUiLocale.en =>
          '$extractedCode: Edit rejected; project was not modified',
        StudioUiLocale.ja => '$extractedCode：編集が拒否されました（プロジェクトは変更されていません）',
        StudioUiLocale.es =>
          '$extractedCode: Edición rechazada; el proyecto no se modificó',
        StudioUiLocale.ar => '$extractedCode: تم رفض التعديل؛ لم يتم تعديل المشروع',
      };
    }
    return trimmedRaw;
  }
}

/// Compact, theme-aware, RTL-safe status badge for EffectDependencyCascade
/// with permanent pure-technical LTR guard `c50_effect_cascade_technical_ltr`.
class EffectCascadeTechnicalStatusBadge extends StatelessWidget {
  const EffectCascadeTechnicalStatusBadge({
    super.key,
    required this.status,
    required this.technicalToken,
    this.statusMessage,
  });

  final CascadeStatusKey status;
  final String technicalToken;
  final String? statusMessage;

  static const Key technicalLtrKey = Key('c50_effect_cascade_technical_ltr');

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = CascadeKeyframeRaster3PanelsStrings.of(context);
    final label = i18n.cascadeStatusLabel(status);
    final detail = statusMessage == null
        ? null
        : i18n.localizeCascadeText(statusMessage!);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Color(palette.textPrimary),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Directionality(
            key: technicalLtrKey,
            textDirection: TextDirection.ltr,
            child: Text(
              technicalToken,
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 11,
              ),
            ),
          ),
          if (detail != null && detail.isNotEmpty)
            Text(
              detail,
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 11,
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact, theme-aware, RTL-safe row badge for RegisteredKeyframeRow
/// with permanent pure-technical LTR guard `c50_registered_keyframe_technical_ltr`.
class RegisteredKeyframeTechnicalBadge extends StatelessWidget {
  const RegisteredKeyframeTechnicalBadge({
    super.key,
    required this.isDocumentSource,
    required this.fieldId,
    this.motionPropertyId,
    required this.pointCount,
    this.effectEnabled = true,
  });

  final bool isDocumentSource;
  final String fieldId;
  final String? motionPropertyId;
  final int pointCount;
  final bool effectEnabled;

  static const Key technicalLtrKey = Key(
    'c50_registered_keyframe_technical_ltr',
  );

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = CascadeKeyframeRaster3PanelsStrings.of(context);
    final label = i18n.registeredRowLabel(
      isDocumentSource: isDocumentSource,
      fieldId: fieldId,
      motionPropertyId: motionPropertyId,
      pointCount: pointCount,
      effectEnabled: effectEnabled,
    );
    final pureKey = motionPropertyId ?? fieldId;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Color(palette.surface),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Color(palette.textPrimary),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          Directionality(
            key: technicalLtrKey,
            textDirection: TextDirection.ltr,
            child: Text(
              pureKey,
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
