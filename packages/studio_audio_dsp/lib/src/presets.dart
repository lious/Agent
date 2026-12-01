/// Official code-layer loudness presets. Changing a preset is undoable
/// and does not rewrite a user's manual gain.
library;

final class LoudnessPreset {
  const LoudnessPreset({
    required this.id,
    required this.label,
    required this.targetLufs,
    this.ceilingDbTp = -1.0,
  });

  final String id;
  final String label;
  final double targetLufs;
  final double ceilingDbTp;

  static const youtubeWeb = LoudnessPreset(
    id: 'youtube-web',
    label: 'YouTube / TikTok / Web (−14 LUFS)',
    targetLufs: -14.0,
  );
  static const podcastMobile = LoudnessPreset(
    id: 'podcast-mobile',
    label: 'Podcast / Mobile (−16 LUFS)',
    targetLufs: -16.0,
  );
  static const ebuR128 = LoudnessPreset(
    id: 'ebu-r128',
    label: 'EBU R128 (−23 LUFS)',
    targetLufs: -23.0,
  );

  static const List<LoudnessPreset> catalog = [
    youtubeWeb,
    podcastMobile,
    ebuR128,
  ];
}

final class LoudnessPresetHistory {
  LoudnessPresetHistory([this.current = LoudnessPreset.youtubeWeb]);

  LoudnessPreset current;
  final List<LoudnessPreset> _undo = [];
  final List<LoudnessPreset> _redo = [];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  double get manualGainDb => _manualGainDb;
  double _manualGainDb = 0;

  void setPreset(LoudnessPreset next) {
    if (identical(next, current) && next.id == current.id) return;
    _undo.add(current);
    _redo.clear();
    current = next;
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(current);
    current = _undo.removeLast();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(current);
    current = _redo.removeLast();
  }

  /// Analysis and normalization must call this, never assign to the
  /// user's manual gain themselves.
  void setManualGainDb(double value) {
    _manualGainDb = value;
  }
}
