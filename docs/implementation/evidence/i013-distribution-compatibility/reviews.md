# Increment 4.16 reviews

## Review 1 — plan binding
The first-check leftover 「不因有API就推断获得自托管权利」 is
already complete under Increment 4.11
A_DOES_NOT_IMPLY_SELF_HOSTING: admitting A (an authorized
third-party API) does not authorize self-hosting. That clause
is not taken. The adjacent vendor/offer verification sentence
is not taken, because that would invent a paid API.

s1a already writes that D and R must check App Store terms,
link and source-code obligations, and weight-redistribution
compatibility. Increment 4.15 officializes only that a
user-initiated download does not automatically exempt the
publisher, and left this D/R sentence unofficial. I-058
officializes the app's own unverified-feature and store-release
gate, not a D/R compatibility declaration. This increment
officializes the missing s1a declaration interface. It does
not evaluate terms, invent a store-terms runtime, or claim
store-release acceptance.

## Review 2 — acceptance gates
D or R is admitted only when store terms, link and source-code
obligations, and weight-redistribution compatibility were
declared checked (storeReleaseClaimed stays false). An unknown
kind, or an operation other than D or R, is
DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN. A D or R path without
a declared store-terms check is
STORE_TERMS_COMPATIBILITY_UNVERIFIED. A missing link/source
check is LINK_SOURCE_OBLIGATION_UNVERIFIED. A missing
weight-redistribution check is
WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED. user_version
stays 9. InversePatch kind stays restoreSnapshot.

## Review 3 — non-claims
I-013 stays partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-001
「两App同asset字节但session不可互读」 is unchanged. I-003
「namespace越界读写=0」 is unchanged. I-005 remainingAcceptance
is unchanged. I-006 and I-007 remainingAcceptance stay empty.
I-012 remainingAcceptance is unchanged. I-025
「恢复最后durable编辑；导出通过I-024」 is unchanged. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed
and are not re-qualified. I-014, I-024, I-026, I-040, I-042,
I-053, and I-054 stay partial. Counts stay 0/62/12/13. No paid
API, no billing runtime, no quote/apply, no job archival, no
secret-store, no packing runtime, and no store-terms runtime.
Store-release is not claimed. Increment 4.11, Increment 4.15,
Increment 4.13, Increment 4.14, and I-033 grant wording are
not re-qualified. 「不伪造grant」 is not officialized again.
I-037 remainingScope FTS sentence is unchanged.
