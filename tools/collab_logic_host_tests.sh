#!/usr/bin/env bash
# Host-VM collab logic suites for Linux / macOS / Windows runners.
# Same-host two logical peers only. Not physical dual-device acceptance.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
REPORT_DIR="${COLLAB_LOGIC_REPORT_DIR:-}"
mkdir -p "${REPORT_DIR:-/tmp/collab-logic-host}"
OUT_DIR="${REPORT_DIR:-/tmp/collab-logic-host}"

run_suite() {
  local name="$1"
  shift
  echo "==> $name: $*"
  if "$@" 2>&1 | tee "$OUT_DIR/${name}.log"; then
    echo "EXIT=0" | tee -a "$OUT_DIR/${name}.log"
  else
    local code=$?
    echo "EXIT=$code" | tee -a "$OUT_DIR/${name}.log"
    return "$code"
  fi
}

# package unit / widget tests (flutter_tester host VM)
PEER_IO_TESTS=(
  packages/studio_peer_io/test/collab_peer_sync_ops_test.dart
  packages/studio_peer_io/test/joiner_subscribe_push_test.dart
  packages/studio_peer_io/test/peer_invite_and_sync_test.dart
  packages/studio_peer_io/test/peer_subscribe_stream_test.dart
  packages/studio_peer_io/test/snapshot_get_test.dart
  packages/studio_peer_io/test/play_deliver_tls_test.dart
  packages/studio_peer_io/test/native_peer_discovery_test.dart
  packages/studio_peer_io/test/dns_sd_codec_test.dart
  packages/studio_peer_io/test/guide_connect_live_server_test.dart
  packages/studio_peer_io/test/play_fetch_and_catchup_test.dart
  packages/studio_peer_io/test/play_push_visibility_and_size_test.dart
)

COLLAB_EDIT_TESTS=(
  packages/studio_collab_edit/test/conflict_and_apply_test.dart
  packages/studio_collab_edit/test/logical_clock_and_target_test.dart
  packages/studio_collab_edit/test/sync_event_log_and_ledger_test.dart
  packages/studio_collab_edit/test/sync_log_product_truncate_test.dart
)

PEER_UI_TESTS=(
  packages/studio_peer_ui/test/peer_fingerprint_confirm_test.dart
  packages/studio_peer_ui/test/peer_invite_logic_fields_test.dart
  packages/studio_peer_ui/test/subscribe_sequence_gap_test.dart
)

EDITOR_UI_TESTS=(
  packages/studio_editor_ui/test/collab_edit_panel_test.dart
  packages/studio_editor_ui/test/collab_foreground_catchup_test.dart
  packages/studio_editor_ui/test/collab_logic_entry_wiring_test.dart
  packages/studio_editor_ui/test/collab_snapshot_ref_fetch_test.dart
  packages/studio_editor_ui/test/collab_truncated_snapshot_catchup_test.dart
  packages/studio_editor_ui/test/play_catchup_joiner_test.dart
  packages/studio_editor_ui/test/play_explicit_device_register_test.dart
)

PLAY_TESTS=(
  packages/studio_play/test/play_peer_scope_mapping_test.dart
  packages/studio_play/test/play_ledger_and_peer_delivery_test.dart
)

DEMO_TESTS=(
  apps/studio_demo/test/collab_workspace_bind_test.dart
  apps/studio_demo/test/collab_logic_scenarios_test.dart
)

status=0
run_suite peer_io flutter test --reporter=compact "${PEER_IO_TESTS[@]}" || status=1
run_suite collab_edit flutter test --reporter=compact "${COLLAB_EDIT_TESTS[@]}" || status=1
run_suite peer_ui flutter test --reporter=compact "${PEER_UI_TESTS[@]}" || status=1
run_suite editor_ui flutter test --reporter=compact "${EDITOR_UI_TESTS[@]}" || status=1
run_suite play flutter test --reporter=compact "${PLAY_TESTS[@]}" || status=1
run_suite demo flutter test --reporter=compact "${DEMO_TESTS[@]}" || status=1

# tls_session child-process case: Platform.resolvedExecutable must be dart CLI.
# flutter test → flutter_tester → 30s hang. Use repo-root dart test instead.
echo "==> tls_session via: dart test packages/studio_peer_io/test/tls_session_test.dart (cwd=repo root)"
if dart test --reporter=compact packages/studio_peer_io/test/tls_session_test.dart \
  2>&1 | tee "$OUT_DIR/tls_session_dart.log"; then
  echo "EXIT=0" | tee -a "$OUT_DIR/tls_session_dart.log"
else
  code=$?
  echo "EXIT=$code" | tee -a "$OUT_DIR/tls_session_dart.log"
  status=1
fi

echo "HOST_COLLAB_LOGIC_DONE status=$status"
exit "$status"
