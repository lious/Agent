"""5.02 planning/IO boundary and immutable-baseline checks."""
import hashlib
from pathlib import Path
import unittest
from tools.tests.test_pro_nle_capability_alignment import FROZEN

ROOT = Path(__file__).resolve().parents[2]

class ProxyRelinkGuard(unittest.TestCase):
    def test_pure_contract_and_truthful_identity(self):
        text = (ROOT / 'packages/studio_media_cache/lib/proxy_relink.dart').read_text()
        self.assertNotIn("import 'dart:io'", text)
        for name in ('ProxyMediaManager', 'OfflineRelinkService', 'MediaBinController',
                     'generating', 'ready', 'failed', 'RELINK_IDENTITY_MISMATCH', 'sourceHash'):
            self.assertIn(name, text)
        io = (ROOT / 'packages/studio_media_cache/lib/studio_media_cache_io.dart').read_text()
        self.assertIn('FfmpegProxyGenerator', io)
        self.assertIn("'mpeg4'", io)

    def test_workbench_hub_and_history_are_wired(self):
        session = (ROOT / 'packages/studio_editor_ui/lib/workbench_session.dart').read_text()
        for token in ('relinkMedia', 'putMedia', 'proxyMode', 'loadedMedia', 'snap.media'):
            self.assertIn(token, session)
        panel = (ROOT / 'packages/studio_editor_ui/lib/media_bin_panel.dart').read_text()
        for token in ('Relink', 'offline-media-banner', '插入时间线', '生成代理', 'MediaBinController'):
            self.assertIn(token, panel)
        hub = (ROOT / 'packages/studio_editor_ui/lib/creation_hub.dart').read_text()
        self.assertIn('mediaToolbar', hub)
        self.assertTrue((ROOT / 'docs/adr/0385-proxy-media-and-offline-relink.md').exists())

    def test_frozen_bytes_unchanged(self):
        for path, digest in FROZEN.items():
            self.assertEqual(hashlib.sha256((ROOT / path).read_bytes()).hexdigest(), digest)

if __name__ == '__main__':
    unittest.main()
