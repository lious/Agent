# Increment 4.19 reviews

## Review 1 — plan binding
Increment 4.15 PublisherResponsibilityAdmission already
refuses treating a user-initiated download as automatically
exempting the publisher
(USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER). That is the s1a
「用户主动下载不自动免除发行方责任」 bound. It does not admit
or refuse a claim that a license end-user exception lifts the
publisher's own obligations.

s1b states, on the Stable Audio Open Small 341M row, that an
end-user exception does not lift publisher obligations. A
license end-user exception is a personal or consumer carve-out
in the terms, not the act of clicking download. Officializing
this sentence would not only wrap that 4.15 code. The same
row's revenue cap, enterprise authorization, commercial
registration, and affiliate aggregation are not officialized,
because those would invent a billing or aggregation runtime or
a CommercialUseContext evaluator.

## Review 2 — acceptance gates
endUserException is admitted only when the caller does not
treat a license end-user exception as lifting publisher
obligations (publisherExemptedByEndUserException stays false,
even when endUserExceptionInvoked is true). An unknown kind is
END_USER_EXCEPTION_KIND_UNKNOWN. Treating an end-user
exception as lifting publisher obligations is
END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER. user_version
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
secret-store, no packing runtime, no store-terms runtime, no
revenue-aggregation runtime, and no CommercialUseContext
evaluator. Store-release is not claimed. Increment 4.15,
Increment 4.18, Increment 3.35, Increment 4.14, Increment 4.17,
Increment 4.16, Increment 4.11, Increment 4.13, and I-033 grant
wording are not re-qualified. 「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
