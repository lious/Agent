/// Playback performance + J-K-L shuttle HUD for the default workbench.
/// Web-safe: no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/playback_controls_i18n.dart';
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
    final palette = EditingBayPalette.of(context);
    final i18n = PlaybackControlsI18n.of(context);
    final sourceLabel = session.playbackSourceHudLabel;
    final totalSeg = session.preRenderValidCount + session.preRenderStaleCount;
    final hitPct = totalSeg == 0
        ? 0
        : ((session.preRenderValidCount / totalSeg) * 100).round();
    final schedulerShort = i18n.schedulerShort(
      initialized: session.backgroundSchedulerNote != null,
      playing: session.backgroundSchedulerPlaybackSignal,
    );
    final theme = Theme.of(context);

    return Material(
      key: const Key('playback-perf-hud-strip'),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Semantics(
        container: true,
        label:
            '${i18n.perfStripPrefix()}：${i18n.targetFpsLabel(session.previewTargetFps)}，'
            '${i18n.qualityLabel(session.playbackPreviewQuality.wireName)}，'
            '${i18n.prefetchLabel(session.playbackPrefetchCount)}，'
            '${i18n.currentShuttle(session.shuttleRateHudLabel, session.shuttleRate, session.shuttlePictureOnlyHudNote)}，'
            '${i18n.playbackSource(sourceLabel)}，'
            '${i18n.prerenderLabel(session.preRenderValidCount, totalSeg, hitPct)}，'
            '${i18n.schedulerLine(schedulerShort, session.backgroundSchedulerPendingCount)}'
            '${session.playbackBudgetNote == null ? "" : "，${session.playbackBudgetNote}"}',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Icon(Icons.speed, size: 18, color: Color(palette.accent)),
                const SizedBox(width: 6),
                Directionality(
                  key: const Key('a46-perf-hud-technical-ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    key: const Key('playback-perf-hud-fps'),
                    i18n.targetFpsLabel(session.previewTargetFps),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                for (final fps
                    in DesktopWorkbenchSession.kPreviewTargetFpsChoices)
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Semantics(
                      button: true,
                      label: i18n.switchTargetFpsSemantic(fps),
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
                  i18n.qualityLabel(session.playbackPreviewQuality.wireName),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
                Text(
                  key: const Key('playback-perf-hud-budget'),
                  session.playbackCompositeSampleCount == 0
                      ? i18n.budgetNoSamples()
                      : i18n.budgetLive(
                          droppedStreak: session.playbackDroppedStreak,
                          droppedTotal:
                              session.playbackDroppedDeliveryFramesTotal,
                          shouldSkip: session.playbackShouldSkip,
                        ),
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  key: const Key('playback-perf-hud-prefetch'),
                  i18n.prefetchLabel(session.playbackPrefetchCount),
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
                      label: i18n.switchShuttleSemantic(
                        i18n.rateSpoken(rate, _rateChipLabel(rate)),
                      ),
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
                  i18n.currentShuttle(
                    session.shuttleRateHudLabel,
                    session.shuttleRate,
                    session.shuttlePictureOnlyHudNote,
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
                Text(
                  key: const Key('playback-perf-hud-source'),
                  i18n.playbackSource(sourceLabel),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 12),
                Text(
                  key: const Key('playback-perf-hud-prerender'),
                  i18n.prerenderLabel(
                    session.preRenderValidCount,
                    totalSeg,
                    hitPct,
                  ),
                  style: TextStyle(color: Color(palette.statusOk), fontSize: 12),
                ),
                Text(
                  key: const Key('playback-perf-hud-scheduler'),
                  i18n.schedulerLine(
                    schedulerShort,
                    session.backgroundSchedulerPendingCount,
                  ),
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
