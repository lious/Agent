/// Pure-Flutter read-only V-024 / I-060 qualification evidence bundle &
/// pre-gate blocker audit strip.
///
/// Directly wires [V024QualificationEvidenceBundleEvaluator] from
/// `package:studio_audio_dsp/studio_audio_dsp.dart` without modal popups,
/// without write toggles, and with five permanent non-dismissible honesty
/// invariants.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

enum _V024SliceFilter {
  all,
  passed,
  pending,
}

class AudioV024QualificationBundleStrip extends StatefulWidget {
  const AudioV024QualificationBundleStrip({
    super.key,
    required this.records,
    this.onBundleUpdated,
    this.onEvaluationError,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('v024_bundle_strip_root');
  static const Key statusBadgeKey = Key('a18-v024-bundle-status-badge');
  static const Key copiedBadgeKey = Key('a18-v024-copied-badge');
  static const Key reevaluateButtonKey = Key('v024_bundle_reevaluate_button');
  static const Key copySummaryButtonKey = Key('a18-v024-copy-summary');
  static const Key honestyBannerKey = Key('v024_bundle_honesty_banner');
  static const Key errorBlockKey = Key('v024_bundle_error_block');
  static const Key filterAllKey = Key('a18-v024-filter-all');
  static const Key filterPassedKey = Key('a18-v024-filter-passed');
  static const Key filterPendingKey = Key('a18-v024-filter-pending');
  static const Key filterEmptyKey = Key('a18-v024-filter-empty');

  /// Five permanent non-dismissible V-024 / I-060 honesty invariants.
  static const List<String> permanentHonestyLocks = <String>[
    'canFlipOfficialExportGate == false',
    'defaultExportUsesLimiter == false',
    'v024OfficialGateFlipped == false',
    'verifiedOnLinuxCpuOnly == true',
    'platformReviewAccepted == false',
  ];

  /// Pure deterministic plain-text audit summary for clipboard export.
  /// Contains zero timestamps and zero randomness.
  static String buildDeterministicBundleSummary(
    V024QualificationEvidenceBundle bundle,
  ) {
    final Map<String, V024SliceEvidenceRecord> byId =
        <String, V024SliceEvidenceRecord>{
      for (final V024SliceEvidenceRecord record in bundle.slices)
        record.sliceId: record,
    };

    final List<String> sliceTokens = <String>[];
    for (final String sliceId
        in V024QualificationEvidenceBundle.requiredSliceIds) {
      final V024SliceEvidenceRecord? record = byId[sliceId];
      if (record == null) {
        sliceTokens.add('$sliceId=MISSING');
      } else {
        final String state = record.passed ? 'PASS' : 'FAIL';
        sliceTokens.add('$sliceId=$state(${record.evidenceSha256})');
      }
    }

    final String gatesText = bundle.remainingBlockingGates.isEmpty
        ? 'none'
        : bundle.remainingBlockingGates.join(',');

    return <String>[
      'schema=studio.audio.v024QualificationBundle.v1',
      'bundleSha256=${bundle.bundleSha256}',
      'allFourLinuxCpuSlicesPassed=${bundle.allFourLinuxCpuSlicesPassed}',
      'slices=${sliceTokens.join(';')}',
      'remainingBlockingGates=$gatesText',
      'honestyLocks=${permanentHonestyLocks.join('; ')}',
      'syncLockUntouched=true; sixPlatformVerified=false',
    ].join('\n');
  }

  final List<V024SliceEvidenceRecord> records;
  final ValueChanged<V024QualificationEvidenceBundle>? onBundleUpdated;
  final ValueChanged<String>? onEvaluationError;
  final VoidCallback? onSummaryCopied;

  @override
  State<AudioV024QualificationBundleStrip> createState() =>
      _AudioV024QualificationBundleStripState();
}

class _AudioV024QualificationBundleStripState
    extends State<AudioV024QualificationBundleStrip> {
  EditingBayPalette _palette = EditingBayPalette.resolve(
    skinMode: EditingBaySkinMode.darkPro,
    accentPreset: EditingBayAccentPreset.iceBlue,
  );
  AudioDiagnosticsDockStrings _strings =
      AudioDiagnosticsDockStrings.forLocale(StudioUiLocale.zhHans);

  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accentPrimary => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentPass => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlocked => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

  V024QualificationEvidenceBundle? _bundle;
  String? _evaluationError;
  _V024SliceFilter _sliceFilter = _V024SliceFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _evaluate(notifyPostFrame: true);
  }

  @override
  void didUpdateWidget(covariant AudioV024QualificationBundleStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.records != widget.records) {
      _copiedSummary = false;
      _evaluate(notifyPostFrame: false);
    }
  }

  void _evaluate({required bool notifyPostFrame}) {
    try {
      final V024QualificationEvidenceBundle nextBundle =
          V024QualificationEvidenceBundleEvaluator.evaluate(widget.records);
      _bundle = nextBundle;
      _evaluationError = null;
      if (notifyPostFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onBundleUpdated?.call(nextBundle);
          }
        });
      } else {
        widget.onBundleUpdated?.call(nextBundle);
      }
    } on ArgumentError catch (e) {
      final String message = e.toString();
      _bundle = null;
      _evaluationError = message;
      if (notifyPostFrame) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onEvaluationError?.call(message);
          }
        });
      } else {
        widget.onEvaluationError?.call(message);
      }
    }
  }

  void _rerunEvaluation() {
    setState(() {
      _copiedSummary = false;
      _evaluate(notifyPostFrame: false);
    });
  }

  void _setSliceFilter(_V024SliceFilter next) {
    setState(() {
      _sliceFilter = next;
      _copiedSummary = false;
    });
  }

  Future<void> _copyDeterministicSummary(
    V024QualificationEvidenceBundle bundle,
  ) async {
    final String summary =
        AudioV024QualificationBundleStrip.buildDeterministicBundleSummary(
      bundle,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call();
  }

  @override
  Widget build(BuildContext context) {
    _palette = EditingBayPalette.of(context);
    _strings = AudioDiagnosticsDockStrings.of(context);
    final V024QualificationEvidenceBundle? bundle = _bundle;
    final String? error = _evaluationError;

    return Material(
      color: _bgSurface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: AudioV024QualificationBundleStrip.stripKey,
        decoration: BoxDecoration(
          color: _bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildHeader(bundle: bundle, error: error),
            const SizedBox(height: 12),
            _buildHonestyBanner(bundle),
            const SizedBox(height: 12),
            if (error != null)
              _buildErrorBlock(error)
            else if (bundle != null) ...<Widget>[
              _buildSummaryCard(bundle),
              const SizedBox(height: 12),
              _buildSliceList(bundle),
              const SizedBox(height: 12),
              _buildBlockingGatesCard(bundle),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildHeader({
    required V024QualificationEvidenceBundle? bundle,
    required String? error,
  }) {
    final bool isError = error != null;
    final String statusText = isError
        ? _strings.bundleFailClosedBadge
        : _strings.bundleBlockingBadge(bundle?.remainingBlockingGates.length ?? 0);
    final Color statusTone = isError ? _accentBlocked : _accentWarn;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              _strings.bundleTitle,
              style: TextStyle(
                color: _textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            Semantics(
              liveRegion: true,
              child: Container(
                key: AudioV024QualificationBundleStrip.statusBadgeKey,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusTone.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: statusTone.withValues(alpha: 0.55)),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusTone,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            if (_copiedSummary && bundle != null && !isError)
              Semantics(
                liveRegion: true,
                child: Container(
                  key: AudioV024QualificationBundleStrip.copiedBadgeKey,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _accentPass.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _accentPass.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    _strings.bundleCopiedBadge,
                    style: TextStyle(
                      color: _accentPass,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          _strings.bundleSubtitle,
          style: TextStyle(color: _textMuted, fontSize: 12),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _buildActionButton(
              key: AudioV024QualificationBundleStrip.reevaluateButtonKey,
              label: _strings.bundleReevaluateButton,
              onTap: _rerunEvaluation,
            ),
            if (bundle != null && !isError)
              _buildActionButton(
                key: AudioV024QualificationBundleStrip.copySummaryButtonKey,
                label: _strings.bundleCopySummaryButton,
                onTap: () => _copyDeterministicSummary(bundle),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required Key key,
    required String label,
    required VoidCallback onTap,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: _bgCard,
            borderRadius: BorderRadius.circular(8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                alignment: Alignment.center,
                child: Text(
                  label,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHonestyBanner(V024QualificationEvidenceBundle? bundle) {
    final bool canFlip = bundle?.canFlipOfficialExportGate ?? false;
    final bool defaultLimiter = bundle?.defaultExportUsesLimiter ?? false;
    final bool gateFlipped = bundle?.v024OfficialGateFlipped ?? false;
    final bool linuxCpuOnly = bundle?.verifiedOnLinuxCpuOnly ?? true;
    final bool platformReview = bundle?.platformReviewAccepted ?? false;

    return Semantics(
      liveRegion: true,
      child: Container(
        key: AudioV024QualificationBundleStrip.honestyBannerKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentWarn.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentWarn.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _strings.bundleHonestyBannerTitle,
            style: TextStyle(
              color: _accentWarn,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Directionality(
            key: const Key('a43-v024-bundle-technical-ltr'),
            textDirection: TextDirection.ltr,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                _pill('canFlipOfficialExportGate: $canFlip', _accentBlocked),
                _pill('defaultExportUsesLimiter: $defaultLimiter', _accentBlocked),
                _pill('v024OfficialGateFlipped: $gateFlipped', _accentBlocked),
                _pill('verifiedOnLinuxCpuOnly: $linuxCpuOnly', _accentWarn),
                _pill('platformReviewAccepted: $platformReview', _accentBlocked),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildErrorBlock(String error) {
    return Semantics(
      liveRegion: true,
      child: Container(
        key: AudioV024QualificationBundleStrip.errorBlockKey,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentBlocked.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _accentBlocked),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _strings.bundleFailClosedHeader,
            style: TextStyle(
              color: _accentBlocked,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            error,
            style: TextStyle(color: _textPrimary, fontSize: 12),
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildSummaryCard(V024QualificationEvidenceBundle bundle) {
    final bool allPassed = bundle.allFourLinuxCpuSlicesPassed;
    final String shortHash = bundle.bundleSha256.length > 16
        ? '${bundle.bundleSha256.substring(0, 16)}...'
        : bundle.bundleSha256;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        children: <Widget>[
          _metricTile(
            _strings.bundleLinuxFourSlicesLabel,
            allPassed ? _strings.bundleFourPassedValue : _strings.bundleMissingOrFailedValue,
            allPassed ? _accentPass : _accentBlocked,
          ),
          _metricTile(
            _strings.bundleRemainingGatesLabel,
            _strings.bundleBlockingCountValue(bundle.remainingBlockingGates.length),
            _accentBlocked,
          ),
          _metricTile(
            'bundleSha256',
            shortHash,
            _textPrimary,
          ),
        ],
      ),
    );
  }

  Widget _buildSliceList(V024QualificationEvidenceBundle bundle) {
    final Map<String, V024SliceEvidenceRecord> byId =
        <String, V024SliceEvidenceRecord>{
      for (final V024SliceEvidenceRecord record in bundle.slices)
        record.sliceId: record,
    };

    final List<String> allIds = V024QualificationEvidenceBundle.requiredSliceIds;
    int passedCount = 0;
    int pendingCount = 0;
    final List<String> visibleIds = <String>[];

    for (final String sliceId in allIds) {
      final V024SliceEvidenceRecord? record = byId[sliceId];
      final bool isPassed = record != null && record.passed;
      if (isPassed) {
        passedCount++;
      } else {
        pendingCount++;
      }
      final bool matches = switch (_sliceFilter) {
        _V024SliceFilter.all => true,
        _V024SliceFilter.passed => isPassed,
        _V024SliceFilter.pending => !isPassed,
      };
      if (matches) {
        visibleIds.add(sliceId);
      }
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _strings.bundleSlicesDetailHeader,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _buildFilterChip(
                key: AudioV024QualificationBundleStrip.filterAllKey,
                label: _strings.bundleFilterAllLabel(allIds.length),
                selected: _sliceFilter == _V024SliceFilter.all,
                onTap: () => _setSliceFilter(_V024SliceFilter.all),
              ),
              _buildFilterChip(
                key: AudioV024QualificationBundleStrip.filterPassedKey,
                label: _strings.bundleFilterPassedLabel(passedCount),
                selected: _sliceFilter == _V024SliceFilter.passed,
                onTap: () => _setSliceFilter(_V024SliceFilter.passed),
              ),
              _buildFilterChip(
                key: AudioV024QualificationBundleStrip.filterPendingKey,
                label: _strings.bundleFilterPendingLabel(pendingCount),
                selected: _sliceFilter == _V024SliceFilter.pending,
                onTap: () => _setSliceFilter(_V024SliceFilter.pending),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (visibleIds.isEmpty)
            Semantics(
              liveRegion: true,
              child: Container(
                key: AudioV024QualificationBundleStrip.filterEmptyKey,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _bgSurface,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  _strings.bundleFilterEmpty,
                  style: TextStyle(color: _textMuted, fontSize: 12),
                ),
              ),
            )
          else
            for (final String sliceId in visibleIds)
              _buildSliceRow(sliceId, byId[sliceId]),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final Color bg = selected ? _accentPrimary : _bgSurface;
    final Color fg = selected ? _onAccent : _textPrimary;
    final Color border = selected ? _accentPrimary : _borderColor;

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
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: key,
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: border),
              ),
              alignment: Alignment.center,
              child: Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildSliceRow(String sliceId, V024SliceEvidenceRecord? record) {
    final bool present = record != null;
    final bool passed = record?.passed ?? false;
    final Color tone = !present
        ? _accentWarn
        : (passed ? _accentPass : _accentBlocked);
    final String statusLabel = !present
        ? 'MISSING'
        : (passed ? 'PASS (Linux CPU)' : 'FAIL');
    final String digest = record == null
        ? '-'
        : (record.evidenceSha256.length > 16
            ? '${record.evidenceSha256.substring(0, 16)}...'
            : record.evidenceSha256);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 64,
            child: Text(
              sliceId,
              style: TextStyle(
                color: _textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          _pill(statusLabel, tone),
          Text(
            'sha256: $digest',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildBlockingGatesCard(V024QualificationEvidenceBundle bundle) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _strings.bundleRemainingGatesHeader,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              for (final String gate in bundle.remainingBlockingGates)
                _pill(gate, _accentBlocked),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metricTile(String label, String value, Color valueColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: TextStyle(color: _textMuted, fontSize: 11)),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _pill(String label, Color tone) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: tone.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tone,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
