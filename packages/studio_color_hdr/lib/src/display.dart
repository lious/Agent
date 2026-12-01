/// Host display and pipeline capability. Defaults are honest: no HDR
/// display is verified on this host, appearance is unqualified, and
/// I-059 / V-006 are not claimed.
final class DisplayColorCapability {
  const DisplayColorCapability({
    this.hdrHeadroom = 1.0,
    this.wideGamutSupported = false,
    this.hardware10BitPipeline = false,
    this.hdrDisplayVerifiedOnHost = false,
    this.reportedPeakNits = 100,
    this.i059Claimed = false,
    this.v006Claimed = false,
    this.appearanceQualified = false,
    this.advancedColorGateMet = false,
  });

  /// Unverified SDR host — the only honest default without a measured
  /// HDR display.
  static const unverifiedSdr = DisplayColorCapability();

  /// Peak EDR / HDR headroom relative to SDR (1.0 means SDR).
  final double hdrHeadroom;
  final bool wideGamutSupported;
  final bool hardware10BitPipeline;

  /// Stays false unless a real HDR display was measured this session.
  final bool hdrDisplayVerifiedOnHost;
  final double reportedPeakNits;
  final bool i059Claimed;
  final bool v006Claimed;
  final bool appearanceQualified;
  final bool advancedColorGateMet;

  bool get numericOnly => !hdrDisplayVerifiedOnHost;
  bool get isSdrTarget =>
      !hdrDisplayVerifiedOnHost || hdrHeadroom <= 1.0 + 1e-9;

  String get hostLabel => hdrDisplayVerifiedOnHost
      ? 'HDR display verified (${reportedPeakNits.toStringAsFixed(0)} nits)'
      : 'SDR-only (unverified)';
}
