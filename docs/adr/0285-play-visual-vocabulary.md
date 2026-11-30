# ADR 0285 — Play role-card / scene-marker / script-binding DEV interface

Status: accepted Increment 3.87 plan plus DEV/interface implementation.
Base `fde381fc771d271903b878043e0335ffd4f5fbf7` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [Play visual vocabulary DEV component interface v1](../studio/spec/play-visual-vocabulary-v1.md).

The Studio 美术设计功能规划 asked for visual/interaction vocabulary
constraints for crew and LARP (角色牌、场景标记、脚本绑定的呈现),
bound to the crew/LARP design page and explicitly not an 8L
PlayRecipe, new protocol, or new Schema. The 3.42 gap audit recorded
this as a genuine design-document candidate with no specified
component API. This increment fills that missing
component-interface contract from those already-written constraints
and lands DEV bindings on top of existing `studio_play` types. It
does not invent an unrelated product surface, a semantic-tree
widget API, finished four-zone FoundationApp chrome, RTC, or
schema v10.

## Decision

1. Official role-card bible slots are motive, relationship, accent,
   action, and emotionArc. Performers and players see only their
   own card and sides. Public screens do not receive role pages or
   mystery truth.
2. Scene markers use already-stable scene and shot ids, plus
   already-derived call sheet and shot list strings. Mystery
   set dressing reuses `SpaceCard` and `PropTag`. Unpublished
   clues stay off the public board.
3. Sides, bible, and markers bind to one immutable script version.
   Derived pages are not a second drifting script. Locked scripts
   are not silently overwritten. Story events are not NLE commands.
4. Joining a role is not portrait or voice-reuse consent.
5. I-025 and I-038 remain partial. I-035, I-055, I-059, I-061,
   FilmCraft mapping, and Look/three-view preview are not
   reopened. `user_version` stays 9.

## Consequences

A later Flutter or Stage B LAN slice may bind these presentation
slots to pixels or devices after those surfaces are officially
opened. This increment does not open them, download production
weights, or open a real inference runtime.
