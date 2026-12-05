"""Оригинальная музыка SKYBOUND LEGENDS: синтез на numpy (без внешних сэмплов — лицензионно чисто).
Каждый трек зациклен без шва (хвост реверберации переносится в начало).
Запуск: python tools/audio/make_music.py <проект>/game/audio/music
"""
import os, sys, wave
import numpy as np

SR = 22050
rng = np.random.default_rng(7)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12.0)


def env_adsr(n, a, d, s, r, sr=SR):
    a, d, r = int(a * sr), int(d * sr), int(r * sr)
    e = np.ones(n, dtype=np.float32) * s
    a = min(a, n)
    e[:a] = np.linspace(0, 1, a, endpoint=False)
    dd = min(d, max(0, n - a))
    e[a:a + dd] = np.linspace(1, s, dd, endpoint=False)
    rr = min(r, n)
    e[n - rr:] *= np.linspace(1, 0, rr)
    return e


def lowpass(x, cutoff, q=0.0):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    h = 1.0 / np.sqrt(1.0 + (f / max(cutoff, 20.0)) ** 4)
    if q > 0:
        h *= 1.0 + q * np.exp(-((f - cutoff) / (cutoff * 0.25 + 1)) ** 2)
    return np.fft.irfft(X * h, len(x)).astype(np.float32)


def highpass(x, cutoff):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    h = 1.0 - 1.0 / np.sqrt(1.0 + (f / max(cutoff, 1.0)) ** 4)
    return np.fft.irfft(X * h, len(x)).astype(np.float32)


def bandpass(x, lo, hi):
    return highpass(lowpass(x, hi), lo)


def saw(freq, t, phase=0.0):
    return (2.0 * ((freq * t + phase) % 1.0) - 1.0).astype(np.float32)


# ---------------------------------------------------------------- инструменты (возвращают моно-буфер нужной длины)

def pad(m, dur, bright=1800.0, voices=4, det=0.12):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n, dtype=np.float32)
    for v in range(voices):
        d = (v - (voices - 1) / 2) * det
        f = hz(m + d * 0.1) * (1 + d * 0.004)
        x += saw(f, t, rng.random())
    x /= voices
    x = lowpass(x, bright)
    return x * env_adsr(n, min(1.2, dur * 0.35), 0.5, 0.85, min(1.5, dur * 0.4))


def choir(m, dur, vowel="a", vib=5.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f0 = hz(m)
    vibr = 1.0 + 0.006 * np.sin(2 * np.pi * vib * t + rng.random() * 6) * np.clip(t / 0.8, 0, 1)
    phase = 2 * np.pi * np.cumsum(f0 * vibr) / SR
    forms = {"a": [(800, 80), (1150, 90), (2900, 120)], "o": [(450, 70), (800, 80), (2830, 100)],
             "u": [(325, 50), (700, 60), (2530, 170)]}[vowel]
    x = np.zeros(n, dtype=np.float32)
    k = 1
    while f0 * k < 4500:
        fk = f0 * k
        amp = 0.0
        for fc, bw in forms:
            amp += np.exp(-((fk - fc) / (bw * 2.5)) ** 2)
        amp = amp * (1.0 / k ** 0.6) + 0.02 / k
        x += (amp * np.sin(phase * k + rng.random() * 6)).astype(np.float32)
        k += 1
    # «хоровость»: второй голос чуть расстроен
    x2 = np.sin(phase * 1.003) * 0.15
    x = x / (np.max(np.abs(x)) + 1e-9) + x2.astype(np.float32)
    return x * env_adsr(n, min(0.7, dur * 0.3), 0.3, 0.9, min(1.0, dur * 0.4))


def pluck(m, dur=1.4, bright=0.6):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(m)
    x = np.zeros(n, dtype=np.float32)
    for k in range(1, 12):
        a = (bright ** (k - 1)) / k
        x += (a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * (2.5 + k * 1.6))).astype(np.float32)
    att = np.clip(t / 0.004, 0, 1)
    return x * att


def bell(m, dur=3.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(m)
    x = np.zeros(n, dtype=np.float32)
    for ratio, amp, dec in [(1, 1, 1.2), (2.76, 0.5, 2.2), (5.4, 0.25, 3.5), (8.93, 0.12, 5), (0.5, 0.3, 0.8)]:
        x += (amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t * dec)).astype(np.float32)
    return x * np.clip(t / 0.002, 0, 1)


def flute(m, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(m)
    vib = 1 + 0.005 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    x = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.08 * np.sin(3 * ph)
    breath = lowpass(rng.standard_normal(n).astype(np.float32), 3000) * 0.06
    return (x + breath).astype(np.float32) * env_adsr(n, 0.08, 0.1, 0.8, 0.25)


def brass(m, dur, bright=1400):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = saw(hz(m), t) * 0.6 + saw(hz(m) * 1.004, t) * 0.4
    e = env_adsr(n, 0.09, 0.2, 0.75, 0.3)
    return lowpass(x, bright) * e


def bass(m, dur, kind="sine"):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = hz(m)
    if kind == "sine":
        x = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t)
    else:
        x = lowpass(saw(f, t), 500)
    return x.astype(np.float32) * env_adsr(n, 0.01, 0.2, 0.8, 0.12)


def taiko(dur=1.2, pitch=60.0, vol=1.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = pitch * (1 + 1.5 * np.exp(-t * 30))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * np.exp(-t * 6)
    nz = lowpass(rng.standard_normal(n).astype(np.float32), 900) * np.exp(-t * 25) * 0.5
    return (x + nz).astype(np.float32) * vol


def snare(dur=0.4, vol=0.6):
    n = int(dur * SR)
    t = np.arange(n) / SR
    nz = bandpass(rng.standard_normal(n).astype(np.float32), 900, 6000) * np.exp(-t * 18)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30) * 0.5
    return (nz + tone).astype(np.float32) * vol


def shaker(dur=0.12, vol=0.25):
    n = int(dur * SR)
    t = np.arange(n) / SR
    return bandpass(rng.standard_normal(n).astype(np.float32), 4000, 9000) * np.exp(-t * 40) * vol


def wind(dur, vol=0.3, lo=200, hi=1200):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = bandpass(rng.standard_normal(n).astype(np.float32), lo, hi)
    mod = 0.5 + 0.5 * np.sin(2 * np.pi * 0.11 * t + 1) * np.sin(2 * np.pi * 0.07 * t)
    return x * (0.4 + 0.6 * mod).astype(np.float32) * vol


def bird(vol=0.15):
    d = 0.08 + rng.random() * 0.1
    n = int(d * SR)
    t = np.arange(n) / SR
    f0 = 2500 + rng.random() * 1800
    f = f0 + np.sin(t * 60) * 400 + t * (rng.random() - 0.5) * 6000
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) * np.sin(np.pi * t / d) * vol).astype(np.float32)


# ---------------------------------------------------------------- сведение

def add(buf, x, at, gain=1.0, pan=0.0):
    i = int(at * SR)
    if i >= buf.shape[1]:
        return
    j = min(buf.shape[1], i + len(x))
    l = np.cos((pan + 1) * np.pi / 4)
    r = np.sin((pan + 1) * np.pi / 4)
    buf[0, i:j] += x[:j - i] * gain * l * 1.41
    buf[1, i:j] += x[:j - i] * gain * r * 1.41


def reverb_ir(seconds=3.0, damp=3.0):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    irl = rng.standard_normal(n) * np.exp(-t * damp)
    irr = rng.standard_normal(n) * np.exp(-t * damp)
    irl = lowpass(irl.astype(np.float32), 5000)
    irr = lowpass(irr.astype(np.float32), 5000)
    irl[:int(0.012 * SR)] = 0
    irr[:int(0.017 * SR)] = 0
    return irl / np.sqrt(np.sum(irl ** 2)), irr / np.sqrt(np.sum(irr ** 2))


def convolve(x, ir):
    n = len(x) + len(ir)
    N = 1 << int(np.ceil(np.log2(n)))
    return np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)[:n].astype(np.float32)


def finish(buf, loop_len, wet=0.28, room=3.0, damp=2.2):
    irl, irr = reverb_ir(room, damp)
    L = convolve(buf[0], irl)
    R = convolve(buf[1], irr)
    out = np.zeros((2, len(L)), dtype=np.float32)
    out[0] = np.pad(buf[0], (0, len(L) - len(buf[0]))) * (1 - wet * 0.5) + L * wet * 0.6
    out[1] = np.pad(buf[1], (0, len(R) - len(buf[1]))) * (1 - wet * 0.5) + R * wet * 0.6
    n = int(loop_len * SR)
    res = out[:, :n].copy()
    tail = out[:, n:]
    k = min(tail.shape[1], n)
    res[:, :k] += tail[:, :k]
    # мягкая компрессия
    res = np.tanh(res * 1.2) / np.tanh(1.2)
    res /= (np.max(np.abs(res)) + 1e-9)
    return res * 0.86


def write(path, st):
    st = np.clip(st, -1, 1)
    inter = np.empty(st.shape[1] * 2, dtype=np.int16)
    inter[0::2] = (st[0] * 32767).astype(np.int16)
    inter[1::2] = (st[1] * 32767).astype(np.int16)
    with wave.open(path, 'wb') as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(inter.tobytes())


# ---------------------------------------------------------------- композиции

MAJ = [0, 2, 4, 5, 7, 9, 11]
MIN = [0, 2, 3, 5, 7, 8, 10]
PHRY = [0, 1, 3, 5, 7, 8, 10]
DOR = [0, 2, 3, 5, 7, 9, 10]


def chord_notes(root, scale, degree, size=3):
    out = []
    for i in range(size):
        d = degree + i * 2
        out.append(root + scale[d % 7] + 12 * (d // 7))
    return out


def melody_line(root, scale, prog, beats_per_chord, beat, density, octave=12, seed=1, rhythm=None):
    r = np.random.default_rng(seed)
    notes = []
    t = 0.0
    prev = 2
    for deg in prog:
        ct = [(deg + 2 * i) % 7 for i in range(3)]
        b = 0.0
        while b < beats_per_chord - 0.01:
            step = rhythm[r.integers(len(rhythm))] if rhythm else (1.0 if r.random() > 0.3 else 0.5)
            step = min(step, beats_per_chord - b)
            if r.random() < density:
                if b == 0.0 or r.random() < 0.55:
                    target = ct[r.integers(3)]
                else:
                    target = prev + r.choice([-1, 1, -2, 2])
                # ближайший к предыдущему
                cand = [target + 7 * o for o in (-1, 0, 1)]
                target = min(cand, key=lambda c: abs(c - prev))
                target = int(np.clip(target, -2, 11))
                prev = target
                m = root + octave + scale[target % 7] + 12 * (target // 7)
                notes.append((t + b * beat, step * beat, m))
            b += step
        t += beats_per_chord * beat
    return notes


def song(name, bpm, root, scale, prog, bars_per_chord, layers, length_bars=None, wet=0.3, room=3.0, seed=3):
    beat = 60.0 / bpm
    bpc = 4 * bars_per_chord
    total_beats = len(prog) * bpc
    if length_bars:
        reps = max(1, int(np.ceil(length_bars * 4 / total_beats)))
        prog = prog * reps
        total_beats = len(prog) * bpc
    dur = total_beats * beat
    buf = np.zeros((2, int((dur + 4.0) * SR)), dtype=np.float32)
    cd = bpc * beat
    for i, deg in enumerate(prog):
        t0 = i * cd
        ch = chord_notes(root, scale, deg, 3)
        sec = i / len(prog)
        for L in layers:
            k = L["k"]
            if "from" in L and sec < L["from"]:
                continue
            if "until" in L and sec >= L["until"]:
                continue
            g = L.get("g", 1.0)
            if k == "pad":
                for j, m in enumerate(ch):
                    add(buf, pad(m + L.get("oct", 0), cd + 0.6, L.get("bright", 1600)), t0, g * 0.16, pan=(j - 1) * 0.5)
            elif k == "choir":
                for j, m in enumerate(ch):
                    add(buf, choir(m + L.get("oct", 12), cd + 0.4, L.get("vowel", "a")), t0, g * 0.1, pan=(j - 1) * 0.6)
            elif k == "bass":
                pat = L.get("pat", [0])
                for b in range(bpc):
                    if pat[b % len(pat)] or b == 0:
                            add(buf, bass(ch[0] - 12 + L.get("oct", 0), beat * L.get("len", 0.9), L.get("tone", "sine")), t0 + b * beat, g * 0.32)
            elif k == "arp":
                order = L.get("order", [0, 1, 2, 1])
                step = L.get("step", 0.5)
                nsteps = int(bpc / step)
                inst = L.get("inst", "pluck")
                for s in range(nsteps):
                    m = ch[order[s % len(order)]] + L.get("oct", 12) + (12 if (s // len(order)) % 2 and L.get("climb") else 0)
                    x = pluck(m, 1.2) if inst == "pluck" else bell(m, 2.0)
                    add(buf, x, t0 + s * step * beat, g * (0.13 if inst == "pluck" else 0.07), pan=np.sin(s) * 0.5)
            elif k == "ostinato":
                step = L.get("step", 0.5)
                pat = L.get("pat", [0, 0, 7, 0])
                for s in range(int(bpc / step)):
                    m = ch[0] + pat[s % len(pat)] + L.get("oct", 0)
                    add(buf, brass(m, step * beat * 0.9, L.get("bright", 900)), t0 + s * step * beat, g * 0.14, pan=-0.2)
            elif k == "drums":
                pat = L.get("pat", "x...x...")
                step = L.get("step", 0.5)
                for s in range(int(bpc / step)):
                    c = pat[s % len(pat)]
                    tt = t0 + s * step * beat
                    if c == "X":
                        add(buf, taiko(1.4, L.get("pitch", 55), 1.0), tt, g * 0.5)
                    elif c == "x":
                        add(buf, taiko(0.9, L.get("pitch", 55) * 1.5, 0.7), tt, g * 0.4, pan=0.2)
                    elif c == "s":
                        add(buf, snare(0.35, 0.6), tt, g * 0.35, pan=-0.1)
                    elif c == "h":
                        add(buf, shaker(), tt, g * 0.6, pan=0.4)
            elif k == "bells":
                for j in range(L.get("count", 2)):
                    m = ch[rng.integers(3)] + 24
                    add(buf, bell(m, 3.5), t0 + rng.random() * cd * 0.8, g * 0.08, pan=rng.random() - 0.5)
            elif k == "wind":
                add(buf, wind(cd + 1.0, 0.25, L.get("lo", 200), L.get("hi", 1400)), t0, g * 0.5)
            elif k == "birds":
                for j in range(L.get("count", 3)):
                    add(buf, bird(), t0 + rng.random() * cd, g, pan=rng.random() * 1.6 - 0.8)
            elif k == "drone":
                add(buf, pad(root - 12, cd + 0.8, 400, 3, 0.2), t0, g * 0.25)
                add(buf, pad(root - 5, cd + 0.8, 500, 2, 0.2), t0, g * 0.12)
    for L in layers:
        if L["k"] in ("melody", "flute", "brassmel", "choirmel"):
            notes = melody_line(root, scale, prog, bpc, beat, L.get("density", 0.7), L.get("oct", 12), L.get("seed", seed), L.get("rhythm"))
            for (t, d, m) in notes:
                sec = t / dur
                if "from" in L and sec < L["from"]:
                    continue
                if "until" in L and sec >= L["until"]:
                    continue
                g = L.get("g", 1.0)
                if L["k"] == "melody":
                    add(buf, pluck(m, max(1.0, d * 2)), t, g * 0.2, pan=0.15)
                elif L["k"] == "flute":
                    add(buf, flute(m, d * 0.95), t, g * 0.16, pan=-0.15)
                elif L["k"] == "brassmel":
                    add(buf, brass(m, d * 0.95, 2200), t, g * 0.17, pan=0.1)
                elif L["k"] == "choirmel":
                    add(buf, choir(m, d + 0.2, "o"), t, g * 0.12)
    return finish(buf, dur, wet, room), dur


TRACKS = {
    # главное меню: эпично-спокойно, хор и арфа
    "menu": dict(bpm=72, root=50, scale=MIN, prog=[0, 5, 2, 6, 0, 3, 4, 4], bars_per_chord=1, wet=0.38, room=4.0, layers=[
        {"k": "pad", "bright": 1300}, {"k": "choir", "vowel": "a", "from": 0.25, "g": 0.9},
        {"k": "arp", "step": 0.5, "order": [0, 1, 2, 1], "oct": 12}, {"k": "bass", "pat": [1, 0, 0, 0]},
        {"k": "drums", "pat": "X.......x.......", "step": 0.25, "from": 0.5, "g": 0.7},
        {"k": "flute", "density": 0.6, "oct": 24, "from": 0.5, "seed": 11}]),
    # вступление в библиотеке: колокольчики, хор
    "intro": dict(bpm=58, root=57, scale=MIN, prog=[0, 5, 3, 4, 0, 5, 6, 4], bars_per_chord=1, wet=0.5, room=5.0, layers=[
        {"k": "pad", "bright": 900}, {"k": "bells", "count": 2}, {"k": "choir", "vowel": "o", "g": 0.7, "from": 0.4},
        {"k": "drone"}]),
    # деревня: тёплый мажор, лютня и флейта
    "village": dict(bpm=96, root=53, scale=MAJ, prog=[0, 4, 5, 3, 0, 3, 4, 0], bars_per_chord=1, wet=0.22, room=2.0, layers=[
        {"k": "pad", "bright": 2200, "g": 0.7}, {"k": "arp", "step": 0.5, "order": [0, 2, 1, 2]}, {"k": "bass", "pat": [1, 0, 1, 0]},
        {"k": "drums", "pat": "x.h.s.h.x.h.s.hh", "step": 0.25, "pitch": 90, "g": 0.6},
        {"k": "flute", "density": 0.8, "oct": 24, "seed": 4, "rhythm": [0.5, 1.0, 0.5, 1.5]}]),
    # лес: атмосферно, птицы
    "forest": dict(bpm=80, root=55, scale=MAJ, prog=[0, 3, 5, 4, 0, 5, 3, 4], bars_per_chord=1, wet=0.4, room=3.5, layers=[
        {"k": "pad", "bright": 1500}, {"k": "birds", "count": 4}, {"k": "wind", "g": 0.5},
        {"k": "arp", "step": 1.0, "order": [0, 1, 2], "oct": 12, "g": 0.8}, {"k": "flute", "density": 0.45, "oct": 24, "seed": 8}]),
    # данж нежити: мрачно
    "dungeon": dict(bpm=54, root=48, scale=PHRY, prog=[0, 1, 0, 6, 0, 1, 5, 4], bars_per_chord=1, wet=0.5, room=5.0, layers=[
        {"k": "drone"}, {"k": "pad", "bright": 600, "oct": -12, "g": 0.8}, {"k": "bells", "count": 1},
        {"k": "drums", "pat": "X...............", "step": 0.25, "pitch": 45, "g": 0.6},
        {"k": "choir", "vowel": "u", "oct": 0, "from": 0.5, "g": 0.6}]),
    # огненный остров: напряжённо и эпично
    "fire": dict(bpm=100, root=52, scale=PHRY, prog=[0, 1, 0, 6, 5, 6, 1, 0], bars_per_chord=1, wet=0.25, room=2.5, layers=[
        {"k": "ostinato", "pat": [0, 0, 12, 0, 1, 0, 7, 0], "step": 0.5, "oct": -12}, {"k": "pad", "bright": 1100},
        {"k": "drums", "pat": "X..x..X.x.x.X...", "step": 0.25, "pitch": 52},
        {"k": "brassmel", "density": 0.55, "oct": 12, "from": 0.25, "seed": 5}, {"k": "bass", "pat": [1, 0, 1, 1]}]),
    # вулканический данж: тяжело
    "volcano": dict(bpm=84, root=45, scale=PHRY, prog=[0, 1, 0, 1, 6, 5, 1, 0], bars_per_chord=1, wet=0.35, room=3.5, layers=[
        {"k": "drone"}, {"k": "ostinato", "pat": [0, 0, 1, 0], "step": 0.5, "oct": -12, "bright": 600},
        {"k": "drums", "pat": "X.....x.X...x...", "step": 0.25, "pitch": 42},
        {"k": "choir", "vowel": "u", "oct": 0, "g": 0.7, "from": 0.4}]),
    # зимний остров: таинственно и спокойно
    "winter": dict(bpm=66, root=59, scale=DOR, prog=[0, 3, 4, 0, 5, 3, 6, 4], bars_per_chord=1, wet=0.45, room=4.5, layers=[
        {"k": "pad", "bright": 1200}, {"k": "arp", "inst": "bell", "step": 1.0, "order": [0, 2, 1], "oct": 12},
        {"k": "wind", "lo": 400, "hi": 2500, "g": 0.6}, {"k": "flute", "density": 0.5, "oct": 12, "seed": 21, "from": 0.3},
        {"k": "bass", "pat": [1, 0, 0, 0]}]),
    # битва с боссом
    "boss": dict(bpm=132, root=50, scale=MIN, prog=[0, 5, 6, 4, 0, 5, 3, 4], bars_per_chord=1, wet=0.22, room=2.5, layers=[
        {"k": "ostinato", "pat": [0, 0, 12, 0, 0, 12, 7, 12], "step": 0.5, "oct": -12, "bright": 1300},
        {"k": "drums", "pat": "X.x.s.x.X.xXs.x.", "step": 0.25, "pitch": 55}, {"k": "pad", "bright": 1400},
        {"k": "choir", "vowel": "a", "g": 0.8, "from": 0.25}, {"k": "brassmel", "density": 0.7, "oct": 12, "seed": 9},
        {"k": "bass", "pat": [1, 1, 1, 1], "tone": "saw"}]),
    # финальная арена — Азрак
    "final": dict(bpm=110, root=50, scale=MIN, prog=[0, 6, 5, 4, 0, 1, 6, 4], bars_per_chord=1, wet=0.4, room=4.0, layers=[
        {"k": "drone"}, {"k": "choir", "vowel": "a", "g": 1.0}, {"k": "ostinato", "pat": [0, 12, 0, 7, 0, 12, 1, 7], "step": 0.5, "oct": -12},
        {"k": "drums", "pat": "X...x.X.X...s.x.", "step": 0.25, "pitch": 48}, {"k": "choirmel", "density": 0.5, "oct": 12, "seed": 13},
        {"k": "bells", "count": 1}]),
    # финал истории
    "ending": dict(bpm=76, root=55, scale=MAJ, prog=[0, 4, 5, 3, 0, 4, 3, 4, 5, 3, 0, 0], bars_per_chord=1, wet=0.4, room=4.0, layers=[
        {"k": "pad", "bright": 2000}, {"k": "choir", "vowel": "o", "from": 0.3}, {"k": "arp", "step": 0.5},
        {"k": "flute", "density": 0.7, "oct": 24, "seed": 17}, {"k": "drums", "pat": "X.......x.......", "step": 0.25, "from": 0.5, "g": 0.6},
        {"k": "bass", "pat": [1, 0, 0, 0]}]),
}


def main():
    out = sys.argv[1]
    only = sys.argv[2:] or list(TRACKS.keys())
    os.makedirs(out, exist_ok=True)
    for name in only:
        spec = dict(TRACKS[name])
        st, dur = song(name, **spec, length_bars=24)
        write(os.path.join(out, name + ".wav"), st)
        print(name, round(dur, 1), "s")


main()
