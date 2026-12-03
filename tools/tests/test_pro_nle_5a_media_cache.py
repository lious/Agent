"""5.01 static boundary checks, not a decoded-media qualification substitute."""
from pathlib import Path
import unittest
from tools.tests.test_pro_nle_capability_alignment import FROZEN
import hashlib

ROOT = Path(__file__).resolve().parents[2]

class MediaCacheGuard(unittest.TestCase):
    def test_core_boundary(self):
        text = (ROOT / 'packages/studio_media_cache/lib/studio_media_cache.dart').read_text()
        self.assertNotIn("import 'dart:io'", text)
        self.assertNotIn('studio_media_cache_io.dart', text)
        for name in ('FilmstripCachePort', 'WaveformPeakCachePort', 'InMemoryFilmstripCache',
                     'InMemoryWaveformPeakCache', 'WFPEAK', 'bucketFrames', 'rms'):
            self.assertIn(name, text)

    def test_real_extraction_and_ui(self):
        io = (ROOT / 'packages/studio_media_cache/lib/studio_media_cache_io.dart').read_text()
        for token in ('FfmpegFilmstripExtractor', 'FfmpegWaveformPeakExtractor', 'f32le',
                      'sourceHash', 'SOURCE_HASH_MISMATCH', '.wfpeak'):
            self.assertIn(token, io)
        ui = (ROOT / 'packages/studio_editor_ui/lib/pro_timeline_editor.dart').read_text()
        for token in ('真实抽取帧', '非解码帧', '未生成 PCM 波形', 'filmstripCache', 'waveformCache'):
            self.assertIn(token, ui)
        self.assertTrue((ROOT / 'docs/adr/0384-real-filmstrip-and-waveform-cache.md').exists())

    def test_frozen_bytes(self):
        for path, digest in FROZEN.items():
            self.assertEqual(hashlib.sha256((ROOT / path).read_bytes()).hexdigest(), digest)

if __name__ == '__main__':
    unittest.main()
