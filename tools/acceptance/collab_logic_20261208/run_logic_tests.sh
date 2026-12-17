#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
export PATH="${FLUTTER_ROOT:-/workspace/toolchains/flutter}/bin:$PATH"
cd "$ROOT"
OUT="$ROOT/docs/implementation/evidence/collab-logic-20261208/test-results.md"
{
  echo "# 逻辑测试结果"
  echo
  echo "时间：$(date '+%Y-%m-%d %H:%M:%S %z')（Asia/Shanghai）"
  echo
  echo "## studio_collab_edit"
  dart test packages/studio_collab_edit/test/sync_event_log_and_ledger_test.dart
  echo
  echo "## studio_peer_io invite/sync"
  dart test packages/studio_peer_io/test/peer_invite_and_sync_test.dart packages/studio_peer_io/test/peer_sync_stream_reader_test.dart
  echo
  echo "## studio_play ledger/delivery"
  dart test packages/studio_play/test/play_ledger_and_peer_delivery_test.dart
  echo
  echo "## studio_editor_ui wiring"
  flutter test packages/studio_editor_ui/test/collab_logic_entry_wiring_test.dart
} | tee "$OUT"
