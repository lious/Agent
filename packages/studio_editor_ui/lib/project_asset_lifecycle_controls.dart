/// Inline project/asset lifecycle controls wiring AppendVideoAsset,
/// AttachPreviewProxies, and DiscardPreviewProxies with zero modals,
/// EditingBayTokens dark hierarchy, and >=48x48dp touch targets.
/// Pure Flutter/Dart and 100% Web-safe.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Slice 2: inherit an ancestor language scope, otherwise bind the shared
/// workbench locale store so standalone mounts follow language switches.
Widget _lifecycleLocaleScope(BuildContext context, WidgetBuilder builder) {
  if (WorkbenchLocaleScope.maybeOf(context) != null) {
    return Builder(builder: builder);
  }
  return WorkbenchLocaleHost(
    store: WorkbenchLocaleStore.shared,
    builder: builder,
  );
}

/// Maps a fixed host/service message to the current language. Unknown text
/// stays unchanged in Simplified Chinese; other languages show a localized
/// status followed by the original detail inside Unicode isolates.
String _lifecycleExternalText(
  BuildContext context,
  String raw, {
  required bool failed,
}) {
  final key = WorkbenchCatalog.mediaSettingsFixedTextKey(raw);
  if (key != null) return workbenchTr(context, key);
  final locale =
      WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
  if (locale == StudioUiLocale.zhHans) return raw;
  final generic = workbenchTr(
    context,
    failed ? 'media.externalFailed' : 'media.externalDone',
  );
  return '$generic \u2068$raw\u2069';
}

/// Host-supplied metadata bundle for appending a validated video asset into
/// `nleDocument` via `AppendVideoAsset`.
final class AppendVideoAssetRequest {
  const AppendVideoAssetRequest({
    required this.asset,
    required this.blob,
    required this.rights,
    required this.clipId,
    this.matchEmptySequence = false,
  });

  final Map<String, dynamic> asset;
  final Map<String, dynamic> blob;
  final Map<String, dynamic> rights;
  final String clipId;
  final bool matchEmptySequence;
}

typedef AppendVideoAssetCallback = Future<AppendVideoAssetRequest?> Function();
typedef AttachPreviewProxiesCallback =
    Future<List<Map<String, dynamic>>?> Function(
      String assetId,
      String sourceHash,
    );

/// Compact inline action strip for registering video assets and managing
/// current-head preview proxy bindings directly inside the workbench.
class ProjectAssetLifecycleStrip extends StatefulWidget {
  static const Key stripKey = Key('project-asset-lifecycle-strip');
  static const Key statusBadgeKey = Key('lifecycle-status-badge');
  static const Key appendVideoAssetKey = Key('lifecycle-append-video-asset');
  static const Key attachProxiesKey = Key('lifecycle-attach-proxies');
  static const Key discardProxiesKey = Key('lifecycle-discard-proxies');
  static const Key emptyHintKey = Key('lifecycle-empty-hint');
  static const Key inlineFeedbackKey = Key('lifecycle-inline-feedback');

  static Key assetChipKey(String id) => Key('lifecycle-asset-chip-$id');

  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'localDiskBytesReadByUi': false,
    'paidRemoteTranscodeEnabled': false,
    'directRtcAvailable': false,
    'verifiedOnCloudLinuxOnly': true,
    'sixPlatformVerified': false,
    'previewExportConsistent': false,
  };

  static String buildDeterministicLifecycleSummary(
    int assetCount,
    int proxiedCount,
    bool busy,
  ) {
    return 'AssetLifecycleSummary | '
        'assets=$assetCount | '
        'proxies=$proxiedCount | '
        'busy=$busy | '
        'localDiskBytesReadByUi=${permanentHonestyLocks['localDiskBytesReadByUi']} | '
        'verifiedOnCloudLinuxOnly=${permanentHonestyLocks['verifiedOnCloudLinuxOnly']} | '
        'sixPlatformVerified=${permanentHonestyLocks['sixPlatformVerified']} | '
        'previewExportConsistent=${permanentHonestyLocks['previewExportConsistent']}';
  }

  const ProjectAssetLifecycleStrip({
    super.key,
    required this.session,
    this.onRequestAppendVideoAsset,
    this.onRequestAttachPreviewProxies,
  });

  final DesktopWorkbenchSession session;
  final AppendVideoAssetCallback? onRequestAppendVideoAsset;
  final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;

  @override
  State<ProjectAssetLifecycleStrip> createState() =>
      _ProjectAssetLifecycleStripState();
}

class _ProjectAssetLifecycleStripState
    extends State<ProjectAssetLifecycleStrip> {
  String? _selectedAssetId;
  String? _feedback;
  String? _feedbackKey;
  bool _feedbackIsError = false;
  bool _busy = false;

  List<Map<String, dynamic>> _videoAssets() {
    final rawAssets =
        widget.session.professional.nleDocument.toJson()['assets'] as List? ??
        const [];
    return [
      for (final item in rawAssets)
        if (item is Map && item['kind'] == 'video')
          Map<String, dynamic>.from(item),
    ];
  }

  Map<String, dynamic>? _resolveSelected(List<Map<String, dynamic>> assets) {
    if (assets.isEmpty) return null;
    for (final a in assets) {
      if (a['id'] == _selectedAssetId) return a;
    }
    return assets.first;
  }

  void _setFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _feedbackKey = null;
      _feedbackIsError = isError;
    });
  }

  void _setFeedbackKey(String key) {
    if (!mounted) return;
    setState(() {
      _feedback = null;
      _feedbackKey = key;
      _feedbackIsError = false;
    });
  }

  Future<void> _handleAppendVideoAsset() async {
    if (_busy) return;
    final picker = widget.onRequestAppendVideoAsset;
    if (picker == null) {
      _setFeedbackKey('mediaAssets.needHostAppend');
      return;
    }
    setState(() => _busy = true);
    try {
      final req = await picker();
      if (req == null) return;
      final outcome = widget.session.professional.appendVideoAsset(
        asset: req.asset,
        blob: req.blob,
        rights: req.rights,
        clipId: req.clipId,
        matchEmptySequence: req.matchEmptySequence,
      );
      if (outcome.ok) {
        _selectedAssetId = req.asset['id'] as String?;
      }
      _setFeedback(outcome.message, isError: !outcome.ok);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleAttachProxies(Map<String, dynamic> asset) async {
    if (_busy) return;
    final assetId = asset['id'] as String? ?? '';
    final sourceHash = asset['originalBlobHash'] as String? ?? '';
    final builder = widget.onRequestAttachPreviewProxies;
    if (builder == null) {
      _setFeedbackKey('mediaAssets.needHostAttach');
      return;
    }
    setState(() => _busy = true);
    try {
      final resources = await builder(assetId, sourceHash);
      if (resources == null || resources.isEmpty) return;
      final outcome = widget.session.professional.attachPreviewProxies(
        resources,
      );
      _setFeedback(outcome.message, isError: !outcome.ok);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _handleDiscardProxies(Map<String, dynamic> asset) {
    if (_busy) return;
    final assetId = asset['id'] as String? ?? '';
    final outcome = widget.session.professional.discardPreviewProxies(assetId);
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  @override
  Widget build(BuildContext context) =>
      _lifecycleLocaleScope(context, _buildScoped);

  Widget _buildScoped(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final surface = Color(palette.surface);
    final surfaceRaised = Color(palette.surfaceRaised);
    final hairline = Color(palette.hairline);
    final accent = Color(palette.accent);
    final onAccent = Color(palette.onAccent);
    final textPrimary = Color(palette.textPrimary);
    final textSecondary = Color(palette.textSecondary);
    final statusOk = Color(palette.statusOk);
    final statusError = Color(palette.statusError);
    final disabled = Color(palette.disabled);
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    const minTouchSize = Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    );

    return AnimatedBuilder(
      animation: widget.session,
      builder: (context, _) {
        final assets = _videoAssets();
        final selected = _resolveSelected(assets);
        final selectedId = selected?['id'] as String?;
        final proxyCount = selected == null
            ? 0
            : (selected['proxyRefs'] as List? ?? const []).length;
        var totalProxyCount = 0;
        for (final asset in assets) {
          totalProxyCount += (asset['proxyRefs'] as List? ?? const []).length;
        }
        final hasProxies = totalProxyCount > 0;
        final badgeLabel = assets.isEmpty
            ? workbenchTr(context, 'mediaAssets.none')
            : workbenchTr(context, 'mediaAssets.badge', {
                'count': assets.length,
                'proxies': totalProxyCount,
              });

        return Material(
          key: ProjectAssetLifecycleStrip.stripKey,
          color: surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      workbenchTr(context, 'mediaAssets.title'),
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: ProjectAssetLifecycleStrip.statusBadgeKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceRaised,
                          borderRadius: radius,
                          border: Border.all(
                            color: hasProxies ? statusOk : hairline,
                          ),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            color: hasProxies ? statusOk : textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !_busy,
                        child: FilledButton.icon(
                          key: ProjectAssetLifecycleStrip.appendVideoAssetKey,
                          onPressed: _busy ? null : _handleAppendVideoAsset,
                          style: FilledButton.styleFrom(
                            minimumSize: minTouchSize,
                            backgroundColor: accent,
                            foregroundColor: onAccent,
                            disabledBackgroundColor: surfaceRaised,
                            disabledForegroundColor: disabled,
                            shape: RoundedRectangleBorder(borderRadius: radius),
                          ),
                          icon: const Icon(
                            Icons.video_call_outlined,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: Text(
                            workbenchTr(context, 'mediaAssets.register'),
                          ),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !_busy && selected != null,
                        child: OutlinedButton.icon(
                          key: ProjectAssetLifecycleStrip.attachProxiesKey,
                          onPressed: (_busy || selected == null)
                              ? null
                              : () => _handleAttachProxies(selected),
                          style: OutlinedButton.styleFrom(
                            minimumSize: minTouchSize,
                            foregroundColor: textPrimary,
                            disabledForegroundColor: disabled,
                            side: BorderSide(
                              color: (_busy || selected == null)
                                  ? disabled
                                  : hairline,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: radius),
                          ),
                          icon: const Icon(
                            Icons.link,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: Text(
                            workbenchTr(context, 'mediaAssets.attach'),
                          ),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !_busy && selected != null && proxyCount > 0,
                        child: OutlinedButton.icon(
                          key: ProjectAssetLifecycleStrip.discardProxiesKey,
                          onPressed:
                              (_busy || selected == null || proxyCount == 0)
                              ? null
                              : () => _handleDiscardProxies(selected),
                          style: OutlinedButton.styleFrom(
                            minimumSize: minTouchSize,
                            foregroundColor: textPrimary,
                            disabledForegroundColor: disabled,
                            side: BorderSide(
                              color:
                                  (_busy || selected == null || proxyCount == 0)
                                  ? disabled
                                  : hairline,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: radius),
                          ),
                          icon: const Icon(
                            Icons.link_off,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: Text(
                            proxyCount > 0
                                ? workbenchTr(
                                    context,
                                    'mediaAssets.discardCount',
                                    {'count': proxyCount},
                                  )
                                : workbenchTr(context, 'mediaAssets.discard'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (assets.isEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: ProjectAssetLifecycleStrip.emptyHintKey,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: surfaceRaised,
                        borderRadius: radius,
                        border: Border.all(color: hairline),
                      ),
                      child: Text(
                        workbenchTr(context, 'mediaAssets.empty'),
                        style: TextStyle(color: textSecondary, fontSize: 12),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final asset in assets)
                        Builder(
                          builder: (context) {
                            final id = asset['id'] as String? ?? '';
                            final count =
                                (asset['proxyRefs'] as List? ?? const [])
                                    .length;
                            final isSelected = id == selectedId;
                            return MergeSemantics(
                              child: Semantics(
                                button: true,
                                enabled: true,
                                selected: isSelected,
                                child: OutlinedButton(
                                  key: ProjectAssetLifecycleStrip.assetChipKey(
                                    id,
                                  ),
                                  onPressed: () => setState(() {
                                    _selectedAssetId = id;
                                  }),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: minTouchSize,
                                    backgroundColor: isSelected
                                        ? accent
                                        : surfaceRaised,
                                    foregroundColor: isSelected
                                        ? onAccent
                                        : textPrimary,
                                    side: BorderSide(
                                      color: isSelected ? accent : hairline,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: radius,
                                    ),
                                  ),
                                  child: Text(
                                    count > 0
                                        ? workbenchTr(
                                            context,
                                            'mediaAssets.chipProxy',
                                            {'id': id, 'count': count},
                                          )
                                        : workbenchTr(
                                            context,
                                            'mediaAssets.chipMaster',
                                            {'id': id},
                                          ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                if (_feedback != null || _feedbackKey != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Material(
                      color: surfaceRaised,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: BorderSide(
                          color: _feedbackIsError ? statusError : statusOk,
                        ),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Text(
                            _feedbackKey != null
                                ? workbenchTr(context, _feedbackKey!)
                                : _lifecycleExternalText(
                                    context,
                                    _feedback!,
                                    failed: _feedbackIsError,
                                  ),
                            key: ProjectAssetLifecycleStrip.inlineFeedbackKey,
                            style: TextStyle(
                              color: _feedbackIsError
                                  ? statusError
                                  : textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
