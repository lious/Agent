"""Increment 5.05/ADR 0388: contracts stay isolated, Web-safe and honest."""
import hashlib
import json
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


class ProMotionFxGuard(unittest.TestCase):
    def test_web_safe_sources_and_independent_package(self):
        package = ROOT / 'packages/studio_motion_fx'
        self.assertEqual(json.loads((package / 'pubspec.yaml').read_text())['name'], 'studio_motion_fx')
        # Web-safety applies to shipped lib/ (+ editor panels). Test helpers may
        # use dart:io to load fixtures / invoke the external Linux vision runner.
        files = list((package / 'lib').rglob('*.dart')) + [
            ROOT / 'packages/studio_editor_ui/lib/bezier_curve_editor_card.dart',
            ROOT / 'packages/studio_editor_ui/lib/motion_fx_inspector_panel.dart',
        ]
        self.assertGreater(len(files), 5)
        io_ban = r"(?:import|export)\s+['\"]dart:(?:io|ffi)['\"]"
        ffi_ban = r"(?:import|export)\s+['\"]dart:ffi['\"]"
        io_only = r"(?:import|export)\s+['\"]dart:io['\"]"
        for path in files:
            body = path.read_text()
            self.assertNotRegex(body, io_ban, str(path))
            self.assertNotIn('Process.run', body)
        for path in package.rglob('*.dart'):
            body = path.read_text()
            self.assertNotRegex(body, ffi_ban, str(path))
            posix = path.as_posix()
            if '/test/' in posix or posix.endswith('_test.dart'):
                continue
            self.assertNotRegex(body, io_only, str(path))

    def test_adr_boundaries_and_public_contracts(self):
        adr = (ROOT / 'docs/adr/0388-pro-motion-fx-keyframes-speed-masks.md').read_text()
        for token in ['Increment 5.05', 'Phase 5C', 'GPU', 'AI', 'hold/linear', '0/62/12/13', '0/8/1/1']:
            self.assertIn(token, adr)
        source = '\n'.join(p.read_text() for p in (ROOT / 'packages/studio_motion_fx/lib').rglob('*.dart'))
        for name in ['KeyframeTrack', 'BezierKeyframe', 'CubicBezierEasing', 'KeyframeEvaluator', 'SpeedRampCurve', 'TimeRemapEvaluator', 'FreezeFrameSegment', 'ShapeMask', 'MaskStack', 'MotionTrackPath', 'MotionTrackSample', 'AdjustmentLayerClip', 'AdjustmentStackResolver']:
            self.assertRegex(source, rf'class {name}\b')
        self.assertIn('performsModelInference => false', source)
        self.assertIn('performsAudioProcessing => false', source)

    def test_frozen_hashes_counts_and_schema_version(self):
        expected = {
            'docs/implementation/task-status.json': '5a3caccd508f1784e097fe20744fcfc28e5cd01a7d5a20294a3433bfb93ae545',
            'docs/implementation/multidevice-status.json': '7245d9b5431cd5041369bd91df581cae11235bead8f4639df9b5ff85dd75dd13',
            'packages/studio_assets/third_party/sodium_web/LICENSE.core': '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683',
            'packages/studio_store/lib/studio_store.dart': 'ef14a0b4b2310d7f04ffaa17e384a73696cb1d769d717f51c3ba66b8ed912367',
        }
        for name, digest in expected.items():
            self.assertEqual(hashlib.sha256((ROOT / name).read_bytes()).hexdigest(), digest, name)
        for name, counts in [('task-status.json', [0, 62, 12, 13]), ('multidevice-status.json', [0, 8, 1, 1])]:
            data = json.loads((ROOT / 'docs/implementation' / name).read_text())
            keys = ['complete', 'partial', 'planned', 'blocked']
            self.assertEqual([data['counts'][key] for key in keys], counts)
            self.assertEqual([sum(t['status'] == key for t in data['tasks']) for key in keys], counts)
        source = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()
        self.assertEqual(max(map(int, re.findall(r'_db\.userVersion\s*=\s*(\d+)', source))), 9)


if __name__ == '__main__':
    unittest.main()
