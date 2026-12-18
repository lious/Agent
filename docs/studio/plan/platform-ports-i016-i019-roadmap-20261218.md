# Studio 多端原生端口路线与前置门禁（I-016～I-019，2026-12-18 Asia/Shanghai）

> 状态口径（严格诚实，绝不虚报）：
> - **`I-016`（macOS 原生端口）**：**`planned`**（仅补齐 `apps/studio_demo/macos/` Flutter 宿主骨架，尚未在 macOS/Xcode 环境编译或真机验收）。
> - **`I-017`（Windows 原生端口）**：**`planned`**（仅补齐 `apps/studio_demo/windows/` Flutter 宿主骨架，尚未在 Windows/MSVC 环境编译或真机验收）。
> - **`I-018`（iOS 原生端口）**：**`planned`**（仅补齐 `apps/studio_demo/ios/` Flutter 宿主骨架，尚未在 macOS/Xcode/iOS 真机签名编译或验收）。
> - **`I-019`（Android 原生端口）**：**`planned`**（仅补齐 `apps/studio_demo/android/` Flutter 宿主骨架，尚未在 Android SDK/NDK 环境构建 APK 或真机验收）。
> - **`I-020`（Web 原生/浏览器端）**：**`partial`**（纯 Dart 层零 `dart:io`/`dart:ffi` 护栏持续保持；按用户优先级降低，不作为当前阻塞项）。
> - **托管网络约束**：直接 RTC 候选因托管网络策略不可用（`directRtcAvailable == false`），跨设备同会话计算保持双向 TLS 回环/局域网通道。

---

## 1. 本切片交付内容（Batch 7 Slice 2）

在 `apps/studio_demo/` 下生成四个缺失的最小 Flutter 宿主骨架目录，且**零改动**既有 `lib/`、`linux/`、`pubspec.yaml`、`test/` 与 `integration_test/`：
- `apps/studio_demo/macos/`（`Runner.xcodeproj/project.pbxproj`、`Runner/Info.plist`、`Runner/DebugProfile.entitlements` 等）
- `apps/studio_demo/windows/`（`CMakeLists.txt`、`runner/CMakeLists.txt`、`runner/main.cpp` 等）
- `apps/studio_demo/ios/`（`Runner.xcodeproj/project.pbxproj`、`Runner/Info.plist`、`Runner/AppDelegate.swift` 等）
- `apps/studio_demo/android/`（`build.gradle.kts`、`app/build.gradle.kts`、`app/src/main/AndroidManifest.xml` 等）

---

## 2. 四端原生端口前置条件矩阵

| 平台 / 追踪项 | 原生构建工具链 | 音频/渲染与 LGPL FFmpeg 动态库 | 硬编解码端口（`studio_hw_codec_ports`） | 签名、权限与分发门禁 | 当前验收状态 |
| --- | --- | --- | --- | --- | --- |
| **macOS (`I-016`)** | macOS 宿主 + Xcode + CocoaPods + CMake | 编出 `libstudio_media.dylib` 并动态链接 LGPL FFmpeg（禁止 `--enable-gpl` / libx264）；音频切换 CoreAudio | `VideoToolbox`（`h264_videotoolbox` / `hevc_videotoolbox`），接入 `HwPortDiagnosticsReport` | App Sandbox 文件选择权限（`com.apple.security.files.user-selected.read-write`）、局域网发现权限（`NSLocalNetworkUsageDescription`）、公证签名 | **`planned`**（未在 macOS 构建） |
| **Windows (`I-017`)** | Windows 10/11 + Visual Studio 2022（Desktop C++）+ CMake | 编出 `studio_media.dll` 并随包分发 LGPL FFmpeg DLL（动态链接、保留 LGPL 替换合规）；音频切换 WASAPI | `MediaFoundation` / D3D11VA / NVENC（通过 LGPL 动态库探针核验，无 GPL 组件） | 文件选择器切换 `file_selector_windows`、防火墙局域网 mTLS 端口放行、代码签名 | **`planned`**（未在 Windows 构建） |
| **iOS (`I-018`)** | macOS 宿主 + Xcode + Apple Developer 证书 | 编出 `libstudio_media.xcframework` + LGPL FFmpeg 动态框架（满足 App Store 动态库与许可证披露）；音频走 AVAudioSession/CoreAudio | `VideoToolbox` 硬件编解码，实测内存上限与后台中断恢复 | `NSLocalNetworkUsageDescription`、`NSBonjourServices`（`_studio-peer._tcp`）、相册/文件访问权限、TestFlight 真机验收 | **`planned`**（未在 Xcode/真机构建） |
| **Android (`I-019`)** | Android SDK + NDK（r26+）+ Gradle + CMake | NDK 交叉编译 `arm64-v8a` / `x86_64` `libstudio_media.so` 与 LGPL FFmpeg `.so`；音频切换 AAudio / Oboe | `MediaCodec`（`h264_mediacodec` / `hevc_mediacodec`） | `INTERNET` / `ACCESS_NETWORK_STATE` / `CHANGE_WIFI_MULTICAST_STATE`（mDNS 发现）、Scoped Storage SAF 文件选择、真机验收 | **`planned`**（未在 Android SDK/NDK 构建） |

---

## 3. 推进顺序与验证红线

1. **禁止云端 Linux 伪造他端通过**：在具备真实 macOS / Windows / iOS / Android 构建机与真机之前，**不得**把 `I-016～I-019` 从 `planned` 改为 `implemented` 或 `verified`，也不得修改 `remainingAcceptance` 冻结项。
2. **文件选择器与 FFI 适配解耦**：`apps/studio_demo/pubspec.yaml` 当前显式引入 `file_selector_linux`；后续进入各端真实编译切片时，再以统一 `file_selector` 插件或按平台插件替换，本切片不改 `pubspec.yaml` 以保持 Linux 现有 CI 零回归。
3. **跨端协同能力复用**：四端原生构建跑通后，直接复用已合入的 `studio_hw_codec_ports`（`HwPortDiagnosticsReport` → `studio.hwCodecCapability.v1`）、`studio_peer_ui`（`ComputeCapabilityRouter` / `ComputeSessionDispatcher` / `ComputeSessionCoordinator`）与 `studio_peer_io`（`ComputeScheduleLiveBridge`），保持 `directRtcAvailable == false` 与 `gplBlocked` 门禁一致。

---

## 4. 修改记录

| 日期 | 文档 | 章节 | 改前 | 改后 | 对应 |
| --- | --- | --- | --- | --- | --- |
| 2026-12-18 | `platform-ports-i016-i019-roadmap-20261218.md` | 全文新增 | `apps/studio_demo/` 仅有 `linux/` 宿主目录，缺少 `macos/`、`windows/`、`ios/`、`android/` 宿主骨架及分平台端口前置条件清单 | 随 Batch 7 Slice 2 补齐四端最小 Flutter 宿主骨架，并新增分平台工具链、LGPL 动态库、硬编解码与权限门禁路线文档；严格保持 `I-016～I-019 = planned`、`I-020 = partial` | 跨端 Batch 7 Slice 2（基于 4/4 过审规划 `e5b36e09`） |
