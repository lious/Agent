# Increment 3.88 evidence — VoiceProfile / VoiceRights display

Official plan: `docs/studio/spec/s8s-voice-profile-display-v1.md`
ADR: `docs/adr/0286-s8s-voice-profile-display.md`

This slice fills the missing VoiceProfile / VoiceRights display
component-interface contract from already-written s8e / s8s and
art-design voice-domain constraints, then lands display-only DEV
bindings. It does not open I-049 or I-050 runtimes, download
Kokoro or CosyVoice weights, or treat TTS as singing.

## Tests

- `packages/studio_voice/test/voice_profile_display_test.dart`
- frozen I-049 and I-050 studio_voice suites
- `tools/tests/test_s8s_voice_profile_display.py`
