# Increment 3.87 reviews

## Review 1 — plan binding
The Studio 美术设计功能规划 asked for visual/interaction vocabulary
constraints for 角色牌、场景标记、脚本绑定的呈现, bound to the
crew/LARP design page and explicitly not an 8L PlayRecipe, new
protocol, or new Schema. The design page already names immutable
script versions, sides, bible slots (动机、关系、口音、动作、情绪弧线),
call-sheet/slate rhythm, mystery 房间卡 / 道具标签 / 线索, public-screen
isolation, and that joining a role is not portrait or voice-reuse
consent. The 3.42 audit recorded this as a genuine design-document
candidate with no specified component API. This increment
officializes that interface and composes existing studio_play types
without inventing persistence or schema v10.

## Review 2 — acceptance gates
A performer or mystery player sees only their own role card and
sides, not the full script and not another character's private
page. A mystery public screen has no role pages, no mystery truth,
and no unpublished clues; room cards, prop tags, and published
clues may be public. Script binding cites scriptVersionId; derived
pages are not a second drifting script; a locked script is not
silently overwritten. Joining a role does not grant portrait or
voice-reuse consent. Story events cannot be disguised as NLE
commands. documentWrites stays 0. user_version stays 9.

## Review 3 — non-claims
I-025 stays partial; FoundationApp is not finished four-zone chrome.
I-038 stays partial and is not this slice. Counts stay 0/62/12/13.
No PlayRecipe, RTC, schema v10, pixel widget tree, or semantic-tree
widget API. Look/three-view preview and FilmCraft mapping are not
reopened. I-035, I-055, I-059, and I-061 stay planned. V-006,
V-020, and V-026 stay unmet. Increments 3.74–3.86 are not
requalified. I-037 remainingAcceptance stays empty and the FTS
remainingScope sentence is unchanged. I-004 attach stays unopened.
