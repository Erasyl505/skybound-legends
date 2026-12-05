"""Оригинальные звуковые эффекты (синтез numpy). Запуск: python tools/audio/make_sfx.py <проект>/game/audio/sfx"""
import os, sys, wave
import numpy as np

SR = 22050
rng = np.random.default_rng(42)


def T(d):
    return np.arange(int(d * SR)) / SR


def noise(d):
    return rng.standard_normal(int(d * SR)).astype(np.float32)


def filt(x, lo=None, hi=None):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    h = np.ones_like(f)
    if hi:
        h *= 1 / np.sqrt(1 + (f / hi) ** 4)
    if lo:
        h *= 1 - 1 / np.sqrt(1 + (f / lo) ** 4)
    return np.fft.irfft(X * h, len(x)).astype(np.float32)


def sweep(f0, f1, d, shape=1.0):
    t = T(d)
    k = (t / d) ** shape
    f = f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR).astype(np.float32)


def tone(f, d, dec=4.0, harm=(1, 0.4, 0.2)):
    t = T(d)
    x = sum(a * np.sin(2 * np.pi * f * (i + 1) * t) for i, a in enumerate(harm))
    return (x * np.exp(-t * dec) * np.clip(t / 0.003, 0, 1)).astype(np.float32)


def env(x, a=0.005, r=0.1):
    n = len(x)
    e = np.ones(n, dtype=np.float32)
    ai, ri = int(a * SR), int(r * SR)
    e[:ai] = np.linspace(0, 1, ai)
    e[n - ri:] *= np.linspace(1, 0, ri)
    return x * e


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n, dtype=np.float32)
    for p in parts:
        out[:len(p)] += p
    return out


def seq(parts, gaps):
    out = np.zeros(int(sum(gaps) * SR) + max(len(p) for p in parts), dtype=np.float32)
    t = 0.0
    for p, g in zip(parts, gaps):
        i = int(t * SR)
        out[i:i + len(p)] += p
        t += g
    return out


def verb(x, d=0.8, wet=0.3):
    n = int(d * SR)
    ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * (5.0 / d))
    ir = filt(ir.astype(np.float32), hi=4000)
    ir /= np.sqrt(np.sum(ir ** 2))
    N = 1 << int(np.ceil(np.log2(len(x) + n)))
    y = np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)[:len(x) + n]
    out = np.zeros(len(y), dtype=np.float32)
    out[:len(x)] = x
    return out * (1 - wet * 0.4) + y.astype(np.float32) * wet * 0.5


def save(path, x, peak=0.9):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())


def growl(d, f=80, rough=0.6):
    t = T(d)
    fm = f * (1 + 0.15 * np.sin(2 * np.pi * 7 * t)) * (1 + rough * 0.3 * filt(noise(d), hi=30))
    x = np.sign(np.sin(2 * np.pi * np.cumsum(fm) / SR)) * 0.5 + np.sin(2 * np.pi * np.cumsum(fm) / SR)
    x = filt(x.astype(np.float32), lo=60, hi=900)
    return env(x * np.sin(np.pi * t / d) ** 0.5, 0.05, 0.2)


SFX = {}
SFX["ui_click"] = lambda: tone(1400, 0.06, 60, (1, 0.3))
SFX["ui_open"] = lambda: mix(sweep(500, 900, 0.18) * np.exp(-T(0.18) * 8) * 0.6, filt(noise(0.2), 2000, 6000) * np.exp(-T(0.2) * 20) * 0.3)
SFX["ui_close"] = lambda: sweep(800, 450, 0.15) * np.exp(-T(0.15) * 10) * 0.6
SFX["coin"] = lambda: seq([tone(1975, 0.4, 8, (1, 0.5, 0.3, 0.2)), tone(2637, 0.6, 6, (1, 0.5, 0.3))], [0.07, 0.0])
SFX["pickup"] = lambda: seq([tone(880, 0.25, 10), tone(1320, 0.4, 8)], [0.06, 0])
SFX["chest"] = lambda: verb(mix(filt(noise(0.6), 80, 900) * np.exp(-T(0.6) * 6) * 0.5,
                                   seq([tone(784, 0.8, 4), tone(988, 0.8, 4), tone(1175, 0.8, 4), tone(1568, 1.2, 3)], [0.35, 0.08, 0.08, 0.08])), 1.0, 0.25)
SFX["potion"] = lambda: mix(*[tone(300 + rng.random() * 500, 0.12, 25, (1, 0.2)) for _ in range(1)],
                            seq([tone(400 + i * 90 + rng.random() * 50, 0.1, 30, (1,)) for i in range(7)], [0.06] * 7))
SFX["levelup"] = lambda: verb(seq([tone(523, 0.9, 3, (1, 0.6, 0.3)), tone(659, 0.9, 3, (1, 0.6, 0.3)), tone(784, 0.9, 3, (1, 0.6, 0.3)),
                                   tone(1047, 1.6, 2, (1, 0.6, 0.3, 0.2))], [0.12, 0.12, 0.12, 0]), 1.5, 0.35)
SFX["quest_new"] = lambda: verb(seq([tone(659, 0.7, 4), tone(880, 1.0, 3)], [0.16, 0]), 1.0, 0.3)
SFX["quest_done"] = lambda: verb(seq([tone(784, 0.6, 4), tone(988, 0.6, 4), tone(1175, 0.6, 4), tone(1568, 1.4, 2.5, (1, 0.5, 0.3, 0.2))],
                                     [0.1, 0.1, 0.1, 0]), 1.4, 0.35)
SFX["portal"] = lambda: verb(mix(sweep(120, 900, 1.6, 1.8) * np.sin(np.pi * T(1.6) / 1.6) * 0.5,
                                 filt(noise(1.6), 300, 3000) * np.sin(np.pi * T(1.6) / 1.6) * 0.4,
                                 sweep(2400, 600, 1.6) * np.sin(np.pi * T(1.6) / 1.6) * 0.15), 1.6, 0.45)
SFX["portal_hum"] = lambda: (lambda t: (np.sin(2 * np.pi * 70 * t) * 0.5 + np.sin(2 * np.pi * 140.5 * t) * 0.3 + np.sin(2 * np.pi * 211 * t) * 0.15
                             * (0.7 + 0.3 * np.sin(2 * np.pi * 0.5 * t))).astype(np.float32))(T(4.0))
SFX["locked"] = lambda: seq([tone(220, 0.3, 10, (1, 0.6, 0.4, 0.3)), tone(185, 0.4, 8, (1, 0.6, 0.4, 0.3))], [0.14, 0])
SFX["door_stone"] = lambda: verb(filt(noise(2.4), 40, 500) * (0.6 + 0.4 * np.sin(T(2.4) * 40)) * np.sin(np.pi * T(2.4) / 2.4), 1.5, 0.4)
SFX["gate_open"] = lambda: verb(mix(filt(noise(4.0), 30, 300) * np.sin(np.pi * T(4.0) / 4.0) * 1.0,
                                    sweep(50, 35, 4.0) * 0.6 * np.sin(np.pi * T(4.0) / 4.0)), 2.5, 0.5)
SFX["magic_cast"] = lambda: verb(mix(sweep(300, 1600, 0.45, 0.6) * np.exp(-T(0.45) * 3) * 0.5, filt(noise(0.45), 2000, 8000) * np.exp(-T(0.45) * 6) * 0.3), 0.7, 0.3)
SFX["magic_hit"] = lambda: verb(mix(sweep(1400, 200, 0.4) * np.exp(-T(0.4) * 8) * 0.6, filt(noise(0.4), 500, 5000) * np.exp(-T(0.4) * 12) * 0.5), 0.6, 0.25)
SFX["holy"] = lambda: verb(mix(*[tone(f, 1.5, 2.0, (1, 0.3)) for f in (523, 659, 784, 1047)]) * 0.5, 1.5, 0.45)
SFX["heal"] = lambda: verb(seq([tone(660 + 110 * i, 0.5, 5, (1, 0.3)) for i in range(6)], [0.07] * 6), 1.0, 0.4)
SFX["fire_cast"] = lambda: verb(filt(noise(0.9), 150, 2500) * np.sin(np.pi * T(0.9) / 0.9) ** 0.5 * (1 + 0.5 * np.sin(T(0.9) * 90)), 0.6, 0.2)
SFX["fire_burst"] = lambda: verb(mix(filt(noise(1.2), 60, 1800) * np.exp(-T(1.2) * 3), sweep(90, 40, 1.2) * np.exp(-T(1.2) * 4) * 0.8), 1.0, 0.3)
SFX["ice_cast"] = lambda: verb(mix(*[tone(2000 + rng.random() * 3000, 0.6, 7, (1, 0.2)) for _ in range(6)]) * 0.4
                                + filt(noise(0.6), 3000, 9000) * np.exp(-T(0.6) * 6) * 0.3, 0.8, 0.35)
SFX["ice_shatter"] = lambda: verb(mix(filt(noise(0.7), 1500, 9000) * np.exp(-T(0.7) * 9),
                                      *[tone(1800 + rng.random() * 4000, 0.4, 12, (1,)) * 0.3 for _ in range(8)]), 0.8, 0.3)
SFX["lava"] = lambda: mix(*[np.pad(filt(noise(0.25), 80, 600) * np.exp(-T(0.25) * 14), (int(rng.random() * 1.5 * SR), 0)) for _ in range(9)])
SFX["ground_slam"] = lambda: verb(mix(sweep(90, 30, 1.4) * np.exp(-T(1.4) * 3) * 1.0, filt(noise(1.4), 30, 700) * np.exp(-T(1.4) * 4) * 0.9), 1.2, 0.35)
SFX["roar_big"] = lambda: verb(mix(growl(2.0, 70, 0.9), growl(2.0, 105, 0.7) * 0.6, filt(noise(2.0), 200, 1500) * np.sin(np.pi * T(2.0) / 2.0) * 0.4), 1.6, 0.4)
SFX["growl"] = lambda: growl(0.9, 110, 0.6)
SFX["bark"] = lambda: seq([env(filt((sweep(650, 420, 0.13) + 0.4 * np.sign(sweep(650, 420, 0.13))).astype(np.float32), 300, 3000), 0.005, 0.05)] * 2, [0.22, 0])
SFX["whine"] = lambda: env(sweep(900, 1500, 0.5, 0.5) * (1 + 0.2 * np.sin(T(0.5) * 70)) * np.sin(np.pi * T(0.5) / 0.5), 0.02, 0.1)
SFX["slime"] = lambda: env(filt(sweep(200, 90, 0.35) * (1 + 0.5 * np.sin(T(0.35) * 140)), 80, 1200), 0.01, 0.1)
SFX["bones"] = lambda: mix(*[np.pad(tone(900 + rng.random() * 1400, 0.08, 40, (1, 0.5)), (int(rng.random() * 0.35 * SR), 0)) for _ in range(10)])
SFX["swing"] = lambda: filt(noise(0.28), 500, 3500) * np.sin(np.pi * T(0.28) / 0.28) ** 2
SFX["hit_flesh"] = lambda: mix(filt(noise(0.18), 80, 1500) * np.exp(-T(0.18) * 22), sweep(140, 60, 0.18) * np.exp(-T(0.18) * 18) * 0.7)
SFX["hit_metal"] = lambda: verb(mix(mix(*[tone(f, 0.5, 9, (1, 0.4)) for f in (1250, 1860, 2730)]) * 0.5, filt(noise(0.1), 2000, 8000) * np.exp(-T(0.1) * 30) * 0.4), 0.5, 0.2)
SFX["hit_stone"] = lambda: mix(filt(noise(0.3), 100, 2000) * np.exp(-T(0.3) * 15), sweep(220, 90, 0.3) * np.exp(-T(0.3) * 14) * 0.6)
SFX["mob_death"] = lambda: verb(mix(sweep(300, 70, 0.7) * np.exp(-T(0.7) * 4) * 0.6, filt(noise(0.7), 80, 1200) * np.exp(-T(0.7) * 6) * 0.4), 0.6, 0.2)
SFX["step_grass"] = lambda: filt(noise(0.12), 600, 5000) * np.exp(-T(0.12) * 35) * 0.6
SFX["step_stone"] = lambda: mix(filt(noise(0.08), 300, 3000) * np.exp(-T(0.08) * 50), tone(180, 0.08, 50, (1,)) * 0.3)
SFX["step_snow"] = lambda: filt(noise(0.18), 900, 6000) * np.exp(-T(0.18) * 18) * (1 + np.sin(T(0.18) * 600)) * 0.4
SFX["jump"] = lambda: filt(noise(0.2), 300, 2500) * np.exp(-T(0.2) * 15) * 0.6
SFX["book_open"] = lambda: verb(mix(filt(noise(0.9), 300, 4000) * np.exp(-T(0.9) * 4) * 0.6, filt(noise(0.9), 60, 300) * np.exp(-T(0.9) * 8) * 0.6), 1.2, 0.35)
SFX["page"] = lambda: filt(noise(0.45), 800, 7000) * np.sin(np.pi * T(0.45) / 0.45) ** 1.5 * 0.6
SFX["artifact"] = lambda: verb(mix(*[tone(f, 2.5, 1.2, (1, 0.4, 0.2)) * 0.3 for f in (392, 587, 784, 1175)],
                                   sweep(200, 1200, 2.5, 2) * np.sin(np.pi * T(2.5) / 2.5) * 0.2), 2.0, 0.5)
SFX["heartbeat"] = lambda: seq([sweep(70, 40, 0.15) * np.exp(-T(0.15) * 20), sweep(60, 35, 0.15) * np.exp(-T(0.15) * 20) * 0.7], [0.22, 0])
SFX["wind_gust"] = lambda: filt(noise(3.0), 200, 1600) * np.sin(np.pi * T(3.0) / 3.0) ** 2 * 0.7
SFX["thunder"] = lambda: verb(filt(noise(3.0), 20, 400) * np.exp(-T(3.0) * 1.3) * (1 + filt(noise(3.0), hi=8) * 3), 2.0, 0.5)
SFX["trap"] = lambda: mix(tone(500, 0.15, 25, (1, 0.6, 0.3)), np.pad(filt(noise(0.3), 1000, 6000) * np.exp(-T(0.3) * 10), (int(0.08 * SR), 0)))
SFX["buy"] = lambda: seq([tone(1568, 0.3, 10, (1, 0.5)), tone(2093, 0.5, 8, (1, 0.5))], [0.08, 0])
SFX["anvil"] = lambda: verb(mix(mix(*[tone(f, 1.2, 4, (1, 0.3)) for f in (1460, 2210, 3670)]) * 0.4, filt(noise(0.05), 2000, 8000) * 0.5), 0.8, 0.3)
SFX["arrow"] = lambda: filt(noise(0.35), 1500, 7000) * np.exp(-T(0.35) * 9) * 0.5 + sweep(900, 700, 0.35) * np.exp(-T(0.35) * 12) * 0.1


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    for k, f in SFX.items():
        save(os.path.join(out, k + ".wav"), np.asarray(f(), dtype=np.float32))
    print("sfx", len(SFX))


main()
