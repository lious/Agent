/// Live caption / lettering overlay on the program monitor.
/// This library does not import dart:io. It does not embed a font file
/// and does not claim burn-in or I-055 completion.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_prefab_assets/caption_style_presets.dart';

final class CaptionOverlayAudit {
  const CaptionOverlayAudit({
    required this.contrast,
    required this.meets45,
    required this.insideOwnSafeArea,
    required this.insideTitleSafe,
    required this.insideActionSafe,
  });

  final double contrast;
  final bool meets45, insideOwnSafeArea, insideTitleSafe, insideActionSafe;

  bool get allClear =>
      meets45 && insideOwnSafeArea && insideTitleSafe && insideActionSafe;
}

/// Audit a caption style against 4.5:1 contrast and safe-area boxes.
CaptionOverlayAudit auditCaptionStyle(
  CaptionStylePreset style, {
  LiveRgb background = const LiveRgb(0.07, 0.08, 0.12),
}) {
  final fill = parseRgbHex(style.primaryColour);
  final plateHex = style.highlightFill ?? style.backColour;
  final plate = parseRgbHex(plateHex);
  final againstPlate = contrastRatio(fill, plate);
  final againstBg = contrastRatio(fill, background);
  final contrast = againstPlate > againstBg ? againstPlate : againstBg;
  final layout = style.layoutNormalized;
  final insets = style.safeAreaInsets;
  bool inside(double left, double top, double right, double bottom) =>
      layout[0] + 1e-9 >= left &&
      layout[1] + 1e-9 >= top &&
      layout[2] - 1e-9 <= right &&
      layout[3] - 1e-9 <= bottom;
  return CaptionOverlayAudit(
    contrast: contrast,
    meets45: contrast + 1e-9 >= 4.5 && style.minContrast + 1e-9 >= 4.5,
    insideOwnSafeArea: inside(
      insets[0],
      insets[1],
      1 - insets[2],
      1 - insets[3],
    ),
    insideTitleSafe: inside(0.10, 0.10, 0.90, 0.90),
    insideActionSafe: inside(0.05, 0.05, 0.95, 0.95),
  );
}

class LiveCaptionOverlay extends StatelessWidget {
  const LiveCaptionOverlay({
    super.key,
    required this.style,
    required this.text,
    this.audit,
  });

  final CaptionStylePreset style;
  final String text;
  final CaptionOverlayAudit? audit;

  @override
  Widget build(BuildContext context) {
    final layout = style.layoutNormalized;
    final fill = _hex(style.primaryColour);
    final outline = _hex(style.outlineColour);
    final back = _hex(style.backColour);
    final plate = style.highlightFill != null
        ? _hex(style.highlightFill!)
        : back;
    final pad = style.padding;
    final shadows = <Shadow>[
      if (style.shadow > 0)
        Shadow(
          color: back.withValues(alpha: 0.85),
          offset: Offset(style.shadow.toDouble(), style.shadow.toDouble()),
          blurRadius: style.shadow.toDouble() * 1.2,
        ),
      if (style.glow > 0)
        Shadow(
          color: (style.accentColour != null ? _hex(style.accentColour!) : fill)
              .withValues(alpha: 0.7),
          offset: Offset.zero,
          blurRadius: style.glow.toDouble() * 1.8,
        ),
    ];
    final fontSize = (style.fontSize / style.playResY * 360).clamp(12, 64);
    Widget lettering = Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: style.requestedFontFamily,
        fontSize: fontSize.toDouble(),
        height: style.lineHeight <= 0 ? 1.2 : style.lineHeight,
        letterSpacing: style.letterSpacing,
        color: fill,
        fontWeight: FontWeight.w700,
        shadows: style.outline > 0 ? const [] : shadows,
      ),
    );
    if (style.outline > 0) {
      lettering = Stack(
        alignment: Alignment.center,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: style.requestedFontFamily,
              fontSize: fontSize.toDouble(),
              height: style.lineHeight <= 0 ? 1.2 : style.lineHeight,
              letterSpacing: style.letterSpacing,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = style.outline.toDouble().clamp(1, 8)
                ..color = outline,
              shadows: shadows,
              fontWeight: FontWeight.w700,
            ),
          ),
          lettering,
        ],
      );
    }
    if (style.gradientEndColour != null) {
      lettering = ShaderMask(
        shaderCallback: (rect) => LinearGradient(
          colors: [fill, _hex(style.gradientEndColour!)],
        ).createShader(rect),
        blendMode: BlendMode.srcIn,
        child: lettering,
      );
    }
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final left = layout[0] * constraints.maxWidth;
          final top = layout[1] * constraints.maxHeight;
          final width = (layout[2] - layout[0]) * constraints.maxWidth;
          final height = (layout[3] - layout[1]) * constraints.maxHeight;
          return Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: width,
                height: height,
                child: Semantics(
                  label: audit == null
                      ? 'Live caption overlay'
                      : (audit!.allClear
                          ? 'Live caption overlay, contrast and safe area pass'
                          : 'Live caption overlay, contrast or safe area warning'),
                  child: DecoratedBox(
                    key: const Key('live-caption-overlay'),
                    decoration: BoxDecoration(
                      color: plate.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(
                        style.cornerRadius.clamp(0, 24).toDouble(),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pad.isEmpty ? 8 : pad[0].clamp(0, 24).toDouble(),
                        pad.length > 1 ? pad[1].clamp(0, 24).toDouble() : 6,
                        pad.length > 2 ? pad[2].clamp(0, 24).toDouble() : 8,
                        pad.length > 3 ? pad[3].clamp(0, 24).toDouble() : 6,
                      ),
                      child: FittedBox(fit: BoxFit.scaleDown, child: lettering),
                    ),
                  ),
                ),
              ),
              if (audit != null)
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Text(
                    audit!.allClear
                        ? 'Caption audit pass'
                        : 'Caption audit warning',
                    key: const Key('live-caption-overlay-audit'),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static Color _hex(String rgb) {
    final value = int.parse(rgb, radix: 16);
    return Color(0xFF000000 | value);
  }
}

class LiveCaptionPreviewControls extends StatefulWidget {
  const LiveCaptionPreviewControls({super.key, required this.controller});

  final StudioWorkbenchController controller;

  @override
  State<LiveCaptionPreviewControls> createState() =>
      _LiveCaptionPreviewControlsState();
}

class _LiveCaptionPreviewControlsState extends State<LiveCaptionPreviewControls> {
  late final TextEditingController _text;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.controller.captionPreviewText);
  }

  @override
  void didUpdateWidget(covariant LiveCaptionPreviewControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_text.text != widget.controller.captionPreviewText) {
      _text.text = widget.controller.captionPreviewText;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final style = controller.liveCaptionStyle;
    final audit = style == null ? null : auditCaptionStyle(style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EditingBaySectionTitle('Live caption overlay'),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: TextField(
            key: const Key('live-caption-text'),
            controller: _text,
            decoration: const InputDecoration(
              isDense: true,
              labelText: 'Preview text',
            ),
            onChanged: controller.setCaptionPreviewText,
          ),
        ),
        if (style != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              style.label,
              key: const Key('live-caption-style-label'),
            ),
          ),
        if (audit != null) ...[
          Text(
            audit.meets45
                ? 'Contrast ${audit.contrast.toStringAsFixed(1)}:1 · 4.5:1 pass'
                : 'Contrast ${audit.contrast.toStringAsFixed(1)}:1 · 4.5:1 fail',
            key: const Key('live-caption-contrast-status'),
            textAlign: TextAlign.center,
          ),
          Text(
            audit.insideOwnSafeArea && audit.insideTitleSafe
                ? 'Safe area pass · title-safe and style insets'
                : 'Safe area warning',
            key: const Key('live-caption-safe-status'),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
