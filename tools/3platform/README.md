# Linux + Web + Android 三端联调脚手架

本目录是同机开发联调脚手架，不是真机 E2E，也不是 XD-010。
`LoopbackPlayLanFabric.claimPhysicalE2e` 保持 `PLAY_LAN_PHYSICAL_E2E_UNCLAIMED`。
不绕过、不重试直接 RTC。不改 `studio_store` schema，`user_version` 必须保持 9。

## 工具链（持久化在 `/workspace/toolchains`）

| 组件 | 路径 |
| --- | --- |
| JDK 17 (Temurin 17.0.21.1+2) | `/workspace/toolchains/jdk-17` |
| Android SDK | `/workspace/toolchains/android-sdk` |
| AVD `studio_api34` (API 34, google_apis x86_64) | `/workspace/toolchains/android-avd` |
| Gradle home | `/workspace/toolchains/gradle-home` |
| Flutter 3.50.1 | `/workspace/toolchains/flutter` |
| Chrome | `/workspace/toolchains/browser/chrome-test` |

先 `source tools/3platform/env.sh`，再运行下面的命令。`flutter doctor -v` 应显示 Android toolchain 通过。

## 一键运行

在仓库根目录：

```bash
source tools/3platform/env.sh
python3 tools/acceptance/run_3platform_harness.py --report tools/3platform/last-report.json
# 或者
tools/3platform/run_all.sh
```

脚本会分别跑：

1. **Linux**：`dart analyze` + `dart test`（`studio_harness` 的 loopback 合同、`device_scheduler`，以及 `studio_peer_io` 的 compute-worker outbox 与 loopback TCP server）。
2. **Web**：`CHROME_EXECUTABLE` 指向本机 Chrome，跑 `apps/studio_web/test/three_platform_browser_test.dart`，以及官方 `browser_test.dart` 中 IndexedDB 与 shared compute 两项。官方编辑器 widget 测试在默认 800×600 WidgetTester 视口里可能点不到 `rename`，本脚手架不改该测试，也不把它当作联调失败。
3. **Android**：`flutter build apk --debug` 构建 `apps/studio_android_harness`；若模拟器 `sys.boot_completed=1`，再 `adb reverse` 接到 Linux loopback compute server，并跑 integration_test。若模拟器未就绪，Android 运行步骤标记为 blocked（fail-closed，不伪造通过）。

模拟器：

```bash
tools/3platform/start_emulator.sh          # 先试 KVM
tools/3platform/start_emulator.sh --accel=off --timeout 240
tools/3platform/stop_emulator.sh
```

## 已知盒内限制（KVM）

`/dev/kvm` 的 ACL 组常为 `pulse-access`。即使用户已在该组，**当前 shell 的补充组可能未刷新**，直接 `open(/dev/kvm)` 会 `Permission denied`；`start_emulator.sh` 会在需要时用 `sg pulse-access` 启动。即便 KVM 对进程可用，本云端仍可能触发宿主 **`KVM_HOST_BUG`**（nested `kvm_arch_vcpu_create`），guest 不 boot、`adb` 长期 `offline`——见 ADR 0568。此时改走公开仓标准 GitHub Actions（`ubuntu-latest`），**不等于**真机验收。

## 已知盒内限制（KVM）

本助手云端电脑是 KVM 客户机，`/dev/kvm` 存在且 `emulator -accel-check` 会报 KVM usable。但在实际创建 vCPU 时，宿主内核可能触发：

`kernel BUG at arch/x86/kvm/x86.c:689` / `kvm_spurious_fault` / `kvm_arch_vcpu_create`

此时进程可能空转、没有 `kvm-vcpu`、adb 设备一直 `offline`。这不是 AVD 配置错误。模拟器 37 默认拒绝 `-accel off`（需 `ANDROID_I_WANT_MY_TCG=yes`，`start_emulator.sh --accel=off` 会设置该变量）。软件模拟如在 3–4 分钟内没有 boot 进展，脚本会停掉进程并在报告里如实记录阻塞，而不是宣布 Android 运行通过。

## 明确不在范围

- 真机 / 双机 / 全平台完成，或把 XD-006 改成 complete、把 XD-010 解除 blocked
- schema v10 / `edit_proposals`
- 直接 RTC 正向重试
- 推送分支、开 PR、合入 main
