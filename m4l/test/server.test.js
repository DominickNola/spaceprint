'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');

const { createReceiverServer, parseWavHeader, sanitizeFilename } = require('../server');
const { build: buildAmxd } = require('../build_amxd');

function makeSyntheticStereoWav(sampleRate = 48000, frames = 4800) {
  const channels = 2;
  const bitsPerSample = 24;
  const blockAlign = channels * (bitsPerSample / 8);
  const byteRate = sampleRate * blockAlign;
  const dataSize = frames * blockAlign;

  const buf = Buffer.alloc(44 + dataSize);
  buf.write('RIFF', 0, 'ascii');
  buf.writeUInt32LE(36 + dataSize, 4);
  buf.write('WAVE', 8, 'ascii');
  buf.write('fmt ', 12, 'ascii');
  buf.writeUInt32LE(16, 16);
  buf.writeUInt16LE(1, 20); // PCM
  buf.writeUInt16LE(channels, 22);
  buf.writeUInt32LE(sampleRate, 24);
  buf.writeUInt32LE(byteRate, 28);
  buf.writeUInt16LE(blockAlign, 32);
  buf.writeUInt16LE(bitsPerSample, 34);
  buf.write('data', 36, 'ascii');
  buf.writeUInt32LE(dataSize, 40);

  // Put a unit impulse peak at frame 0 (24-bit signed little-endian)
  buf[44] = 0x00;
  buf[45] = 0x00;
  buf[46] = 0x7f;
  buf[47] = 0x00;
  buf[48] = 0x00;
  buf[49] = 0x7f;
  return buf;
}

test('sanitizeFilename strips unsafe characters cleanly', () => {
  assert.equal(sanitizeFilename('French Quarter Courtyard!! / #1'), 'French_Quarter_Courtyard_1');
  assert.equal(sanitizeFilename('   '), 'Captured_Space');
});

test('parseWavHeader validates 24-bit stereo 48kHz WAV', () => {
  const wav = makeSyntheticStereoWav(48000, 4800);
  const info = parseWavHeader(wav);
  assert.equal(info.valid, true);
  assert.equal(info.channels, 2);
  assert.equal(info.sampleRate, 48000);
  assert.equal(info.bitsPerSample, 24);
  assert.equal(info.durationSec, 0.1);
});

test('AMXD generator produces valid ampf/meta/ptch binary wrapper', () => {
  const { amxdPath } = buildAmxd();
  const data = fs.readFileSync(amxdPath);
  assert.equal(data.toString('ascii', 0, 4), 'ampf');
  assert.equal(data.readUInt32LE(4), 4);
  assert.equal(data.toString('ascii', 8, 12), 'aaaa');
  assert.equal(data.toString('ascii', 12, 16), 'meta');
  assert.equal(data.toString('ascii', 24, 28), 'ptch');
  const jsonLen = data.readUInt32LE(28);
  assert.equal(32 + jsonLen, data.length);
  const parsed = JSON.parse(data.subarray(32).toString('utf8'));
  assert.equal(parsed.patcher.openinpresentation, 1);
  assert.ok(parsed.patcher.boxes.some((b) => b.box.id === 'convolver'));
});

test('HTTP receiver accepts beamed WAV, persists sidecar, and triggers load callback', async () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'spaceprint-test-'));
  let loadedEvent = null;

  const receiver = createReceiverServer({
    port: 0,
    libraryDir: tmpDir,
    onLoadIR: (evt) => { loadedEvent = evt; },
  });

  const { port } = await receiver.start();
  try {
    // 1. Check /health
    const healthRes = await fetch(`http://127.0.0.1:${port}/health`);
    assert.equal(healthRes.status, 200);
    const health = await healthRes.json();
    assert.equal(health.ok, true);
    assert.equal(health.count, 0);

    // 2. Reject invalid non-WAV upload
    const badRes = await fetch(`http://127.0.0.1:${port}/ir`, {
      method: 'POST',
      headers: { 'Content-Type': 'audio/wav' },
      body: Buffer.from('not-a-wav'),
    });
    assert.equal(badRes.status, 400);

    // 3. Beam valid stereo WAV
    const wav = makeSyntheticStereoWav(48000, 9600);
    const uploadRes = await fetch(`http://127.0.0.1:${port}/ir`, {
      method: 'POST',
      headers: {
        'Content-Type': 'audio/wav',
        'X-Spaceprint-Name': 'French Quarter Courtyard',
        'X-Spaceprint-Id': 'nola-fq-01',
        'X-Spaceprint-RT60': '1.84',
        'X-Spaceprint-PreDelay': '12.0',
        'X-Spaceprint-Source': 'r05_split',
        'X-Spaceprint-Location': 'New Orleans, LA',
      },
      body: wav,
    });
    assert.equal(uploadRes.status, 200);
    const uploaded = await uploadRes.json();
    assert.equal(uploaded.ok, true);
    assert.equal(uploaded.filename, 'French_Quarter_Courtyard.wav');
    assert.equal(uploaded.loaded, true);

    assert.ok(fs.existsSync(path.join(tmpDir, 'French_Quarter_Courtyard.wav')));
    assert.ok(fs.existsSync(path.join(tmpDir, 'French_Quarter_Courtyard.json')));
    assert.ok(loadedEvent);
    assert.equal(loadedEvent.metadata.rt60, 1.84);
    assert.equal(loadedEvent.metadata.source, 'r05_split');

    // 4. Verify /library lists the saved capture
    const libRes = await fetch(`http://127.0.0.1:${port}/library`);
    const lib = await libRes.json();
    assert.equal(lib.items.length, 1);
    assert.equal(lib.items[0].name, 'French Quarter Courtyard');
  } finally {
    await receiver.stop();
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});
