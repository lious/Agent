#!/usr/bin/env node
'use strict';

/**
 * Host for the studio_media wasm32 program-compose module.
 *
 * Loads the SAME Emscripten build of studio_media.cpp (Pulse off) that
 * native/studio_media/wasm/build produces. Media bytes are written into
 * MEMFS at absolute virtual paths — not NODERAWFS, not a second compositor,
 * not WebCodecs/ffmpeg.wasm.
 *
 * Browser: after init(), globalThis.studioMediaWasmHost exposes the API.
 * Node official checks use the same module + MEMFS.
 */

const path = require('path');

function moduleJsPath() {
  if (process.env.STUDIO_MEDIA_WASM_JS) {
    return process.env.STUDIO_MEDIA_WASM_JS;
  }
  return path.join(__dirname, 'build', 'studio_media.js');
}


/** Native uint64 ABI uses BigInt under emscripten 7; JS API keeps Number. */
function fromHandle(h) {
  if (typeof h === 'bigint') return Number(h);
  return h;
}
function toHandle(h) {
  if (typeof h === 'bigint') return h;
  return BigInt(h);
}

function allocUTF8(mod, s) {
  const len = mod.lengthBytesUTF8(s) + 1;
  const ptr = mod._malloc(len);
  mod.stringToUTF8(s, ptr, len);
  return ptr;
}

function consumeString(mod, ptr) {
  if (!ptr) return null;
  try {
    return mod.UTF8ToString(ptr);
  } finally {
    mod._sm_string_free(ptr);
  }
}

function ensureParentDirs(mod, absPath) {
  const parts = absPath.split('/').filter(Boolean);
  let cur = '';
  for (let i = 0; i < parts.length - 1; i++) {
    cur += '/' + parts[i];
    try {
      mod.FS.mkdir(cur);
    } catch (_) {
      /* exists */
    }
  }
}

function installGlobal(mod) {
  const host = {
    async init() {
      return host;
    },
    abiVersion() {
      return mod._sm_abi_version();
    },
    /** Write bytes into MEMFS at an absolute virtual path (browser-like). */
    mountBytes(absPath, bytes) {
      if (!absPath || absPath[0] !== '/') {
        throw new Error('LOCAL_FILE_REQUIRED');
      }
      ensureParentDirs(mod, absPath);
      const u8 =
        bytes instanceof Uint8Array
          ? bytes
          : bytes instanceof ArrayBuffer
            ? new Uint8Array(bytes)
            : Buffer.from(bytes);
      mod.FS.writeFile(absPath, u8);
      return absPath;
    },
    unmountPath(absPath) {
      try {
        mod.FS.unlink(absPath);
      } catch (_) {
        /* missing */
      }
    },
    create(namespace) {
      const ns = allocUTF8(mod, namespace || 'web');
      try {
        const h = fromHandle(mod._sm_create(ns));
        if (!h) throw new Error('NATIVE_ENGINE_CREATE');
        return h;
      } finally {
        mod._free(ns);
      }
    },
    close(handle, namespace) {
      const ns = allocUTF8(mod, namespace || 'web');
      try {
        return mod._sm_close(toHandle(handle), ns);
      } finally {
        mod._free(ns);
      }
    },
    capabilities() {
      return JSON.parse(consumeString(mod, mod._sm_capabilities()) || '{}');
    },
    /**
     * sm_preview with recipe JSON. path inside recipe must be a MEMFS abs path
     * previously passed to mountBytes (or otherwise present in the virtual FS).
     */
    previewSync(handle, namespace, recipeJson) {
      const ns = allocUTF8(mod, namespace || 'web');
      const arg = allocUTF8(
        mod,
        typeof recipeJson === 'string' ? recipeJson : JSON.stringify(recipeJson),
      );
      try {
        const raw = consumeString(mod, mod._sm_preview(toHandle(handle), ns, arg));
        if (!raw) throw new Error('NATIVE_ALLOCATION_FAILED');
        return raw;
      } finally {
        mod._free(ns);
        mod._free(arg);
      }
    },
    exportSync(handle, namespace, recipeJson) {
      const ns = allocUTF8(mod, namespace || 'web');
      const arg = allocUTF8(
        mod,
        typeof recipeJson === 'string' ? recipeJson : JSON.stringify(recipeJson),
      );
      try {
        const raw = consumeString(mod, mod._sm_export(toHandle(handle), ns, arg));
        if (!raw) throw new Error('NATIVE_ALLOCATION_FAILED');
        return raw;
      } finally {
        mod._free(ns);
        mod._free(arg);
      }
    },
    probeSync(handle, namespace, absPath) {
      const ns = allocUTF8(mod, namespace || 'web');
      const arg = allocUTF8(mod, absPath);
      try {
        const raw = consumeString(mod, mod._sm_probe(toHandle(handle), ns, arg));
        if (!raw) throw new Error('NATIVE_ALLOCATION_FAILED');
        return raw;
      } finally {
        mod._free(ns);
        mod._free(arg);
      }
    },
    /** Read a MEMFS file back out (e.g. export output). */
    readBytes(absPath) {
      return mod.FS.readFile(absPath, { encoding: 'binary' });
    },
  };
  globalThis.studioMediaWasmHost = host;
  return host;
}

async function loadModule() {
  // Browser: script tag sets global StudioMediaModule (EXPORT_NAME).
  if (typeof globalThis.StudioMediaModule === 'function') {
    return globalThis.StudioMediaModule();
  }
  if (typeof require === 'function') {
    const jsPath = moduleJsPath();
    const factory = require(jsPath);
    return factory();
  }
  throw new Error('ENGINE_BACKEND_UNAVAILABLE: StudioMediaModule not loaded');
}

async function main() {
  const mod = await loadModule();
  const host = installGlobal(mod);
  const args = process.argv.slice(2);
  if (args[0] === '--memfs-preview') {
    // --memfs-preview <hostInputPath> <virtualAbsPath> <time_n/d> <rgbaOut>
    const fs = require('fs');
    const hostPath = args[1];
    const virt = args[2];
    const timeSpec = args[3] || '0/1';
    const rgbaOut = args[4];
    const bytes = fs.readFileSync(hostPath);
    host.mountBytes(virt, bytes);
    const ns = 'wasm-memfs-verify';
    const handle = host.create(ns);
    const slash = timeSpec.indexOf('/');
    const n = slash < 0 ? timeSpec : timeSpec.slice(0, slash);
    const d = slash < 0 ? 1 : Number(timeSpec.slice(slash + 1));
    const raw = host.previewSync(handle, ns, {
      path: virt,
      time: { n: String(n), d },
      indexed: true,
    });
    const j = JSON.parse(raw);
    if (!j.ok) {
      console.error(raw);
      process.exit(1);
    }
    const rgba = Buffer.from(j.value.rgba);
    fs.writeFileSync(rgbaOut, rgba);
    console.log(
      JSON.stringify({
        width: j.value.width,
        height: j.value.height,
        bytes: rgba.length,
        pts: j.value.pts,
        startPts: j.value.startPts,
        virtualPath: virt,
      }),
    );
    host.close(handle, ns);
    return;
  }

  if (args[0] === '--memfs-export') {
    // --memfs-export <hostInput> <virtIn> <virtOut> <frameCount> <hostOutMp4>
    const fs = require('fs');
    const hostPath = args[1];
    const virtIn = args[2];
    const virtOut = args[3];
    const frameCount = Number(args[4] || 2);
    const hostOut = args[5];
    host.mountBytes(virtIn, fs.readFileSync(hostPath));
    try { host.unmountPath(virtOut); } catch (_) {}
    const ns = 'wasm-memfs-export';
    const handle = host.create(ns);
    const recipe = {
      outputPath: virtOut,
      width: 320,
      height: 180,
      fps: { n: 30, d: 1 },
      frameCount,
      captureFrames: [0],
      segments: [
        {
          path: virtIn,
          startFrame: 0,
          frameCount,
          sourceStart: { n: '0', d: 1 },
          streamIndex: 0,
        },
      ],
    };
    const raw = host.exportSync(handle, ns, recipe);
    const j = JSON.parse(raw);
    if (!j.ok) {
      console.error(raw);
      process.exit(1);
    }
    const mp4 = host.readBytes(virtOut);
    fs.writeFileSync(hostOut, Buffer.from(mp4));
    const samples = (j.value && j.value.preEncoderSamples) || [];
    console.log(JSON.stringify({
      ok: true,
      mp4Bytes: mp4.length,
      valueKeys: Object.keys(j.value || {}),
      preEncoderSampleCount: samples.length,
      encoder: j.value && j.value.encoder,
    }));
    if (samples[0] && samples[0].rgba) {
      fs.writeFileSync(hostOut + '.capture0.rgba', Buffer.from(samples[0].rgba));
      console.log(JSON.stringify({
        capture0: {
          width: samples[0].width,
          height: samples[0].height,
          bytes: samples[0].rgba.length,
          stage: samples[0].stage,
          frame: samples[0].frame,
        },
      }));
    }
    host.close(handle, ns);
    return;
  }

  if (require.main === module && args.length === 0) {
    // Keep process alive only when used as a library; default no-op after init.
    await host.init();
  }
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}

module.exports = { loadModule, installGlobal, moduleJsPath };


/** Browser page entry: load already-included StudioMediaModule and install host. */
async function bootstrapBrowserHost() {
  const mod = await loadModule();
  return installGlobal(mod);
}

if (typeof window !== 'undefined') {
  globalThis.bootstrapStudioMediaWasmHost = bootstrapBrowserHost;
}
