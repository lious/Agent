/// Accessibility preferences, live-region announcements, and text-scale
/// clamp. This is not a VoiceOver / TalkBack qualification.
library;

final class A11yPreferences {
  A11yPreferences({
    this.reduceMotion = false,
    this.highContrast = false,
    double textScale = 1.0,
  }) : textScale = clampTextScale(textScale);

  bool reduceMotion;
  bool highContrast;
  double textScale;

  static const minTextScale = 1.0;
  static const maxTextScale = 2.0;
  static const textScaleStops = <double>[1.0, 1.5, 2.0];

  static double clampTextScale(double value) {
    if (value < minTextScale) return minTextScale;
    if (value > maxTextScale) return maxTextScale;
    return value;
  }

  void setTextScale(double value) {
    textScale = clampTextScale(value);
  }
}

enum AnnouncementPoliteness { polite, assertive }

final class LiveAnnouncement {
  const LiveAnnouncement({
    required this.message,
    required this.politeness,
    required this.kind,
  });

  final String message;
  final AnnouncementPoliteness politeness;
  final String kind;
}

final class LiveRegionAnnouncer {
  final List<LiveAnnouncement> history = [];

  LiveAnnouncement? get latest => history.isEmpty ? null : history.last;

  void announce(
    String message, {
    AnnouncementPoliteness politeness = AnnouncementPoliteness.polite,
    String kind = 'status',
  }) {
    history.add(
      LiveAnnouncement(message: message, politeness: politeness, kind: kind),
    );
  }

  void clear() => history.clear();
}
