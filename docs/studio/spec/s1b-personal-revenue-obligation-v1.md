# s1b low personal revenue does not lift territory or similar obligations, and does not promise global consumer distribution DEV API v1 (Increment 4.20)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base eed655c7114b89f2bf8e225ca2ab50671d290856 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover 「§2(d)输出可商业使用不等于商业运行权重获准」
is already complete and is not officialized or re-qualified here.
Increment 4.11 `OperationImplicationAdmission` already refuses
treating an admitted O (commercial output) as reverse-authorizing
a disallowed weight run (`O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN`).
s1a already writes 「O不反向授权违规运行权重」. The FLUX NC License
§2(d) sentence is that same bound. Officializing it would only
wrap that code. The adjacent FLUX sentences are also not taken:
「量化不绕过」 is already complete under Increment 3.35
`UPSTREAM_CONDITIONS_WASHED`, and 「合法获授权API输出独立核验」
would invent vendor-offer or paid-API verification.

This fills the missing component-interface contract for s1b
「个人低营收不解除地域等义务，不能据此承诺全球C端发行」.
Source: s1b Tencent HunyuanVideo-1.5 row. Increment 4.14
officializes only disclosure of *known* restrictions. Increment
4.18 officializes only that territory must not be empty and that
unknown revenue or competition must not be filled in as 0 or
false. Increment 4.19 officializes only that a license end-user
exception does not lift publisher obligations. None of those
admits or refuses treating *low personal revenue* as lifting
territory or similar obligations, or as authorizing a promise of
global consumer distribution. This admission does not evaluate
actual revenue or territory membership, and does not invent a
`CommercialUseContext` evaluator, a revenue-aggregation runtime,
or a store-release claim. Declared flags are labels only.

This increment does not re-qualify Increment 4.11, Increment 3.35,
Increment 4.18, Increment 4.14, Increment 4.19, Increment 4.15,
Increment 4.17, Increment 4.16, Increment 4.13, or I-033
「不代表许可grant」. 「最终用户例外不解除发行方义务」,
「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-013 stays partial and is not marked
complete. Existing I-013 remainingAcceptance wording is not
silently rewritten. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a CommercialUseContext evaluator, a billing
runtime, a paid API, a packing runtime, or a store-terms
runtime, downloading production weights, or claiming
real-device, paid-API, or store-release acceptance.
Real-funds reconciliation stays unopened.

`PersonalRevenueObligationAdmission.admit()`:

- admits `personalRevenueObligation` only when low personal
  revenue is not treated as lifting territory or similar
  obligations, and is not treated as authorizing a promise of
  global consumer distribution
  (`territoryObligationsLiftedByLowPersonalRevenue` and
  `globalConsumerDistributionPromised` stay false)
- an unknown kind is `PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN`
- treating low personal revenue as lifting territory or similar
  obligations is `LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY`
- treating low personal revenue as authorizing a global
  consumer-distribution promise is
  `LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION`

`operationImplicationRequalified`, `licenseProvenanceRequalified`,
`unknownDefaultRequalified`, `restrictionDisclosureRequalified`,
`endUserExceptionRequalified`, `publisherResponsibilityRequalified`,
`sharedObligationRequalified`, `distributionCompatibilityRequalified`,
`subjectClassificationRequalified`, `i033GrantRequalified`,
`paidApiCalled`, `jobArchivalInvented`, `quoteApplyStarted`,
`secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, `storeReleaseClaimed`, and
`affiliateRevenueAggregated` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-personal-revenue-obligation/`.
ADR 0304.
