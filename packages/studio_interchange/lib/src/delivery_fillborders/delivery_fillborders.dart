/// Phase 32.02 delivery fillborders planner contracts and the
/// FFmpeg `fillborders` command compiler.
///
/// This module only plans a delivery fillborders filter graph from
/// caller-declared `left` / `right` / `top` / `bottom` pixel widths
/// plus a catalogued mode (or a catalogued fixture width on an
/// apply preset). It does not analyze frames or invent dirty-edge
/// / overscan detection. When no complete legal border remains,
/// the planner returns
/// [DeliveryFillbordersIssueCode.insufficientFillbordersSpec] or
/// [DeliveryFillbordersIssueCode.invalidFillbordersSpec] and an
/// empty filter graph — it never emits a bare `fillborders` (which
/// is SHA-identical to the source on FFmpeg 7.1.5 and must not
/// count as a successful fill).
///
/// Compiled filters were verified against FFmpeg 7.1.5
/// (`ffmpeg -h filter=fillborders` and Phase 32 plan §2): options
/// are `left`/`right`/`top`/`bottom` (int, default 0), `mode`
/// (smear / mirror / fixed / reflect / wrap / fade / margins;
/// default smear), and `color` (default black, used by fixed /
/// fade). This increment only emits `smear`, `mirror`, and
/// `fixed`. The compiler writes long option names in the locked
/// key order `left:right:top:bottom:mode`, then `color` for fixed
/// presets (always written explicitly as `color=black`), then
/// appends `format=yuv420p`. It never writes timeline `enable=`
/// expressions, and it never emits `wrap`, `fade`, `reflect`, or
/// `margins`.
///
/// Apply presets that omit all four sides use the documented
/// fixture default `8,8,8,8` (Phase 32 plan §2, 320×180 board).
/// [DeliveryFillbordersPreset.reportOnly] does not invent fixture
/// widths. This planner must not be substituted with `crop` /
/// `letterbox_crop`, `delogo`, `pad`, privacy `boxblur` / `geq`,
/// solid `drawbox` fill, or `cover_rect`. Keys are isolated from
/// `deliveryDelogo*`, `letterboxCrop*`, and `privacyBlur*`. The
/// planner itself never launches FFmpeg.
///
/// Web-safe: this library does not import dart:io and does not use
/// dart2js-unsupported 64-bit integer literals. Integer ceilings
/// use `(1 << 53) - 1`.
///
/// Public type names ([DeliveryFillbordersPlanner],
/// [DeliveryFillbordersPlan], [DeliveryFillbordersRequest],
/// [DeliveryFillbordersSides], [PlannedDeliveryFillborders],
/// [DeliveryFillbordersPreset], [DeliveryFillbordersMode],
/// [DeliveryFillbordersConfig], [DeliveryFillbordersIssue],
/// [DeliveryFillbordersIssueCode],
/// [DeliveryFillbordersIssueSeverity]) are chosen so they do not
/// collide with Master QC, deliverable matrix, letterbox crop,
/// privacy blur, delivery watermark, delivery orientation,
/// delivery flip, delivery photosensitivity, delivery delogo, or
/// interchange model types already exported by the package barrel.
library;

export 'delivery_fillborders_config.dart';
export 'delivery_fillborders_models.dart';
export 'delivery_fillborders_plan.dart';
export 'delivery_fillborders_planner.dart';
