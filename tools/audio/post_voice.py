"""Обработка сырой озвучки: нормализация, тембр голоса (Азрак, великаны — ниже и с эхом, рассказчик — зал библиотеки).
Запуск: python tools/audio/post_voice.py <сырые_wav> <проект>/game/audio/voice <проект>/game/data/voice_lines.json
"""
import json, os, sys, wave
import numpy as np

SR = 22050


def read_wav(p):
    with wave.open(p, 'rb') as w:
        sr, ch, sw = w.getframerate(), w.getnchannels(), w.getsampwidth()
        d = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768.0
    if ch > 1:
        d = d.reshape(-1, ch).mean(axis=1)
    return d, sr


def resample(x, sr_from, sr_to):
    if sr_from == sr_to:
        return x
    n = int(len(x) * sr_to / sr_from)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x).astype(np.float32)


def reverb(x, sr, size=0.35, wet=0.25, damp=0.4):
    out = np.copy(x)
    delays = [int(sr * s * size) for s in (0.0297, 0.0371, 0.0411, 0.0437, 0.053, 0.061)]
    tail = np.zeros(len(x) + int(sr * 1.2), dtype=np.float32)
    tail[:len(x)] = x
    acc = np.zeros_like(tail)
    for i, d in enumerate(delays):
        g = 0.72 - i * 0.03
        y = np.zeros_like(tail)
        for k in range(1, 9):
            off = d * k
            if off >= len(tail):
                break
            y[off:] += tail[:len(tail) - off] * (g ** k)
        acc += y
    acc /= len(delays)
    # мягкий фильтр хвоста
    a = damp
    for i in range(1, len(acc)):
        acc[i] = acc[i] * (1 - a) + acc[i - 1] * a
    res = np.zeros_like(tail)
    res[:len(out)] = out * (1 - wet * 0.3)
    res += acc * wet * 2.2
    return res


def pitch_down(x, factor):
    """Сдвиг вниз: растягиваем (медленнее и ниже)."""
    n = int(len(x) * factor)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x).astype(np.float32)


def sub_octave(x, mix=0.35):
    # «гулкость» — добавляем низкий обертон через выпрямление и фильтр
    env = np.abs(x)
    lo = np.copy(x)
    a = 0.92
    for i in range(1, len(lo)):
        lo[i] = lo[i] * (1 - a) + lo[i - 1] * a
    return x + lo * mix * 3.0 + np.tanh(env * 6.0) * x * 0.15


def trim(x, thr=0.004):
    idx = np.where(np.abs(x) > thr)[0]
    if len(idx) == 0:
        return x
    a = max(0, idx[0] - int(SR * 0.05))
    b = min(len(x), idx[-1] + int(SR * 0.25))
    return x[a:b]


def norm(x, peak=0.89):
    m = np.max(np.abs(x)) + 1e-9
    return x * (peak / m)


def write(p, x):
    x = np.clip(x, -1, 1)
    with wave.open(p, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def main():
    src, dst, meta = sys.argv[1], sys.argv[2], sys.argv[3]
    os.makedirs(dst, exist_ok=True)
    lines = json.load(open(meta, encoding='utf-8'))['lines']
    for vid, l in lines.items():
        p = os.path.join(src, vid + '.wav')
        if not os.path.exists(p):
            print('missing', vid)
            continue
        x, sr = read_wav(p)
        x = resample(x, sr, SR)
        x = trim(x)
        v = l['voice']
        if v == 'narrator':
            x = reverb(x, SR, 0.6, 0.18, 0.5)
        elif v == 'azrak':
            x = pitch_down(x, 1.18)
            x = sub_octave(x, 0.4)
            x = reverb(x, SR, 1.4, 0.42, 0.55)
        elif v == 'giant':
            x = pitch_down(x, 1.28)
            x = sub_octave(x, 0.55)
            x = reverb(x, SR, 1.1, 0.35, 0.6)
        elif v in ('elder', 'old_woman'):
            x = reverb(x, SR, 0.3, 0.08, 0.4)
        write(os.path.join(dst, vid + '.wav'), norm(x))
    print('done', len(lines))


main()
