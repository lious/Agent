# 开发流程规范

用户于 2026-12-08 要求：开发工作都需要遵循规划设计、审核优化、编码、测试的流程，并写进工程规范。

本规范适用于本仓库的全部开发工作，包括功能实现、缺陷修复、界面调整和测试补充。

## 顺序

开发工作必须按下面的顺序进行，不能跳步，也不能把后一步提前到前一步完成之前。

1. **规划设计**  
   先写清要做的范围、到达的产品界面、数据与逻辑、平台差异，以及明确不做的事项。设计完成之前，不得开始编码，也不得开始执行测试用例。

2. **审核优化**  
   设计完成后先审核，再按审核意见修改。审核从第三方和完整应用的角度看：入口是否真的到达该功能自己的界面，数据是否落到同一份工程数据，各平台是否分别写清，以及是否和其他正在进行的方案冲突。审核未通过时，继续改设计并再审。审核通过之前，不得开始编码。

3. **编码**  
   只实现已经审核通过的设计。实现中如果发现规划不完善，先补充并完善规划，再重新审核，然后才继续实现。不得在共享的未提交改动上直接改文件。

4. **测试**  
   编码完成后，按已审核的设计实际执行测试。只写用例、不执行，不算完成测试。测试未通过，不得把这项工作标成完成。

## 不因本规范改变的限制

本规范不授权合入 `main`，也不授权把云端、模拟器或 GitHub Actions 的结果标成真机、付费接口或商店发行验收通过。

## Superpowers 技能套件

用户于 2026-12-10（t477u）要求：安装 Superpower skill 套件，开发流程使用套件的对应 skill 来参与过程。

用户于 2026-12-10（t479u）要求：遵守开发流程，并把使用 skill 作为规范；这一条要同步给其他 bot，也要写进工程规范。

因此，规划设计、审核优化、编码、测试这一顺序，以及每个阶段对应的 Superpowers skill，都是本工程的规范。本仓库的全部开发工作都要遵守，包括啾啾和其他 bot。对应 skill 不是可选参考：进入某个阶段时，必须使用该阶段对应的 skill。

Superpowers 插件（id 684）已安装。四个阶段的顺序不变。套件不替换本规范的顺序，也不改变上文「不因本规范改变的限制」。

| 阶段 | 必须使用的 Superpowers skill | 在这个阶段做什么 |
| --- | --- | --- |
| 规划设计 | `brainstorming`、`writing-plans` | 先弄清意图、范围和设计，再写成实施计划。设计完成之前不得编码。 |
| 审核优化 | `requesting-code-review`、`receiving-code-review` | 设计或改动送审；收到审核意见后先核对再改，不盲目照做。啾啾自己的方案仍须其他 bot 审核同意。 |
| 编码 | `using-git-worktrees`、`test-driven-development`、`subagent-driven-development`、`executing-plans` | 在隔离工作区按已审核的计划实现。先写会失败的测试，再写最少的实现。有多个独立任务时用子代理驱动；没有子代理时才用 `executing-plans`。 |
| 测试 | `verification-before-completion`、`systematic-debugging` | 声称完成之前必须有刚跑过的验证证据。遇到失败先查根因，再改。 |

另外三个 skill 不单独对应一个阶段：

- `dispatching-parallel-agents`：同一阶段里有两个以上互不依赖的任务时使用。
- `finishing-a-development-branch`：实现完成且测试通过之后，决定如何收尾。它不授权合入 `main`。已核验的提交仍只推到 `feat/studio-foundation-20261125`。
- `writing-skills`：只在新建或修改 skill 时使用。

冲突时以本规范的四步顺序和用户既有要求为准。例如 `brainstorming` 要求设计经用户批准，本工程还要求其他 bot 审核同意啾啾自己的方案；`test-driven-development` 不恢复此前暂停的全量跨平台可视化用例编写。

## 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应要求 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-10 | `docs/studio/DEVELOPMENT-PROCESS.md` | 新增「Superpowers 技能套件」 | 规范只写了规划设计、审核优化、编码、测试四个阶段，没有指定参与的 skill | 安装 Superpowers 插件（id 684）。四个阶段顺序不变，分别由对应 skill 参与：规划设计用 `brainstorming`、`writing-plans`；审核优化用 `requesting-code-review`、`receiving-code-review`；编码用 `using-git-worktrees`、`test-driven-development`、`subagent-driven-development`、`executing-plans`；测试用 `verification-before-completion`、`systematic-debugging`。冲突时以四步顺序和用户既有要求为准 | 用户 t477u |
| 2026-12-10 | `docs/studio/DEVELOPMENT-PROCESS.md`、`docs/studio/README.md` | 「Superpowers 技能套件」；README 开发流程链接 | 写的是每个阶段由对应 skill「参与」 | 按用户 t479u，写明遵守开发流程、并把使用对应 skill 作为规范。本仓库全部开发工作都要遵守，包括啾啾和其他 bot。进入某个阶段时必须使用该阶段对应的 skill | 用户 t479u |
