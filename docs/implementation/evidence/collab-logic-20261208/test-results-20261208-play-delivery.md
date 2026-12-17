# Test results — play delivery / discovery / invite payload (2026-12-08 17:27 Asia/Shanghai)

## Commands and results

```
cd packages/studio_peer_ui && flutter test test/peer_invite_logic_fields_test.dart
→ 3 passed (public payload + hostAddressKnown gate)

cd packages/studio_peer_io && dart test test/play_deliver_tls_test.dart
→ 1 passed (same-machine TLS play.deliver + publish to other subscriber)

cd packages/studio_peer_io && dart test test/peer_invite_and_sync_test.dart
→ 7 passed

cd packages/studio_play && dart test test/play_ledger_and_peer_delivery_test.dart
→ 2 passed

cd packages/studio_editor_ui && flutter test test/collab_logic_entry_wiring_test.dart
→ 14 passed (includes unpaired/web honesty + send-hook delivery)
```

## Cwd note

Invite logic field tests are green from `packages/studio_peer_ui`.
If an editor_ui-driven material shader asset resolution fails for
`packages/material_ui/shaders/ink_sparkle.frag`, re-run under
`packages/studio_peer_ui` — not a product regression for this change.

## Not claimed

- Physical dual-device
- Real system Bonjour/mDNS on this Linux box
- Full-platform RTC / Web cross-device delivery
