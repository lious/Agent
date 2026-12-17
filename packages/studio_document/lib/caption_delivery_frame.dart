import 'time.dart';

/// Design 3.5 / Task 10 S4: caption hit test on delivery frame n.
/// Exact rational compare — no second rounding for the boundary:
/// `caption.start ≤ frameTime(n) < caption.end`.
bool captionCoversDeliveryFrame({
  required Q captionStart,
  required Q captionEnd,
  required FrameRate sequenceFps,
  required int deliveryFrameIndex,
}) {
  if (deliveryFrameIndex < 0) {
    throw ArgumentError('deliveryFrameIndex must be >= 0');
  }
  if (captionEnd <= captionStart) {
    throw ArgumentError('captionEnd must be after captionStart');
  }
  final t = sequenceFps.frameTime(BigInt.from(deliveryFrameIndex));
  return captionStart <= t && t < captionEnd;
}

/// `localTimeUs` = one [Rounding.tiesToEven] on exact
/// `frameTime(n) − caption.start` converted to microseconds (design 3.5).
int captionLocalTimeUs({
  required Q captionStart,
  required FrameRate sequenceFps,
  required int deliveryFrameIndex,
}) {
  if (deliveryFrameIndex < 0) {
    throw ArgumentError('deliveryFrameIndex must be >= 0');
  }
  final t = sequenceFps.frameTime(BigInt.from(deliveryFrameIndex));
  final diff = t - captionStart;
  return sampleIndex(diff, 1000000, Rounding.tiesToEven).toInt();
}

/// `captionDurationUs` = one [Rounding.tiesToEven] on exact
/// `caption.end − caption.start` converted to microseconds (design 3.5 / v5).
int captionDurationUs({
  required Q captionStart,
  required Q captionEnd,
}) {
  if (captionEnd <= captionStart) {
    throw ArgumentError('captionEnd must be after captionStart');
  }
  final diff = captionEnd - captionStart;
  return sampleIndex(diff, 1000000, Rounding.tiesToEven).toInt();
}

/// Delivery-frame start time in microseconds (tiesToEven once).
int deliveryFrameTimeUs({
  required FrameRate sequenceFps,
  required int deliveryFrameIndex,
}) {
  if (deliveryFrameIndex < 0) {
    throw ArgumentError('deliveryFrameIndex must be >= 0');
  }
  final t = sequenceFps.frameTime(BigInt.from(deliveryFrameIndex));
  return sampleIndex(t, 1000000, Rounding.tiesToEven).toInt();
}
