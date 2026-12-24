/// Playback performance + J-K-L shuttle HUD for the default workbench.
/// Web-safe: no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Compact strip between the preview stage and timeline dock.
///
/// Shows target FPS chips, adaptive preview quality, frame-budget / drop
/// state, prefetch count, discrete J-K-L rates (-2x/-1x/pause/1x/2x),
/// playback source (proxy vs master), prerender hit rate, and background
/// scheduler status. The strip stays a single row and scrolls horizontally
/// on narrow shells so the timeline dock does not grow vertically. All
/// interactive controls carry Semantics labels.
class PlaybackPerfHudStrip extends StatelessWidget {
  const PlaybackPerfHudStrip({super.key, required this.session});

  final DesktopWorkbenchSession session;

  /// Chip face text (must stay unique vs render-queue 「暂停」 button).
  static String _rateChipLabel(int rate) {
    if (rate == 0) return '0x';
    final sign = rate < 0 ? '-' : '';
    return '$sign${rate.abs()}x';
  }

  /// Spoken / status label preferred by ADR 0420 (−2x/−1x/暂停/1x/2x).
  static String _rateSpokenLabel(int rate) {
    if (rate == 0) return '暂停';
    return _rateChipLabel(rate);
  }

  @override
  Widget build(BuildContext context) {
    // L3/G56: real composite samples arrive as session notifications; the HUD
    // listens itself so dropped / quality text updates inline wherever hosted.
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => _buildStrip(context),
    );
  }

  Widget _buildStrip(BuildContext context) {
    final sourceLabel = session.playbackSourceHudLabel;
    final totalSeg = session.preRenderValidCount + session.preRenderStaleCount;
    final hitPct = totalSeg == 0
        ? 0
        : ((session.preRenderValidCount / totalSeg) * 100).round();
    final schedulerShort = session.backgroundSchedulerNote == null
        ? '调度未初始化'
        : (session.backgroundSchedulerPlaybackSignal ? '播放中暂停' : '空闲可跑');
    final theme = Theme.of(context);

    return Material(
      key: const Key('playback-perf-hud-strip'),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Semantics(
        container: true,
        label:
            '回放性能条：目标 ${session.previewTargetFps} FPS，'
            '画质 ${session.playbackPreviewQuality.wireName}，'
            '前瞻 ${session.playbackPrefetchCount}，'
            '变速 ${session.shuttleRateHudLabel}，'
            '回放源 $sourceLabel，'
            '预渲染命中 $hitPct%，'
            '后台调度 $schedulerShort'
            '${session.playbackBudgetNote == null ? "" : "，${session.playbackBudgetNote}"}',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Icon(Icons.speed, size: 18, color: const Color(EditingBayTokens.accent)),
                const SizedBox(width: 6),
                Text(
                  key: const Key('playback-perf-hud-fps'),
                  '目标 ${session.previewTargetFps} FPS',
                  style: theme.textTheme.bodySmall,
                ),
                for (final fps
                    in DesktopWorkbenchSession.kPreviewTargetFpsChoices)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Semantics(
                      button: true,
                      label: '切换目标帧率为 $fps FPS',
                      selected: session.previewTargetFps == fps,
                      child: FilterChip(
                        key: Key('playback-perf-hud-fps-$fps'),
                        label: Text('$fps'),
                        selected: session.previewTargetFps == fps,
                        onSelected: (_) => session.setPreviewTargetFps(fps),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                Text(
                  key: const Key('playback-perf-hud-quality'),
                  '画质 ${session.playbackPreviewQuality.wireName}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
                Text(
                  key: const Key('playback-perf-hud-budget'),
                  session.playbackCompositeSampleCount == 0
                      ? '掉帧 暂无真实合成样本'
                      : '掉帧 ${session.playbackDroppedStreak}'
                          ' · 跳过 ${session.playbackDroppedDeliveryFramesTotal}'
                          '${session.playbackShouldSkip ? " 跳帧" : " 稳"}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  key: const Key('playback-perf-hud-prefetch'),
                  '前瞻 ${session.playbackPrefetchCount}',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 12),
                Text('J-K-L', style: theme.textTheme.labelSmall),
                const SizedBox(width: 6),
                for (final rate in DesktopWorkbenchSession.kShuttleHudRates)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Semantics(
                      button: true,
                      label: '切换变速为 ${_rateSpokenLabel(rate)}',
                      selected: session.shuttleRate == rate,
                      child: FilterChip(
                        key: Key('playback-perf-hud-rate-$rate'),
                        label: Text(_rateChipLabel(rate)),
                        selected: session.shuttleRate == rate,
                        onSelected: (_) => session.setShuttleRateHud(rate),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                Text(
                  key: const Key('playback-perf-hud-rate-status'),
                  session.shuttlePictureOnlyHudNote.isEmpty
                      ? '当前：${session.shuttleRateHudLabel}'
                      : '当前：${session.shuttleRateHudLabel}（${session.shuttlePictureOnlyHudNote}）',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
                Text(
                  key: const Key('playback-perf-hud-source'),
                  '回放源：$sourceLabel',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 12),
                Text(
                  key: const Key('playback-perf-hud-prerender'),
                  '预渲染：绿 ${session.preRenderValidCount}/$totalSeg（$hitPct%）',
                  style: TextStyle(color: const Color(EditingBayTokens.statusOk), fontSize: 12),
                ),
                Text(
                  key: const Key('playback-perf-hud-scheduler'),
                  '调度：$schedulerShort'
                  '${session.backgroundSchedulerPendingCount > 0 ? " · 待跑 ${session.backgroundSchedulerPendingCount}" : ""}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
