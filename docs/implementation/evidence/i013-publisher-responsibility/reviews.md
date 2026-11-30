# Increment 4.15 reviews

## Review 1 — plan binding
s1a already writes that a user-initiated download does not
automatically exempt the publisher. Increment 4.11
OperationImplicationAdmission officializes that C does not
imply H or D and A does not imply self-hosting; that is an
operation-implication bound, not this publisher-responsibility
bound. Increment 4.13 officializes subject classification
(free acquisition is not automatically non-commercial; creator
and operator rights are evaluated separately). Increment 4.14
officializes disclosure of known restrictions. I-033
「不代表许可grant」 is a billing/execution scope limit, not a
user-download exemption bound. This increment officializes the
missing s1a publisher-responsibility interface and does not
invent a store-terms, packing, or paid-API runtime.

## Review 2 — acceptance gates
A publisher-responsibility path is admitted only when a
user-initiated download is not treated as automatically
exempting the publisher (publisherExemptedByUserDownload stays
false, including when userInitiatedDownload is true). An
unknown kind is PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN, even if
an exemption claim is also present. Treating a user-initiated
download as automatically exempting the publisher is
USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER. App Store term checks
and “不因有API就推断获得自托管权利” are not officialized here.
user_version stays 9. InversePatch kind stays restoreSnapshot.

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
Increment 4.11, Increment 4.13, Increment 4.14, and I-033
grant wording are not re-qualified. 「不伪造grant」 is not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
