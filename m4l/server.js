#!/usr/bin/env node
/**
 * Spaceprint Receiver — Node for Max HTTP + Bonjour Server
 *
 * Zero external npm dependencies so it runs immediately inside Ableton Live 12's
 * bundled Node for Max runtime without requiring `npm install`.
 *
 * - Advertises `_spaceprint._tcp` on macOS via built-in `/usr/bin/dns-sd`.
 * - Receives stereo/mono WAV impulse responses from the Spaceprint iPad app.
 * - Saves each IR + metadata sidecar to `~/Music/Ableton/User Library/Spaceprint IRs`
 *   (so they are immediately usable in Ableton's Hybrid Reverb as well).
 * - Signals the Max for Live patcher to hot-load the WAV into `buffer~` + `multiconvolve~`.
 */

'use strict';

const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawn } = require('child_process');

// Optional Max for Live bridge (gracefully falls back when run in Node CLI/tests)
let maxApi = null;
try {
  maxApi = require('max-api');
} catch (_) {
  maxApi = null;
}

const DEFAULT_PORT = parseInt(process.env.SPACEPRINT_PORT || '9742', 10);
const MAX_UPLOAD_BYTES = 120 * 1024 * 1024; // 120 MB safety cap

function getDefaultLibraryDir() {
  if (process.env.SPACEPRINT_IR_DIR) {
    return path.resolve(process.env.SPACEPRINT_IR_DIR);
  }
  return path.join(os.homedir(), 'Music', 'Ableton', 'User Library', 'Spaceprint IRs');
}

function getLocalIPv4() {
  const ifaces = os.networkInterfaces();
  for (const name of Object.keys(ifaces)) {
    for (const iface of ifaces[name] || []) {
      if (iface.family === 'IPv4' && !iface.internal) {
        return iface.address;
      }
    }
  }
  return '127.0.0.1';
}

function sanitizeFilename(rawName) {
  const cleaned = String(rawName || 'Captured Space')
    .replace(/[^\w\s-]/g, '')
    .trim()
    .replace(/\s+/g, '_')
    .slice(0, 80);
  return cleaned || 'Captured_Space';
}

/**
 * Minimal RIFF/WAVE header parser to validate uploads and extract audio specs.
 */
function parseWavHeader(buf) {
  if (!Buffer.isBuffer(buf) || buf.length < 44) {
    return { valid: false, error: 'File too small to be a valid WAV' };
  }
  if (buf.toString('ascii', 0, 4) !== 'RIFF' || buf.toString('ascii', 8, 12) !== 'WAVE') {
    return { valid: false, error: 'Missing RIFF/WAVE header' };
  }

  let offset = 12;
  let fmt = null;
  let dataSize = 0;

  while (offset + 8 <= buf.length) {
    const chunkId = buf.toString('ascii', offset, offset + 4);
    const chunkSize = buf.readUInt32LE(offset + 4);
    const bodyStart = offset + 8;

    if (chunkId === 'fmt ' && bodyStart + 16 <= buf.length) {
      fmt = {
        audioFormat: buf.readUInt16LE(bodyStart),
        channels: buf.readUInt16LE(bodyStart + 2),
        sampleRate: buf.readUInt32LE(bodyStart + 4),
        bitsPerSample: buf.readUInt16LE(bodyStart + 14),
      };
    } else if (chunkId === 'data') {
      dataSize = chunkSize;
    }

    offset = bodyStart + chunkSize + (chunkSize % 2);
  }

  if (!fmt) {
    return { valid: false, error: 'Missing fmt chunk in WAV file' };
  }
  if (fmt.channels < 1 || fmt.channels > 8) {
    return { valid: false, error: `Unsupported channel count: ${fmt.channels}` };
  }

  const bytesPerFrame = fmt.channels * (fmt.bitsPerSample / 8);
  const durationSec = bytesPerFrame > 0 && fmt.sampleRate > 0
    ? dataSize / (bytesPerFrame * fmt.sampleRate)
    : 0;

  return {
    valid: true,
    ...fmt,
    durationSec: Number(durationSec.toFixed(3)),
  };
}

function sendJson(res, statusCode, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(statusCode, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Access-Control-Allow-Origin': '*',
  });
  res.end(body);
}

function emitMax(outletName, ...args) {
  if (maxApi && typeof maxApi.outlet === 'function') {
    maxApi.outlet(outletName, ...args);
  }
}

function logMax(msg) {
  if (maxApi && typeof maxApi.post === 'function') {
    maxApi.post(`[Spaceprint] ${msg}`);
  } else if (process.env.NODE_ENV !== 'test') {
    console.log(`[Spaceprint] ${msg}`);
  }
}

function startBonjourAdvertiser(port, hostname) {
  if (process.platform !== 'darwin' || process.env.SPACEPRINT_NO_MDNS === '1') {
    return null;
  }
  const instanceName = `Spaceprint (${hostname.replace(/\.local$/i, '')})`;
  try {
    const proc = spawn('/usr/bin/dns-sd', [
      '-R',
      instanceName,
      '_spaceprint._tcp',
      'local',
      String(port),
      'version=1',
      `host=${hostname}`,
      'daw=AbletonLive12',
    ], { stdio: 'ignore' });
    proc.on('error', (err) => {
      logMax(`Bonjour dns-sd warning: ${err.message}`);
    });
    logMax(`Advertising Bonjour _spaceprint._tcp on port ${port} as "${instanceName}"`);
    return proc;
  } catch (err) {
    logMax(`Could not launch dns-sd: ${err.message}`);
    return null;
  }
}

function createReceiverServer(options = {}) {
  const libraryDir = options.libraryDir || getDefaultLibraryDir();
  const port = options.port !== undefined ? options.port : DEFAULT_PORT;
  const host = options.host || '0.0.0.0';
  const hostname = os.hostname();
  const onLoadIR = options.onLoadIR || null;

  fs.mkdirSync(libraryDir, { recursive: true });

  let activeIR = null;
  let bonjourProc = null;

  function listLibrary() {
    if (!fs.existsSync(libraryDir)) return [];
    const files = fs.readdirSync(libraryDir).filter((f) => f.toLowerCase().endsWith('.wav'));
    return files.map((filename) => {
      const fullPath = path.join(libraryDir, filename);
      const sidecarPath = fullPath.replace(/\.wav$/i, '.json');
      let meta = {
        name: filename.replace(/\.wav$/i, '').replace(/_/g, ' '),
        filename,
        path: fullPath,
      };
      if (fs.existsSync(sidecarPath)) {
        try {
          meta = { ...meta, ...JSON.parse(fs.readFileSync(sidecarPath, 'utf8')) };
        } catch (_) {
          // Ignore malformed sidecar
        }
      }
      const stat = fs.statSync(fullPath);
      return {
        ...meta,
        filename,
        path: fullPath,
        sizeBytes: stat.size,
        modifiedAt: stat.mtime.toISOString(),
      };
    }).sort((a, b) => (b.modifiedAt > a.modifiedAt ? 1 : -1));
  }

  const server = http.createServer((req, res) => {
    const urlObj = new URL(req.url, `http://${req.headers.host || 'localhost'}`);

    if (req.method === 'OPTIONS') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, X-Spaceprint-Name, X-Spaceprint-Id, X-Spaceprint-RT60, X-Spaceprint-PreDelay, X-Spaceprint-Source, X-Spaceprint-Location, X-Spaceprint-Load',
      });
      res.end();
      return;
    }

    if (req.method === 'GET' && urlObj.pathname === '/health') {
      const items = listLibrary();
      sendJson(res, 200, {
        ok: true,
        name: 'Spaceprint Receiver',
        host: hostname,
        ip: getLocalIPv4(),
        port: server.address() ? server.address().port : port,
        version: '1.0.0',
        libraryDir,
        activeIR,
        count: items.length,
      });
      return;
    }

    if (req.method === 'GET' && urlObj.pathname === '/library') {
      sendJson(res, 200, {
        ok: true,
        libraryDir,
        items: listLibrary(),
      });
      return;
    }

    if (req.method === 'POST' && urlObj.pathname === '/ir') {
      const chunks = [];
      let totalBytes = 0;
      let aborted = false;

      req.on('data', (chunk) => {
        totalBytes += chunk.length;
        if (totalBytes > MAX_UPLOAD_BYTES) {
          aborted = true;
          sendJson(res, 413, { ok: false, error: 'WAV file exceeds 120 MB limit' });
          req.destroy();
          return;
        }
        chunks.push(chunk);
      });

      req.on('end', () => {
        if (aborted) return;
        const wavBuffer = Buffer.concat(chunks);
        const wavInfo = parseWavHeader(wavBuffer);
        if (!wavInfo.valid) {
          sendJson(res, 400, { ok: false, error: wavInfo.error });
          return;
        }

        const displayName = String(req.headers['x-spaceprint-name'] || 'Captured Space').trim();
        const captureId = String(req.headers['x-spaceprint-id'] || '');
        const rt60 = parseFloat(String(req.headers['x-spaceprint-rt60'] || '0')) || 0;
        const preDelayMs = parseFloat(String(req.headers['x-spaceprint-predelay'] || '0')) || 0;
        const source = String(req.headers['x-spaceprint-source'] || 'sweep');
        const location = String(req.headers['x-spaceprint-location'] || 'New Orleans, LA');
        const shouldLoad = String(req.headers['x-spaceprint-load'] || 'true').toLowerCase() !== 'false';

        const safeBase = sanitizeFilename(displayName);
        const filename = `${safeBase}.wav`;
        const wavPath = path.join(libraryDir, filename);
        const sidecarPath = path.join(libraryDir, `${safeBase}.json`);

        const metadata = {
          id: captureId || safeBase,
          name: displayName,
          filename,
          rt60: Number(rt60.toFixed(2)),
          preDelayMs: Number(preDelayMs.toFixed(1)),
          source,
          location,
          sampleRate: wavInfo.sampleRate,
          bitsPerSample: wavInfo.bitsPerSample,
          channels: wavInfo.channels,
          durationSec: wavInfo.durationSec,
          receivedAt: new Date().toISOString(),
        };

        try {
          fs.writeFileSync(wavPath, wavBuffer);
          fs.writeFileSync(sidecarPath, JSON.stringify(metadata, null, 2));
        } catch (err) {
          sendJson(res, 500, { ok: false, error: `Failed to save IR: ${err.message}` });
          return;
        }

        if (shouldLoad) {
          activeIR = filename;
          emitMax('load_ir', wavPath, wavInfo.channels, displayName, metadata.rt60);
          if (typeof onLoadIR === 'function') {
            onLoadIR({ wavPath, metadata });
          }
        }

        const totalCount = listLibrary().length;
        emitMax('library_count', totalCount);
        logMax(`Received "${displayName}" (${wavInfo.channels}ch ${wavInfo.sampleRate}Hz ${wavInfo.bitsPerSample}-bit, RT60 ${metadata.rt60}s)`);

        sendJson(res, 200, {
          ok: true,
          filename,
          path: wavPath,
          loaded: shouldLoad,
          metadata,
        });
      });

      req.on('error', (err) => {
        if (!aborted) {
          sendJson(res, 500, { ok: false, error: err.message });
        }
      });
      return;
    }

    sendJson(res, 404, { ok: false, error: 'Not found' });
  });

  function start() {
    return new Promise((resolve, reject) => {
      server.once('error', (err) => {
        if (err.code === 'EADDRINUSE' && port !== 0) {
          logMax(`Port ${port} busy, binding to ephemeral port`);
          server.listen(0, host);
        } else {
          reject(err);
        }
      });
      server.listen(port, host, () => {
        const addr = server.address();
        const boundPort = addr.port;
        const ip = getLocalIPv4();
        bonjourProc = startBonjourAdvertiser(boundPort, hostname);
        emitMax('status', 'online', boundPort, ip, hostname);
        emitMax('library_count', listLibrary().length);
        logMax(`Listening on http://${ip}:${boundPort} -> ${libraryDir}`);
        resolve({ port: boundPort, ip, hostname, libraryDir });
      });
    });
  }

  function stop() {
    return new Promise((resolve) => {
      if (bonjourProc && !bonjourProc.killed) {
        bonjourProc.kill('SIGTERM');
        bonjourProc = null;
      }
      emitMax('status', 'offline', 0, '', hostname);
      server.close(() => resolve());
    });
  }

  return { server, start, stop, listLibrary, libraryDir };
}

// Wire Max for Live message handlers when running inside Max
if (require.main === module) {
  const receiver = createReceiverServer();

  if (maxApi) {
    maxApi.addHandler('open_folder', () => {
      if (process.platform === 'darwin') {
        spawn('/usr/bin/open', [receiver.libraryDir], { stdio: 'ignore' });
      }
    });
    maxApi.addHandler('refresh_library', () => {
      emitMax('library_count', receiver.listLibrary().length);
    });
  }

  receiver.start().catch((err) => {
    logMax(`Fatal startup error: ${err.message}`);
    process.exit(1);
  });

  const shutdown = () => {
    receiver.stop().then(() => process.exit(0));
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

module.exports = {
  createReceiverServer,
  parseWavHeader,
  sanitizeFilename,
};
