# ADR 0286 — VoiceProfile / VoiceRights display-only DEV interface

Status: accepted Increment 3.88 plan plus DEV/interface implementation.
Base `bb969ad216b86c2bafb03bc7930d0c3fff3d6789` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s8s VoiceProfile / VoiceRights display DEV API v1](../studio/spec/s8s-voice-profile-display-v1.md).

The Studio 美术设计功能规划 asked for VoiceProfile and
VoiceRightsRecord display constraints: language, sample net
duration, whether cloning is allowed, revocation, and export
without samples, without implementing a TTS or clone pipeline.
The 3.42 gap audit recorded that these display-only requirements
are not a new engine and that I-049 / I-050 runtimes stay closed.
This increment fills that missing component-interface contract
from the already-written s8e / s8s constraints and lands
display-only DEV bindings.

## Decision

1. Present official VoiceProfile languages and declared sample net
   duration / original timecode. Do not decode audio or run VAD.
2. Display cloning as allowed only with a live voiceClone right.
   A voice description is not an already-cloned identity.
3. Revoked or expired rights are shown as such and block new TTS
   or clone starts without opening those runtimes.
4. Export omits samples by default. Raw sample bytes stay out of
   this slice. TTS is not singing.
5. I-036, I-049, and I-050 remain partial. I-035, I-055, I-059,
   I-061, FilmCraft mapping, Look/three-view preview, and play
   visual vocabulary are not reopened. `user_version` stays 9.

## Consequences

A later I-049 / I-050 or I-004 slice may bind short-phrase preview
playback or sample packaging after those surfaces are officially
opened. This increment does not open them, download production
weights, or treat TTS as singing.
