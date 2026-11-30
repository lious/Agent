#!/usr/bin/env node
'use strict';

/**
 * Host for the I-010 C.6 wasm32 OpenType engine.
 *
 * Loads the Emscripten module (studio_text_shaper.js + .wasm) and
 * exposes a synchronous shapeSync() used by both the Node official
 * tests and a browser (after init()). This is the same wasm module
 * a Web build would load; it is not a stub and does not call the
 * Linux libstudio_text_shaper.so.
 */

const fs = require('fs');
const path = require('path');
const net = require('net');

function moduleJsPath() {
  if (process.env.STUDIO_TEXT_SHAPER_WASM_JS) {
    return process.env.STUDIO_TEXT_SHAPER_WASM_JS;
  }
  return path.join(__dirname, 'build', 'studio_text_shaper.js');
}

function allocUTF8(mod, s) {
  const len = mod.lengthBytesUTF8(s) + 1;
  const ptr = mod._malloc(len);
  mod.stringToUTF8(s, ptr, len);
  return ptr;
}

function allocBytes(mod, buf) {
  const ptr = mod._malloc(buf.length);
  mod.HEAPU8.set(buf, ptr);
  return ptr;
}

function shapeWithModule(mod, request) {
  const fonts = request.fonts || [];
  if (!fonts.length) {
    return {
      status: 1,
      errorCode: 'FONT_REF_REQUIRED',
      glyphs: [],
    };
  }
  const fontArr = mod._malloc(16 * fonts.length);
  const hold = [];
  try {
    for (let i = 0; i < fonts.length; i++) {
      const bytes = Buffer.from(fonts[i].bytesB64, 'base64');
      const bptr = allocBytes(mod, bytes);
      const rptr = allocUTF8(mod, fonts[i].fontRef || '');
      hold.push(bptr, rptr);
      const base = fontArr + i * 16;
      mod.HEAPU32[base >> 2] = bptr;
      mod.HEAPU32[(base + 4) >> 2] = bytes.length;
      mod.HEAPU32[(base + 8) >> 2] = rptr;
      mod.HEAP32[(base + 12) >> 2] = fonts[i].licensedForFallback ? 1 : 0;
    }
    const tptr = allocUTF8(mod, request.text || '');
    const sptr = allocUTF8(mod, request.script || 'auto');
    const lptr = allocUTF8(mod, request.language || 'auto');
    const dptr = allocUTF8(mod, request.direction || 'auto');
    hold.push(tptr, sptr, lptr, dptr);
    const jsonPtr = mod._studio_ot_shape_json(
      fontArr,
      fonts.length,
      tptr,
      sptr,
      lptr,
      dptr,
      Number(request.fontSizePx || 0),
    );
    const json = jsonPtr ? mod.UTF8ToString(jsonPtr) : null;
    if (jsonPtr) mod._studio_ot_string_free(jsonPtr);
    if (!json) {
      return {
        status: 1,
        errorCode: 'ENGINE_BACKEND_UNAVAILABLE',
        glyphs: [],
      };
    }
    return JSON.parse(json);
  } finally {
    for (const p of hold) mod._free(p);
    mod._free(fontArr);
  }
}

async function loadModule() {
  const jsPath = moduleJsPath();
  if (!fs.existsSync(jsPath)) {
    throw new Error('ENGINE_BACKEND_UNAVAILABLE: missing ' + jsPath);
  }
  const wasmPath = jsPath.replace(/\.js$/, '.wasm');
  if (!fs.existsSync(wasmPath)) {
    throw new Error('ENGINE_BACKEND_UNAVAILABLE: missing ' + wasmPath);
  }
  const factory = require(jsPath);
  return factory();
}

function installGlobal(mod) {
  const host = {
    async init() {
      return host;
    },
    shapeSync(requestJson) {
      const request =
        typeof requestJson === 'string' ? JSON.parse(requestJson) : requestJson;
      const result = shapeWithModule(mod, request);
      return JSON.stringify(result);
    },
    async shape(request) {
      return JSON.parse(host.shapeSync(JSON.stringify(request)));
    },
  };
  globalThis.studioOtWasmHost = host;
  return host;
}

function parseArgs(argv) {
  const out = { oneshot: false, oneshotFile: null, outputFile: null, portFile: null, client: false, port: 0 };
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--oneshot') out.oneshot = true;
    else if (a === '--oneshot-file') out.oneshotFile = argv[++i];
    else if (a === '--output-file') out.outputFile = argv[++i];
    else if (a === '--port-file') out.portFile = argv[++i];
    else if (a === '--client') out.client = true;
    else if (a === '--port') out.port = Number(argv[++i]);
  }
  return out;
}

function clientRoundTrip(port, requestText) {
  return new Promise((resolve, reject) => {
    const socket = net.connect({ host: '127.0.0.1', port }, () => {
      socket.write(requestText.endsWith('\n') ? requestText : requestText + '\n');
    });
    let buf = '';
    socket.setEncoding('utf8');
    socket.on('data', (chunk) => {
      buf += chunk;
      const idx = buf.indexOf('\n');
      if (idx >= 0) {
        socket.end();
        resolve(buf.slice(0, idx));
      }
    });
    socket.on('error', reject);
    socket.setTimeout(20000, () => {
      socket.destroy();
      reject(new Error('ENGINE_BACKEND_UNAVAILABLE: client timeout'));
    });
  });
}

async function main() {
  const args = parseArgs(process.argv);
  if (args.client) {
    if (!args.port) {
      console.error('missing --port');
      process.exit(2);
    }
    let request;
    if (args.oneshotFile) {
      request = fs.readFileSync(args.oneshotFile, 'utf8');
    } else {
      const chunks = [];
      for await (const chunk of process.stdin) chunks.push(chunk);
      request = Buffer.concat(chunks).toString('utf8');
    }
    const result = await clientRoundTrip(args.port, request);
    if (args.outputFile) fs.writeFileSync(args.outputFile, result);
    else process.stdout.write(result + '\n');
    return;
  }
  const mod = await loadModule();
  const host = installGlobal(mod);

  if (args.oneshotFile) {
    const request = JSON.parse(fs.readFileSync(args.oneshotFile, 'utf8'));
    const result = host.shapeSync(JSON.stringify(request));
    if (args.outputFile) {
      fs.writeFileSync(args.outputFile, result);
    } else {
      process.stdout.write(result + '\n');
    }
    return;
  }

  if (args.oneshot) {
    const chunks = [];
    for await (const chunk of process.stdin) chunks.push(chunk);
    const request = JSON.parse(Buffer.concat(chunks).toString('utf8'));
    process.stdout.write(host.shapeSync(JSON.stringify(request)) + '\n');
    return;
  }

  if (args.portFile) {
    const server = net.createServer((socket) => {
      let buf = '';
      socket.setEncoding('utf8');
      socket.on('data', (chunk) => {
        buf += chunk;
        let idx;
        while ((idx = buf.indexOf('\n')) >= 0) {
          const line = buf.slice(0, idx);
          buf = buf.slice(idx + 1);
          if (!line.trim()) continue;
          try {
            const result = host.shapeSync(line);
            socket.write(result + '\n');
          } catch (err) {
            socket.write(
              JSON.stringify({
                status: 1,
                errorCode: 'ENGINE_BACKEND_UNAVAILABLE',
                glyphs: [],
                message: String(err && err.message ? err.message : err),
              }) + '\n',
            );
          }
        }
      });
    });
    server.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      fs.writeFileSync(args.portFile, String(addr.port) + '\n');
    });
    return;
  }

  console.error(
    'usage: studio_ot_wasm_host.js --oneshot | --oneshot-file FILE | --port-file FILE',
  );
  process.exit(2);
}

if (require.main === module) {
  main().catch((err) => {
    console.error(err);
    process.exit(1);
  });
}

module.exports = { loadModule, installGlobal, shapeWithModule };
