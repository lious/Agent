/// Playback performance + J-K-L shuttle HUD for the default workbench.
/// Web-safe: no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Compact strip between the preview stage and timeline dock.
///
/// Shows target FPS, discrete J-K-L rates (-2x/-1x/pause/1x/2x), playback
/// source (proxy vs master), prerender hit rate, and background scheduler
/// status. All interactive controls carry Semantics labels.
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
    final decision = session.currentPlaybackDecision();
    final sourceLabel = decision.usingProxy ? '代理' : '原始母版';
    final totalSeg = session.preRenderValidCount + session.preRenderStaleCount;
    final hitPct = totalSeg == 0
        ? 0
        : ((session.preRenderValidCount / totalSeg) * 100).round();
    final schedulerShort = session.backgroundSchedulerNote == null
        ? '调度未初始化'
        : (session.backgroundSchedulerSimPlaying ? '播放中暂停' : '空闲可跑');
    final theme = Theme.of(context);

    return Material(
      key: const Key('playback-perf-hud-strip'),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Semantics(
        container: true,
        label:
            '回放性能条：目标 ${session.previewTargetFps} FPS，'
            '变速 ${session.shuttleRateHudLabel}，'
            '回放源 $sourceLabel，'
            '预渲染命中 $hitPct%，'
            '后台调度 $schedulerShort',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Icon(Icons.speed, size: 18, color: Colors.teal.shade700),
              const SizedBox(width: 6),
              Text(
                key: const Key('playback-perf-hud-fps'),
                '目标 ${session.previewTargetFps} FPS',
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
                '当前：${session.shuttleRateHudLabel}',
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
                style: TextStyle(color: Colors.green.shade700, fontSize: 12),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  key: const Key('playback-perf-hud-scheduler'),
                  '调度：$schedulerShort'
                  '${session.backgroundSchedulerPendingCount > 0 ? " · 待跑 ${session.backgroundSchedulerPendingCount}" : ""}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
