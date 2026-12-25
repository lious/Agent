/// Prefer-proxy switch, smart prerender status bar, and background idle
/// scheduler status bar for the default workbench.
/// 100% Web-safe (pure Flutter/Dart, EditingBayTokens, >=48x48dp touch targets,
/// zero popups).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

ButtonStyle _barTextButtonStyle({bool emphasize = false}) {
  return TextButton.styleFrom(
    minimumSize: const Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    ),
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    foregroundColor: Color(
      emphasize ? EditingBayTokens.accent : EditingBayTokens.textPrimary,
    ),
    disabledForegroundColor: const Color(EditingBayTokens.disabled),
    textStyle: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  );
}

Widget _editingBayFilterChip({
  required Key chipKey,
  required String label,
  required bool selected,
  required ValueChanged<bool> onSelected,
}) {
  return ConstrainedBox(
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
                  ? EditingBayTokens.onAccent
                  : EditingBayTokens.textPrimary,
            ),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        selected: selected,
        onSelected: onSelected,
        showCheckmark: false,
        selectedColor: const Color(EditingBayTokens.accent),
        backgroundColor: const Color(EditingBayTokens.surfaceRaised),
        side: BorderSide(
          color: Color(
            selected ? EditingBayTokens.accent : EditingBayTokens.hairline,
          ),
        ),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
      ),
    ),
  );
}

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
        _editingBayFilterChip(
          chipKey: const Key('prefer-proxy-preview-toggle'),
          label: compact
              ? (session.preferProxyForEdit ? '代理' : '母版')
              : (session.preferProxyForEdit ? '优先代理预览' : '母版预览'),
          selected: session.preferProxyForEdit,
          onSelected: session.setPreferProxyForEdit,
        ),
        if (!tight) ...[
          const SizedBox(width: 8),
          Text(
            key: const Key('prefer-proxy-playback-source'),
            '编辑回放：$sourceLabel · 导出始终高分母版',
            style: const TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 12,
            ),
          ),
        ],
        if (!tight) ...[
          const SizedBox(width: 8),
          TextButton(
            key: const Key('high-res-proxy-generate'),
            style: _barTextButtonStyle(emphasize: true),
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

    final counters = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(
          Icons.bolt,
          size: 18,
          color: Color(EditingBayTokens.statusOk),
        ),
        const SizedBox(width: 6),
        Text(
          key: const Key('smart-prerender-valid-count'),
          '绿 $valid',
          style: const TextStyle(
            color: Color(EditingBayTokens.statusOk),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 12),
        const Icon(
          Icons.warning_amber,
          size: 18,
          color: Color(EditingBayTokens.statusError),
        ),
        const SizedBox(width: 6),
        Text(
          key: const Key('smart-prerender-stale-count'),
          '红 $stale',
          style: const TextStyle(
            color: Color(EditingBayTokens.statusError),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );

    final noteText = Text(
      key: const Key('smart-prerender-note'),
      note,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: Color(EditingBayTokens.textSecondary),
        fontSize: 12,
      ),
    );

    final actions = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton(
          key: const Key('smart-prerender-run-dirty'),
          style: _barTextButtonStyle(emphasize: true),
          onPressed: session.prerenderBusy
              ? null
              : () => session.runDirtyPreRenders(),
          child: Text(session.prerenderBusy ? '预渲染中…' : '一键预渲染脏区'),
        ),
        TextButton(
          key: const Key('smart-prerender-seed-demo'),
          style: _barTextButtonStyle(),
          onPressed: session.seedDemoPreRenderSegments,
          child: const Text('示例区段'),
        ),
      ],
    );

    return Material(
      key: const Key('smart-prerender-status-bar'),
      color: const Color(EditingBayTokens.surface),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(EditingBayTokens.hairline)),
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
                    Row(
                      children: [
                        counters,
                        const SizedBox(width: 10),
                        Expanded(child: noteText),
                      ],
                    ),
                    const SizedBox(height: 2),
                    actions,
                  ],
                );
              }
              return Row(
                children: [
                  counters,
                  const SizedBox(width: 12),
                  Expanded(child: noteText),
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

  final DesktopWorkbenchSession session;

  @override
  Widget build(BuildContext context) {
    final note =
        session.backgroundSchedulerNote ?? '后台空闲调度：待初始化 · 播放中自动暂停 / 空闲自动恢复';

    final statusHeader = Row(
      children: [
        const Icon(
          Icons.schedule,
          size: 18,
          color: Color(EditingBayTokens.statusInfo),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            key: const Key('p10-bg-scheduler-note'),
            note,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 12,
            ),
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _editingBayFilterChip(
          chipKey: const Key('p10-bg-scheduler-playing-toggle'),
          label: session.backgroundSchedulerSimPlaying ? '模拟播放中' : '模拟空闲',
          selected: session.backgroundSchedulerSimPlaying,
          onSelected: session.setBackgroundSchedulerSimPlaying,
        ),
        TextButton(
          key: const Key('p10-bg-scheduler-seed'),
          style: _barTextButtonStyle(),
          onPressed: session.seedDemoBackgroundSchedulerJobs,
          child: const Text('示例作业'),
        ),
        TextButton(
          key: const Key('p10-bg-scheduler-refresh'),
          style: _barTextButtonStyle(emphasize: true),
          onPressed: session.refreshBackgroundSchedulerStatus,
          child: const Text('刷新调度'),
        ),
      ],
    );

    return Material(
      key: const Key('p10-bg-scheduler-status-bar'),
      color: const Color(EditingBayTokens.surface),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(EditingBayTokens.hairline)),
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
