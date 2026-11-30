# Increment 4.25 reviews

## Review 1 — plan binding
Increment 4.11 A_DOES_NOT_IMPLY_SELF_HOSTING officializes only
that an admitted A (authorized third-party API) does not imply
self-hosting rights for that same admitted surface. The s1b
leftover 「不把Wan2.6 API许可倒推其他权重」 is a different
fact: an API license for one model (for example Wan2.6) must
not be used to infer rights over other weight packs (for
example Wan2.2 official weights). 4.11 cannot refuse
transferring an API license across weight packs unless the
implied operation is specifically self-hosting of the same
surface. Increment 4.23 officializes only that prior-version
license evidence is not automatically inherited. Increment 4.21
officializes only that one component being commercial does not
make a chained component commercial. This leftover remains a
missing component-interface.

Same-row 「不代表手机性能已验证」 is not officialized in this
slice, because that is a separate leftover and officializing it
here would risk inventing a real-device qualification runtime.
Same-row 「也不替换现有Wan2.6适配器」 is a product-scope
non-claim, not officialized as an admission.

## Review 2 — acceptance gates
apiLicenseScope is admitted only when the caller does not treat
an API license for one model as authorizing other weight packs
(transferredToOtherWeights stays false, even when
sourceHasApiLicense is true). An unknown kind is
API_LICENSE_SCOPE_KIND_UNKNOWN. Treating that API license as
authorizing other weight packs is
API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS. user_version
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
revenue-aggregation runtime, no training runtime, no
real-device qualification runtime, and no CommercialUseContext
evaluator. Store-release is not claimed. Increment 4.11,
Increment 4.24, Increment 4.23, Increment 3.35, Increment 4.22,
Increment 4.17, Increment 4.13, Increment 4.21, Increment 4.20,
Increment 4.18, Increment 4.14, Increment 4.19, Increment 4.15,
Increment 4.16, and I-033 grant wording are not re-qualified.
「面向用户的商业App托管与商业权重再分发授权不从此推导」,
「不能按系列名启用」, 「CosyVoice3不自动继承2的证据」,
「Kokoro权重Apache不覆盖eSpeak GPL」, 「本地不等于非商业」,
「OpenVoice可商用不使串接F5预训练变成可商用」,
「§2(d)输出可商业使用不等于商业运行权重获准」, 「量化不绕过」,
「最终用户例外不解除发行方义务」, 「用户主动下载不自动免除发行方责任」,
「可信AppProfile商业角色不可被LLM/外部Skill/个人模式降级」,
「不因有API就推断获得自托管权利」, and 「不伪造grant」 are not
officialized again. I-037 remainingScope FTS sentence is
unchanged.
