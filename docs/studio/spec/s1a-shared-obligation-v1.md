# s1a itemized SBOM / rights verification and license, NOTICE, modification-notice, attribution, and AUP retention DEV API v1 (Increment 4.17)

Status: official PLAN plus a DEV-PURE admission implementation slice.
Base d06de5077e91cd4f2b73ceac52a31ce4b17e5aee was clean and matched
origin/feat/studio-foundation-20261125 before editing.

The first-check leftover is this s1a 「共同义务」 sentence, not the
already-official neighboring sentences. Increment 3.35
`LicenseProvenanceAdmission` already refuses washing upstream
conditions by quantize, LoRA, merge, or rename
(`UPSTREAM_CONDITIONS_WASHED`) and substituting a model name for
a file hash (`MODEL_NAME_NOT_HASH`). Those are the next sentences
on the same row, not this one. The Increment 4.08
package-public-license-info contract already completed s1a
「工程仅存许可ID、条款hash、公开义务与可分发清单，不带密钥/合同私密正文」
under ADR 0099 / Increment 1.92 / Increment 2.53 / Increment 3.22
/ Increment 3.24: a project stores public license identifiers,
terms hashes, public obligations, and a distributable inventory,
and must not pack credentials or private contract bodies. That
storage bound is not an itemized SBOM / rights-verification
admission, and it is not a requirement to retain public license
text, NOTICE, modification notices, attribution, and AUP.

This fills the missing component-interface contract for
「代码、权重、VAE、tokenizer、phonemizer、声库、训练数据和参考素材逐项SBOM/权利核验；保许可证/NOTICE/修改说明/归因/AUP」.
Source: s1a row 「共同义务」. Increment 3.41 officializes only
「输出不保证独占/可版权/不侵权」. This admission does not build an
SBOM, invent a packing runtime or a secret-store, or store a
private contract body (`privateContractBodyStored` stays false).
Declared checks and retention flags are labels only.

This increment does not re-qualify Increment 3.35, the Increment
4.08 package-public-license-info contract, Increment 3.41,
Increment 4.16, Increment 4.11, Increment 4.15, Increment 4.13,
Increment 4.14, or I-033 「不代表许可grant」. 「不因有API就推断获得自托管权利」
and 「不伪造grant」 are not officialized again. I-013 stays
partial and is not marked complete. Existing I-013
remainingAcceptance wording is not silently rewritten. I-033
「真实资金对账仍未打开」 and 「不代表许可grant」 stay listed.

## P1 — scope and non-claims

t170u, t169u, t155u, and t158u permit officializing this
already-planned leftover as a Linux/Web interface. They do not
authorize inventing a packing runtime, a secret-store, a paid
API, or a store-terms runtime, downloading production weights,
or claiming real-device, paid-API, or store-release acceptance.

`SharedObligationAdmission.admit()`:

- admits one of the eight itemized component kinds only when
  SBOM / rights verification was declared and public license
  text, NOTICE, modification notice, attribution, and AUP were
  retained (`privateContractBodyStored` stays false)
- an unknown kind, or a component kind outside that set, is
  `SHARED_OBLIGATION_KIND_UNKNOWN`
- a path without declared rights verification is
  `COMPONENT_RIGHTS_UNVERIFIED`
- dropping the public license text is `LICENSE_TEXT_NOT_RETAINED`
- dropping NOTICE is `NOTICE_NOT_RETAINED`
- dropping the modification notice is
  `MODIFICATION_NOTICE_NOT_RETAINED`
- dropping attribution is `ATTRIBUTION_NOT_RETAINED`
- dropping AUP is `AUP_NOT_RETAINED`

`licenseProvenanceRequalified`, `packagePublicLicenseRequalified`,
`outputAssuranceRequalified`, `distributionCompatibilityRequalified`,
`operationImplicationRequalified`, `publisherResponsibilityRequalified`,
`subjectClassificationRequalified`, `restrictionDisclosureRequalified`,
`i033GrantRequalified`, `paidApiCalled`, `jobArchivalInvented`,
`quoteApplyStarted`, `secretStoreInvented`, `packingRuntimeInvented`,
`billingRuntimeInvented`, `commercialUseContextInvented`,
`storeTermsRuntimeInvented`, and `storeReleaseClaimed` stay false.

Project `user_version` stays 9. InversePatch kind stays
`restoreSnapshot`. Schema v10 is not merged. Production FTS/RAG
is not opened.

## Evidence

`docs/implementation/evidence/i013-shared-obligation/`.
ADR 0301.
