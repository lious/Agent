#!/usr/bin/env node
/**
 * ADR 0594 spike: Chrome headless runs WebCodecs + mediabunny encode harness.
 * Writes a real MP4 fixture and JSON evidence. Not 60s formal acceptance.
 */
import { createServer } from 'node:http';
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { dirname, join, extname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import puppeteer from 'puppeteer-core';

const __dirname = dirname(fileURLToPath(import.meta.url));
const root = join(__dirname, '../../../apps/studio_web/web');
const evidenceDir = join(__dirname, '../../../docs/implementation/evidence/web-real-encode-0594');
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
    timeout: 60000,
  });
  const result = await page.waitForFunction(
    () => window.__ENCODE_RESULT__ && typeof window.__ENCODE_RESULT__.ok === 'boolean',
    { timeout: 60000 },
  ).then(() => page.evaluate(() => window.__ENCODE_RESULT__));

  mkdirSync(evidenceDir, { recursive: true });
  if (!result.ok) {
    writeFileSync(
      join(evidenceDir, 'spike-failed.json'),
      JSON.stringify({ ...result, timezone: 'Asia/Shanghai' }, null, 2),
    );
    console.error('ENCODE_FAILED', result);
    process.exitCode = 1;
  } else {
    const bytes = b64ToBytes(result.bytesBase64);
    const ftyp = bytes.slice(4, 8).toString('ascii');
    if (ftyp !== 'ftyp') {
      console.error('missing ftyp', ftyp);
      process.exitCode = 1;
    } else {
      const fixture = join(evidenceDir, 'tiny-avc-webcodecs-mediabunny.mp4');
      writeFileSync(fixture, bytes);
      // Also copy for Dart VM fixture under package test data
      const dartFixtureDir = join(__dirname, '../../../packages/studio_web_media/test/fixtures');
      mkdirSync(dartFixtureDir, { recursive: true });
      writeFileSync(join(dartFixtureDir, 'tiny-avc-webcodecs-mediabunny.mp4'), bytes);
      writeFileSync(
        join(evidenceDir, 'spike-passed.json'),
        JSON.stringify(
          {
            schema: 'studio.phase40.webRealEncodeSpike.v1',
            timezone: 'Asia/Shanghai',
            ok: true,
            byteLength: bytes.length,
            ftyp,
            codec: result.codec,
            muxer: result.muxer,
            encoder: result.encoder,
            frameCount: result.frameCount,
            formal60sClaimed: false,
            reviewClaimed: false,
            fixture: 'tiny-avc-webcodecs-mediabunny.mp4',
          },
          null,
          2,
        ),
      );
      console.log(JSON.stringify({ ok: true, byteLength: bytes.length, ftyp, fixture }, null, 2));
    }
  }
} finally {
  await browser.close();
  server.close();
}
