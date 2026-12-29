# SPACEPRINT

<img width="2160" height="1511" alt="IMG_3329" src="https://github.com/user-attachments/assets/71db73a7-b00c-46b1-b575-9a8c63db042e" />

**Tactile iPad Impulse Response Field Recorder & Ableton Live 12 / Max for Live Wireless Convolution Receiver**

**Live Interactive Preview:** https://dominicknola.github.io/spaceprint/

Capture real-world architectural spaces—courtyards, chapels, brick warehouses, stairwells, underpasses—with either your **iPad** or a **Roland R-05** field recorder, audition dry drums/synths/vocals inside the room on headphones right on location, and **beam 24-bit stereo `.wav` impulse responses over home Wi-Fi straight into Ableton Live 12**.

No iCloud required: everything lives locally on your iPad and syncs directly to your Mac mini over LAN.

---

## Features

### iPad App (`ios/`)
- **Braun / Teenage Engineering Tactile Light Hardware UI:** High-contrast matte warm-gray interface designed for readability outdoors in bright sunlight, with a dot-grid acoustic scope, safety-orange IR waveform, and teal Schroeder logarithmic decay curve.
- **Three Capture Modes:**
  - **SWEEP:** Farina exponential logarithmic sine sweep (25 Hz–20 kHz) deconvolved on-device with Apple `Accelerate` (`vDSP`) radix-2 FFT.
  - **R-05 IMPORT (Split-Device Pro Mode):** Plays a pilot-synced sweep sequence from the iPad (or a Bluetooth/portable speaker) while your **Roland R-05** records 10–30 ft away onto SD card. On SD import, Spaceprint detects the dual pilot sync chirps, corrects crystal clock drift via Catmull-Rom cubic resampling, and deconvolves with zero high-frequency smearing.
  - **TRANSIENT (Stealth Mode):** Quick capture for balloon pops (14" recommended), wooden claves, or hand claps in public spaces.
- **Urban Noise Cleanup:**
  - **3× Median Noise Rejection:** Plays 3 sweeps back-to-back and takes the sample-wise median across deconvolved takes—eliminating passing cars, sirens, or voices (verified **85× cleaner** than averaging in synthetic noise tests).
  - **Per-Band Noise-Floor Tail Cleanup:** Separately cleans low and high bands as they hit the ambient noise floor without dulling early reflections.
- **Instant On-Site Headphone Audition:** Trigger built-in dry **SNARE**, **SYNTH**, or **VOCAL** stimuli convolved with the room you *just* captured before walking away.
- **Tactile Shaping & Local Library:** Non-destructive `TRIM`, `TAIL CLEAN`, `TILT EQ`, and `WIDTH` encoders, space photo attachment, and one-tap **BEAM TO ABLETON** via Bonjour (`_spaceprint._tcp`).

### Ableton Live 12 Max for Live Receiver (`m4l/`)
- **Zero-dependency Node for Max Server (`server.js`):** Runs directly inside Ableton Live 12's bundled Node runtime with **no `npm install` needed** and advertises `_spaceprint._tcp` via macOS's native `/usr/bin/dns-sd`.
- **Instant Hot-Load + Permanent Library:** Beamed `.wav` files are saved automatically to `~/Music/Ableton/User Library/Spaceprint IRs/` (so you can also drag them into Ableton's stock **Hybrid Reverb**) *and* immediately loaded into **HISSTools `multiconvolve~`** on your live track.
- **Matching Spaceprint Light UI:** Includes `MIX`, `PRE-DLY`, `HI DAMP`, `WIDTH`, `WET dB`, a **`MONO CHK`** toggle (handy for checking binaural captures on studio monitors), live orange `waveform~` display, and `OPEN IR FOLDER`.

---

## Quick Start on Your Mac Mini

### 1. Clone the Repo
```bash
git clone https://github.com/DominickNola/spaceprint.git
cd spaceprint
```

### 2. Set Up the Ableton Live 12 Receiver (`m4l/`)
1. **Verify HISSTools (`multiconvolve~`):**
   - If you already have Ableton's **Convolution Reverb** pack installed, `multiconvolve~` is usually available. If Max shows `multiconvolve~: no such object`, open any Max for Live device in Max, click the **Package Manager** (box icon in the top-left toolbar), search for **HISSTools Impulse Response Toolbox (HIRT)**, and click **Install** (free, Apple Silicon native).
2. **Load the Device:**
   - Keep `m4l/Spaceprint Receiver.amxd` and `m4l/server.js` in the same folder (or copy both into `~/Music/Ableton/User Library/Presets/Audio Effects/Max Audio Effect/Spaceprint/`).
   - Drag **`Spaceprint Receiver.amxd`** onto an audio or return track in Ableton Live 12.
   - The status pill at the top of the device will switch to **`● LIVE · <your-mac-ip>:9742`**.
3. **Optional — Pin your IRs for Hybrid Reverb:**
   - Click **OPEN IR FOLDER** on the device (or add `~/Music/Ableton/User Library/Spaceprint IRs` to **Places** in Ableton's browser) so every beamed IR is also one drag away from **Hybrid Reverb**.

### 3. Install the iPad App (`ios/`)
1. **Check if Xcode is installed on your Mac mini:**
   - Open Spotlight (`⌘ + Space`) and search for **Xcode**. If not installed, download **Xcode** for free from the **Mac App Store** (grab a coffee—it's a large install).
2. **Open the Project:**
   - Double-click **`ios/Spaceprint.xcodeproj`**.
3. **Sign with Your Free Apple ID:**
   - Click the blue **Spaceprint** project icon in the left sidebar → select the **Spaceprint** target → open **Signing & Capabilities**.
   - Under **Team**, sign in with your Apple ID (Personal Team works for free—no \$99 developer account needed to run on your own iPad; note free personal builds need a quick 5-second re-run from Xcode every 7 days).
   - If Xcode says the bundle identifier is taken, change `com.dominicknola.spaceprint` to anything unique.
4. **Run on Your iPad:**
   - Plug your iPad into your Mac mini via USB-C, unlock the iPad, and enable **Settings → Privacy & Security → Developer Mode** if prompted.
   - Select your iPad at the top of Xcode and press **`⌘ + R`** (Run).
   - First launch: accept **Microphone** and **Local Network** permissions on the iPad.

---

## Roland R-05 Field Capture Checklist

1. **R-05 Settings:**
   - Format: **`WAV 24-bit / 48 kHz`** (or `96 kHz`—Spaceprint automatically resamples cleanly)
   - **Limiter:** `OFF`
   - **Low-Cut:** `OFF`
   - **Auto Level / Rehearsal:** `OFF` during the actual take
   - **Pre-Record:** `ON` (2-second rolling buffer—great for balloon/clapper takes)
2. **Split-Device Sweep Workflow:**
   - Place your iPad (or a portable Bluetooth speaker paired to it) on one side of the space.
   - Stand 10–30 ft away with the **Roland R-05** and press **REC**.
   - In Spaceprint, select **`R-05 IMPORT`** → tap the orange capture button → tap **Play Pilot Sweep**.
   - Stop the R-05, plug its SD card into a USB-C SD reader on your iPad (or connect via Mini-B → USB-C), and tap **Import R-05 WAV**.
   - Spaceprint locks onto the pilot chirps, corrects quartz clock drift, runs 3× median noise rejection, and opens the room right on the scope for instant headphone preview and Ableton beaming.

---

## Development & Verification Tests

```bash
# 1. Verify Farina sweep deconvolution, R-05 clock-drift lock, and 3x median noise rejection
python3 dsp/verify_dsp.py

# 2. Rebuild Spaceprint Receiver.amxd & run Node HTTP/WAV/AMXD receiver tests
cd m4l
npm run build:amxd
npm test
```

See [docs/PROTOCOL.md](docs/PROTOCOL.md) for the full Bonjour, HTTP API, and DSP mathematical specification.
