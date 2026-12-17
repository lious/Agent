'use strict';

/**
 * Browser-only host for studio_media.wasm (MEMFS).
 * Same C ABI as the Node host; no require/fs. Loaded after studio_media.js
 * which defines globalThis.StudioMediaModule.
 */

function allocUTF8(mod, s) {
  const len = mod.lengthBytesUTF8(s) + 1;
  const ptr = mod._malloc(len);
  mod.stringToUTF8(s, ptr, len);
  return ptr;
}

function fromHandle(h) {
  if (typeof h === 'bigint') return Number(h);
  return h;
}
function toHandle(h) {
  if (typeof h === 'bigint') return h;
  return BigInt(h);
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
    mountBytes(absPath, bytes) {
      if (!absPath || absPath[0] !== '/') throw new Error('LOCAL_FILE_REQUIRED');
      ensureParentDirs(mod, absPath);
      const u8 =
        bytes instanceof Uint8Array
          ? bytes
          : bytes instanceof ArrayBuffer
            ? new Uint8Array(bytes)
            : Uint8Array.from(bytes);
      mod.FS.writeFile(absPath, u8);
      return absPath;
    },
    unmountPath(absPath) {
      try {
        mod.FS.unlink(absPath);
      } catch (_) {}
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
    previewSync(handle, namespace, recipeJson) {
      const ns = allocUTF8(mod, namespace || 'web');
      const arg = allocUTF8(
        mod,
        typeof recipeJson === 'string' ? recipeJson : JSON.stringify(recipeJson),
      );
      try {
        const raw = consumeString(
          mod,
          mod._sm_preview(toHandle(handle), ns, arg),
        );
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
        const raw = consumeString(
          mod,
          mod._sm_export(toHandle(handle), ns, arg),
        );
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
        const raw = consumeString(
          mod,
          mod._sm_probe(toHandle(handle), ns, arg),
        );
        if (!raw) throw new Error('NATIVE_ALLOCATION_FAILED');
        return raw;
      } finally {
        mod._free(ns);
        mod._free(arg);
      }
    },
    readBytes(absPath) {
      return mod.FS.readFile(absPath, { encoding: 'binary' });
    },
  };
  globalThis.studioMediaWasmHost = host;
  return host;
}

async function bootstrapStudioMediaWasmHost() {
  if (typeof globalThis.StudioMediaModule !== 'function') {
    throw new Error('ENGINE_BACKEND_UNAVAILABLE: StudioMediaModule missing');
  }
  const mod = await globalThis.StudioMediaModule();
  return installGlobal(mod);
}

globalThis.bootstrapStudioMediaWasmHost = bootstrapStudioMediaWasmHost;
