/// Prefer-proxy switch, smart prerender status bar, and background idle
/// scheduler status bar for the default workbench.
/// 100% Web-safe (pure Flutter/Dart, EditingBayTokens, >=48x48dp touch targets,
/// zero popups).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ButtonStyle _barTextButtonStyle({
  required EditingBayPalette palette,
  bool emphasize = false,
}) {
  return TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    foregroundColor: Color(
      emphasize ? palette.accent : palette.textPrimary,
    ),
    disabledForegroundColor: Color(palette.disabled),
    textStyle: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );
}

Widget _barActionButton({
  required EditingBayPalette palette,
  required Key buttonKey,
  required String label,
  required VoidCallback? onPressed,
  bool emphasize = false,
}) {
  return MergeSemantics(
    child: Semantics(
      button: true,
      enabled: onPressed != null,
      child: TextButton(
        key: buttonKey,
        style: _barTextButtonStyle(palette: palette, emphasize: emphasize),
        onPressed: onPressed,
        child: Text(label),
      ),
    ),
  );
}

Widget _editingBayFilterChip({
  required EditingBayPalette palette,
  required Key chipKey,
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
}) {
  return MergeSemantics(
    child: Semantics(
      button: true,
      enabled: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: Center(
          widthFactor: 1.0,
          child: FilterChip(
            key: chipKey,
            label: Text(
              label,
              style: TextStyle(
                color: Color(
                  selected
                      ? palette.onAccent
                      : palette.textPrimary,
                ),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            selected: selected,
            onSelected: onSelected,
            showCheckmark: false,
            selectedColor: Color(palette.accent),
            backgroundColor: Color(palette.surfaceRaised),
            side: BorderSide(
              color: Color(
                selected ? palette.accent : palette.hairline,
              ),
            ),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            visualDensity: VisualDensity.standard,
          ),
        ),
      ),
    ),
  );
}

/// Compact top-bar control: prefer proxy for edit preview.
class PreferProxyPreviewSwitch extends StatelessWidget {
  const PreferProxyPreviewSwitch({super.key, required this.session});

  static const Key statusBadgeKey = Key('prefer-proxy-m38-status-badge');

  static const List<String> permanentHonestyLocks =
      SmartPreRenderStatusBar.permanentHonestyLocks;

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final decision = session.currentPlaybackDecision();
    final sourceLabel = decision.usingProxy ? '代理' : '母版';
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final tight = width < 1200;
    return Row(
      key: const Key('prefer-proxy-preview-row'),
      mainAxisSize: MainAxisSize.min,
      children: [
        _editingBayFilterChip(
      palette: palette,
          chipKey: const Key('prefer-proxy-preview-toggle'),
          label: compact
              ? (session.preferProxyForEdit ? '代理' : '母版')
              : (session.preferProxyForEdit ? '优先代理预览' : '母版预览'),
          selected: session.preferProxyForEdit,
          onSelected: session.setPreferProxyForEdit,
        ),
        if (!tight) ...[
          const SizedBox(width: 8),
          Semantics(
            key: statusBadgeKey,
            liveRegion: true,
            child: Text(
              key: const Key('prefer-proxy-playback-source'),
              '编辑回放：$sourceLabel · 导出始终高分母版',
              style: TextStyle(
                color: Color(palette.textSecondary),
                fontSize: 12,
              ),
            ),
          ),
        ],
        if (!tight) ...[
          const SizedBox(width: 8),
          _barActionButton(
      palette: palette,
            buttonKey: const Key('high-res-proxy-generate'),
            label: session.proxyBusy ? '代理生成中…' : '生成高分代理',
            emphasize: true,
            onPressed: session.proxyBusy
                ? null
                : () => session.generateDemoHighResProxy(),
          ),
        ],
      ],
    );
  }
}

/// Timeline dock status bar for smart prerender cache health.
class SmartPreRenderStatusBar extends StatelessWidget {
  const SmartPreRenderStatusBar({super.key, required this.session});

  static const Key statusBadgeKey = Key('smart-prerender-m38-status-badge');

  static const List<String> permanentHonestyLocks = <String>[
    'exportAlwaysUsesHighResMaster=true',
    'playbackPriorityPausesBackground=true',
    'previewExportConsistent=false',
    'sixPlatformVerified=false',
    'physicalPresentationVerified=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  static String buildDeterministicSummaryText(
    DesktopWorkbenchSession session,
  ) {
    final decision = session.currentPlaybackDecision();
    final source = decision.usingProxy ? 'proxy' : 'master';
    return <String>[
      'ProxyPrerenderWorkbenchBarSummary',
      'preferProxy=${session.preferProxyForEdit}',
      'playbackSource=$source',
      'valid=${session.preRenderValidCount}',
      'stale=${session.preRenderStaleCount}',
      'simPlaying=${session.backgroundSchedulerSimPlaying}',
      ...permanentHonestyLocks,
    ].join('\n');
  }

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final valid = session.preRenderValidCount;
    final stale = session.preRenderStaleCount;
    final isEmptySegments = session.preRenderSegments.isEmpty;
    final note = session.proxyPrerenderNote ??
        (isEmptySegments
            ? '当前无预渲染区段'
            : '智能预渲染：绿 $valid 已缓存 · 红 $stale 脏区');

    final counters = Wrap(
      spacing: 8,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (isEmptySegments)
          Text(
            '当前无预渲染区段',
            key: const Key('smart-prerender-empty-state'),
            style: TextStyle(
              color: Color(palette.textSecondary),
              fontSize: 12,
            ),
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.bolt,
              size: 18,
              color: Color(palette.statusOk),
            ),
            const SizedBox(width: 6),
            Text(
              key: const Key('smart-prerender-valid-count'),
              '绿 $valid',
              style: TextStyle(
                color: Color(palette.statusOk),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 12),
            Icon(
              Icons.warning_amber,
              size: 18,
              color: Color(palette.statusError),
            ),
            const SizedBox(width: 6),
            Text(
              key: const Key('smart-prerender-stale-count'),
              '红 $stale',
              style: TextStyle(
                color: Color(palette.statusError),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );

    final noteText = Text(
      key: const Key('smart-prerender-note'),
      note,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: Color(palette.textSecondary),
        fontSize: 12,
      ),
    );

    final actions = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _barActionButton(
      palette: palette,
          buttonKey: const Key('smart-prerender-run-dirty'),
          label: session.prerenderBusy ? '预渲染中…' : '一键预渲染脏区',
          emphasize: true,
          onPressed: session.prerenderBusy
              ? null
              : () => session.runDirtyPreRenders(),
        ),
        _barActionButton(
      palette: palette,
          buttonKey: const Key('smart-prerender-seed-demo'),
          label: '示例区段',
          onPressed: session.seedDemoPreRenderSegments,
        ),
      ],
    );

    return Material(
      key: const Key('smart-prerender-status-bar'),
      color: Color(palette.surface),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(palette.hairline)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      key: statusBadgeKey,
                      liveRegion: true,
                      child: Row(
                        children: [
                          Flexible(child: counters),
                          const SizedBox(width: 10),
                          Expanded(child: noteText),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    actions,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(
                    child: Semantics(
                      key: statusBadgeKey,
                      liveRegion: true,
                      child: Row(
                        children: [
                          Flexible(child: counters),
                          const SizedBox(width: 12),
                          Expanded(child: noteText),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  actions,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Background idle auto-proxy / prerender scheduler status (Phase 10.01).
class BackgroundIdleSchedulerStatusBar extends StatelessWidget {
  const BackgroundIdleSchedulerStatusBar({super.key, required this.session});

  static const Key statusBadgeKey = Key('p10-bg-scheduler-m38-status-badge');

  static const List<String> permanentHonestyLocks =
      SmartPreRenderStatusBar.permanentHonestyLocks;

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final note =
        session.backgroundSchedulerNote ?? '后台空闲调度：待初始化 · 播放中自动暂停 / 空闲自动恢复';

    final statusHeader = Semantics(
      key: statusBadgeKey,
      liveRegion: true,
      child: Row(
        children: [
          Icon(
            Icons.schedule,
            size: 18,
            color: Color(palette.statusInfo),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              key: const Key('p10-bg-scheduler-note'),
              note,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );

    final actions = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _editingBayFilterChip(
      palette: palette,
          chipKey: const Key('p10-bg-scheduler-playing-toggle'),
          label: session.backgroundSchedulerSimPlaying ? '模拟播放中' : '模拟空闲',
          selected: session.backgroundSchedulerSimPlaying,
          onSelected: session.setBackgroundSchedulerSimPlaying,
        ),
        _barActionButton(
      palette: palette,
          buttonKey: const Key('p10-bg-scheduler-seed'),
          label: '示例作业',
          onPressed: session.seedDemoBackgroundSchedulerJobs,
        ),
        _barActionButton(
      palette: palette,
          buttonKey: const Key('p10-bg-scheduler-refresh'),
          label: '刷新调度',
          emphasize: true,
          onPressed: session.refreshBackgroundSchedulerStatus,
        ),
      ],
    );

    return Material(
      key: const Key('p10-bg-scheduler-status-bar'),
      color: Color(palette.surface),
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(palette.hairline)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 720) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    statusHeader,
                    const SizedBox(height: 2),
                    actions,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: statusHeader),
                  const SizedBox(width: 8),
                  actions,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
