/// Slice A46 (2027-01-01): 5-locale (zh-CN / en / ja / es / ar) localization
/// helper for SnapControls, PlaybackPerfHudStrip, WorkbenchTransportBar,
/// and InspectorSpeedCurveEditor.
///
/// Web-safe pure Flutter/Dart: no `dart:io`, no `dart:ffi`, no `dart:isolate`,
/// no `dart:html`, no `flutter/material.dart`, no barrel imports.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

final class PlaybackControlsI18n {
  const PlaybackControlsI18n(
    this.locale, {
    required this.hasLocaleScope,
  });

  final StudioUiLocale locale;
  final bool hasLocaleScope;

  static PlaybackControlsI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return PlaybackControlsI18n(
      store?.locale ?? StudioUiLocale.zhHans,
      hasLocaleScope: store != null,
    );
  }

  StudioUiLocale get _enDefaultLocale =>
      hasLocaleScope ? locale : StudioUiLocale.en;

  // --- WorkbenchTransportBar ---
  String exportButton() => switch (_enDefaultLocale) {
    StudioUiLocale.zhHans => '导出',
    StudioUiLocale.en => 'Export',
    StudioUiLocale.ja => '書き出し',
    StudioUiLocale.es => 'Exportar',
    StudioUiLocale.ar => 'تصدير',
  };

  String undoSemantic() => switch (locale) {
    StudioUiLocale.zhHans => '撤销',
    StudioUiLocale.en => 'Undo',
    StudioUiLocale.ja => '元に戻す',
    StudioUiLocale.es => 'Deshacer',
    StudioUiLocale.ar => 'تراجع',
  };

  String redoSemantic() => switch (locale) {
    StudioUiLocale.zhHans => '重做',
    StudioUiLocale.en => 'Redo',
    StudioUiLocale.ja => 'やり直し',
    StudioUiLocale.es => 'Rehacer',
    StudioUiLocale.ar => 'إعادة',
  };

  // --- PlaybackPerfHudStrip ---
  String perfStripPrefix() => switch (locale) {
    StudioUiLocale.zhHans => '回放性能条',
    StudioUiLocale.en => 'Playback perf HUD',
    StudioUiLocale.ja => '再生パフォーマンスバー',
    StudioUiLocale.es => 'Barra de rendimiento',
    StudioUiLocale.ar => 'شريط أداء التشغيل',
  };

  String targetFpsLabel(int fps) => switch (locale) {
    StudioUiLocale.zhHans => '目标 $fps FPS',
    StudioUiLocale.en => 'Target $fps FPS',
    StudioUiLocale.ja => '目標 $fps FPS',
    StudioUiLocale.es => 'Objetivo $fps FPS',
    StudioUiLocale.ar => 'الهدف $fps FPS',
  };

  String switchTargetFpsSemantic(int fps) => switch (locale) {
    StudioUiLocale.zhHans => '切换目标帧率为 $fps FPS',
    StudioUiLocale.en => 'Switch target FPS to $fps',
    StudioUiLocale.ja => '目標フレームレートを $fps FPS に切替',
    StudioUiLocale.es => 'Cambiar FPS objetivo a $fps',
    StudioUiLocale.ar => 'تبديل معدل الإطارات المستهدف إلى $fps FPS',
  };

  String qualityLabel(String wireName) => switch (locale) {
    StudioUiLocale.zhHans => '画质 $wireName',
    StudioUiLocale.en => 'Quality $wireName',
    StudioUiLocale.ja => '画質 $wireName',
    StudioUiLocale.es => 'Calidad $wireName',
    StudioUiLocale.ar => 'الجودة $wireName',
  };

  String budgetNoSamples() => switch (locale) {
    StudioUiLocale.zhHans => '掉帧 暂无真实合成样本',
    StudioUiLocale.en => 'Drops: no live composite samples',
    StudioUiLocale.ja => 'ドロップ：合成サンプルなし',
    StudioUiLocale.es => 'Caídos: sin muestras reales',
    StudioUiLocale.ar => 'الإطارات المفقودة: لا توجد عينات حية',
  };

  String budgetLive({
    required int droppedStreak,
    required int droppedTotal,
    required bool shouldSkip,
  }) => switch (locale) {
    StudioUiLocale.zhHans =>
      '掉帧 $droppedStreak · 跳过 $droppedTotal${shouldSkip ? " 跳帧" : " 稳"}',
    StudioUiLocale.en =>
      'Drops $droppedStreak · Skipped $droppedTotal${shouldSkip ? " skip" : " steady"}',
    StudioUiLocale.ja =>
      'ドロップ $droppedStreak · スキップ $droppedTotal${shouldSkip ? " スキップ" : " 安定"}',
    StudioUiLocale.es =>
      'Caídos $droppedStreak · Omitidos $droppedTotal${shouldSkip ? " salto" : " estable"}',
    StudioUiLocale.ar =>
      'مفقود $droppedStreak · متخطى $droppedTotal${shouldSkip ? " تخطي" : " مستقر"}',
  };

  String prefetchLabel(int count) => switch (locale) {
    StudioUiLocale.zhHans => '前瞻 $count',
    StudioUiLocale.en => 'Prefetch $count',
    StudioUiLocale.ja => '先読み $count',
    StudioUiLocale.es => 'Precarga $count',
    StudioUiLocale.ar => 'جلب مسبق $count',
  };

  String rateSpoken(int rate, String chipLabel) => rate == 0
      ? switch (locale) {
          StudioUiLocale.zhHans => '暂停',
          StudioUiLocale.en => 'Paused',
          StudioUiLocale.ja => '一時停止',
          StudioUiLocale.es => 'Pausa',
          StudioUiLocale.ar => 'متوقف',
        }
      : chipLabel;

  String switchShuttleSemantic(String spoken) => switch (locale) {
    StudioUiLocale.zhHans => '切换变速为 $spoken',
    StudioUiLocale.en => 'Switch shuttle rate to $spoken',
    StudioUiLocale.ja => 'シャトル速度を $spoken に切替',
    StudioUiLocale.es => 'Cambiar velocidad a $spoken',
    StudioUiLocale.ar => 'تبديل سرعة التنقل إلى $spoken',
  };

  String currentShuttle(String rawLabel, int rate, String pictureOnlyNote) {
    final displayRate =
        locale == StudioUiLocale.zhHans ? rawLabel : rateSpoken(rate, rawLabel);
    final localizedNote = pictureOnlyNote.isEmpty
        ? ''
        : (locale == StudioUiLocale.zhHans
              ? '（$pictureOnlyNote）'
              : switch (locale) {
                  StudioUiLocale.zhHans => '（$pictureOnlyNote）',
                  StudioUiLocale.en => ' (picture only)',
                  StudioUiLocale.ja => '（映像のみ）',
                  StudioUiLocale.es => ' (solo imagen)',
                  StudioUiLocale.ar => ' (صورة فقط)',
                });
    return switch (locale) {
      StudioUiLocale.zhHans => '当前：$displayRate$localizedNote',
      StudioUiLocale.en => 'Rate: $displayRate$localizedNote',
      StudioUiLocale.ja => '現在：$displayRate$localizedNote',
      StudioUiLocale.es => 'Actual: $displayRate$localizedNote',
      StudioUiLocale.ar => 'الحالي: $displayRate$localizedNote',
    };
  }

  String playbackSource(String rawSource) {
    if (locale == StudioUiLocale.zhHans) return '回放源：$rawSource';
    final isProxy = rawSource.contains('代理') && !rawSource.contains('回退母版');
    final isFallback = rawSource.contains('回退母版');
    final translated = isFallback
        ? switch (locale) {
            StudioUiLocale.zhHans => rawSource,
            StudioUiLocale.en => 'Master (proxy unready, fallback)',
            StudioUiLocale.ja => 'マスター（プロキシ未準備・フォールバック）',
            StudioUiLocale.es => 'Máster (proxy no listo, respaldo)',
            StudioUiLocale.ar => 'الأصل (البديل غير جاهز، رجوع للأصل)',
          }
        : isProxy
        ? switch (locale) {
            StudioUiLocale.zhHans => rawSource,
            StudioUiLocale.en => 'Proxy',
            StudioUiLocale.ja => 'プロキシ',
            StudioUiLocale.es => 'Proxy',
            StudioUiLocale.ar => 'بروكسي',
          }
        : switch (locale) {
            StudioUiLocale.zhHans => rawSource,
            StudioUiLocale.en => 'Master',
            StudioUiLocale.ja => 'マスター',
            StudioUiLocale.es => 'Máster',
            StudioUiLocale.ar => 'الأصل',
          };
    return switch (locale) {
      StudioUiLocale.zhHans => '回放源：$translated',
      StudioUiLocale.en => 'Source: $translated',
      StudioUiLocale.ja => '再生ソース：$translated',
      StudioUiLocale.es => 'Fuente: $translated',
      StudioUiLocale.ar => 'المصدر: $translated',
    };
  }

  String prerenderLabel(int valid, int total, int hitPct) => switch (locale) {
    StudioUiLocale.zhHans => '预渲染：绿 $valid/$total（$hitPct%）',
    StudioUiLocale.en => 'Prerender: $valid/$total ($hitPct%)',
    StudioUiLocale.ja => 'プリレンダー：$valid/$total（$hitPct%）',
    StudioUiLocale.es => 'Prerrender: $valid/$total ($hitPct%)',
    StudioUiLocale.ar => 'التصيير المسبق: $valid/$total ($hitPct%)',
  };

  String schedulerShort({required bool initialized, required bool playing}) {
    if (!initialized) {
      return switch (locale) {
        StudioUiLocale.zhHans => '调度未初始化',
        StudioUiLocale.en => 'Uninit',
        StudioUiLocale.ja => '未初期化',
        StudioUiLocale.es => 'Sin iniciar',
        StudioUiLocale.ar => 'غير مهيأ',
      };
    }
    if (playing) {
      return switch (locale) {
        StudioUiLocale.zhHans => '播放中暂停',
        StudioUiLocale.en => 'Paused on play',
        StudioUiLocale.ja => '再生中一時停止',
        StudioUiLocale.es => 'Pausado al reproducir',
        StudioUiLocale.ar => 'متوقف أثناء التشغيل',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => '空闲可跑',
      StudioUiLocale.en => 'Idle ready',
      StudioUiLocale.ja => '待機中',
      StudioUiLocale.es => 'Listo',
      StudioUiLocale.ar => 'جاهز',
    };
  }

  String schedulerLine(String shortStatus, int pending) {
    final pendingSuffix = pending > 0
        ? switch (locale) {
            StudioUiLocale.zhHans => ' · 待跑 $pending',
            StudioUiLocale.en => ' · queued $pending',
            StudioUiLocale.ja => ' · 待機 $pending',
            StudioUiLocale.es => ' · en cola $pending',
            StudioUiLocale.ar => ' · بالانتظار $pending',
          }
        : '';
    return switch (locale) {
      StudioUiLocale.zhHans => '调度：$shortStatus$pendingSuffix',
      StudioUiLocale.en => 'Scheduler: $shortStatus$pendingSuffix',
      StudioUiLocale.ja => 'スケジューラ：$shortStatus$pendingSuffix',
      StudioUiLocale.es => 'Planificador: $shortStatus$pendingSuffix',
      StudioUiLocale.ar => 'المجدول: $shortStatus$pendingSuffix',
    };
  }

  // --- InspectorSpeedCurveEditor ---
  String speedCurveHeader() => switch (locale) {
    StudioUiLocale.zhHans => '变速曲线（studio.fx/speedCurve@1.0.0）',
    StudioUiLocale.en => 'Speed Curve (studio.fx/speedCurve@1.0.0)',
    StudioUiLocale.ja => '速度カーブ（studio.fx/speedCurve@1.0.0）',
    StudioUiLocale.es => 'Curva de velocidad (studio.fx/speedCurve@1.0.0)',
    StudioUiLocale.ar => 'منحنى السرعة (studio.fx/speedCurve@1.0.0)',
  };

  String speedCurveLatch(bool admitted) => switch (locale) {
    StudioUiLocale.zhHans =>
      admitted ? '门闩：curvePointEditing = admitted' : '门闩：curvePointEditing 未打开',
    StudioUiLocale.en =>
      admitted ? 'Gate: curvePointEditing = admitted' : 'Gate: curvePointEditing closed',
    StudioUiLocale.ja =>
      admitted ? 'ゲート：curvePointEditing = admitted' : 'ゲート：curvePointEditing 未開放',
    StudioUiLocale.es =>
      admitted ? 'Compuerta: curvePointEditing = admitted' : 'Compuerta: curvePointEditing cerrada',
    StudioUiLocale.ar =>
      admitted ? 'البوابة: curvePointEditing = admitted' : 'البوابة: curvePointEditing مغلقة',
  };

  String speedCurveNoClip() => switch (locale) {
    StudioUiLocale.zhHans => '当前：未选择片段',
    StudioUiLocale.en => 'Current: no clip selected',
    StudioUiLocale.ja => '現在：クリップ未選択',
    StudioUiLocale.es => 'Actual: sin clip seleccionado',
    StudioUiLocale.ar => 'الحالي: لا يوجد مقطع محدد',
  };

  String speedCurveClipStatus(String clipId, int? pointCount) {
    if (pointCount == null) {
      return switch (locale) {
        StudioUiLocale.zhHans => '当前片段 $clipId：恒定速率（未挂载曲线）',
        StudioUiLocale.en => 'Clip $clipId: constant speed (no curve)',
        StudioUiLocale.ja => 'クリップ $clipId：定速（カーブ未適用）',
        StudioUiLocale.es => 'Clip $clipId: velocidad constante (sin curva)',
        StudioUiLocale.ar => 'المقطع $clipId: سرعة ثابتة (بدون منحنى)',
      };
    }
    return switch (locale) {
      StudioUiLocale.zhHans => '当前片段 $clipId：已挂载曲线 · $pointCount 点',
      StudioUiLocale.en => 'Clip $clipId: curve attached · $pointCount pts',
      StudioUiLocale.ja => 'クリップ $clipId：カーブ適用済み · $pointCount 点',
      StudioUiLocale.es => 'Clip $clipId: curva adjunta · $pointCount pts',
      StudioUiLocale.ar => 'المقطع $clipId: منحنى مُرفق · $pointCount نقطة',
    };
  }

  String speedCurveTrackLocked() => switch (locale) {
    StudioUiLocale.zhHans => '视频轨已锁定：写入/移除将被拒绝（FIELD_LOCKED）',
    StudioUiLocale.en => 'Video track locked: write/remove rejected (FIELD_LOCKED)',
    StudioUiLocale.ja => 'ビデオトラック保護中：変更・削除不可（FIELD_LOCKED）',
    StudioUiLocale.es => 'Pista de video bloqueada: rechazado (FIELD_LOCKED)',
    StudioUiLocale.ar => 'مسار الفيديو مقفل: مرفوض (FIELD_LOCKED)',
  };

  String speedCurvePresetLabel(String id, String zhFallback) =>
      locale == StudioUiLocale.zhHans
          ? zhFallback
          : switch (id) {
              'constant' => switch (locale) {
                StudioUiLocale.zhHans => zhFallback,
                StudioUiLocale.en => 'Constant',
                StudioUiLocale.ja => '等速',
                StudioUiLocale.es => 'Constante',
                StudioUiLocale.ar => 'ثابت',
              },
              'ease-in-accel' => switch (locale) {
                StudioUiLocale.zhHans => zhFallback,
                StudioUiLocale.en => 'Ease-in Accel',
                StudioUiLocale.ja => '緩やか加速',
                StudioUiLocale.es => 'Aceleración suave',
                StudioUiLocale.ar => 'تسارع تدريجي',
              },
              'climax-slow' => switch (locale) {
                StudioUiLocale.zhHans => zhFallback,
                StudioUiLocale.en => 'Climax Slow',
                StudioUiLocale.ja => 'クライマックス減速',
                StudioUiLocale.es => 'Clímax lento',
                StudioUiLocale.ar => 'تباطؤ الذروة',
              },
              'montage-cut' => switch (locale) {
                StudioUiLocale.zhHans => zhFallback,
                StudioUiLocale.en => 'Montage Cut',
                StudioUiLocale.ja => 'モンタージュ',
                StudioUiLocale.es => 'Montaje rápido',
                StudioUiLocale.ar => 'مونتاج سريع',
              },
              'hero-moment' => switch (locale) {
                StudioUiLocale.zhHans => zhFallback,
                StudioUiLocale.en => 'Hero Moment',
                StudioUiLocale.ja => 'ヒーローモーメント',
                StudioUiLocale.es => 'Momento héroe',
                StudioUiLocale.ar => 'لحظة بطولية',
              },
              'bullet-time' => switch (locale) {
                StudioUiLocale.zhHans => zhFallback,
                StudioUiLocale.en => 'Bullet Time',
                StudioUiLocale.ja => 'バレットタイム',
                StudioUiLocale.es => 'Tiempo bala',
                StudioUiLocale.ar => 'وقت الرصاصة',
              },
              _ => zhFallback,
            };

  String speedCurvePointUField() => switch (locale) {
    StudioUiLocale.zhHans => 'u（片段局部时间）',
    StudioUiLocale.en => 'u (clip local time)',
    StudioUiLocale.ja => 'u（クリップ局所時間）',
    StudioUiLocale.es => 'u (tiempo local)',
    StudioUiLocale.ar => 'u (الوقت المحلي)',
  };

  String speedCurveDeletePointTooltip() => switch (locale) {
    StudioUiLocale.zhHans => '删除控制点',
    StudioUiLocale.en => 'Delete control point',
    StudioUiLocale.ja => '制御点を削除',
    StudioUiLocale.es => 'Eliminar punto',
    StudioUiLocale.ar => 'حذف نقطة التحكم',
  };

  String speedCurveAddPoint() => switch (locale) {
    StudioUiLocale.zhHans => '添加控制点',
    StudioUiLocale.en => 'Add point',
    StudioUiLocale.ja => '制御点を追加',
    StudioUiLocale.es => 'Añadir punto',
    StudioUiLocale.ar => 'إضافة نقطة',
  };

  String speedCurveApply() => switch (locale) {
    StudioUiLocale.zhHans => '应用',
    StudioUiLocale.en => 'Apply',
    StudioUiLocale.ja => '適用',
    StudioUiLocale.es => 'Aplicar',
    StudioUiLocale.ar => 'تطبيق',
  };

  String speedCurveRemove() => switch (locale) {
    StudioUiLocale.zhHans => '移除曲线',
    StudioUiLocale.en => 'Remove curve',
    StudioUiLocale.ja => 'カーブを削除',
    StudioUiLocale.es => 'Quitar curva',
    StudioUiLocale.ar => 'إزالة المنحنى',
  };

  String speedCurveRemoveTransitionAndApply() => switch (locale) {
    StudioUiLocale.zhHans => '移除冲突转场并应用变速曲线',
    StudioUiLocale.en => 'Remove conflicting transition & apply curve',
    StudioUiLocale.ja => '競合トランジションを削除して適用',
    StudioUiLocale.es => 'Quitar transición en conflicto y aplicar',
    StudioUiLocale.ar => 'إزالة الانتقال المتعارض وتطبيق المنحنى',
  };

  String speedCurveClipNotFound() => switch (locale) {
    StudioUiLocale.zhHans => '请先在时间线选中片段：CLIP_NOT_FOUND；工程未改动',
    StudioUiLocale.en => 'Select a clip on the timeline first: CLIP_NOT_FOUND; project unchanged',
    StudioUiLocale.ja => '先にクリップを選択してください：CLIP_NOT_FOUND（未変更）',
    StudioUiLocale.es => 'Selecciona un clip primero: CLIP_NOT_FOUND; sin cambios',
    StudioUiLocale.ar => 'اختر مقطعًا أولًا: CLIP_NOT_FOUND؛ دون تغيير',
  };

  String speedCurveInvalidPoints() => switch (locale) {
    StudioUiLocale.zhHans =>
      '变速曲线点列无法解析（u/rate 须为有理数，点数 2…64）：UNSUPPORTED_EDIT_TECHNIQUE；工程未改动',
    StudioUiLocale.en =>
      'Cannot parse speed curve points (rational u/rate, 2..64 pts): UNSUPPORTED_EDIT_TECHNIQUE; project unchanged',
    StudioUiLocale.ja =>
      '速度カーブ点列を解析できません（有理数、2〜64点）：UNSUPPORTED_EDIT_TECHNIQUE（未変更）',
    StudioUiLocale.es =>
      'No se pueden analizar los puntos (racionales, 2..64): UNSUPPORTED_EDIT_TECHNIQUE; sin cambios',
    StudioUiLocale.ar =>
      'تعذر تحليل نقاط المنحنى (2..64 نقطة): UNSUPPORTED_EDIT_TECHNIQUE؛ دون تغيير',
  };
}
