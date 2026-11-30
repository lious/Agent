# Play visual vocabulary DEV component interface v1 (Increment 3.87)

Status: official PLAN plus a DEV/interface implementation slice.
Base fde381fc771d271903b878043e0335ffd4f5fbf7 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the
already-written role-card / scene-marker / script-binding visual
vocabulary, then lands DEV bindings. Sources: Studio 美术设计功能规划
(play domain: 「角色牌、场景标记、脚本绑定的呈现」; design
constraints, not a new protocol or Schema; visual vocabulary follows
the crew/LARP design page; not an 8L PlayRecipe), the design page
「Studio 跨端协作｜剧组创作与实景剧本杀设计提案」, in-repo
multidevice-v1.9 play-mode addenda, the 3.42 gap audit (this was a
design-document candidate with no specified component API), and the
3.67 inventory. It composes already-landed `studio_play` types
(`ScriptVersion`, `WorkPackage`, `SpaceCard`, `PropTag`,
`MysteryClue`) and does not invent a new persistence schema.

It is not I-038, not an 8L PlayRecipe, not RTC, not schema v10, not
a semantic-tree widget API, and not a FoundationApp four-zone
rewrite.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize downloading
production weights, opening a real inference, HDR/LUT, or glTF
runtime, merging XD10 schema v10 into this branch, or claiming
real-device, paid-API, or store-release acceptance.

`PlayVisualVocabulary.present(...)`:

- **Role card.** Presents a character's stable id and name, official
  bible slots already named by the design page (动机 motive、关系
  relationship、口音 accent、动作 action、情绪弧线 emotionArc),
  and that character's sides. Bible values cite the source script
  version and are not a second drifting script. A performer or
  mystery player sees only their own card and participating-scene
  sides, not the full script and not other characters' private
  pages. A mystery public screen does not receive role pages or
  mystery truth. A director or GM may see private citations that
  are not official card slots. Crew confidentiality may hide the
  full script from performers; that is not mystery-style truth
  masking.
- **Scene marker.** Presents stable scene and shot ids, plus the
  work-package call sheet and shot list as already-derived strings
  (拍板/通告组织节奏; this increment does not invent a new slate
  numbering scheme). In mystery mode, official set-dressing markers
  are `SpaceCard` (房间卡) and `PropTag` (道具标签). Published
  clues may appear as public markers; unpublished or private clues
  are hidden from the public screen and from other players.
- **Script binding.** Sides, bible, and markers bind to one
  immutable `scriptVersionId`. Derived pages are regenerated from
  that version. A locked script is not silently overwritten.
  A stale version is not auto-accepted. Turn-of-act / story events
  stay story events and are not disguised as NLE or
  `edit_proposals` commands (reuse `PLAY_UNSUPPORTED_PROPOSAL`).
- Joining a role is not portrait or voice-reuse consent. Face-swap,
  voice clone, and public release stay off by default and need
  independent authorization.
- Does not invent an 8L PlayRecipe, open I-038, open RTC, or merge
  schema v10. `user_version` stays 9. No ProjectDocument writes.
- Does not invent a semantic-tree widget API and does not rewrite
  FoundationApp into finished four-zone chrome.
- Look / three-view preview, I-035, I-055, I-059, I-061, and
  FilmCraft mapping are not reopened.

## P2 — errors

- `PLAY_FULL_SCRIPT_HIDDEN` — a performer, player, or public
  screen is asked to present the full script
- `PLAY_MYSTERY_TRUTH_HIDDEN` — a public screen or other player
  is asked to present mystery truth or another character's page
- `PLAY_PRIVATE_CLUE_HIDDEN` — an unpublished or private clue is
  asked onto a public marker
- `PLAY_SCRIPT_BINDING_DRIFT` — derived sides/bible are treated
  as a second drifting script, or the work package is bound to a
  different script version
- `PLAY_SILENT_OVERWRITE_FORBIDDEN` — a locked script would be
  silently overwritten
- `PLAY_ROLE_JOIN_IS_NOT_CONSENT` — joining a role is treated as
  portrait or voice-reuse consent
- `PLAY_UNSUPPORTED_PROPOSAL` — already admitted: story events
  may not be disguised as NLE / `edit_proposals` commands
- `PLAY_UNKNOWN_CHARACTER` — the requested character is not on
  the bound script

## P3 — tests

1. A performer role card shows official bible slots and own sides,
   not the full script and not another character's sides.
2. A mystery public screen has no role pages, no mystery truth,
   and no unpublished clues; published clues and room/prop markers
   may be public.
3. A mystery player sees only their own role card; a GM may see
   all role pages.
4. Script binding cites `scriptVersionId`; treating derived pages
   as a second script, or silently overwriting a locked script, is
   refused. A stale version is not auto-accepted.
5. Joining a role does not grant portrait or voice-reuse consent.
6. Frozen `studio_play` crew and mystery suites still pass; schema
   v10 is not merged; I-037 「签名包导入与 FTS 召回仍未打开」 is
   kept.

## P4 — landing

I-025 remains partial; FoundationApp is still not finished product
UI. I-038 remains partial and is not this slice. Counts stay
0/62/12/13. This DEV binding is not a pixel widget tree, not
cross-device Stage B, and not a store-release or real-device
qualification.
