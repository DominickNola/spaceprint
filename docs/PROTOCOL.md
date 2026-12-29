# Spaceprint Protocol & DSP Specification

## 1. LAN Discovery (Bonjour / mDNS)

- **Service Type:** `_spaceprint._tcp.`
- **Default Port:** `9742` (falls back to any open ephemeral port if occupied; advertised port is always authoritative)
- **TXT Record Keys:**
  - `version=1`
  - `host=<mac-hostname>`
  - `daw=Ableton Live 12`
  - `device=Spaceprint Receiver`

On macOS, the Max for Live `node.script` advertises via macOS's built-in `/usr/bin/dns-sd -R` (zero native npm build dependencies required inside Max for Live!), and gracefully skips mDNS when running headless tests on Linux. On iPadOS, `NWBrowser` discovers `_spaceprint._tcp` automatically. A manual `host:port` override is also supported in Settings.

---

## 2. HTTP Transfer API (iPad → Mac Mini M4L Receiver)

### `GET /health`
Returns receiver status and current library count:
```json
{
  "ok": true,
  "name": "Spaceprint Receiver",
  "host": "Mac-mini",
  "version": "1.0.0",
  "libraryDir": "/Users/<you>/Music/Ableton/User Library/Spaceprint IRs",
  "activeIR": "French Quarter Courtyard.wav",
  "count": 4
}
```

### `GET /library`
Lists all `.wav` IRs stored in the Mac's Spaceprint IR library folder along with parsed sidecar metadata.

### `POST /ir`
Uploads a processed stereo 24-bit (or 32-bit float) `.wav` impulse response from the iPad.

- **Body:** Raw binary `.wav` payload (`Content-Type: audio/wav`)
- **Headers:**
  - `X-Spaceprint-Name`: Human-readable name (e.g., `French Quarter Courtyard`)
  - `X-Spaceprint-Id`: Capture UUID
  - `X-Spaceprint-RT60`: Estimated RT60 in seconds (e.g., `1.84`)
  - `X-Spaceprint-PreDelay`: Estimated pre-delay in ms (e.g., `12.0`)
  - `X-Spaceprint-Source`: Capture mode (`sweep`, `r05_split`, `transient`)
  - `X-Spaceprint-Location`: Optional location label (e.g., `New Orleans, LA`)
  - `X-Spaceprint-Load`: `"true"` (default) to immediately load into `multiconvolve~`, or `"false"` for batch-syncing without interrupting playback

- **Response (`200 OK`):**
```json
{
  "ok": true,
  "filename": "French_Quarter_Courtyard.wav",
  "path": "/Users/<you>/Music/Ableton/User Library/Spaceprint IRs/French_Quarter_Courtyard.wav",
  "loaded": true
}
```

When `loaded` is `true`, `server.js` emits `load_ir <absolute_path> <display_name> <rt60>` to the Max patcher, which:
1. Sends `replace "<path>"` to `buffer~ #0_sp_ir`
2. On buffer read completion (`bang` from `buffer~`'s right outlet), configures `multiconvolve~ 2 2 zero` via `set 1 1 #0_sp_ir 1` and `set 2 2 #0_sp_ir 2`
3. Updates the device display readout and waveform viewer immediately.

---

## 3. Acoustic DSP Pipeline (iPad & Roland R-05 Split Mode)

### 3.1 Exponential Sine Sweep (Farina Method)
For sweep duration $T$, start frequency $f_1 = 20\text{ Hz}$, end frequency $f_2 = 20{,}000\text{ Hz}$:
$$L = \frac{T}{\ln(f_2 / f_1)}, \quad x(t) = w(t)\sin\left(2\pi f_1 L \left(e^{t/L} - 1\right)\right)$$
where $w(t)$ applies short raised-cosine fade-in/fade-out tapers (20 ms / 10 ms) to prevent click energy.

The matched inverse filter is the time-reversed sweep scaled by an amplitude envelope decaying at $-6\text{ dB/octave}$:
$$f_{\text{inv}}(t) = x(T - t) \cdot \left(\frac{f_1}{f_2}\right)^{t/T}$$

Linear convolution via radix-2 FFT (`vDSP_fft_zrip` on iPad) yields the linear impulse response at $t = T$ while pushing harmonic speaker distortion products to negative time ($t < T$), cleanly separating speaker nonlinearity from the true room response.

### 3.2 Split-Device Crystal Clock-Drift Alignment (Roland R-05)
When the iPad plays the test sequence and the Roland R-05 records independently onto SD card, their quartz clocks differ by ~10–50 ppm. Spaceprint wraps each sweep sequence with two identical **pilot sync markers** (short 100 ms high-bandwidth 1 kHz–8 kHz logarithmic chirps):
1. `[0.5s silence] [Pilot A] [0.4s gap] [Sweep 1] ... [Sweep N] [2.5s tail] [Pilot B]`
2. On import, cross-correlation against the known pilot template locates the exact sub-sample peaks $p_A$ and $p_B$ (via parabolic peak interpolation).
3. The exact clock ratio is $r = (p_B - p_A) / \Delta_{\text{expected}}$.
4. If $|r - 1| > 10^{-6}$, the recording is cubic-interpolated to exact sample-rate lock before deconvolution—eliminating high-frequency smearing.

### 3.3 Noisy Urban Space Cleanup
1. **Multi-Sweep Median Rejection (`3x` mode):** When 3 back-to-back sweeps are captured, each sweep is deconvolved individually, aligned to its onset peak, and combined sample-by-sample via the **median** across takes. Transient street noise (passing cars, voices, birds) that occurs during only one sweep is rejected cleanly.
2. **Per-Band Noise-Floor Tail Cleanup:** Real rooms decay exponentially with high frequencies dying faster than lows. Spaceprint splits the IR tail into frequency bands (low / mid / high), detects where each band meets its steady background noise floor, and applies a smooth per-band exponential fade—removing steady street/AC hiss without dulling early reflections.
