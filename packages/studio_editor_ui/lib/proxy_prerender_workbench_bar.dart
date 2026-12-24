/// Prefer-proxy switch + smart prerender status bar for the default workbench.
/// Web-safe: no dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Compact top-bar control: prefer proxy for edit preview.
class PreferProxyPreviewSwitch extends StatelessWidget {
  const PreferProxyPreviewSwitch({super.key, required this.session});

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final decision = session.currentPlaybackDecision();
    final sourceLabel = decision.usingProxy ? '代理' : '母版';
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 600;
    final tight = width < 1200;
    return Row(
      key: const Key('prefer-proxy-preview-row'),
      mainAxisSize: MainAxisSize.min,
      children: [
        FilterChip(
          key: const Key('prefer-proxy-preview-toggle'),
          label: Text(
            compact
                ? (session.preferProxyForEdit ? '代理' : '母版')
                : (session.preferProxyForEdit ? '优先代理预览' : '母版预览'),
          ),
          selected: session.preferProxyForEdit,
          onSelected: session.setPreferProxyForEdit,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        if (!tight) ...[
          const SizedBox(width: 8),
          Text(
            key: const Key('prefer-proxy-playback-source'),
            '编辑回放：$sourceLabel · 导出始终高分母版',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        if (!tight) ...[
          const SizedBox(width: 8),
          TextButton(
            key: const Key('high-res-proxy-generate'),
            onPressed: session.proxyBusy
                ? null
                : () => session.generateDemoHighResProxy(),
            child: Text(session.proxyBusy ? '代理生成中…' : '生成高分代理'),
          ),
        ],
      ],
    );
  }
}

/// Timeline dock status bar for smart prerender cache health.
class SmartPreRenderStatusBar extends StatelessWidget {
  const SmartPreRenderStatusBar({super.key, required this.session});

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final valid = session.preRenderValidCount;
    final stale = session.preRenderStaleCount;
    final note =
        session.proxyPrerenderNote ?? '智能预渲染：绿 $valid 已缓存 · 红 $stale 脏区';
    return Material(
      key: const Key('smart-prerender-status-bar'),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.bolt, size: 18, color: const Color(EditingBayTokens.statusOk)),
            const SizedBox(width: 6),
            Text(
              key: const Key('smart-prerender-valid-count'),
              '绿 $valid',
              style: TextStyle(color: const Color(EditingBayTokens.statusOk)),
            ),
            const SizedBox(width: 12),
            Icon(Icons.warning_amber, size: 18, color: const Color(EditingBayTokens.statusError)),
            const SizedBox(width: 6),
            Text(
              key: const Key('smart-prerender-stale-count'),
              '红 $stale',
              style: TextStyle(color: const Color(EditingBayTokens.statusError)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                key: const Key('smart-prerender-note'),
                note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              key: const Key('smart-prerender-run-dirty'),
              onPressed: session.prerenderBusy
                  ? null
                  : () => session.runDirtyPreRenders(),
              child: Text(session.prerenderBusy ? '预渲染中…' : '一键预渲染脏区'),
            ),
            TextButton(
              key: const Key('smart-prerender-seed-demo'),
              onPressed: session.seedDemoPreRenderSegments,
              child: const Text('示例区段'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Background idle auto-proxy / prerender scheduler status (Phase 10.01).
class BackgroundIdleSchedulerStatusBar extends StatelessWidget {
  const BackgroundIdleSchedulerStatusBar({super.key, required this.session});

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final note =
        session.backgroundSchedulerNote ?? '后台空闲调度：待初始化 · 播放中自动暂停 / 空闲自动恢复';
    return Material(
      key: const Key('p10-bg-scheduler-status-bar'),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            Icon(Icons.schedule, size: 18, color: const Color(EditingBayTokens.statusInfo)),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                key: const Key('p10-bg-scheduler-note'),
                note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            FilterChip(
              key: const Key('p10-bg-scheduler-playing-toggle'),
              label: Text(
                session.backgroundSchedulerSimPlaying ? '模拟播放中' : '模拟空闲',
              ),
              selected: session.backgroundSchedulerSimPlaying,
              onSelected: session.setBackgroundSchedulerSimPlaying,
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const Key('p10-bg-scheduler-seed'),
              onPressed: session.seedDemoBackgroundSchedulerJobs,
              child: const Text('示例作业'),
            ),
            TextButton(
              key: const Key('p10-bg-scheduler-refresh'),
              onPressed: session.refreshBackgroundSchedulerStatus,
              child: const Text('刷新调度'),
            ),
          ],
        ),
      ),
    );
  }
}
