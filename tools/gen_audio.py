#!/usr/bin/env python3
"""
JETDELVE audio generator.

Synthesizes every sound effect and music track for the game as chiptune-style
WAV files (22050 Hz, 16-bit, mono) using only the Python standard library.
Output is fully deterministic (all randomness comes from seeded generators).

Usage (from the project root):
    python tools/gen_audio.py

Writes to assets/audio/ (relative to the project root, i.e. the parent of tools/).
"""

import array
import math
import os
import random
import sys
import wave

SR = 22050
TWO_PI = 2.0 * math.pi
SFX_PEAK_DB = -3.0
MUSIC_PEAK_DB = -6.0

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "audio")


# ---------------------------------------------------------------------------
# Basic helpers
# ---------------------------------------------------------------------------

def ns(t):
    """Seconds -> sample count."""
    return int(round(t * SR))


def db_to_lin(db):
    return 10.0 ** (db / 20.0)


def osc(dur, f0=440.0, f1=None, wave="square", duty=0.5, curve="exp", fn=None,
        vib_rate=0.0, vib_depth=0.0, vib_delay=0.0, n=None, duty_end=None):
    """Phase-accumulating oscillator with optional pitch sweep / vibrato.

    wave: 'square' (pulse, DC-compensated), 'tri' (NES-style 4-bit), 'saw', 'sine'.
    fn: optional fn(t_seconds) -> frequency, overrides f0/f1 sweep.
    """
    if n is None:
        n = ns(dur)
    if f1 is None:
        f1 = f0
    out = [0.0] * n
    ph = 0.0
    inv = 1.0 / max(1, n - 1)
    ratio = (f1 / f0) if f0 > 0 else 1.0
    for i in range(n):
        u = i * inv
        t = i / SR
        if fn is not None:
            f = fn(t)
        elif f1 == f0:
            f = f0
        elif curve == "exp":
            f = f0 * ratio ** u
        else:
            f = f0 + (f1 - f0) * u
        if vib_depth and t >= vib_delay:
            f *= 1.0 + vib_depth * math.sin(TWO_PI * vib_rate * (t - vib_delay))
        ph += f / SR
        ph -= math.floor(ph)
        if wave == "square":
            d = duty if duty_end is None else duty + (duty_end - duty) * u
            v = (1.0 if ph < d else -1.0) - (2.0 * d - 1.0)
        elif wave == "tri":
            p = ph + 0.25
            p -= math.floor(p)
            v = 4.0 * abs(p - 0.5) - 1.0
            v = round((v + 1.0) * 7.5) / 7.5 - 1.0  # 16-level stepped triangle
        elif wave == "saw":
            v = 2.0 * ph - 1.0
        else:
            v = math.sin(TWO_PI * ph)
        out[i] = v
    return out


def noise(dur, rate0=SR, rate1=None, seed=0, n=None, curve="exp"):
    """Sample-and-hold noise. rate = how many new random values per second
    (SR = white noise; lower = 'pitched' NES-like noise)."""
    if n is None:
        n = ns(dur)
    if rate1 is None:
        rate1 = rate0
    rng = random.Random(seed)
    out = [0.0] * n
    acc = 1.0
    val = 0.0
    inv = 1.0 / max(1, n - 1)
    ratio = rate1 / rate0
    for i in range(n):
        u = i * inv
        rate = rate0 * ratio ** u if curve == "exp" else rate0 + (rate1 - rate0) * u
        acc += rate / SR
        if acc >= 1.0:
            acc -= math.floor(acc)
            val = rng.uniform(-1.0, 1.0)
        out[i] = val
    return out


def env(n, fn):
    """Build an envelope of n samples from fn(t_seconds, u_0_to_1)."""
    inv = 1.0 / max(1, n - 1)
    return [fn(i / SR, i * inv) for i in range(n)]


def mul(a, b):
    return [x * y for x, y in zip(a, b)]


def scale(a, g):
    return [x * g for x in a]


def shape(sig, fn):
    """Multiply a signal by an envelope function fn(t, u)."""
    return mul(sig, env(len(sig), fn))


def mix(*parts):
    """parts: (signal, gain, offset_seconds) tuples."""
    total = 0
    for sig, _g, off in parts:
        total = max(total, ns(off) + len(sig))
    out = [0.0] * total
    for sig, g, off in parts:
        o = ns(off)
        for i, v in enumerate(sig):
            out[o + i] += v * g
    return out


def concat(*sigs):
    out = []
    for s in sigs:
        out.extend(s)
    return out


def lowpass(x, fc, y=0.0):
    """One-pole low-pass. fc may be a number or fn(u_0_to_1) -> Hz."""
    n = len(x)
    out = [0.0] * n
    if callable(fc):
        inv = 1.0 / max(1, n - 1)
        for i in range(n):
            a = 1.0 - math.exp(-TWO_PI * max(10.0, fc(i * inv)) / SR)
            y += a * (x[i] - y)
            out[i] = y
    else:
        a = 1.0 - math.exp(-TWO_PI * fc / SR)
        for i in range(n):
            y += a * (x[i] - y)
            out[i] = y
    return out


def highpass(x, fc):
    lp = lowpass(x, fc)
    return [a - b for a, b in zip(x, lp)]


def lowpass_circ(x, fc):
    """Low-pass that treats the buffer as circular (for seamless loops):
    warm the filter up on one pass, then filter again from the end state."""
    warm = lowpass(x, fc)
    return lowpass(x, fc, y=warm[-1])


def highpass_circ(x, fc):
    lp = lowpass_circ(x, fc)
    return [a - b for a, b in zip(x, lp)]


def crush(x, hold=2, bits=6):
    """Sample-rate + bit-depth reduction for crunch."""
    levels = float(2 ** (bits - 1))
    out = [0.0] * len(x)
    v = 0.0
    for i in range(len(x)):
        if i % hold == 0:
            v = round(x[i] * levels) / levels
        out[i] = v
    return out


def fade(x, fin=0.002, fout=0.008):
    x = list(x)
    n = len(x)
    a = min(ns(fin), n // 2)
    b = min(ns(fout), n // 2)
    for i in range(a):
        x[i] *= i / a
    for i in range(b):
        x[n - 1 - i] *= i / b
    return x


def normalize(x, peak_db):
    peak = max((abs(v) for v in x), default=0.0)
    if peak <= 0:
        return list(x)
    g = db_to_lin(peak_db) / peak
    return [v * g for v in x]


def write_wav(name, x):
    path = os.path.join(OUT_DIR, name)
    data = array.array("h", (int(round(max(-1.0, min(1.0, v)) * 32767)) for v in x))
    if sys.byteorder == "big":
        data.byteswap()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    return path


def exp_dec(tau, attack=0.0):
    """Envelope fn: optional linear attack then exponential decay."""
    def f(t, _u):
        if attack > 0 and t < attack:
            return t / attack
        return math.exp(-(t - attack) / tau)
    return f


# ---------------------------------------------------------------------------
# Notes
# ---------------------------------------------------------------------------

NOTE_BASE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    """'C4' -> 60, 'F#5', 'Eb3', 'Bb2' ..."""
    letter = name[0]
    i = 1
    acc = 0
    while i < len(name) and name[i] in "#b":
        acc += 1 if name[i] == "#" else -1
        i += 1
    octave = int(name[i:])
    return 12 * (octave + 1) + NOTE_BASE[letter] + acc


def mfreq(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def nf(name):
    return mfreq(midi(name))


def pluck(freq, dur, wave="square", duty=0.5, tau=0.15, attack=0.003, **kw):
    return shape(osc(dur, freq, wave=wave, duty=duty, **kw), exp_dec(tau, attack))


# ---------------------------------------------------------------------------
# Sound effects
# ---------------------------------------------------------------------------

def sfx_shoot():
    a = shape(osc(0.13, 1400, 260, "square", duty=0.25), exp_dec(0.045))
    b = shape(noise(0.03, seed=11), lambda t, u: 1.0 - u)
    return mix((a, 1.0, 0), (b, 0.25, 0))


def sfx_hit():
    a = shape(osc(0.06, 320, 120, "square"), exp_dec(0.015))
    b = shape(lowpass(noise(0.06, seed=12), 3000), exp_dec(0.012))
    return mix((a, 0.6, 0), (b, 0.9, 0))


def sfx_enemy_die():
    pop = shape(osc(0.08, 1000, 180, "square"), exp_dec(0.025))
    sq = noise(0.28, 9000, 2000, seed=13)
    sq = lowpass(sq, lambda u: 2500 * (0.1 ** u))
    sq = shape(sq, exp_dec(0.08, attack=0.01))
    body = shape(osc(0.2, 220, 60, "tri"), exp_dec(0.06))
    return mix((pop, 0.5, 0), (sq, 1.2, 0.01), (body, 0.6, 0))


def sfx_xp():
    a = osc(0.035, nf("G6"), wave="square", duty=0.125)
    b = shape(osc(0.05, nf("C7"), wave="square", duty=0.125), exp_dec(0.02))
    return concat(a, b)


def sfx_coin():
    a = osc(0.075, nf("B5"), wave="square")
    b = shape(osc(0.4, nf("E6"), wave="square"), exp_dec(0.12))
    return concat(a, b)


def sfx_level_up():
    notes = ["C5", "E5", "G5", "C6", "E6"]
    parts = []
    step = 0.075
    for i, nm in enumerate(notes):
        parts.append((pluck(nf(nm), 0.25, duty=0.25, tau=0.08), 0.6, i * step))
        parts.append((pluck(nf(nm) / 2, 0.25, wave="tri", tau=0.08), 0.4, i * step))
    last = len(notes) * step
    parts.append((pluck(nf("G6"), 0.42, duty=0.25, tau=0.16, vib_rate=10, vib_depth=0.01), 0.7, last))
    parts.append((pluck(nf("C6"), 0.42, duty=0.5, tau=0.16), 0.3, last))
    return mix(*parts)


def sfx_hurt():
    a = osc(0.32, 600, 70, "square")
    b = noise(0.32, 6000, 800, seed=14)
    m = mix((a, 0.6, 0), (b, 0.5, 0))
    m = shape(m, exp_dec(0.1, attack=0.004))
    return crush(m, hold=3, bits=5)


def sfx_explosion():
    nz = noise(0.6, 11025, 600, seed=15)
    nz = lowpass(nz, lambda u: 6000 * (400 / 6000) ** u)
    nz = shape(nz, lambda t, u: (min(1.0, t / 0.005)) * math.exp(-t / 0.18) * (1.0 - u))
    thump = shape(osc(0.4, 90, 30, "tri"), exp_dec(0.15))
    return mix((nz, 1.6, 0), (thump, 0.7, 0))


def sfx_dig():
    a = shape(highpass(noise(0.09, seed=16), 1500), exp_dec(0.02))
    tick = shape(osc(0.03, 1100, 500, "square", duty=0.25), exp_dec(0.008))
    grit = shape(lowpass(noise(0.09, 4000, seed=17), 2500), exp_dec(0.03))
    return mix((a, 0.8, 0), (tick, 0.35, 0), (grit, 0.7, 0))


def sfx_block_break():
    rng = random.Random(18)
    parts = []
    crack = shape(osc(0.05, 400, 120, "square"), exp_dec(0.015))
    parts.append((crack, 0.4, 0))
    times = [0.0, 0.03, 0.07, 0.11, 0.16, 0.22, 0.29]
    for k, t0 in enumerate(times):
        t0 += rng.uniform(0, 0.01)
        g = noise(0.06, 5000, 2000, seed=100 + k)
        g = lowpass(g, rng.uniform(1200, 3500))
        g = shape(g, exp_dec(0.02))
        parts.append((g, 1.3 * (1.0 - k / (len(times) + 1)), t0))
    return mix(*parts)


def sfx_place():
    a = shape(osc(0.12, 260, 90, "tri"), exp_dec(0.03))
    b = shape(lowpass(noise(0.12, seed=19), 1200), exp_dec(0.01))
    return mix((a, 0.8, 0), (b, 1.0, 0))


def sfx_jetpack():
    """Exactly loopable filtered noise hiss (0.5 s, steady level)."""
    n = ns(0.5)
    rng = random.Random(20)
    white = [rng.uniform(-1, 1) for _ in range(n)]
    white2 = [rng.uniform(-1, 1) for _ in range(n)]
    hiss = highpass_circ(lowpass_circ(white, 2600), 250)
    rumble = lowpass_circ(lowpass_circ(white2, 320), 320)
    out = [0.0] * n
    for i in range(n):
        ph = i / n
        # integer cycle counts per loop -> modulation is seamless too
        g = 1.0 + 0.10 * math.sin(TWO_PI * 4 * ph) + 0.05 * math.sin(TWO_PI * 9 * ph)
        out[i] = (hiss[i] * 1.0 + rumble[i] * 2.2) * g
    return out


def sfx_chest():
    parts = []
    sparkle = ["C6", "E6", "G6", "C7", "E7"]
    for i, nm in enumerate(sparkle):
        parts.append((pluck(nf(nm), 0.3, duty=0.125, tau=0.1), 0.45, i * 0.05))
    t0 = 0.3
    for nm, g in (("C5", 0.35), ("E5", 0.3), ("G5", 0.3), ("C6", 0.3)):
        tone = osc(0.75, nf(nm), wave="square", duty=0.5)
        tone = shape(tone, lambda t, u: min(1.0, t / 0.01) * (1.0 - u) ** 1.5
                     * (0.75 + 0.25 * math.sin(TWO_PI * 12 * t)))
        parts.append((tone, g, t0))
    parts.append((shape(osc(0.75, nf("C4"), wave="tri"), lambda t, u: min(1.0, t / 0.01) * (1 - u)), 0.5, t0))
    rng = random.Random(21)
    penta = ["C7", "D7", "E7", "G7", "A7", "C8"]
    for k in range(9):
        t = 0.3 + rng.uniform(0, 0.6)
        parts.append((pluck(nf(rng.choice(penta)), 0.08, duty=0.25, tau=0.025), 0.2, t))
    return mix(*parts)


def sfx_boss_roar():
    dur = 1.2

    def f(t):
        return 95.0 * (1.0 + 0.18 * math.sin(math.pi * t / dur)) * math.exp(-0.6 * t)

    a = lowpass(osc(dur, wave="square", fn=f), 1200)
    b = lowpass(osc(dur, wave="saw", fn=lambda t: f(t) * 1.012), 1500)
    nz = lowpass(noise(dur, 2000, seed=22), 800)
    m = mix((a, 0.7, 0), (b, 0.5, 0), (nz, 0.8, 0))

    def e(t, u):
        att = min(1.0, t / 0.12)
        rel = min(1.0, (dur - t) / 0.35)
        growl = 0.6 + 0.4 * math.sin(TWO_PI * 28 * t)
        return att * rel * growl
    return crush(shape(m, e), hold=2, bits=7)


def sfx_click():
    a = shape(osc(0.035, 1800, wave="square"), exp_dec(0.006))
    b = shape(osc(0.012, 900, wave="square"), exp_dec(0.004))
    return mix((a, 0.7, 0), (b, 0.5, 0))


def sfx_lightning():
    dur = 0.5
    rng = random.Random(23)
    n = ns(dur)
    nz = highpass(noise(dur, seed=24), 1000)
    gate = []
    g = 1.0
    for i in range(n):
        if i % ns(0.008) == 0:
            g = 1.0 if rng.random() < 0.55 else 0.15
        gate.append(g)
    crackle = shape(mul(nz, gate), exp_dec(0.18))
    zap = osc(dur, wave="square", duty=0.25,
              fn=lambda t: 300.0 * (2500.0 / 300.0) ** (1.0 - (t % 0.05) / 0.05))
    zap = shape(zap, exp_dec(0.12))
    return mix((crackle, 1.0, 0), (zap, 0.45, 0))


def sfx_laser():
    dur = 0.4
    a = osc(dur, 1500, 900, "square", duty=0.25, vib_rate=35, vib_depth=0.06)
    b = osc(dur, 750, 450, "saw", vib_rate=35, vib_depth=0.06)
    m = mix((a, 0.6, 0), (b, 0.3, 0))
    return shape(m, lambda t, u: min(1.0, t / 0.01) * min(1.0, (dur - t) / 0.12))


def sfx_pulse():
    a = shape(osc(0.55, 160, 35, "tri"), exp_dec(0.18, attack=0.015))
    s = shape(osc(0.55, 70, 40, "sine"), exp_dec(0.2, attack=0.01))
    nz = lowpass(noise(0.55, seed=25), lambda u: 150 + 2350 * math.sin(math.pi * min(1.0, u * 1.6 + 0.15)) ** 2)
    nz = shape(nz, exp_dec(0.15, attack=0.03))
    return mix((a, 0.8, 0), (s, 0.7, 0), (nz, 1.0, 0))


def sfx_throw():
    nz = noise(0.25, seed=26)
    nz = lowpass(nz, lambda u: 800 + 3500 * math.sin(math.pi * u))
    nz = highpass(nz, 300)
    return shape(nz, lambda t, u: math.sin(math.pi * u) ** 1.5)


def sfx_dash():
    nz = lowpass(noise(0.2, seed=27), lambda u: 500 * 12.0 ** u)
    nz = shape(nz, lambda t, u: (u ** 0.5) * (1.0 - u) ** 1.2 * 2.6)
    sq = shape(osc(0.2, 250, 1000, "square", duty=0.125), lambda t, u: (1.0 - u) ** 2)
    return mix((nz, 1.0, 0), (sq, 0.18, 0))


def render_jingle(voices, step_dur, tail=0.15):
    """voices: list of (sequence 'N:len N:len', wave, duty, gain, tau, vib)."""
    parts = []
    for seq, wv, duty, gain, tau, vib in voices:
        step = 0
        for tok in seq.split():
            nm, ln = tok.split(":")
            ln = int(ln)
            if nm != "R":
                d = ln * step_dur
                sig = osc(d + tail, nf(nm), wave=wv, duty=duty,
                          vib_rate=6.0, vib_depth=vib, vib_delay=0.15)
                gate = d * 0.95

                def e(t, _u, gate=gate, tau=tau):
                    a = min(1.0, t / 0.004)
                    body = math.exp(-t / tau) if tau else 1.0
                    rel = 1.0 if t < gate else max(0.0, 1.0 - (t - gate) / tail)
                    return a * body * rel
                sig = shape(sig, e)
                parts.append((sig, gain, step * step_dur))
            step += ln
    return mix(*parts)


def sfx_victory():
    sd = 0.1
    lead = "G4:1 C5:1 E5:1 G5:3 E5:1 G5:3 Ab5:2 Bb5:2 C6:10"
    harm = "E4:1 G4:1 C5:1 E5:3 C5:1 E5:3 Eb5:2 F5:2 G5:10"
    bass = "C3:6 C3:4 Ab2:2 Bb2:2 C3:10"
    return render_jingle([
        (lead, "square", 0.25, 0.5, 0.9, 0.012),
        (harm, "square", 0.5, 0.25, 0.9, 0.0),
        (bass, "tri", 0.5, 0.6, 0.0, 0.0),
    ], sd, tail=0.1)


def sfx_game_over():
    sd = 0.125
    lead = "E5:2 D5:2 C5:2 B4:2 A4:2 G#4:2 A4:4"
    harm = "C5:4 A4:4 E4:4 C4:4"
    bass = "A2:4 F2:4 E2:4 A2:4"
    m = render_jingle([
        (lead, "square", 0.5, 0.45, 0.6, 0.015),
        (harm, "square", 0.25, 0.18, 0.6, 0.0),
        (bass, "tri", 0.5, 0.6, 0.0, 0.0),
    ], sd, tail=0.12)
    return lowpass(m, 5000)


def sfx_buy():
    c1 = shape(highpass(noise(0.06, seed=28), 2000), exp_dec(0.02))
    c2 = shape(highpass(noise(0.06, seed=29), 2500), exp_dec(0.02))
    ding = mix((osc(0.45, nf("E6"), wave="square"), 0.5, 0), (osc(0.45, nf("B6"), wave="square", duty=0.25), 0.4, 0))
    ding = shape(ding, lambda t, u: min(1.0, t / 0.003) * math.exp(-t / 0.18) * (0.7 + 0.3 * math.sin(TWO_PI * 25 * t)))
    return mix((c1, 0.8, 0), (c2, 0.8, 0.06), (ding, 1.0, 0.1))


def sfx_error():
    def buzz():
        m = mix((osc(0.11, 140, wave="square"), 0.5, 0), (osc(0.11, 148, wave="square"), 0.5, 0))
        m = lowpass(m, 3000)
        return shape(m, lambda t, u: min(1.0, t / 0.004) * min(1.0, (0.11 - t) / 0.01))
    b = buzz()
    return mix((b, 1.0, 0), (b, 1.0, 0.16))


def sfx_heal():
    parts = []
    for i, nm in enumerate(["C5", "E5", "G5", "C6"]):
        parts.append((pluck(nf(nm), 0.35, wave="tri", tau=0.12, attack=0.01), 0.6, i * 0.1))
        parts.append((pluck(nf(nm) * 2, 0.3, duty=0.125, tau=0.08, attack=0.01,
                            vib_rate=7, vib_depth=0.01), 0.15, i * 0.1))
    return mix(*parts)


def sfx_warning():
    dur = 1.0
    a = osc(dur, wave="square", fn=lambda t: 988.0 if int(t / 0.25) % 2 == 0 else 740.0)
    a = lowpass(a, 4000)
    return shape(a, lambda t, u: min(1.0, t / 0.005) * (1.0 - 0.35 * u) * min(1.0, (dur - t) / 0.06))


SFX = [
    ("shoot.wav", sfx_shoot),
    ("hit.wav", sfx_hit),
    ("enemy_die.wav", sfx_enemy_die),
    ("xp.wav", sfx_xp),
    ("coin.wav", sfx_coin),
    ("level_up.wav", sfx_level_up),
    ("hurt.wav", sfx_hurt),
    ("explosion.wav", sfx_explosion),
    ("dig.wav", sfx_dig),
    ("block_break.wav", sfx_block_break),
    ("place.wav", sfx_place),
    ("jetpack.wav", sfx_jetpack),
    ("chest.wav", sfx_chest),
    ("boss_roar.wav", sfx_boss_roar),
    ("click.wav", sfx_click),
    ("lightning.wav", sfx_lightning),
    ("laser.wav", sfx_laser),
    ("pulse.wav", sfx_pulse),
    ("throw.wav", sfx_throw),
    ("dash.wav", sfx_dash),
    ("victory.wav", sfx_victory),
    ("game_over.wav", sfx_game_over),
    ("buy.wav", sfx_buy),
    ("error.wav", sfx_error),
    ("heal.wav", sfx_heal),
    ("warning.wav", sfx_warning),
]

LOOPING_SFX = {"jetpack.wav"}  # no fades: must loop seamlessly


# ---------------------------------------------------------------------------
# Music engine
# ---------------------------------------------------------------------------

STEPS_PER_BAR = 16  # 16th-note grid, 4/4

QUALITIES = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10)}


def chord_info(name):
    """'Em' -> (root pitch class, intervals)."""
    i = 1
    while i < len(name) and name[i] in "#b":
        i += 1
    root = name[:i]
    pc = midi(root + "0") % 12
    return pc, QUALITIES[name[i:]]


def chord_note(name, octave, degree):
    """degree index into chord tones; wraps upward into higher octaves."""
    pc, iv = chord_info(name)
    k = len(iv)
    return 12 * (octave + 1) + pc + iv[degree % k] + 12 * (degree // k)


def parse_seq(text):
    """'E5:2 G5:2 R:4 ... | ...' -> events [(step, length, midi)], bar count.
    Each bar must total 16 sixteenth-steps."""
    events = []
    bars = [b for b in text.split("|")]
    for bi, bar in enumerate(bars):
        total = 0
        for tok in bar.split():
            nm, ln = tok.split(":")
            ln = int(ln)
            if nm != "R":
                events.append((bi * STEPS_PER_BAR + total, ln, midi(nm)))
            total += ln
        if total != STEPS_PER_BAR:
            raise ValueError("bar %d has %d steps: %r" % (bi + 1, total, bar))
    return events, len(bars)


_note_cache = {}


def note_signal(freq, gate, wave="square", duty=0.5, a=0.004, d=0.08, s=0.6, r=0.04,
                vib_depth=0.0, vib_rate=5.5, vib_delay=0.15):
    key = (round(freq, 4), gate, wave, duty, a, d, s, r, vib_depth, vib_rate, vib_delay)
    sig = _note_cache.get(key)
    if sig is not None:
        return sig
    an = max(1, ns(a))
    dn = max(1, ns(d))
    rn = max(1, ns(r))
    n = gate + rn
    sig = osc(None, freq, wave=wave, duty=duty, n=n,
              vib_rate=vib_rate, vib_depth=vib_depth, vib_delay=vib_delay)

    def lvl(i):
        if i < an:
            return i / an
        if i < an + dn:
            return 1.0 - (1.0 - s) * (i - an) / dn
        return s
    g_rel = lvl(gate - 1)
    for i in range(n):
        if i < gate:
            sig[i] *= lvl(i)
        else:
            sig[i] *= g_rel * (1.0 - (i - gate) / rn)
    _note_cache[key] = sig
    return sig


def add_wrap(buf, sig, start, gain):
    """Mix sig into buf at start; anything past the end wraps to the start
    (so note tails / echoes carry across the loop point)."""
    L = len(buf)
    start %= L
    for i, v in enumerate(sig):
        j = start + i
        if j >= L:
            j -= L
        buf[j] += v * gain


class Track:
    def __init__(self, bpm, bars):
        self.bpm = bpm
        self.bars = bars
        self.sps = SR * 60.0 / bpm / 4.0  # samples per 16th step
        self.length = int(round(bars * STEPS_PER_BAR * self.sps))

    def pos(self, step):
        return int(round(step * self.sps))

    def buffer(self):
        return [0.0] * self.length

    def render(self, buf, events, gain, gate_frac=0.9, detune=1.0, **params):
        for step, ln, m in events:
            start = self.pos(step)
            end = self.pos(step + ln)
            gate = max(8, int((end - start) * gate_frac))
            sig = note_signal(mfreq(m) * detune, gate, **params)
            add_wrap(buf, sig, start, gain)

    def hits(self, buf, kit, pattern_fn):
        """pattern_fn(bar) -> list of (step_in_bar, drum_name, gain)."""
        for bar in range(self.bars):
            for st, name, g in pattern_fn(bar):
                add_wrap(buf, kit[name], self.pos(bar * STEPS_PER_BAR + st), g)


def echo_wrap(buf, delay_samples, gains):
    out = list(buf)
    L = len(buf)
    for k, g in enumerate(gains, start=1):
        off = (delay_samples * k) % L
        for i in range(L):
            j = i + off
            if j >= L:
                j -= L
            out[j] += buf[i] * g
    return out


def drum_kit(seed, heavy=False):
    kit = {}
    k_body = shape(osc(0.25, 170 if heavy else 150, 42, "sine"), exp_dec(0.14 if heavy else 0.11))
    k_tri = shape(osc(0.12, 180, 50, "tri"), exp_dec(0.04))
    k_click = shape(noise(0.004, seed=seed), lambda t, u: 1.0 - u)
    kit["kick"] = mix((k_body, 1.0, 0), (k_tri, 0.35, 0), (k_click, 0.3, 0))
    s_nz = shape(lowpass(noise(0.2, seed=seed + 1), 6500), exp_dec(0.09 if heavy else 0.07))
    s_tone = shape(osc(0.08, 200, 150, "tri"), exp_dec(0.04))
    kit["snare"] = mix((s_nz, 0.9, 0), (s_tone, 0.6, 0))
    kit["hat"] = shape(highpass(noise(0.06, seed=seed + 2), 6000), exp_dec(0.022))
    kit["ohat"] = shape(highpass(noise(0.25, seed=seed + 3), 5500), exp_dec(0.1))
    kit["crash"] = shape(highpass(noise(1.0, 16000, seed=seed + 4), 3000), exp_dec(0.4))
    kit["tom_hi"] = shape(osc(0.2, 240, 120, "tri"), exp_dec(0.08))
    kit["tom_lo"] = shape(osc(0.25, 150, 70, "tri"), exp_dec(0.1))
    return kit


def pattern_to_hits(pat, name, gain):
    return [(i, name, gain) for i, c in enumerate(pat) if c == "x"]


def soft_clip(buf, drive):
    return [math.tanh(v * drive) / drive for v in buf]


# ---------------------------------------------------------------------------
# Music: menu (A minor, 90 BPM, 16 bars)
# ---------------------------------------------------------------------------

def music_menu():
    chords = ["Am", "Am", "F", "F", "Dm", "Dm", "E", "E",
              "Am", "Am", "F", "F", "G", "G", "E", "E"]
    tr = Track(90, len(chords))
    melody, nb = parse_seq(
        "E5:6 A5:2 C6:8 | B5:4 A5:4 E5:8 | F5:6 A5:2 C6:8 | D6:4 C6:4 A5:8 |"
        "D5:6 F5:2 A5:8 | G5:4 F5:4 D5:8 | E5:6 G#5:2 B5:8 | R:16 |"
        "A5:6 C6:2 E6:8 | D6:4 C6:4 B5:4 A5:4 | C6:6 A5:2 F5:8 | G5:4 A5:4 C6:8 |"
        "B5:6 D6:2 G5:8 | A5:4 B5:4 D6:8 | B5:8 G#5:8 | E5:12 R:4")
    assert nb == tr.bars

    # arpeggio: 16ths over the chord, up/down shape across two octaves
    arp_shape = [0, 2, 3, 4, 5, 4, 3, 2]
    arp = []
    bass = []
    for b, c in enumerate(chords):
        for s in range(16):
            arp.append((b * 16 + s, 1, chord_note(c, 3, arp_shape[s % 8])))
        root = chord_note(c, 2, 0)
        fifth = chord_note(c, 2, 2)
        if b % 2 == 0:
            bass += [(b * 16, 8, root), (b * 16 + 8, 4, fifth), (b * 16 + 12, 4, root + 12)]
        else:
            bass += [(b * 16, 8, root), (b * 16 + 8, 8, fifth)]

    wet = tr.buffer()
    tr.render(wet, arp, 0.10, gate_frac=0.6, wave="square", duty=0.25,
              a=0.003, d=0.12, s=0.25, r=0.05)
    tr.render(wet, melody, 0.30, gate_frac=0.92, wave="tri",
              a=0.03, d=0.25, s=0.7, r=0.18, vib_depth=0.006, vib_rate=5.0, vib_delay=0.25)
    tr.render(wet, melody, 0.06, gate_frac=0.92, wave="square", duty=0.125, detune=2.0,
              a=0.05, d=0.3, s=0.4, r=0.2, vib_depth=0.006, vib_rate=5.0, vib_delay=0.25)
    wet = echo_wrap(wet, tr.pos(3), [0.35, 0.18, 0.09])

    dry = tr.buffer()
    tr.render(dry, bass, 0.38, gate_frac=0.92, wave="tri", a=0.01, d=0.3, s=0.75, r=0.08)
    kit = drum_kit(500)
    tr.hits(dry, kit, lambda bar: [(2, "hat", 0.05), (6, "hat", 0.05), (10, "hat", 0.05),
                                   (14, "ohat", 0.04)] + ([(0, "kick", 0.25)] if bar % 2 == 0 else []))

    out = [a + b for a, b in zip(wet, dry)]
    out = lowpass_circ(out, 7000)
    return normalize(out, MUSIC_PEAK_DB), tr


# ---------------------------------------------------------------------------
# Music: stage (E minor, 140 BPM, 16 bars)
# ---------------------------------------------------------------------------

def music_stage():
    chords = ["Em", "C", "G", "D", "Em", "C", "G", "D",
              "C", "D", "Em", "Em", "C", "D", "B", "B"]
    tr = Track(140, len(chords))
    melody, nb = parse_seq(
        # A: motif call/response
        "E5:2 G5:2 B5:4 A5:2 G5:2 E5:4 | E5:2 G5:2 A5:4 G5:2 E5:2 D5:4 |"
        "D5:2 G5:2 B5:4 D6:4 B5:4 | A5:4 F#5:4 D5:8 |"
        "E5:2 G5:2 B5:4 A5:2 G5:2 E5:4 | E5:2 G5:2 A5:4 C6:2 B5:2 G5:4 |"
        "B5:2 A5:2 G5:2 D5:2 G5:4 B5:4 | A5:8 R:4 D5:2 E5:2 |"
        # B: climb, then V (B major) leading back to Em
        "G5:4 E5:2 G5:2 C6:4 B5:4 | A5:4 F#5:2 A5:2 D6:4 C6:4 |"
        "B5:2 G5:2 E5:2 G5:2 B5:2 E6:6 | D6:2 B5:2 G5:2 E5:2 G5:2 A5:2 B5:4 |"
        "G5:4 E5:2 G5:2 C6:4 E6:4 | D6:4 C6:2 B5:2 A5:4 F#5:4 |"
        "F#5:4 D#5:4 B4:4 D#5:4 | F#5:8 R:4 B4:2 D#5:2")
    assert nb == tr.bars

    arp_shape = [0, 1, 2, 3, 2, 1, 2, 3]
    arp, bass = [], []
    for b, c in enumerate(chords):
        for s in range(16):
            arp.append((b * 16 + s, 1, chord_note(c, 4, arp_shape[s % 8])))
        r2 = chord_note(c, 2, 0)
        for s in range(0, 16, 2):
            bass.append((b * 16 + s, 2, r2 + (12 if (s // 2) % 2 else 0)))

    mel = tr.buffer()
    tr.render(mel, melody, 0.26, gate_frac=0.9, wave="square", duty=0.25,
              a=0.004, d=0.09, s=0.6, r=0.04, vib_depth=0.004, vib_rate=6.0, vib_delay=0.12)
    mel = echo_wrap(mel, tr.pos(3), [0.22])

    rest = tr.buffer()
    tr.render(rest, bass, 0.42, gate_frac=0.85, wave="tri", a=0.002, d=0.05, s=0.85, r=0.02)
    tr.render(rest, arp, 0.08, gate_frac=0.6, wave="square", duty=0.125,
              a=0.002, d=0.04, s=0.4, r=0.02)

    kit = drum_kit(700)
    K = "x.....x.x.....x."
    S = "....x.......x..."
    FILL_S = "....x.......xxxx"

    def pat(bar):
        h = []
        fill = bar in (7, 15)
        h += pattern_to_hits(K if not fill else "x.....x.x.......", "kick", 0.55)
        if fill:
            h += [(i, "snare", 0.25 + 0.04 * (i - 12) if i >= 12 else 0.38)
                  for i, c in enumerate(FILL_S) if c == "x"]
        else:
            h += pattern_to_hits(S, "snare", 0.38)
        for i in range(0, 16, 2):
            if fill and i >= 12:
                continue
            h.append((i, "ohat" if i == 14 else "hat", 0.10 if i % 4 else 0.13))
        if bar % 8 == 0:
            h.append((0, "crash", 0.16))
        return h
    drums = tr.buffer()
    tr.hits(drums, kit, pat)

    out = [a + b + c for a, b, c in zip(mel, rest, drums)]
    out = lowpass_circ(out, 9000)
    return normalize(out, MUSIC_PEAK_DB), tr


# ---------------------------------------------------------------------------
# Music: boss (D minor / phrygian flavour, 160 BPM, 20 bars)
# ---------------------------------------------------------------------------

def music_boss():
    chords = ["Dm", "Eb", "Dm", "C",
              "Dm", "Bb", "Gm", "A", "Dm", "Bb", "Eb", "A",
              "Gm", "A", "Dm", "Bb", "Gm", "Eb", "A", "A"]
    tr = Track(160, len(chords))
    melody, nb = parse_seq(
        # intro riff
        "D5:2 D5:2 F5:2 D5:2 A5:2 D5:2 F5:2 E5:2 | Eb5:2 Eb5:2 G5:2 Eb5:2 Bb5:2 Eb5:2 G5:2 F5:2 |"
        "D5:2 D5:2 F5:2 D5:2 A5:2 D5:2 F5:2 A5:2 | G5:4 E5:4 C5:4 C#5:4 |"
        # A
        "D6:4 A5:2 F5:2 D5:4 F5:2 A5:2 | Bb5:4 A5:2 F5:2 D5:4 F5:4 |"
        "G5:2 A5:2 Bb5:4 D6:4 C6:2 Bb5:2 | A5:6 C#6:2 E6:4 C#6:4 |"
        "D6:4 A5:2 F5:2 D5:4 F5:2 A5:2 | D6:4 C6:2 Bb5:2 F5:4 D6:4 |"
        "Eb6:4 D6:2 C6:2 Bb5:2 G5:2 Eb5:4 | E5:2 F5:2 G5:2 A5:2 C#6:4 E6:4 |"
        # B
        "D6:2 Bb5:2 G5:2 Bb5:2 D6:2 G6:6 | E6:2 C#6:2 A5:2 C#6:2 E6:2 A6:6 |"
        "F6:4 E6:2 D6:2 A5:4 D6:4 | F6:4 D6:2 Bb5:2 F5:4 Bb5:4 |"
        "G5:2 Bb5:2 D6:2 G6:2 F6:2 D6:2 Bb5:4 | Eb6:2 G6:2 Bb6:4 G6:2 Eb6:2 Bb5:4 |"
        "A5:4 C#6:4 E6:4 G6:4 | A6:8 E6:2 C#6:2 A5:2 C#6:2")
    assert nb == tr.bars

    arp_shape = [0, 1, 2, 1, 3, 2, 1, 2]
    arp, bass = [], []
    gallop = [0, 0, 12, 0]
    for b, c in enumerate(chords):
        for s in range(16):
            arp.append((b * 16 + s, 1, chord_note(c, 5, arp_shape[s % 8])))
        r1 = chord_note(c, 1, 0) + 12  # octave 2
        for s in range(16):
            bass.append((b * 16 + s, 1, r1 + gallop[s % 4]))

    mel = tr.buffer()
    lead = dict(a=0.003, d=0.07, s=0.65, r=0.035, vib_depth=0.005, vib_rate=6.5, vib_delay=0.1)
    tr.render(mel, melody, 0.20, gate_frac=0.9, wave="square", duty=0.5, **lead)
    tr.render(mel, melody, 0.10, gate_frac=0.9, wave="square", duty=0.25, detune=1.004, **lead)
    tr.render(mel, melody, 0.07, gate_frac=0.9, wave="square", duty=0.125, detune=0.5, **lead)

    low = tr.buffer()
    tr.render(low, bass, 0.34, gate_frac=0.7, wave="square", duty=0.5, a=0.002, d=0.05, s=0.7, r=0.015)
    low = lowpass_circ(low, 900)
    sub = tr.buffer()
    tr.render(sub, [(b * 16 + s, 4, chord_note(c, 1, 0)) for b, c in enumerate(chords) for s in (0, 4, 8, 12)],
              0.3, gate_frac=0.9, wave="tri", a=0.002, d=0.1, s=0.8, r=0.02)
    arpbuf = tr.buffer()
    tr.render(arpbuf, arp, 0.06, gate_frac=0.55, wave="square", duty=0.125, a=0.002, d=0.03, s=0.35, r=0.015)

    kit = drum_kit(900, heavy=True)
    K = "x...x...x...x.x."
    K2 = "x.x.x...x.x.x.xx"
    S = "....x.......x..."

    def pat(bar):
        h = []
        fill = bar in (3, 11, 19)
        if fill:
            h += pattern_to_hits("x...x...x.......", "kick", 0.6)
            h += [(4, "snare", 0.4)]
            h += [(8, "tom_hi", 0.5), (9, "tom_hi", 0.45), (10, "tom_hi", 0.5), (11, "tom_hi", 0.45),
                  (12, "tom_lo", 0.55), (13, "tom_lo", 0.5), (14, "snare", 0.4), (15, "snare", 0.45)]
            h += [(i, "hat", 0.08) for i in range(0, 8)]
        else:
            h += pattern_to_hits(K2 if bar % 2 else K, "kick", 0.6)
            h += pattern_to_hits(S, "snare", 0.45)
            for i in range(16):
                h.append((i, "hat", 0.10 if i % 2 == 0 else 0.06))
        if bar % 4 == 0:
            h.append((0, "crash", 0.18))
        return h
    drums = tr.buffer()
    tr.hits(drums, kit, pat)
    drums = soft_clip(drums, 1.8)

    out = [a + b + c + d + e for a, b, c, d, e in zip(mel, low, sub, arpbuf, drums)]
    out = lowpass_circ(out, 9000)
    return normalize(out, MUSIC_PEAK_DB), tr


MUSIC = [
    ("music_menu.wav", music_menu),
    ("music_stage.wav", music_stage),
    ("music_boss.wav", music_boss),
]


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def seam_ratio(x):
    """|jump across the loop point| relative to the median sample-to-sample step."""
    diffs = sorted(abs(x[i + 1] - x[i]) for i in range(len(x) - 1))
    med = diffs[len(diffs) // 2] or 1e-9
    return abs(x[0] - x[-1]) / med


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    notes = {}
    for name, fn in SFX:
        x = fn()
        if name not in LOOPING_SFX:
            x = fade(x)
        x = normalize(x, SFX_PEAK_DB)
        write_wav(name, x)
        if name in LOOPING_SFX:
            notes[name] = "loop seam %.2fx median step" % seam_ratio(x)
    for name, fn in MUSIC:
        _note_cache.clear()
        x, tr = fn()
        write_wav(name, x)
        notes[name] = "%d bars @ %d BPM, loop seam %.2fx median step" % (tr.bars, tr.bpm, seam_ratio(x))

    # Verify by reading every file back
    print("%-18s %9s %9s  %s" % ("file", "dur (s)", "peak dB", "notes"))
    print("-" * 78)
    ok = True
    for name, _fn in SFX + MUSIC:
        path = os.path.join(OUT_DIR, name)
        with wave.open(path, "rb") as w:
            assert w.getnchannels() == 1 and w.getsampwidth() == 2 and w.getframerate() == SR
            frames = w.getnframes()
            data = array.array("h")
            data.frombytes(w.readframes(frames))
        if sys.byteorder == "big":
            data.byteswap()
        peak = max(abs(v) for v in data) / 32767.0
        pdb = 20 * math.log10(peak) if peak > 0 else -999
        dur = frames / SR
        if frames == 0 or peak < 0.1:
            ok = False
        print("%-18s %9.3f %9.2f  %s" % (name, dur, pdb, notes.get(name, "")))
    print("-" * 78)
    print("%d files written to %s" % (len(SFX) + len(MUSIC), OUT_DIR))
    if not ok:
        print("WARNING: some files look empty/silent")
        sys.exit(1)


if __name__ == "__main__":
    main()
