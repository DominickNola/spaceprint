(() => {
  'use strict';

  // =========================================================================
  // NEW ORLEANS ARCHITECTURAL SPACE PRESETS
  // =========================================================================
  const SPACES = [
    {
      id: 'courtyard',
      name: 'French Quarter Courtyard',
      rt60: 1.84,
      preDelayMs: 12,
      snr: 68,
      passes: 3,
      time: '04:12 PM',
      mode: 'R-05 IMPORT',
      clockDrift: '+14.2 ppm',
      thumb: 'assets/courtyard.jpg',
      brightness: 0.62,
      density: 0.78,
      seed: 101,
    },
    {
      id: 'warehouse',
      name: 'Bywater Warehouse',
      rt60: 3.40,
      preDelayMs: 22,
      snr: 71,
      passes: 3,
      time: '02:48 PM',
      mode: 'SWEEP',
      clockDrift: null,
      thumb: 'assets/warehouse.jpg',
      brightness: 0.48,
      density: 0.92,
      seed: 202,
    },
    {
      id: 'stairwell',
      name: 'Marigny Stairwell',
      rt60: 1.22,
      preDelayMs: 8,
      snr: 64,
      passes: 1,
      time: '11:35 AM',
      mode: 'TRANSIENT',
      clockDrift: null,
      thumb: 'assets/stairwell.jpg',
      brightness: 0.82,
      density: 0.66,
      seed: 303,
    },
    {
      id: 'underpass',
      name: 'Underpass Arch',
      rt60: 2.90,
      preDelayMs: 18,
      snr: 66,
      passes: 3,
      time: '05:19 PM',
      mode: 'R-05 IMPORT',
      clockDrift: '-9.6 ppm',
      thumb: 'assets/underpass.jpg',
      brightness: 0.54,
      density: 0.85,
      seed: 404,
    },
  ];

  // Application State
  const state = {
    activeSpaceIdx: 0,
    beamedSpaceIdx: 0,
    captureMode: 'SWEEP',
    inputMode: 'IPAD STEREO',
    shaping: {
      trim: 0,
      tailClean: 45,
      tiltEQ: 0,
      width: 100,
    },
    m4l: {
      mix: 48,
      hiDamp: 14000,
      monoCheck: false,
    },
    isRunningSweep: false,
    activeStimulus: null,
  };

  // DOM References
  const spaceListEl = document.getElementById('spaceList');
  const scopeCanvas = document.getElementById('scopeCanvas');
  const overviewCanvas = document.getElementById('overviewCanvas');
  const m4lWaveCanvas = document.getElementById('m4lWaveCanvas');
  const rt60El = document.getElementById('rt60Readout');
  const preDelayEl = document.getElementById('preDelayReadout');
  const clockBadgeEl = document.getElementById('clockBadge');
  const passesEl = document.getElementById('passesReadout');
  const snrEl = document.getElementById('snrReadout');
  const captureBtn = document.getElementById('captureBtn');
  const captureBtnLabel = document.getElementById('captureBtnLabel');
  const sweepOverlay = document.getElementById('sweepOverlay');
  const beamBtn = document.getElementById('beamBtn');
  const beamBtnText = document.getElementById('beamBtnText');
  const m4lDeviceEl = document.getElementById('m4lDevice');
  const m4lSpaceLbl = document.getElementById('m4lSpaceLbl');
  const toastEl = document.getElementById('toast');
  const ledDots = Array.from(document.querySelectorAll('#ledStrip .led-dot'));

  // Deterministic PRNG for realistic stereo acoustic IR synthesis
  function mulberry32(seed) {
    let a = seed >>> 0;
    return function () {
      a |= 0;
      a = (a + 0x6d2b79f5) | 0;
      let t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }

  // Generate stereo Float32Arrays for a space + current shaping params
  function synthesizeSpaceIR(space, sampleRate, shaping) {
    const dur = Math.min(3.8, Math.max(1.2, space.rt60 * 1.1));
    const n = Math.floor(dur * sampleRate);
    const left = new Float32Array(n);
    const right = new Float32Array(n);

    const rngL = mulberry32(space.seed * 17 + 1);
    const rngR = mulberry32(space.seed * 31 + 7);
    const preSamples = Math.floor((space.preDelayMs / 1000) * sampleRate);
    const tau = space.rt60 / Math.log(1000);
    const cleanFactor = 1.0 + (shaping.tailClean / 100) * 0.45;
    const tiltSlope = shaping.tiltEQ / 6; // -1..+1

    // Direct impulse + distinct early architectural reflections
    left[0] = 0.92;
    right[0] = 0.92;
    for (let r = 1; r <= 7; r++) {
      const idxL = Math.min(n - 1, preSamples + Math.floor(r * 0.0085 * sampleRate * (0.85 + rngL() * 0.35)));
      const idxR = Math.min(n - 1, preSamples + Math.floor(r * 0.0085 * sampleRate * (0.85 + rngR() * 0.35)));
      const amp = 0.48 * Math.pow(0.76, r);
      left[idxL] += (rngL() > 0.5 ? 1 : -1) * amp;
      right[idxR] += (rngR() > 0.5 ? 1 : -1) * amp;
    }

    let lpL = 0;
    let lpR = 0;
    for (let i = preSamples; i < n; i++) {
      const t = (i - preSamples) / sampleRate;
      const env = Math.exp((-t * cleanFactor) / tau);
      const wL = rngL() * 2 - 1;
      const wR = rngR() * 2 - 1;
      const baseBright = Math.max(0.08, Math.min(0.95, space.brightness + tiltSlope * 0.25));
      const alpha = Math.max(0.05, baseBright * Math.exp(-t * (1.2 - tiltSlope * 0.3)));
      lpL += alpha * (wL - lpL);
      lpR += alpha * (wR - lpR);
      left[i] += lpL * env * 0.42 * space.density;
      right[i] += lpR * env * 0.42 * space.density;
    }

    // Mid/Side stereo width & trim gain
    const widthMult = shaping.width / 100;
    const gainMult = Math.pow(10, shaping.trim / 20);
    for (let i = 0; i < n; i++) {
      const mid = 0.5 * (left[i] + right[i]);
      const side = 0.5 * (left[i] - right[i]) * widthMult;
      left[i] = Math.max(-1, Math.min(1, (mid + side) * gainMult));
      right[i] = Math.max(-1, Math.min(1, (mid - side) * gainMult));
    }

    return { left, right, sampleRate };
  }

  // Downsample preview + Schroeder curve for fast canvas rendering
  function computeVisualData(space, shaping) {
    const ir = synthesizeSpaceIR(space, 12000, shaping);
    const bins = 240;
    const step = Math.max(1, Math.floor(ir.left.length / bins));
    const wave = new Float32Array(bins);
    for (let b = 0; b < bins; b++) {
      let peak = 0;
      const start = b * step;
      const end = Math.min(ir.left.length, start + step);
      for (let i = start; i < end; i++) {
        const s = 0.5 * (ir.left[i] + ir.right[i]);
        if (Math.abs(s) > Math.abs(peak)) peak = s;
      }
      wave[b] = peak;
    }

    const curveBins = 100;
    const curveDB = new Float32Array(curveBins);
    const cleanBias = (shaping.tailClean / 100) * 10;
    for (let i = 0; i < curveBins; i++) {
      const frac = i / (curveBins - 1);
      const t = frac * 2.2;
      const db = Math.max(-60, -(60 / space.rt60) * t * (0.72 + (shaping.tailClean / 100) * 0.28) - cleanBias * frac * 0.5);
      curveDB[i] = db;
    }
    return { wave, curveDB };
  }

  // =========================================================================
  // CANVAS RENDERERS (Dot-Grid Scope, Mini Timeline, M4L Orange Waveform)
  // =========================================================================
  function fitCanvas(canvas) {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const rect = canvas.getBoundingClientRect();
    const w = Math.max(10, Math.round(rect.width * dpr));
    const h = Math.max(10, Math.round(rect.height * dpr));
    if (canvas.width !== w || canvas.height !== h) {
      canvas.width = w;
      canvas.height = h;
    }
    const ctx = canvas.getContext('2d');
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    return { ctx, w: rect.width, h: rect.height };
  }

  function renderScope() {
    const space = SPACES[state.activeSpaceIdx];
    const { wave, curveDB } = computeVisualData(space, state.shaping);

    // 1. Main Scope
    const { ctx, w, h } = fitCanvas(scopeCanvas);
    ctx.clearRect(0, 0, w, h);

    const midY = h * 0.5;
    const onsetX = w * 0.05;
    const spanW = w - onsetX - 42;

    // Horizontal dB gridlines + labels
    const dbLabels = ['-0dB', '-12dB', '-24dB', '-36dB', '-48dB', '-60dB'];
    ctx.font = '10px "JetBrains Mono", monospace';
    ctx.textAlign = 'right';
    ctx.textBaseline = 'middle';

    for (let r = 0; r < 6; r++) {
      const y = 12 + (r / 5) * (h - 24);
      ctx.strokeStyle = 'rgba(210, 209, 201, 0.85)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(w - 44, y);
      ctx.stroke();

      ctx.fillStyle = '#70706b';
      ctx.fillText(dbLabels[r], w - 6, y);
    }

    // Vertical time divisions
    for (let c = 1; c < 7; c++) {
      const x = onsetX + (c / 7) * spanW;
      ctx.strokeStyle = 'rgba(210, 209, 201, 0.6)';
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, h);
      ctx.stroke();
    }

    // Teal Schroeder Decay Envelope + Fill
    const topY = 14;
    ctx.beginPath();
    ctx.moveTo(0, topY);
    ctx.lineTo(onsetX, topY);
    for (let i = 0; i < curveDB.length; i++) {
      const frac = i / (curveDB.length - 1);
      const x = onsetX + frac * spanW;
      const norm = (curveDB[i] + 60) / 60;
      const y = midY - norm * (midY - topY);
      ctx.lineTo(x, y);
    }

    const grad = ctx.createLinearGradient(0, topY, 0, midY);
    grad.addColorStop(0, 'rgba(31, 157, 139, 0.25)');
    grad.addColorStop(1, 'rgba(31, 157, 139, 0.02)');
    ctx.save();
    ctx.lineTo(onsetX + spanW, midY);
    ctx.lineTo(onsetX, midY);
    ctx.closePath();
    ctx.fillStyle = grad;
    ctx.fill();
    ctx.restore();

    ctx.strokeStyle = '#1f9d8b';
    ctx.lineWidth = 1.7;
    ctx.stroke();

    // Safety-Orange Waveform
    ctx.strokeStyle = '#f2541b';
    ctx.lineWidth = 1.35;
    ctx.beginPath();
    ctx.moveTo(0, midY);
    ctx.lineTo(onsetX, midY);
    for (let i = 0; i < wave.length; i++) {
      const frac = i / (wave.length - 1);
      const x = onsetX + frac * spanW;
      const amp = Math.min(1, Math.abs(wave[i]));
      const halfBar = amp * (h * 0.43);
      ctx.moveTo(x, midY - halfBar);
      ctx.lineTo(x, midY + halfBar);
    }
    ctx.stroke();

    // 2. Mini Overview Bar
    const ov = fitCanvas(overviewCanvas);
    ov.ctx.clearRect(0, 0, ov.w, ov.h);
    const bars = 110;
    const step = Math.max(1, Math.floor(wave.length / bars));
    const barW = ov.w / bars;
    ov.ctx.fillStyle = 'rgba(112, 112, 107, 0.45)';
    for (let i = 0; i < bars; i++) {
      const amp = Math.min(1, Math.abs(wave[Math.min(wave.length - 1, i * step)]));
      const bh = Math.max(2, amp * (ov.h - 6));
      ov.ctx.fillRect(i * barW + 2, ov.h - bh - 3, Math.max(1.2, barW * 0.55), bh);
    }
  }

  function renderM4LWaveform() {
    const space = SPACES[state.beamedSpaceIdx];
    const { wave } = computeVisualData(space, state.shaping);
    const { ctx, w, h } = fitCanvas(m4lWaveCanvas);
    ctx.clearRect(0, 0, w, h);

    const midY = h * 0.5;
    ctx.strokeStyle = '#d2d1c9';
    ctx.lineWidth = 1;
    ctx.beginPath();
    ctx.moveTo(0, midY);
    ctx.lineTo(w, midY);
    ctx.stroke();

    ctx.strokeStyle = '#f2541b';
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    for (let i = 0; i < wave.length; i++) {
      const x = (i / (wave.length - 1)) * w;
      const halfBar = Math.min(1, Math.abs(wave[i])) * (h * 0.44);
      ctx.moveTo(x, midY - halfBar);
      ctx.lineTo(x, midY + halfBar);
    }
    ctx.stroke();
  }

  // =========================================================================
  // REAL WEB AUDIO API CONVOLUTION AUDITION ENGINE
  // =========================================================================
  let audioCtx = null;

  function getAudioContext() {
    if (!audioCtx) {
      const AC = window.AudioContext || window.webkitAudioContext;
      audioCtx = new AC();
    }
    if (audioCtx.state === 'suspended') {
      audioCtx.resume();
    }
    return audioCtx;
  }

  function buildDryStimulusBuffer(ctx, kind) {
    const sr = ctx.sampleRate;
    if (kind === 'snare') {
      const n = Math.floor(0.24 * sr);
      const buf = ctx.createBuffer(1, n, sr);
      const ch = buf.getChannelData(0);
      const rng = mulberry32(888);
      for (let i = 0; i < n; i++) {
        const t = i / sr;
        const f = 195 * Math.exp(-t * 14) + 140;
        const body = Math.sin(2 * Math.PI * f * t) * Math.exp(-t * 28);
        const snap = (rng() * 2 - 1) * Math.exp(-t * 22);
        ch[i] = 0.52 * body + 0.62 * snap;
      }
      return buf;
    }

    if (kind === 'synth') {
      const n = Math.floor(0.65 * sr);
      const buf = ctx.createBuffer(1, n, sr);
      const ch = buf.getChannelData(0);
      const freqs = [261.63, 311.13, 392.0, 466.16, 587.33]; // Cm9 Rhodes stab
      for (let i = 0; i < n; i++) {
        const t = i / sr;
        const attack = Math.min(1, t / 0.008);
        const decay = Math.exp(-t * 4.0);
        let sum = 0;
        for (const f of freqs) {
          sum += Math.sin(2 * Math.PI * f * t) + 0.22 * Math.sin(4 * Math.PI * f * t) * Math.exp(-t * 8);
        }
        ch[i] = (sum / freqs.length) * attack * decay * 0.85;
      }
      return buf;
    }

    // Vocal formant phrase
    const n = Math.floor(0.75 * sr);
    const buf = ctx.createBuffer(1, n, sr);
    const ch = buf.getChannelData(0);
    const formants = [
      [730, 1.0],
      [1090, 0.55],
      [2440, 0.22],
    ];
    for (let i = 0; i < n; i++) {
      const t = i / sr;
      const e1 = t < 0.28 ? Math.sin((Math.PI * t) / 0.28) : 0;
      const e2 = t > 0.34 && t < 0.68 ? Math.sin((Math.PI * (t - 0.34)) / 0.34) : 0;
      const env = Math.max(e1, e2);
      const pitch = 220 * (1 + 0.008 * Math.sin(2 * Math.PI * 5.2 * t)) * (t > 0.34 ? 1.122 : 1.0);
      let v = 0;
      for (let k = 1; k <= 14; k++) {
        const fk = pitch * k;
        let g = 0;
        for (const [ff, amp] of formants) {
          const d = (fk - ff) / 140;
          g += amp * Math.exp(-d * d);
        }
        v += g * Math.sin(2 * Math.PI * fk * t);
      }
      ch[i] = v * env * 0.24;
    }
    return buf;
  }

  function playAudition(kind) {
    const ctx = getAudioContext();
    const space = SPACES[state.activeSpaceIdx];
    const effectiveShaping = {
      ...state.shaping,
      width: state.m4l.monoCheck ? 0 : state.shaping.width,
    };

    const ir = synthesizeSpaceIR(space, ctx.sampleRate, effectiveShaping);
    const irBuf = ctx.createBuffer(2, ir.left.length, ctx.sampleRate);
    irBuf.copyToChannel(ir.left, 0);
    irBuf.copyToChannel(ir.right, 1);

    const src = ctx.createBufferSource();
    src.buffer = buildDryStimulusBuffer(ctx, kind);

    const convolver = ctx.createConvolver();
    convolver.normalize = true;
    convolver.buffer = irBuf;

    const hiDamp = ctx.createBiquadFilter();
    hiDamp.type = 'lowpass';
    hiDamp.frequency.value = state.m4l.hiDamp;

    const dryGain = ctx.createGain();
    const wetGain = ctx.createGain();
    const wetRatio = state.m4l.mix / 100;
    dryGain.gain.value = (1 - wetRatio * 0.55) * 0.72;
    wetGain.gain.value = wetRatio * 0.95;

    src.connect(dryGain).connect(ctx.destination);
    src.connect(convolver).connect(hiDamp).connect(wetGain).connect(ctx.destination);
    src.start();

    // Highlight active pad & animate LED meter
    state.activeStimulus = kind;
    updateAuditionPads();
    animateMeter(Math.min(1800, space.rt60 * 650));

    window.setTimeout(() => {
      if (state.activeStimulus === kind) {
        state.activeStimulus = null;
        updateAuditionPads();
      }
    }, Math.min(2200, space.rt60 * 800 + 350));
  }

  function playDemoSweep() {
    if (state.isRunningSweep) return;
    state.isRunningSweep = true;
    captureBtn.classList.add('running');
    sweepOverlay.classList.add('active');

    const ctx = getAudioContext();
    const now = ctx.currentTime;
    const dur = state.captureMode === 'TRANSIENT' ? 0.9 : 2.1;

    if (state.captureMode === 'TRANSIENT') {
      sweepOverlay.textContent = 'CAPTURING STEALTH TRANSIENT (BALLOON / CLAP)...';
      const click = ctx.createBufferSource();
      click.buffer = buildDryStimulusBuffer(ctx, 'snare');
      const g = ctx.createGain();
      g.gain.value = 0.25;
      click.connect(g).connect(ctx.destination);
      click.start(now + 0.15);
    } else {
      sweepOverlay.textContent = state.captureMode === 'R-05 IMPORT'
        ? 'EMITTING PILOT CHIRP + LOG SINE SWEEP FOR ROLAND R-05...'
        : 'EMITTING FARINA LOG SINE SWEEP + DECONVOLVING...';

      const osc = ctx.createOscillator();
      const gain = ctx.createGain();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(60, now);
      osc.frequency.exponentialRampToValueAtTime(9000, now + dur);
      gain.gain.setValueAtTime(0.001, now);
      gain.gain.linearRampToValueAtTime(0.10, now + 0.04);
      gain.gain.setValueAtTime(0.10, now + dur - 0.06);
      gain.gain.linearRampToValueAtTime(0.0001, now + dur);
      osc.connect(gain).connect(ctx.destination);
      osc.start(now);
      osc.stop(now + dur + 0.02);
    }

    const startTs = performance.now();
    animateMeter(dur * 1000);

    function tick(ts) {
      const p = Math.min(1, (ts - startTs) / (dur * 1000));
      sweepOverlay.style.setProperty('--prog', `${Math.round(p * 100)}%`);
      if (p < 1) {
        requestAnimationFrame(tick);
      } else {
        sweepOverlay.classList.remove('active');
        captureBtn.classList.remove('running');
        state.isRunningSweep = false;
        showToast(`Deconvolved "${SPACES[state.activeSpaceIdx].name}" · Clock Locked`);
        renderScope();
      }
    }
    requestAnimationFrame(tick);
  }

  let meterTimer = null;
  function animateMeter(durationMs) {
    if (meterTimer) clearInterval(meterTimer);
    const start = performance.now();
    meterTimer = setInterval(() => {
      const elapsed = performance.now() - start;
      if (elapsed > durationMs) {
        clearInterval(meterTimer);
        ledDots.forEach((d) => d.classList.remove('on', 'hot'));
        return;
      }
      const decay = 1 - elapsed / durationMs;
      const lit = Math.round((0.35 + Math.random() * 0.65) * decay * ledDots.length);
      ledDots.forEach((d, idx) => {
        d.classList.toggle('on', idx < lit && idx < 6);
        d.classList.toggle('hot', idx < lit && idx >= 6);
      });
    }, 65);
  }

  // =========================================================================
  // UI BINDINGS & INTERACTIVITY
  // =========================================================================
  function showToast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add('visible');
    clearTimeout(showToast._t);
    showToast._t = setTimeout(() => toastEl.classList.remove('visible'), 2500);
  }

  function renderSpaceList() {
    spaceListEl.innerHTML = '';
    SPACES.forEach((sp, idx) => {
      const li = document.createElement('li');
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `space-item${idx === state.activeSpaceIdx ? ' active' : ''}`;
      btn.innerHTML = `
        <img class="space-thumb" src="${sp.thumb}" alt="${sp.name}" loading="lazy" />
        <span class="space-meta">
          <span class="space-name">${sp.name}</span>
          <span class="space-sub">
            <span class="rt60-badge">${sp.rt60.toFixed(1)}s</span>
            <span class="space-time">${sp.time}</span>
          </span>
        </span>
      `;
      btn.addEventListener('click', () => {
        state.activeSpaceIdx = idx;
        updateTelemetry();
        renderSpaceList();
        renderScope();
      });
      li.appendChild(btn);
      spaceListEl.appendChild(li);
    });
  }

  function updateTelemetry() {
    const sp = SPACES[state.activeSpaceIdx];
    rt60El.textContent = `${sp.rt60.toFixed(2)}s`;
    preDelayEl.textContent = `${sp.preDelayMs}ms`;
    passesEl.textContent = `${sp.passes}x`;
    snrEl.textContent = `SNR ${sp.snr}dB`;
    if (sp.clockDrift) {
      clockBadgeEl.style.display = 'inline-block';
      clockBadgeEl.textContent = `R-05 CLOCK LOCKED (${sp.clockDrift})`;
    } else {
      clockBadgeEl.style.display = 'none';
    }
  }

  function updateAuditionPads() {
    document.querySelectorAll('.audition-btn').forEach((btn) => {
      btn.classList.toggle('playing', btn.dataset.stim === state.activeStimulus);
    });
  }

  function formatKnob(param, val) {
    if (param === 'trim' || param === 'tiltEQ') {
      const sign = val > 0.05 ? '+' : '';
      return `${sign}${val.toFixed(1)} dB`;
    }
    return `${Math.round(val)}%`;
  }

  function initKnobs() {
    document.querySelectorAll('.knob-unit').forEach((unit) => {
      const param = unit.dataset.param;
      const min = parseFloat(unit.dataset.min);
      const max = parseFloat(unit.dataset.max);
      const def = parseFloat(unit.dataset.default);
      const dial = unit.querySelector('.knob-dial');
      const indicator = unit.querySelector('.knob-indicator');
      const valEl = document.getElementById(`val-${param}`);

      function setValue(next) {
        const clamped = Math.max(min, Math.min(max, next));
        state.shaping[param] = clamped;
        const norm = (clamped - min) / (max - min);
        const deg = -135 + norm * 270;
        indicator.style.transform = `rotate(${deg}deg)`;
        valEl.textContent = formatKnob(param, clamped);
        renderScope();
        if (state.activeSpaceIdx === state.beamedSpaceIdx) {
          renderM4LWaveform();
        }
      }

      setValue(def);

      let dragging = false;
      let startY = 0;
      let startVal = def;

      dial.addEventListener('pointerdown', (e) => {
        dragging = true;
        startY = e.clientY;
        startVal = state.shaping[param];
        dial.setPointerCapture(e.pointerId);
      });

      dial.addEventListener('pointermove', (e) => {
        if (!dragging) return;
        const dy = startY - e.clientY;
        const delta = (dy / 130) * (max - min);
        setValue(startVal + delta);
      });

      dial.addEventListener('pointerup', () => {
        dragging = false;
      });

      dial.addEventListener('dblclick', () => {
        setValue(def);
        showToast(`${param.toUpperCase()} reset`);
      });

      dial.addEventListener('wheel', (e) => {
        e.preventDefault();
        const step = (max - min) * 0.04;
        setValue(state.shaping[param] + (e.deltaY < 0 ? step : -step));
      }, { passive: false });
    });
  }

  // Mode Switch
  document.querySelectorAll('.mode-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      state.captureMode = btn.dataset.mode;
      document.querySelectorAll('.mode-btn').forEach((b) => b.classList.toggle('active', b === btn));
      if (state.captureMode === 'SWEEP') {
        captureBtnLabel.innerHTML = 'CAPTURE /<br />SWEEP';
      } else if (state.captureMode === 'R-05 IMPORT') {
        captureBtnLabel.innerHTML = 'R-05 /<br />PLAY+SD';
      } else {
        captureBtnLabel.innerHTML = 'LISTEN /<br />CLAP';
      }
    });
  });

  // Input Mode Pill
  document.getElementById('inputModePill').addEventListener('click', () => {
    state.inputMode = state.inputMode === 'IPAD STEREO' ? 'RAW MEASURE' : 'IPAD STEREO';
    document.getElementById('inputModeText').textContent = `R-05 SPLIT / ${state.inputMode}`;
    showToast(`Input route: ${state.inputMode}`);
  });

  // Capture Trigger
  captureBtn.addEventListener('click', playDemoSweep);

  // Audition Pads
  document.querySelectorAll('.audition-btn').forEach((btn) => {
    btn.addEventListener('click', () => playAudition(btn.dataset.stim));
  });

  // Beam to Ableton Interactive Transfer
  beamBtn.addEventListener('click', () => {
    const sp = SPACES[state.activeSpaceIdx];
    beamBtn.classList.add('beaming');
    beamBtnText.textContent = 'BEAMING 24-BIT WAV...';

    setTimeout(() => {
      state.beamedSpaceIdx = state.activeSpaceIdx;
      m4lSpaceLbl.textContent = `${sp.name} · ${sp.rt60.toFixed(2)}s`;
      renderM4LWaveform();
      m4lDeviceEl.classList.add('flash');
      beamBtn.classList.remove('beaming');
      beamBtnText.textContent = 'LOADED IN ABLETON ✓';
      showToast(`Beamed "${sp.name}.wav" → Spaceprint Receiver.amxd`);

      setTimeout(() => {
        m4lDeviceEl.classList.remove('flash');
        beamBtnText.textContent = 'BEAM TO ABLETON · MAC MINI';
      }, 1500);
    }, 520);
  });

  // M4L Strip Interactive Controls
  const m4lMix = document.getElementById('m4lMix');
  const m4lMixVal = document.getElementById('m4lMixVal');
  m4lMix.addEventListener('input', () => {
    state.m4l.mix = parseInt(m4lMix.value, 10);
    m4lMixVal.textContent = `${state.m4l.mix}%`;
  });

  const m4lDamp = document.getElementById('m4lDamp');
  const m4lDampVal = document.getElementById('m4lDampVal');
  m4lDamp.addEventListener('input', () => {
    state.m4l.hiDamp = parseInt(m4lDamp.value, 10);
    m4lDampVal.textContent = state.m4l.hiDamp >= 1000
      ? `${(state.m4l.hiDamp / 1000).toFixed(1)}k`
      : `${state.m4l.hiDamp}Hz`;
  });

  const m4lMonoBtn = document.getElementById('m4lMonoBtn');
  m4lMonoBtn.addEventListener('click', () => {
    state.m4l.monoCheck = !state.m4l.monoCheck;
    m4lMonoBtn.classList.toggle('on', state.m4l.monoCheck);
    m4lMonoBtn.textContent = state.m4l.monoCheck ? 'MONO ON' : 'MONO CHK';
    showToast(state.m4l.monoCheck ? 'M4L Mono Check enabled' : 'M4L Stereo Width active');
  });

  // Initial Render
  renderSpaceList();
  updateTelemetry();
  initKnobs();
  renderScope();
  renderM4LWaveform();
  window.addEventListener('resize', () => {
    renderScope();
    renderM4LWaveform();
  });
})();
