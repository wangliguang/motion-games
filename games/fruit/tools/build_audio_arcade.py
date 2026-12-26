#!/usr/bin/env python3
"""Build the offline arcade punch sound bank for JoyFruit.

Design goals: crisp blade transient + juicy low-end thump + wide stereo sweep,
combo-sensitive ascending variants, and a master loudness target that stays
punchy without clipping when several sounds overlap.

Output: 44100 Hz / 16-bit / stereo WAV in a new temporary directory. Slice files are only the base layer.
Run: python3 tools/build_audio_arcade.py
"""
import math
import os
import tempfile
import wave
import numpy as np

SR = 44100
OUT = tempfile.mkdtemp(prefix="JoyFruit-SFX-")
rng = np.random.default_rng(20261223)


def n_of(dur: float) -> int:
    return max(1, int(SR * dur))


def fft_filter(x: np.ndarray, low: float = 0.0, high: float = 0.0, slope: float = 0.18) -> np.ndarray:
    """Smooth zero-phase band filter via FFT (fast, no scipy dependency)."""
    n = len(x)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    resp = np.ones_like(freqs)
    if low > 0:
        resp *= np.clip((freqs - low * (1.0 - slope)) / max(low * slope, 1.0), 0.0, 1.0)
    if high > 0:
        resp *= np.clip((high * (1.0 + slope) - freqs) / max(high * slope, 1.0), 0.0, 1.0)
    return np.fft.irfft(np.fft.rfft(x) * resp, n=n)


def add(buf: np.ndarray, seg: np.ndarray, start: float = 0.0, gain: float = 1.0) -> None:
    s = int(start * SR)
    if s >= len(buf):
        return
    e = min(len(buf), s + len(seg))
    buf[s:e] += seg[: e - s] * gain


def env(n: int, attack: float = 0.002, decay: float = 20.0, release: float = 0.02) -> np.ndarray:
    t = np.arange(n) / SR
    dur = n / SR
    a = np.clip(t / max(attack, 1e-5), 0.0, 1.0)
    r = np.clip((dur - t) / max(release, 1e-5), 0.0, 1.0)
    return a * np.exp(-t * decay) * r


def sweep_tone(f0: float, f1: float, dur: float, decay: float = 10.0, harmonics=(1.0,)) -> np.ndarray:
    n = n_of(dur)
    t = np.arange(n) / SR
    u = t / dur
    f = f0 * (f1 / f0) ** u
    phase = 2 * np.pi * np.cumsum(f) / SR
    out = np.zeros(n)
    for k, amp in enumerate(harmonics, start=1):
        out += amp * np.sin(phase * k)
    return out * env(n, 0.0015, decay, min(0.03, dur * 0.3))


def noise(n: int) -> np.ndarray:
    return rng.normal(0.0, 1.0, n)


def click(fc: float, dur: float, decay: float = 70.0) -> np.ndarray:
    x = noise(n_of(dur))
    return fft_filter(x, low=fc * 0.6, high=fc * 1.6) * env(len(x), 0.0005, decay, 0.005)


def stereo(mono: np.ndarray, pan: float = 0.0, width_ms: float = 0.0) -> np.ndarray:
    """Equal-power pan; optional Haas widening for arena feel."""
    angle = (np.clip(pan, -1.0, 1.0) + 1.0) * math.pi * 0.25
    left = mono * math.cos(angle)
    right = mono * math.sin(angle)
    if width_ms > 0:
        d = int(SR * width_ms / 1000)
        if d < len(mono):
            right[d:] += mono[:-d] * 0.16
            left[: len(mono) - d] += mono[d:] * 0.10
    return np.stack([left, right], axis=1)


def stereo_sweep(mono: np.ndarray, pan0: float, pan1: float) -> np.ndarray:
    u = np.linspace(0.0, 1.0, len(mono))
    pan = pan0 + (pan1 - pan0) * u
    angle = (pan + 1.0) * math.pi * 0.25
    return np.stack([mono * np.cos(angle), mono * np.sin(angle)], axis=1)


def slapback(x: np.ndarray, taps=((26, 0.22), (58, 0.13), (96, 0.07))) -> np.ndarray:
    out = x.copy()
    for ms, g in taps:
        d = int(SR * ms / 1000)
        if d < len(x):
            out[d:] += x[:-d] * g
    return out


def saturate(x: np.ndarray, drive: float = 1.25) -> np.ndarray:
    return np.tanh(x * drive) / math.tanh(drive)


def finish(x: np.ndarray, peak: float = 0.94, drive: float = 1.15) -> np.ndarray:
    """Soft-saturate then peak-normalize, trimming trailing silence."""
    x = saturate(x, drive)
    m = np.max(np.abs(x))
    if m > 1e-6:
        x = x * (peak / m)
    idx = np.where(np.abs(x).max(axis=1) > 0.004)[0]
    if len(idx):
        x = x[: min(len(x), idx[-1] + int(SR * 0.03))]
    fade = min(len(x), int(SR * 0.008))
    if fade > 1:
        x[:fade] *= np.linspace(0.0, 1.0, fade)[:, None]
        x[-fade:] *= np.linspace(1.0, 0.0, fade)[:, None]
    return x


def save(name: str, x: np.ndarray) -> None:
    pcm = (np.clip(x, -0.99, 0.99) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{name:16s} {len(x)/SR:.2f}s  peak={np.max(np.abs(x)):.2f}  rms={np.sqrt(np.mean(x**2)):.3f}")


# ---------------------------------------------------------------------------
# whoosh: short, sharp blade air with a left-to-right stereo sweep
# ---------------------------------------------------------------------------
def make_whoosh() -> np.ndarray:
    n = n_of(0.20)
    t = np.arange(n) / SR
    raw = noise(n)
    air = fft_filter(raw, low=650.0, high=6800.0)
    swirl = air * (0.55 + 0.45 * np.sin(2 * np.pi * (700 + 2600 * t / 0.20) * t))
    body = fft_filter(raw, low=180.0, high=900.0) * 0.28
    env_shape = np.sin(np.pi * np.clip(t / 0.17, 0.0, 1.0)) ** 1.4 * np.exp(-t * 6.0)
    mono = (swirl * 0.85 + body) * env_shape
    return finish(stereo_sweep(mono, -0.65, 0.65), 0.78, 1.1)


# ---------------------------------------------------------------------------
# slice: crisp cut + wet pop + juice spray; 4 variants to avoid ear fatigue
# ---------------------------------------------------------------------------
def make_slice(idx: int) -> np.ndarray:
    dur = 0.34 + idx * 0.012
    n = n_of(dur)
    buf = np.zeros(n)
    pitch = 1.0 + (idx - 1.5) * 0.055

    # A: razor transient at t=0
    razor = fft_filter(noise(n_of(0.10)), low=2200 * pitch, high=11000)
    add(buf, razor * env(len(razor), 0.0004, 46.0, 0.008), 0.0, 0.85)
    add(buf, click(3400 * pitch, 0.035, 95.0), 0.004, 0.55)

    # B: skin rupture (crunchy mid burst)
    crunch = fft_filter(noise(n_of(0.11)), low=900 * pitch, high=3800 * pitch)
    add(buf, crunch * env(len(crunch), 0.0008, 32.0, 0.01), 0.012, 0.62)

    # C: juicy sub pop (the "thump" that gives satisfaction)
    pop = sweep_tone(190 * pitch, 58 * pitch, 0.20, decay=17.0, harmonics=(1.0, 0.32))
    add(buf, pop, 0.016, 0.90)
    wet = fft_filter(noise(n_of(0.18)), low=240.0, high=1150.0)
    add(buf, wet * env(len(wet), 0.003, 18.0, 0.02), 0.018, 0.45)

    # D: juice droplets sprayed across the stereo field
    for _ in range(7):
        at = rng.uniform(0.035, 0.20)
        fc = rng.uniform(1200.0, 4200.0)
        drop = fft_filter(noise(n_of(0.045)), low=fc * 0.75, high=fc * 1.35)
        add(buf, drop * env(len(drop), 0.001, 85.0, 0.006), at, rng.uniform(0.10, 0.24))

    # E: bright sparkle tail
    add(buf, sweep_tone(880 * pitch, 1320 * pitch, 0.14, decay=20.0) * 0.10, 0.04, 1.0)

    st = stereo_sweep(buf, -0.35 if idx % 2 == 0 else 0.35, 0.35 if idx % 2 == 0 else -0.35)
    return finish(slapback(st, ((19, 0.16), (43, 0.08))), 0.94, 1.25)


# ---------------------------------------------------------------------------
# combo: ascending arcade brass + bell + drum, 6 pitch steps
# ---------------------------------------------------------------------------
def make_combo(level: int) -> np.ndarray:
    n = n_of(0.62)
    buf = np.zeros((n, 2))
    scale = [523.25, 587.33, 659.25, 783.99, 880.00, 1046.50]
    root = scale[min(level, len(scale) - 1)]
    chord = [(1.0, 0.0, 0.0), (1.25, 0.045, 0.06), (1.5, 0.09, -0.05)]

    # Brass stab with detuned harmonics
    for mult, start, pan in chord:
        f = root * mult
        dur = 0.42
        m = n_of(dur)
        t = np.arange(m) / SR
        tone = (
            np.sin(2 * np.pi * f * t)
            + 0.45 * np.sin(2 * np.pi * f * 1.003 * t)
            + 0.30 * np.sin(2 * np.pi * f * 2 * t)
            + 0.14 * np.sin(2 * np.pi * f * 3 * t)
        )
        tone *= env(m, 0.003, 6.5, 0.05)
        st = stereo(tone, pan, width_ms=7)
        s = int(start * SR)
        e = min(n, s + m)
        buf[s:e] += st[: e - s] * 0.26

    # Bell sparkle an octave up
    bell = (
        np.sin(2 * np.pi * root * 2 * np.arange(n) / SR) * 0.6
        + np.sin(2 * np.pi * root * 3 * np.arange(n) / SR) * 0.25
    ) * env(n, 0.002, 7.0, 0.06)
    buf += stereo(bell, 0.15) * 0.16

    # Kick punch
    kick = sweep_tone(135.0, 48.0, 0.18, decay=18.0)
    buf[: len(kick)] += stereo(kick, 0.0) * 0.55
    buf[: n_of(0.03)] += stereo(click(6000.0, 0.03, 100.0), 0.0) * 0.25
    return finish(slapback(buf, ((24, 0.18), (52, 0.10))), 0.93, 1.18)


# ---------------------------------------------------------------------------
# bomb: reverse-suck riser + sub drop + wide blast + debris
# ---------------------------------------------------------------------------
def make_bomb() -> np.ndarray:
    n = n_of(1.05)
    left = np.zeros(n)
    right = np.zeros(n)

    # Pre-impact riser (0.08s) for a split-second "oh no"
    riser_n = n_of(0.08)
    t = np.arange(riser_n) / SR
    riser = fft_filter(noise(riser_n), low=400.0, high=5200.0) * (t / 0.08) ** 2
    add(left, riser, 0.0, 0.30)
    add(right, riser, 0.0, 0.30)

    blast_n = n_of(0.95)
    tb = np.arange(blast_n) / SR
    # Sub drop
    sub = sweep_tone(150.0, 27.0, 0.85, decay=3.4, harmonics=(1.0, 0.28))
    add(left, sub, 0.08, 0.95)
    add(right, sub, 0.08, 0.95)
    # Wide noisy explosion
    nl = noise(blast_n)
    nr = noise(blast_n)
    crack_l = fft_filter(nl, low=120.0, high=5200.0) * env(blast_n, 0.001, 7.5, 0.05)
    crack_r = fft_filter(nr, low=120.0, high=5200.0) * env(blast_n, 0.001, 7.5, 0.05)
    add(left, crack_l, 0.08, 0.70)
    add(right, crack_r, 0.08, 0.70)
    # Rolling low rumble
    rumble_l = fft_filter(nl, low=35.0, high=260.0) * env(blast_n, 0.005, 2.2, 0.10)
    rumble_r = fft_filter(nr, low=35.0, high=260.0) * env(blast_n, 0.005, 2.2, 0.10)
    add(left, rumble_l, 0.08, 0.80)
    add(right, rumble_r, 0.08, 0.80)
    # Metallic shrapnel
    for _ in range(9):
        at = rng.uniform(0.09, 0.42)
        fc = rng.uniform(2400.0, 8000.0)
        sh = click(fc, 0.05, 65.0)
        pan = rng.uniform(-0.9, 0.9)
        st = stereo(sh, pan)
        s = int(at * SR)
        e = min(n, s + len(st))
        left[s:e] += st[: e - s, 0] * 0.16
        right[s:e] += st[: e - s, 1] * 0.16

    return finish(slapback(np.stack([left, right], axis=1), ((38, 0.18), (79, 0.09))), 0.96, 1.35)


def make_start() -> np.ndarray:
    n = n_of(0.70)
    buf = np.zeros((n, 2))
    kick = sweep_tone(130.0, 50.0, 0.22, decay=14.0)
    buf[: len(kick)] += stereo(kick, 0.0) * 0.75
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.50]):
        m = n_of(0.34)
        t = np.arange(m) / SR
        s = int((0.02 + i * 0.085) * SR)
        tone = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2 * t)) * env(m, 0.002, 7.0, 0.04)
        st = stereo(tone, -0.2 + i * 0.13)
        e = min(n, s + m)
        buf[s:e] += st[: e - s] * 0.34
    buf[: n_of(0.04)] += stereo(click(5000.0, 0.04, 90.0), 0.0) * 0.30
    return finish(slapback(buf, ((30, 0.16), (65, 0.09))), 0.93, 1.20)


def make_freeze() -> np.ndarray:
    n = n_of(0.80)
    buf = np.zeros((n, 2))
    for i, f in enumerate([1567.98, 2093.00, 2637.02, 3135.96, 4186.01]):
        m = n_of(0.45)
        t = np.arange(m) / SR
        tone = (np.sin(2 * np.pi * f * t) + 0.22 * np.sin(2 * np.pi * f * 2.01 * t)) * env(m, 0.001, 8.0, 0.05)
        st = stereo(tone, -0.55 + i * 0.27)
        s = int((i * 0.065) * SR)
        e = min(n, s + m)
        buf[s:e] += st[: e - s] * 0.24
    shatter = fft_filter(noise(n_of(0.25)), low=3200.0, high=12000.0)
    add(buf, stereo(shatter * env(len(shatter), 0.001, 16.0, 0.02), 0.0), 0.02, 0.35)
    thump = sweep_tone(160.0, 60.0, 0.16, decay=18.0)
    buf[: len(thump)] += stereo(thump, 0.0) * 0.35
    return finish(slapback(buf, ((37, 0.20), (82, 0.11))), 0.90, 1.15)


def make_double() -> np.ndarray:
    n = n_of(0.72)
    buf = np.zeros((n, 2))
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.50, 1318.51]):
        m = n_of(0.36)
        t = np.arange(m) / SR
        tone = (np.sin(2 * np.pi * f * t) + 0.28 * np.sin(2 * np.pi * f * 2 * t)) * env(m, 0.001, 8.5, 0.04)
        s = int((i * 0.055) * SR)
        e = min(n, s + m)
        buf[s:e] += stereo(tone, -0.45 + i * 0.22)[: e - s] * 0.30
    kick = sweep_tone(140.0, 52.0, 0.18, decay=16.0)
    buf[: len(kick)] += stereo(kick, 0.0) * 0.50
    return finish(slapback(buf, ((26, 0.18), (55, 0.10))), 0.93, 1.20)


def make_frenzy() -> np.ndarray:
    n = n_of(0.90)
    buf = np.zeros((n, 2))
    # Accelerating tribal drums
    for i in range(9):
        at = (i * 0.072) ** 0.88 * 0.95
        m = n_of(0.14)
        drum = sweep_tone(150 + i * 9, 58 + i * 3, 0.13, decay=22.0)
        add(buf, stereo(drum, -0.30 if i % 2 else 0.30), at, 0.40 + i * 0.025)
    # Rising synth alarm
    nn = n_of(0.75)
    t = np.arange(nn) / SR
    f = 380 + 1250 * (t / 0.75)
    alarm = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / 0.75) ** 0.7
    add(buf, stereo(alarm, 0.0, width_ms=9), 0.06, 0.24)
    # Final power chord
    for f in [523.25, 659.25, 783.99]:
        m = n_of(0.35)
        tt = np.arange(m) / SR
        tone = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt)) * env(m, 0.002, 6.5, 0.04)
        add(buf, stereo(tone, 0.0, width_ms=6), 0.48, 0.28)
    return finish(slapback(buf, ((28, 0.16), (60, 0.08))), 0.94, 1.25)


def make_gameover() -> np.ndarray:
    n = n_of(1.15)
    buf = np.zeros((n, 2))
    for i, f in enumerate([392.00, 329.63, 261.63, 196.00]):
        m = n_of(0.42)
        t = np.arange(m) / SR
        tone = (np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * f * 2 * t) + 0.15 * np.sin(2 * np.pi * f * 3 * t))
        tone *= env(m, 0.003, 5.0, 0.06)
        add(buf, stereo(tone, -0.25 + i * 0.16), i * 0.19, 0.30)
    kick = sweep_tone(105.0, 42.0, 0.45, decay=5.0)
    buf[: len(kick)] += stereo(kick, 0.0) * 0.50
    return finish(slapback(buf, ((55, 0.20), (115, 0.11))), 0.90, 1.15)


def main() -> None:
    save("whoosh", make_whoosh())
    for i in range(1, 5):
        s = make_slice(i)
        save(f"slice_{i}", s)
    for lvl in range(1, 7):
        c = make_combo(lvl)
        save(f"combo_{lvl}", c)
    save("bomb", make_bomb())
    save("start", make_start())
    save("freeze", make_freeze())
    save("double", make_double())
    save("frenzy", make_frenzy())
    save("gameover", make_gameover())
    print(OUT)
    print("arcade sound bank built:", len([f for f in os.listdir(OUT) if f.endswith(".wav")]), "wav files")


if __name__ == "__main__":
    main()
