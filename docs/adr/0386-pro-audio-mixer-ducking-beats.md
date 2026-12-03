# ADR 0386 — 专业音频混音、自动闪避与节拍引擎

- 状态：Accepted（Increment 5.03，Phase 5E 引擎切片）
- 来源：`132e3d91d9264c80c76ac61b6f1559eae6d8423d`；源父提交 `82a9994f94091748ac29e522fb623f150224a454`。
- 集成基线：`70657e5e9623c2c66943eb7ff7d6034fd4c9e9c8`。

## 决策与实现

隔离重放音频助手的冻结提交，仅扩展 `studio_audio_dsp` 的纯 Dart 数值处理核心及其测试、证据，不改助手源克隆。公开 AudioMixerGraph / MixerTrack / MixerBus：Gate → 三段 RBJ 参数 EQ → Compressor → 推子及音量/声像自动化 → 等功率声像 → Mute/Solo → 子总线/主总线。Mute 优先于 Solo；声像中心双声道 unity、极端声像采用 sqrt(2) 增益的显式约定以测试为准。

同时提供 AutoDuckingProcessor 及 trace、基于 FFT spectral flux 的 BeatMarkerDetector，以及 linear/hold 自动化插值。处理输入为已解码 PCM；参数非法或不支持的采样布局显式拒绝，不承诺任意媒体输入。

## 诚实边界

这是 Phase 5E 的提前引擎交付，不代表规划中 Phase 5B 结构编辑或完整 Phase 5E 产品体验完成；规划路线原编号与本次实际顺序通过本 ADR 区分，既有规划/台账不改写。未接默认工作台 Mixer UI、实时设备/媒体解码、最终导出渲染管线；NoiseGate 不等于 AI/频谱降噪；节拍检测不等于任意音乐的人工标注真值。仅以受测子总线汇入 master 的路径为本次保证，不宣称任意深度/环路总线路由。没有引入商业音效、模型权重或宿主 FFmpeg 分发。

## 父级验证

- `dart analyze packages/studio_audio_dsp`：0 issues。
- `dart test packages/studio_audio_dsp`：54/54 通过。
- 源分支、HEAD、唯一父提交、作者及干净状态已只读核对；新增核心及整个音频包无 `dart:io` 导入。
- 源差异为 18 文件，仅增加库/测试/证据并扩展导出；既有测试未修改，无 build/权重/冻结文件变更。
- 保持 LICENSE.core、SQLite user_version=9、87 项台账 0/62/12/13 与 XD 0/8/1/1 不变；不将上述引擎测试当作真机或最终产品验收。
