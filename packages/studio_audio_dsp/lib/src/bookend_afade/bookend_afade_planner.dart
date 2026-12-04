/// Deterministic program-level bookend afade planner.
/// Web-safe: no dart:io.
library;

import 'bookend_afade_error.dart';
import 'bookend_afade_filter.dart';
import 'bookend_afade_input.dart';
import 'bookend_afade_plan.dart';
import 'bookend_afade_preset.dart';
import 'bookend_afade_preset_id.dart';
import 'bookend_afade_units.dart';
import 'bookend_afade_warning.dart';

/// Plans a program-level `afade` bookend pass (or a report-only /
/// exceeds-duration no-op) on a single audio stream.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never emits
/// `acrossfade` / `adeclick` / `adeclip` / `loudnorm` / `limiter` /
/// `adelay` / room-tone bed filters, never forges fade-detection
/// timestamps, and never silently clamps overlapping bookends.
/// When fade-in plus fade-out exceeds the program duration it
/// returns an empty filter graph with
/// [BookendAfadeError.fadeExceedsProgramDurationCode].
final class BookendAfadePlanner {
  const BookendAfadePlanner();

  /// Plan a bookend afade from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [BookendAfadePresetId.softHsinInout]).
  BookendAfadePlan plan({
    required BookendAfadeInput input,
    BookendAfadePreset? preset,
    BookendAfadePresetId? presetId,
  }) {
    final target =
        preset ??
        BookendAfadePreset.byId(
          presetId ?? BookendAfadePresetId.softHsinInout,
        );
    final warningCodes = <String>{};

    if (target.reportsOnly) {
      warningCodes.add(BookendAfadeWarning.reportOnlyNoFadeCode);
      return BookendAfadePlan(
        preset: target,
        input: input,
        appliedFadeInSec: 0.0,
        appliedFadeOutSec: 0.0,
        fadeOutStartSec: 0.0,
        curve: input.curve ?? target.curve,
        warnings: _warningsInCanonicalOrder(warningCodes),
        filter: BookendAfadeFilterSpec.empty(),
        expectedOutputDurationSec: input.durationSec,
        error: null,
      );
    }

    final fadeIn = canonicalizeBookendAfadeDouble(
      input.fadeInSec ?? target.fadeInSec,
    );
    final fadeOut = canonicalizeBookendAfadeDouble(
      input.fadeOutSec ?? target.fadeOutSec,
    );
    final curve = input.curve ?? target.curve;

    if (fadeIn + fadeOut > input.durationSec + bookendAfadeEpsilon) {
      return BookendAfadePlan(
        preset: target,
        input: input,
        appliedFadeInSec: fadeIn,
        appliedFadeOutSec: fadeOut,
        fadeOutStartSec: 0.0,
        curve: curve,
        warnings: const <BookendAfadeWarning>[],
        filter: BookendAfadeFilterSpec.empty(),
        expectedOutputDurationSec: input.durationSec,
        error: BookendAfadeError.fadeExceedsProgramDuration(
          fadeInSec: fadeIn,
          fadeOutSec: fadeOut,
          programDurationSec: input.durationSec,
        ),
      );
    }

    final fadeOutStart = fadeOut > bookendAfadeEpsilon
        ? canonicalizeBookendAfadeDouble(input.durationSec - fadeOut)
        : 0.0;
    final filter = BookendAfadeFilterSpec.compile(
      programDurationSec: input.durationSec,
      fadeInSec: fadeIn,
      fadeOutSec: fadeOut,
      curve: curve,
      inputIndex: input.inputIndex,
    );
    return BookendAfadePlan(
      preset: target,
      input: input,
      appliedFadeInSec: fadeIn,
      appliedFadeOutSec: fadeOut,
      fadeOutStartSec: fadeOutStart,
      curve: curve,
      warnings: _warningsInCanonicalOrder(warningCodes),
      filter: filter,
      expectedOutputDurationSec: input.durationSec,
      error: null,
    );
  }

  static List<BookendAfadeWarning> _warningsInCanonicalOrder(
    Set<String> codes,
  ) {
    final warnings = <BookendAfadeWarning>[];
    for (final code in BookendAfadeWarning.canonicalCodeOrder) {
      if (!codes.contains(code)) continue;
      warnings.add(_warningFor(code));
    }
    return warnings;
  }

  static BookendAfadeWarning _warningFor(String code) {
    switch (code) {
      case BookendAfadeWarning.reportOnlyNoFadeCode:
        return BookendAfadeWarning.reportOnlyNoFade();
      default:
        throw ArgumentError.value(code, 'code', 'unknown warning code');
    }
  }
}
