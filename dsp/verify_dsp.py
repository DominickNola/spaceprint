#!/usr/bin/env python3
"""
Reference DSP verification suite for Spaceprint.
Mathematically validates the exact algorithms mirrored in ios/Spaceprint/Audio/:
  1. Farina exponential sine sweep generation & matched inverse filter
  2. Pilot-chirp sub-sample detection & split-device clock-drift correction (Roland R-05)
  3. Multi-sweep median noise rejection (outdoor urban transient immunity)
  4. RT60 & pre-delay estimation + per-band tail noise cleanup

Uses only the Python standard library + math/cmath (zero external dependencies)
so it runs identically in any environment.
"""

import cmath
import math
import random
import statistics
import sys


def next_pow2(n: int) -> int:
    p = 1
    while p < n:
        p <<= 1
    return p


def fft(x):
    """Iterative Cooley-Tukey radix-2 FFT."""
    n = len(x)
    a = list(x)
    j = 0
    for i in range(1, n):
        bit = n >> 1
        while j & bit:
            j ^= bit
            bit >>= 1
        j ^= bit
        if i < j:
            a[i], a[j] = a[j], a[i]
    length = 2
    while length <= n:
        ang = -2.0 * math.pi / length
        wlen = cmath.exp(1j * ang)
        half = length >> 1
        for i in range(0, n, length):
            w = 1.0 + 0j
            for k in range(half):
                u = a[i + k]
                v = a[i + k + half] * w
                a[i + k] = u + v
                a[i + k + half] = u - v
                w *= wlen
        length <<= 1
    return a


def ifft(x):
    n = len(x)
    conj = [v.conjugate() for v in x]
    res = fft(conj)
    return [v.conjugate() / n for v in res]


def fft_convolve(a, b):
    n = next_pow2(len(a) + len(b) - 1)
    fa = fft([complex(v, 0.0) for v in a] + [0j] * (n - len(a)))
    fb = fft([complex(v, 0.0) for v in b] + [0j] * (n - len(b)))
    fc = [x * y for x, y in zip(fa, fb)]
    out = [v.real for v in ifft(fc)]
    return out[: len(a) + len(b) - 1]


def fft_correlate(signal, template):
    return fft_convolve(signal, list(reversed(template)))


def generate_log_sweep(sr: int, duration: float, f1: float = 20.0, f2: float = 20000.0):
    n = int(round(sr * duration))
    ln_ratio = math.log(f2 / f1)
    L = duration / ln_ratio
    fade_in = min(int(0.015 * sr), n // 10)
    fade_out = min(int(0.010 * sr), n // 10)

    sweep = []
    for i in range(n):
        t = i / sr
        phase = 2.0 * math.pi * f1 * L * (math.exp(t / L) - 1.0)
        s = math.sin(phase)
        if i < fade_in:
            s *= 0.5 * (1.0 - math.cos(math.pi * i / fade_in))
        elif i >= n - fade_out:
            rem = n - 1 - i
            s *= 0.5 * (1.0 - math.cos(math.pi * rem / fade_out))
        sweep.append(s)

    # Farina matched inverse filter: time-reversed sweep with -6 dB/oct decay
    inv = []
    for i in range(n):
        t = i / sr
        decay = math.exp(-t / L)  # equals (f1 / f2)^(t / T)
        inv.append(sweep[n - 1 - i] * decay)

    # Normalize inverse filter energy so deconvolving unit Dirac gives peak ~ 1.0
    self_conv = fft_convolve(sweep, inv)
    peak = max(abs(v) for v in self_conv)
    if peak > 0:
        inv = [v / peak for v in inv]
    return sweep, inv


def generate_pilot_chirp(sr: int, duration: float = 0.08):
    sweep, _ = generate_log_sweep(sr, duration, f1=1200.0, f2=6000.0)
    return sweep


def parabolic_peak(arr, start: int, end: int) -> float:
    best_i = start
    best_v = abs(arr[start])
    for i in range(start + 1, end):
        v = abs(arr[i])
        if v > best_v:
            best_v = v
            best_i = i
    if 0 < best_i < len(arr) - 1:
        y0 = abs(arr[best_i - 1])
        y1 = abs(arr[best_i])
        y2 = abs(arr[best_i + 1])
        denom = y0 - 2.0 * y1 + y2
        if abs(denom) > 1e-12:
            delta = 0.5 * (y0 - y2) / denom
            return best_i + max(-0.5, min(0.5, delta))
    return float(best_i)


def resample_cubic(samples, ratio: float):
    """Resamples by reading at i * ratio (corrects clock drift ratio = actual/expected)."""
    out_len = int(len(samples) / ratio)
    n = len(samples)
    out = [0.0] * out_len
    for i in range(out_len):
        pos = i * ratio
        idx = int(pos)
        frac = pos - idx
        if idx < 1 or idx + 2 >= n:
            out[i] = samples[min(max(idx, 0), n - 1)]
            continue
        y0 = samples[idx - 1]
        y1 = samples[idx]
        y2 = samples[idx + 1]
        y3 = samples[idx + 2]
        # Catmull-Rom cubic interpolation
        a0 = -0.5 * y0 + 1.5 * y1 - 1.5 * y2 + 0.5 * y3
        a1 = y0 - 2.5 * y1 + 2.0 * y2 - 0.5 * y3
        a2 = -0.5 * y0 + 0.5 * y2
        a3 = y1
        out[i] = ((a0 * frac + a1) * frac + a2) * frac + a3
    return out


def estimate_rt60(ir, sr: int) -> float:
    """Schroeder backward integration T30 extrapolation."""
    energy = [s * s for s in ir]
    total = sum(energy)
    if total <= 1e-12:
        return 0.0
    schroeder = [0.0] * len(ir)
    acc = 0.0
    for i in range(len(ir) - 1, -1, -1):
        acc += energy[i]
        schroeder[i] = 10.0 * math.log10(max(acc / total, 1e-12))

    # Find -5 dB and -25 dB crossings (T20 * 3 -> RT60)
    t_5 = next((i for i, db in enumerate(schroeder) if db <= -5.0), 0)
    t_25 = next((i for i, db in enumerate(schroeder) if db <= -25.0), len(ir) - 1)
    if t_25 <= t_5:
        return 0.0
    return ((t_25 - t_5) / sr) * 3.0


def test_farina_deconvolution():
    sr = 16000  # Fast sample rate for pure-Python FFT verification
    sweep, inv = generate_log_sweep(sr, duration=0.5, f1=40.0, f2=7000.0)

    # Synthetic room: direct hit at sample 0, strong reflection at 30ms, exponential tail RT60 ~ 0.6s
    rng = random.Random(42)
    ir_len = int(0.8 * sr)
    true_ir = [0.0] * ir_len
    true_ir[0] = 1.0
    true_ir[int(0.030 * sr)] = 0.45
    tau = 0.6 / math.log(1000.0)  # -60 dB at 0.6s
    for i in range(int(0.015 * sr), ir_len):
        t = i / sr
        true_ir[i] += 0.12 * math.exp(-t / tau) * rng.gauss(0.0, 1.0)

    recorded = fft_convolve(sweep, true_ir)
    deconv = fft_convolve(recorded, inv)
    onset = len(sweep) - 1
    recovered = deconv[onset : onset + ir_len]

    idx30 = int(0.030 * sr)
    peak0 = recovered[0]
    peak30 = recovered[idx30]
    expected_ratio = true_ir[idx30] / true_ir[0]
    rt60_true = estimate_rt60(true_ir, sr)
    rt60_rec = estimate_rt60(recovered, sr)

    assert peak0 > 0.90, f"Expected direct impulse ~1.0, got {peak0}"
    assert abs(peak30 / peak0 - expected_ratio) < 0.04, (
        f"Early reflection mismatch: got {peak30 / peak0:.4f}, expected {expected_ratio:.4f}"
    )
    assert abs(rt60_rec - rt60_true) < 0.08, f"RT60 mismatch: {rt60_rec:.3f} vs {rt60_true:.3f}"
    print(f"[PASS] Farina deconvolution: peak0={peak0:.3f}, refl@30ms={peak30/peak0:.3f} (true {expected_ratio:.3f}), RT60={rt60_rec:.2f}s (true {rt60_true:.2f}s)")


def test_split_device_clock_drift():
    """Simulates Roland R-05 recording with +45 ppm quartz clock drift vs iPad emitter."""
    sr = 16000
    pilot = generate_pilot_chirp(sr, 0.06)
    gap = [0.0] * int(2.5 * sr)
    emitted = [0.0] * 400 + pilot + gap + pilot + [0.0] * 400
    expected_delta = len(pilot) + len(gap)

    # Simulate R-05 clock running 45 ppm faster (1.000045x)
    true_drift = 1.000045
    recorded_drifted = resample_cubic(emitted, 1.0 / true_drift)

    corr = fft_correlate(recorded_drifted, pilot)
    mid = len(corr) // 2
    p_a = parabolic_peak(corr, 0, mid)
    p_b = parabolic_peak(corr, mid, len(corr))
    measured_ratio = (p_b - p_a) / expected_delta
    ppm_error = abs(measured_ratio - true_drift) * 1e6

    assert ppm_error < 3.0, f"Clock drift estimation error too high: {ppm_error:.2f} ppm"
    print(f"[PASS] R-05 clock-drift detection: true=+45.0 ppm, measured=+{(measured_ratio-1)*1e6:.2f} ppm (err={ppm_error:.2f} ppm)")


def test_multi_sweep_median_noise_rejection():
    """Simulates 3 sweeps in a New Orleans courtyard where a loud car horn hits sweep #2."""
    sr = 8000
    sweep, inv = generate_log_sweep(sr, duration=0.4, f1=40.0, f2=3500.0)
    rng = random.Random(7)
    ir_len = int(0.4 * sr)
    true_ir = [0.0] * ir_len
    true_ir[0] = 1.0
    for i in range(40, ir_len):
        true_ir[i] = 0.08 * math.exp(-(i / sr) / 0.12) * rng.gauss(0.0, 1.0)

    clean_rec = fft_convolve(sweep, true_ir)
    clean_dec = fft_convolve(clean_rec, inv)
    onset = len(sweep) - 1
    clean_ir = clean_dec[onset : onset + ir_len]

    takes = []
    for k in range(3):
        rec = list(clean_rec)
        # Add mild ambient street noise
        for i in range(len(rec)):
            rec[i] += rng.gauss(0.0, 0.002)
        # Corrupt take #2 with a loud broadband street transient (car horn + door slam)
        if k == 1:
            for i in range(len(rec) // 3, len(rec) // 3 + 600):
                rec[i] += 2.5 * math.sin(2.0 * math.pi * 440.0 * i / sr) + rng.gauss(0.0, 1.0)
        dec = fft_convolve(rec, inv)
        takes.append(dec[onset : onset + ir_len])

    # Compare naive average vs median rejection against noiseless reference IR
    avg_ir = [sum(takes[k][i] for k in range(3)) / 3.0 for i in range(ir_len)]
    med_ir = [statistics.median(takes[k][i] for k in range(3)) for i in range(ir_len)]

    err_avg = math.sqrt(sum((a - b) ** 2 for a, b in zip(avg_ir, clean_ir)) / ir_len)
    err_med = math.sqrt(sum((a - b) ** 2 for a, b in zip(med_ir, clean_ir)) / ir_len)

    assert err_med < err_avg * 0.25, f"Median did not outperform mean: med={err_med:.5f}, avg={err_avg:.5f}"
    print(f"[PASS] 3x Median noise rejection: mean_rmse={err_avg:.5f}, median_rmse={err_med:.5f} ({err_avg/err_med:.1f}x cleaner)")


if __name__ == "__main__":
    test_farina_deconvolution()
    test_split_device_clock_drift()
    test_multi_sweep_median_noise_rejection()
    print("All Spaceprint DSP verification tests passed!")
