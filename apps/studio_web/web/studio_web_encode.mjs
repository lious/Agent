/**
 * ADR 0594 — Real WebCodecs VideoEncoder + mediabunny Mp4OutputFormat mux.
 * Not ffmpeg.wasm. Not native FFmpeg.
 * Exposes window.studioWebEncode(request) => Promise<{ok, bytesBase64|code, detail}>
 */
import {
  Output,
  Mp4OutputFormat,
  BufferTarget,
  EncodedVideoPacketSource,
  EncodedPacket,
} from './vendor/mediabunny-1.66.5.min.mjs';

function b64FromBytes(bytes) {
  let s = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    s += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk));
  }
  return btoa(s);
}

function assertFtyp(bytes) {
  // ISO BMFF: size(4) + 'ftyp'(4) typically at offset 4
  if (bytes.length < 8) return false;
  const tag = String.fromCharCode(bytes[4], bytes[5], bytes[6], bytes[7]);
  return tag === 'ftyp';
}

/**
 * @param {{
 *   codec?: string,
 *   width?: number,
 *   height?: number,
 *   frameCount?: number,
 *   fps?: number,
 *   bitrate?: number,
 *   jobId?: string,
 * }} request
 */
export async function studioWebEncode(request = {}) {
  const codec = request.codec || 'avc1.42001e';
  const width = request.width || 320;
  const height = request.height || 240;
  const frameCount = Math.max(1, Math.min(request.frameCount || 8, 90));
  const fps = request.fps || 10;
  const bitrate = request.bitrate || 400_000;
  const cancelled = () =>
    !!(request.isCancelled && request.isCancelled());

  if (typeof VideoEncoder === 'undefined') {
    return { ok: false, code: 'BROWSER_FEATURE_UNVERIFIED', detail: 'VideoEncoder missing' };
  }

  const support = await VideoEncoder.isConfigSupported({
    codec,
    width,
    height,
    bitrate,
    framerate: fps,
    avc: { format: 'avc' },
  });
  if (!support.supported) {
    return { ok: false, code: 'CODEC_UNSUPPORTED', detail: codec };
  }

  const output = new Output({
    format: new Mp4OutputFormat(),
    target: new BufferTarget(),
  });
  const source = new EncodedVideoPacketSource('avc');
  output.addVideoTrack(source, { frameRate: fps });
  await output.start();

  let encoderError = null;
  const encoder = new VideoEncoder({
    output: async (chunk, meta) => {
      await source.add(EncodedPacket.fromEncodedChunk(chunk), meta);
    },
    error: (e) => {
      encoderError = e;
    },
  });
  encoder.configure({
    codec,
    width,
    height,
    bitrate,
    framerate: fps,
    avc: { format: 'avc' },
  });

  const canvas = new OffscreenCanvas(width, height);
  const ctx = canvas.getContext('2d', { alpha: false });

  try {
    for (let i = 0; i < frameCount; i++) {
      if (cancelled()) {
        try { encoder.close(); } catch (_) {}
        try { await output.cancel?.(); } catch (_) {}
        return { ok: false, code: 'RENDER_CANCELLED', detail: request.jobId || '' };
      }
      // Distinct solid frames so the bitstream is not empty padding.
      const t = i / Math.max(1, frameCount - 1);
      ctx.fillStyle = `rgb(${Math.floor(40 + 200 * t)},40,${Math.floor(200 - 160 * t)})`;
      ctx.fillRect(0, 0, width, height);
      ctx.fillStyle = '#ffffff';
      ctx.font = '24px sans-serif';
      ctx.fillText(`f${i}`, 16, 40);

      const frame = new VideoFrame(canvas, {
        timestamp: Math.round((i * 1e6) / fps),
        duration: Math.round(1e6 / fps),
      });
      encoder.encode(frame, { keyFrame: i === 0 || i % 5 === 0 });
      frame.close();
      if (typeof request.onProgress === 'function') {
        request.onProgress((i + 1) / (frameCount + 2));
      }
      // Drain encoder queue a bit
      while (encoder.encodeQueueSize > 4) {
        await new Promise((r) => setTimeout(r, 0));
      }
    }
    await encoder.flush();
    encoder.close();
    if (encoderError) {
      return { ok: false, code: 'WEB_ENCODE_FAILED', detail: String(encoderError) };
    }
    await output.finalize();
    const buf = output.target.buffer;
    if (!buf || buf.byteLength === 0) {
      return { ok: false, code: 'WEB_ENCODE_EMPTY', detail: 'mux produced empty buffer' };
    }
    const bytes = new Uint8Array(buf);
    if (!assertFtyp(bytes)) {
      return { ok: false, code: 'WEB_ENCODE_NOT_MP4', detail: 'missing ftyp box' };
    }
    if (typeof request.onProgress === 'function') request.onProgress(1);
    return {
      ok: true,
      bytesBase64: b64FromBytes(bytes),
      byteLength: bytes.byteLength,
      codec,
      muxer: 'mediabunny@1.66.5',
      encoder: 'WebCodecs.VideoEncoder',
      frameCount,
    };
  } catch (e) {
    try { encoder.close(); } catch (_) {}
    return { ok: false, code: 'WEB_ENCODE_FAILED', detail: String(e && e.message ? e.message : e) };
  }
}

if (typeof window !== 'undefined') {
  window.studioWebEncode = studioWebEncode;
}
