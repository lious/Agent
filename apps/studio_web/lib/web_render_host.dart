import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:studio_web_media/studio_web_media.dart';
import 'package:web/web.dart' as web;

import 'web_encode_bridge.dart';

/// ADR 0593/0594 — build the default Web [WebMediaRenderExecutor] for studio_web.
/// Detects VideoEncoder presence and Chrome/Edge vs unverified browsers.
/// ADR 0594 wires [BrowserJsWebEncodePipeline] (real WebCodecs + mediabunny).
/// Does not vendor ffmpeg.wasm or native FFmpeg. Does not claim 60s formal.
bool studioWebCodecsApiPresent() {
  try {
    return globalContext.has('VideoEncoder');
  } catch (_) {
    return false;
  }
}

WebBrowser studioWebDetectBrowser() {
  final ua = web.window.navigator.userAgent.toLowerCase();
  if (ua.contains('edg/')) return WebBrowser.edge;
  if (ua.contains('chrome/') && !ua.contains('edg/')) return WebBrowser.chrome;
  if (ua.contains('safari/') && !ua.contains('chrome/')) {
    return WebBrowser.safari;
  }
  if (ua.contains('firefox/')) return WebBrowser.firefox;
  // Unknown → treat as unverified (not first-batch Chrome/Edge).
  return WebBrowser.firefox;
}

/// Default durable quota for the in-origin Web encode vault (not SQLite).
WebMediaRenderExecutor createStudioWebRenderExecutor({
  FakeOpfsStorage? storage,
  WebOutputVault? vault,
  WebCodecHost? codecHost,
  bool? webCodecsApiPresent,
  WebBrowser? browser,
  WebEncodePipeline? encodePipeline,
}) {
  final api = webCodecsApiPresent ?? studioWebCodecsApiPresent();
  final b = browser ?? studioWebDetectBrowser();
  final codecs = <String>{
    if (api) ...{'avc1.42001e', 'mp4a.40.2', 'vp09.00.10.08', 'opus'},
  };
  return WebMediaRenderExecutor(
    codecHost: codecHost ?? FakeWebCodecHost(supportedCodecs: codecs),
    storage:
        storage ??
        FakeOpfsStorage(quotaBytes: 512 * 1024 * 1024, persistentGranted: true),
    browser: b,
    webCodecsApiPresent: api,
    vault: vault ?? WebOutputVault(),
    demuxLibraryId: mp4boxCandidate.id,
    muxLibraryId: mediabunnyCandidate.id,
    encodePipeline: encodePipeline ?? const BrowserJsWebEncodePipeline(),
  );
}
