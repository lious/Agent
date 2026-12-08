#!/usr/bin/env node
/**
 * ADR 0594/0597 spike: Chrome headless WebCodecs + mediabunny (H.264 + AAC).
 * Writes real MP4 fixture(s) and JSON evidence. Not 60s formal acceptance.
 */
import { createServer } from 'node:http';
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join, extname } from 'node:path';
import { fileURLToPath } from 'node:url';
import puppeteer from 'puppeteer-core';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = join(__dirname, '../../../apps/studio_web/web');
const evidence594 = join(__dirname, '../../../docs/implementation/evidence/web-real-encode-0594');
const evidence597 = join(__dirname, '../../../docs/implementation/evidence/web-real-encode-0597');
const chrome =
  process.env.CHROME_PATH ||
  process.env.GOOGLE_CHROME_BIN ||
  '/usr/bin/google-chrome-stable';

const mime = {
  '.html': 'text/html; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
};

function serve() {
  return new Promise((resolve) => {
    const server = createServer((req, res) => {
      const url = new URL(req.url, 'http://127.0.0.1');
      let path = url.pathname === '/' ? '/encode_harness.html' : url.pathname;
      const file = join(root, path.replace(/^\//, ''));
      if (!file.startsWith(root) || !existsSync(file)) {
        res.writeHead(404);
        res.end('missing');
        return;
      }
      const body = readFileSync(file);
      res.writeHead(200, { 'Content-Type': mime[extname(file)] || 'application/octet-stream' });
      res.end(body);
    });
    server.listen(0, '127.0.0.1', () => {
      const { port } = server.address();
      resolve({ server, port });
    });
  });
}

function b64ToBytes(b64) {
  return Buffer.from(b64, 'base64');
}

function hasFourcc(bytes, fourcc) {
  const a = fourcc.charCodeAt(0), b = fourcc.charCodeAt(1), c = fourcc.charCodeAt(2), d = fourcc.charCodeAt(3);
  for (let i = 0; i < bytes.length - 3; i++) {
    if (bytes[i] === a && bytes[i + 1] === b && bytes[i + 2] === c && bytes[i + 3] === d) return true;
  }
  return false;
}

const { server, port } = await serve();
const browser = await puppeteer.launch({
  executablePath: chrome,
  headless: 'new',
  args: ['--no-sandbox', '--disable-dev-shm-usage', '--disable-gpu'],
});
try {
  const page = await browser.newPage();
  page.on('pageerror', (e) => console.error('pageerror', e));
  page.on('console', (m) => console.log('console', m.type(), m.text()));
  await page.goto(`http://127.0.0.1:${port}/encode_harness.html`, {
    waitUntil: 'networkidle0',
    timeout: 90000,
  });
  const result = await page
    .waitForFunction(
      () => window.__ENCODE_RESULT__ && typeof window.__ENCODE_RESULT__.ok === 'boolean',
      { timeout: 90000 },
    )
    .then(() => page.evaluate(() => window.__ENCODE_RESULT__));

  mkdirSync(evidence597, { recursive: true });
  mkdirSync(evidence594, { recursive: true });
  if (!result.ok) {
    writeFileSync(
      join(evidence597, 'spike-failed.json'),
      JSON.stringify({ ...result, timezone: 'Asia/Shanghai' }, null, 2),
    );
    console.error('ENCODE_FAILED', result);
    process.exitCode = 1;
  } else {
    const bytes = b64ToBytes(result.bytesBase64);
    const ftyp = bytes.slice(4, 8).toString('ascii');
    const hasAudio = hasFourcc(bytes, 'mp4a') || hasFourcc(bytes, 'soun');
    if (ftyp !== 'ftyp') {
      console.error('missing ftyp', ftyp);
      process.exitCode = 1;
    } else if (result.includeAudio && !hasAudio) {
      console.error('missing audio fourcc');
      process.exitCode = 1;
    } else {
      const name = hasAudio
        ? 'tiny-avc-aac-webcodecs-mediabunny.mp4'
        : 'tiny-avc-webcodecs-mediabunny.mp4';
      writeFileSync(join(evidence597, name), bytes);
      // Keep package/app fixtures in sync for VM tests
      for (const dir of [
        join(__dirname, '../../../packages/studio_web_media/test/fixtures'),
        join(__dirname, '../../../apps/studio_web/test/fixtures'),
      ]) {
        mkdirSync(dir, { recursive: true });
        writeFileSync(join(dir, name), bytes);
        // Default happy-path fixture becomes A/V when audio present
        if (hasAudio) {
          writeFileSync(join(dir, 'tiny-avc-webcodecs-mediabunny.mp4'), bytes);
        }
      }
      const evidence = {
        schema: 'studio.phase40.webRealEncodeSpike.v2',
        timezone: 'Asia/Shanghai',
        ok: true,
        byteLength: bytes.length,
        ftyp,
        codec: result.codec,
        audioCodec: result.audioCodec || null,
        includeAudio: !!result.includeAudio,
        hasAudioTrack: hasAudio,
        muxer: result.muxer,
        encoder: result.encoder,
        frameCount: result.frameCount,
        inputCount: result.inputCount,
        multiInputDemux: false,
        formal60sClaimed: false,
        reviewClaimed: false,
        fixture: name,
      };
      writeFileSync(join(evidence597, 'spike-passed.json'), JSON.stringify(evidence, null, 2));
      console.log(JSON.stringify({ ok: true, byteLength: bytes.length, ftyp, hasAudio, fixture: name }, null, 2));
    }
  }
} finally {
  await browser.close();
  server.close();
}
