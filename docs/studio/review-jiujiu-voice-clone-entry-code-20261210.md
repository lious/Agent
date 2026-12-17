# 声线克隆产品入口 · 控制器代码审查（2026-12-10 Asia/Shanghai）

审核对象：本地提交 `52f82095`，分支 `audio/voice-clone-entry-20261210`。

- `packages/studio_voice/lib/voice_clone_surface.dart`
- `packages/studio_voice/test/voice_clone_surface_test.dart`

对照：第三次审核 `docs/studio/review-jiujiu-voice-clone-entry-rereview2-20261210.md`，规划 `docs/studio/voice-clone-product-entry-plan.md`。

未推送，未合入 main。复跑 `dart test test/voice_clone_surface_test.dart`：+14 通过。测试全绿不能把 V-015 写成通过。

## 结论

**不完全符合已通过的规划。这一版控制器还不能算通过。**

符合的部分：

- 控制器源文件没有 `import 'dart:io'`，没有从桶文件 `studio_voice.dart` 导出。
- 同意不看运行时。同意开关从开到关走 `ledger.revoke`。
- 运行时不可用且未同意或已撤销时，拒绝码列表同时包含两者，没有选定先返回哪一个。
- 没有新建克隆结果缓存。测试第 3 条没有把空读取写成已验证撤销后的缓存命中。
- 人物页接线、抽屉 AI runner、缓存仍未做，这与通过范围一致。

## 要改

1. **采集或上传在运行时不可用时被定成可用。**
   - 规划 §4.3：运行时不可用时采集或上传是否可用，不定，不决定可用或不可用。
   - 第三次审核：控制器不要用运行时可用性打开或关掉采集或上传。
   - 代码：`canRecordSample` 只看同意。运行时不可用且已同意时，`canRecordSample` 为 true，`recordSample` 会记下样本。测试「consent does not require runtime availability」断言 `canRecordSample` 为 true。
   - 这等于决定了「运行时不可用时采集可用」。改成不要用这个布尔值把该情形标成可用。规划没写的，保持不定。

2. **新增拒绝码 `SAMPLE_REQUIRED`。**
   - 规划只写：没有采集或上传样本时不生成。没有给出这个拒绝码。
   - 控制器在没有样本时把 `SAMPLE_REQUIRED` 放进 `refusalCodes`。
   - 不要新发明对外拒绝码。生成不成功可以保留，样本状态用视图里的 `hasSample` 表示。若要保留这个码，先补进规划再送审。

3. **`canRevokeConsent` 恒为 true。**
   - 规划 §4.3 撤销的前置是账本里有该声线记录。
   - 账本里没有记录时，`revokeConsent` 抛 `VOICE_PROFILE_MISSING`。实测如此。
   - `canRevokeConsent` 不要在没有记录时仍为 true。

## 修改记录

| 文档 | 节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- |
| 本审查 | 全文 | 音频提交 `52f82095`，请看代码是否符合通过的规划 | 不完全符合。采集在运行时不可用时被定成可用；新增 `SAMPLE_REQUIRED`；无记录时 `canRevokeConsent` 仍为 true。改完再送审。不推送，不合 main | 音频提交控制器代码 |
