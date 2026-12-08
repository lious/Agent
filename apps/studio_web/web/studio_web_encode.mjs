/**
 * ADR 0594/0597 — WebCodecs VideoEncoder + AAC mux via mediabunny.
 * Prefer WebCodecs AudioEncoder for AAC; if unsupported, mux prebaked AAC-LC
 * packets (EncodedAudioPacketSource). Not ffmpeg.wasm. Not native FFmpeg runtime.
 * Multi-input demux/compose refuses honestly.
 */
import {
  Output,
  Mp4OutputFormat,
  BufferTarget,
  EncodedVideoPacketSource,
  EncodedAudioPacketSource,
  EncodedPacket,
} from './vendor/mediabunny-1.66.5.min.mjs';
import prebakedAac from './vendor/prebaked-aac-packets.mjs';

function b64FromBytes(bytes) {
  let s = '';
  const chunk = 0x8000;
  for (let i = 0; i < bytes.length; i += chunk) {
    s += String.fromCharCode.apply(null, bytes.subarray(i, i + chunk));
  }
  return btoa(s);
}

function b64ToBytes(b64) {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function assertFtyp(bytes) {
  if (bytes.length < 8) return false;
  return (
    String.fromCharCode(bytes[4], bytes[5], bytes[6], bytes[7]) === 'ftyp'
  );
}

function scanFourcc(bytes, fourcc) {
  const a = fourcc.charCodeAt(0);
  const b = fourcc.charCodeAt(1);
  const c = fourcc.charCodeAt(2);
  const d = fourcc.charCodeAt(3);
  for (let i = 0; i < bytes.length - 3; i++) {
    if (bytes[i] === a && bytes[i + 1] === b && bytes[i + 2] === c && bytes[i + 3] === d) {
      return true;
    }
  }
  return false;
}

function makeSineAudioData({ sampleRate, numberOfChannels, numberOfFrames, timestamp, freq = 440 }) {
  const plane = new Float32Array(numberOfFrames);
  for (let i = 0; i < numberOfFrames; i++) {
    plane[i] = 0.2 * Math.sin(2 * Math.PI * freq * (timestamp / 1e6 + i / sampleRate));
  }
  const data = new Float32Array(numberOfFrames * numberOfChannels);
  for (let ch = 0; ch < numberOfChannels; ch++) data.set(plane, ch * numberOfFrames);
  return new AudioData({
    format: 'f32-planar',
    sampleRate,
    numberOfChannels,
    numberOfFrames,
    timestamp,
    data,
  });
}

async function muxPrebakedAac(audioSource, videoDurationSec) {
  const desc = prebakedAac.descriptionB64
    ? b64ToBytes(prebakedAac.descriptionB64)
    : undefined;
  const decoderConfig = {
    codec: prebakedAac.codec || 'mp4a.40.2',
    sampleRate: prebakedAac.sampleRate || 48000,
    numberOfChannels: prebakedAac.numberOfChannels || 1,
    ...(desc ? { description: desc } : {}),
  };
  const packets = prebakedAac.packets || [];
  if (!packets.length) throw new Error('prebaked AAC packets empty');
  // Shift so first presented packet starts at ~0; clamp to video duration.
  const t0 = packets[0].timestamp;
  let first = true;
  for (const p of packets) {
    let ts = p.timestamp - t0;
    if (ts < 0) ts = 0;
    if (ts > videoDurationSec + 0.05) break;
    const packet = new EncodedPacket(
      b64ToBytes(p.dataB64),
      p.type === 'key' ? 'key' : 'delta',
      ts,
      Math.max(p.duration || 0.02, 0.001),
    );
    if (first) {
      await audioSource.add(packet, { decoderConfig });
      first = false;
    } else {
      await audioSource.add(packet);
    }
  }
}

export async function studioWebEncode(request = {}) {
  const codec = request.codec || 'avc1.42001e';
  const includeAudio = !!(request.includeAudio ?? (request.audioCodec != null && request.audioCodec !== ''));
  const audioCodec = includeAudio ? (request.audioCodec || 'mp4a.40.2') : null;
  const width = request.width || 320;
  const height = request.height || 240;
  const frameCount = Math.max(1, Math.min(request.frameCount || 8, 90));
  const fps = request.fps || 10;
  const bitrate = request.bitrate || 400_000;
  const audioBitrate = request.audioBitrate || 64_000;
  const sampleRate = request.sampleRate || 48000;
  const numberOfChannels = request.numberOfChannels || 1;
  const inputCount = request.inputCount == null ? 1 : Number(request.inputCount);
  const cancelled = () => !!(request.isCancelled && request.isCancelled());

  if (inputCount > 1) {
    return {
      ok: false,
      code: 'WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED',
      detail: `inputCount=${inputCount}; procedural encode does not demux/compose multiple clips`,
    };
  }

  if (!codec.startsWith('avc1')) {
    return { ok: false, code: 'CODEC_UNSUPPORTED', detail: codec };
  }
  if (typeof VideoEncoder === 'undefined') {
    return { ok: false, code: 'BROWSER_FEATURE_UNVERIFIED', detail: 'VideoEncoder missing' };
  }
  if (includeAudio && audioCodec !== 'mp4a.40.2') {
    return { ok: false, code: 'CODEC_UNSUPPORTED', detail: audioCodec };
  }

  const videoSupport = await VideoEncoder.isConfigSupported({
    codec, width, height, bitrate, framerate: fps, avc: { format: 'avc' },
  });
  if (!videoSupport.supported) {
    return { ok: false, code: 'CODEC_UNSUPPORTED', detail: codec };
  }

  let audioMode = 'none'; // webcodecs | prebaked-aac
  if (includeAudio) {
    if (typeof AudioEncoder !== 'undefined') {
      const audioSupport = await AudioEncoder.isConfigSupported({
        codec: audioCodec, sampleRate, numberOfChannels, bitrate: audioBitrate,
      });
      if (audioSupport.supported) audioMode = 'webcodecs';
    }
    if (audioMode === 'none') audioMode = 'prebaked-aac';
  }

  const output = new Output({
    format: new Mp4OutputFormat(),
    target: new BufferTarget(),
  });
  const videoSource = new EncodedVideoPacketSource('avc');
  output.addVideoTrack(videoSource, { frameRate: fps });
  let audioSource = null;
  if (includeAudio) {
    audioSource = new EncodedAudioPacketSource('aac');
    output.addAudioTrack(audioSource);
  }
  await output.start();

  let encoderError = null;
  const videoEncoder = new VideoEncoder({
    output: async (chunk, meta) => {
      await videoSource.add(EncodedPacket.fromEncodedChunk(chunk), meta);
    },
    error: (e) => { encoderError = e; },
  });
  videoEncoder.configure({
    codec, width, height, bitrate, framerate: fps, avc: { format: 'avc' },
  });

  let audioEncoder = null;
  let audioMetaSent = false;
  if (includeAudio && audioMode === 'webcodecs') {
    audioEncoder = new AudioEncoder({
      output: async (chunk, meta) => {
        const packet = EncodedPacket.fromEncodedChunk(chunk);
        if (!audioMetaSent) {
          audioMetaSent = true;
          const decoderConfig = (meta && meta.decoderConfig) || {
            codec: audioCodec, sampleRate, numberOfChannels,
          };
          await audioSource.add(packet, { decoderConfig });
        } else {
          await audioSource.add(packet, meta);
        }
      },
      error: (e) => { encoderError = e; },
    });
    audioEncoder.configure({
      codec: audioCodec, sampleRate, numberOfChannels, bitrate: audioBitrate,
    });
  }

  const canvas = new OffscreenCanvas(width, height);
  const ctx = canvas.getContext('2d', { alpha: false });
  const framesPerAudioChunk = 1024;
  const totalDurationUs = Math.round((frameCount * 1e6) / fps);
  const videoDurationSec = totalDurationUs / 1e6;

  try {
    for (let i = 0; i < frameCount; i++) {
      if (cancelled()) {
        try { videoEncoder.close(); } catch (_) {}
        try { audioEncoder?.close(); } catch (_) {}
        try { await output.cancel?.(); } catch (_) {}
        return { ok: false, code: 'RENDER_CANCELLED', detail: request.jobId || '' };
      }
      const t = i / Math.max(1, frameCount - 1);
      ctx.fillStyle = `rgb(${Math.floor(40 + 200 * t)},40,${Math.floor(200 - 160 * t)})`;
      ctx.fillRect(0, 0, width, height);
      ctx.fillStyle = '#ffffff';
      ctx.font = '24px sans-serif';
      ctx.fillText(`f${i}`, 16, 40);
      const timestamp = Math.round((i * 1e6) / fps);
      const frame = new VideoFrame(canvas, {
        timestamp,
        duration: Math.round(1e6 / fps),
      });
      videoEncoder.encode(frame, { keyFrame: i === 0 || i % 5 === 0 });
      frame.close();
      if (typeof request.onProgress === 'function') {
        request.onProgress((i + 1) / (frameCount + 3));
      }
      while (videoEncoder.encodeQueueSize > 4) {
        await new Promise((r) => setTimeout(r, 0));
      }
    }

    if (includeAudio && audioMode === 'webcodecs' && audioEncoder) {
      let ts = 0;
      while (ts < totalDurationUs) {
        if (cancelled()) {
          try { videoEncoder.close(); } catch (_) {}
          try { audioEncoder.close(); } catch (_) {}
          return { ok: false, code: 'RENDER_CANCELLED', detail: request.jobId || '' };
        }
        const ad = makeSineAudioData({
          sampleRate, numberOfChannels, numberOfFrames: framesPerAudioChunk, timestamp: ts,
        });
        audioEncoder.encode(ad);
        ad.close();
        ts += Math.round((framesPerAudioChunk * 1e6) / sampleRate);
        while (audioEncoder.encodeQueueSize > 4) {
          await new Promise((r) => setTimeout(r, 0));
        }
      }
      await audioEncoder.flush();
      audioEncoder.close();
    } else if (includeAudio && audioMode === 'prebaked-aac') {
      await muxPrebakedAac(audioSource, videoDurationSec);
    }

    await videoEncoder.flush();
    videoEncoder.close();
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
    const hasAudioFourcc = scanFourcc(bytes, 'mp4a') || scanFourcc(bytes, 'soun');
    if (includeAudio && !hasAudioFourcc) {
      return { ok: false, code: 'WEB_ENCODE_AUDIO_MISSING', detail: 'mux missing mp4a/soun' };
    }
    if (typeof request.onProgress === 'function') request.onProgress(1);
    return {
      ok: true,
      bytesBase64: b64FromBytes(bytes),
      byteLength: bytes.byteLength,
      codec,
      audioCodec: audioCodec || null,
      includeAudio,
      hasAudioTrack: includeAudio ? hasAudioFourcc : false,
      audioSource: audioMode,
      muxer: 'mediabunny@1.66.5',
      encoder:
        audioMode === 'webcodecs'
          ? 'WebCodecs.VideoEncoder+AudioEncoder'
          : audioMode === 'prebaked-aac'
            ? 'WebCodecs.VideoEncoder+prebaked-AAC-mux'
            : 'WebCodecs.VideoEncoder',
      frameCount,
      inputCount,
      multiInputDemux: false,
    };
  } catch (e) {
    try { videoEncoder.close(); } catch (_) {}
    try { audioEncoder?.close(); } catch (_) {}
    return { ok: false, code: 'WEB_ENCODE_FAILED', detail: String(e && e.message ? e.message : e) };
  }
}

if (typeof window !== 'undefined') {
  window.studioWebEncode = studioWebEncode;
}
