"""Музыка «живыми» инструментами и звуки природы — всё синтезируется здесь, без внешних сэмплов.

    python3 tools/compose_band.py [имена...]   → assets/audio/music/*.ogg и assets/audio/sfx/*.ogg

Инструменты: щипковые струны (Карплус — Стронг), флейта, голос без слов, струнные, колокольчики, калимба, медь,
бас, барабаны. Общий зал — свёртка с затухающим шумом. Ноты: «НОТА:доли», R — пауза; аккорды — словами.
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MUSIC = os.path.join(ROOT, "assets", "audio", "music")
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
RNG = np.random.default_rng(11)

NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8, "Ab": 8,
         "A": 9, "A#": 10, "Bb": 10, "B": 11}


def midi(note):
    return NAMES[note[:-1]] + (int(note[-1]) + 1) * 12


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


CH = {"": (0, 4, 7), "m": (0, 3, 7), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "sus": (0, 5, 7), "dim": (0, 3, 6),
      "5": (0, 7, 12)}


def chord(name, octave=3):
    root = name[:2] if len(name) > 1 and name[1] in "#b" else name[:1]
    kind = name[len(root):]
    base = NAMES[root] + (octave + 1) * 12
    return [base + i for i in CH[kind]]


def lp(x, f, order=2):
    return sosfilt(butter(order, min(f, SR * 0.45), "low", fs=SR, output="sos"), x)


def hp(x, f, order=2):
    return sosfilt(butter(order, f, "high", fs=SR, output="sos"), x)


def bp(x, a, b, order=2):
    return sosfilt(butter(order, [a, b], "band", fs=SR, output="sos"), x)


def adsr(n, a, d, s, r):
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4))
    e *= np.where(t < a, 1, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = min(n, int(r * SR))
    if rel > 1:
        e[-rel:] *= np.linspace(1, 0, rel) ** 1.5
    return e


# ------------------------------------------------------------------ инструменты: (нота MIDI, секунды, громкость) → сигнал

def pluck(m, dur, vel=1.0, bright=0.5, ring=1.6):
    """Гитара / лютня / арфа."""
    f = hz(m)
    n = int((dur + ring) * SR)
    # период с дробной задержкой — иначе высокие ноты фальшивят
    P = SR / f - 0.5
    N = max(2, int(P))
    fr = P - N
    burst = np.zeros(n)
    exc = RNG.uniform(-1, 1, N)
    exc = lfilter([bright, 1 - bright], [1], exc)
    burst[:N] = exc - np.mean(exc)
    rho = 0.001 ** (1 / (f * (0.9 + ring)))
    a = np.zeros(N + 3)
    a[0], a[N], a[N + 1], a[N + 2] = 1, -rho * 0.5 * (1 - fr), -rho * 0.5, -rho * 0.5 * fr
    y = lfilter([1], a, burst)
    y = hp(y, 60)
    fade = np.ones(n)
    k = int(0.25 * SR)
    fade[-k:] = np.linspace(1, 0, k)
    return y * fade * vel * 1.9


def flute(m, dur, vel=1.0):
    f = hz(m)
    n = int((dur + 0.12) * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.18) / 0.3, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    y = np.sin(ph) + 0.32 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph) + 0.04 * np.sin(4 * ph)
    breath = bp(RNG.normal(0, 1, n), max(200, f * 0.9), min(9000, f * 3.2)) * (0.05 + 0.18 * np.exp(-t * 18))
    return (y * 0.5 + breath) * adsr(n, 0.05, 0.3, 0.8, 0.12) * vel * 0.55


def voice(m, dur, vel=1.0):
    """Голос без слов («у-у»)."""
    f = hz(m)
    n = int((dur + 0.25) * SR)
    t = np.arange(n) / SR
    vib = 1 + 0.009 * np.sin(2 * np.pi * 4.8 * t + 0.4) * np.clip((t - 0.25) / 0.5, 0, 1)
    ph = np.cumsum(f * vib) / SR
    saw = 2 * (ph % 1) - 1
    y = bp(saw, 260, 460) * 1.2 + bp(saw, 700, 1050) * 0.5 + bp(saw, 2300, 2900) * 0.08 + 0.35 * np.sin(2 * np.pi * ph)
    return lp(y, 3200) * adsr(n, 0.12, 0.4, 0.85, 0.25) * vel * 0.6


def strings(m, dur, vel=1.0, a=0.22, cut=2200):
    f = hz(m)
    n = int((dur + 0.35) * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for det, p in ((-0.09, 0.1), (0.0, 0.5), (0.08, 0.8)):
        ff = f * 2 ** (det / 12) * (1 + 0.003 * np.sin(2 * np.pi * (4.7 + det * 4) * t + p * 7))
        ph = np.cumsum(ff) / SR + p
        y += 2 * (ph % 1) - 1
    return lp(y / 3, cut) * adsr(n, a, 0.6, 0.85, 0.35) * vel * 0.72


def stacc(m, dur, vel=1.0):
    return strings(m, min(dur, 0.11), vel * 1.4, a=0.012, cut=3000)


def brass(m, dur, vel=1.0):
    f = hz(m)
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    ph = np.cumsum(f * (1 + 0.004 * np.sin(2 * np.pi * 5 * t) * np.clip((t - 0.2) / 0.3, 0, 1))) / SR
    saw = 2 * (ph % 1) - 1 + 0.5 * (2 * ((ph * 1.003) % 1) - 1)
    soft, hard = lp(saw, 700), lp(saw, 2600)
    k = np.clip(t / 0.09, 0, 1) * np.exp(-t * 0.6)
    return (soft * (1 - k) + hard * k) * adsr(n, 0.03, 0.4, 0.78, 0.13) * vel * 0.42


def reed(m, dur, vel=1.0):
    """Дудук / шалмей."""
    f = hz(m)
    n = int((dur + 0.15) * SR)
    t = np.arange(n) / SR
    bend = 2 ** (-0.6 / 12 * np.exp(-t * 14))
    vib = 1 + 0.008 * np.sin(2 * np.pi * 5.0 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    ph = np.cumsum(f * bend * vib) / SR
    sq = np.tanh(3 * np.sin(2 * np.pi * ph) + 0.6)
    return bp(sq, 180, 1900) * adsr(n, 0.05, 0.4, 0.85, 0.15) * vel * 0.34


def bell(m, dur, vel=1.0):
    f = hz(m)
    n = int((dur + 2.0) * SR)
    t = np.arange(n) / SR
    y = sum(a * np.sin(2 * np.pi * f * r * t) * np.exp(-t * d) for r, a, d in ((1, 1, 2.2), (2.0, 0.45, 3.4), (3.01, 0.25, 5), (4.2, 0.15, 8), (5.43, 0.08, 11)))
    return y * np.minimum(1, t / 0.002) * vel * 0.34


def kalimba(m, dur, vel=1.0):
    f = hz(m)
    n = int((dur + 1.0) * SR)
    t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) * np.exp(-t * 4) + 0.35 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 26) + 0.12 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 8)
    return y * np.minimum(1, t / 0.0015) * vel * 0.5


def bass(m, dur, vel=1.0):
    f = hz(m)
    n = int((dur + 0.08) * SR)
    t = np.arange(n) / SR
    y = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) * np.exp(-t * 5) + 0.12 * np.sin(6 * np.pi * f * t) * np.exp(-t * 9)
    return y * adsr(n, 0.008, 0.5, 0.65, 0.08) * vel * 0.46


# ------------------------------------------------------------------ ударные

def dr(kind):
    if kind == "k":  # большой барабан
        n = int(0.5 * SR); t = np.arange(n) / SR
        return np.sin(2 * np.pi * np.cumsum(48 + 90 * np.exp(-t * 34)) / SR) * np.exp(-t * 9) * 1.1
    if kind == "T":  # тайко
        n = int(0.9 * SR); t = np.arange(n) / SR
        y = np.sin(2 * np.pi * np.cumsum(62 + 60 * np.exp(-t * 22)) / SR) * np.exp(-t * 5.5)
        return y * 1.2 + lp(RNG.normal(0, 1, n), 900) * np.exp(-t * 40) * 0.7
    if kind == "t":  # ручной барабан, край
        n = int(0.25 * SR); t = np.arange(n) / SR
        return np.sin(2 * np.pi * np.cumsum(190 + 60 * np.exp(-t * 50)) / SR) * np.exp(-t * 20) * 0.6 + bp(RNG.normal(0, 1, n), 900, 3500) * np.exp(-t * 60) * 0.6
    if kind == "s":
        n = int(0.3 * SR); t = np.arange(n) / SR
        return bp(RNG.normal(0, 1, n), 300, 7000) * np.exp(-t * 17) * 0.55 + np.sin(2 * np.pi * 185 * t) * np.exp(-t * 26) * 0.4
    if kind == "h":  # шейкер
        n = int(0.09 * SR); t = np.arange(n) / SR
        return hp(RNG.normal(0, 1, n), 6000) * np.minimum(1, t / 0.012) * np.exp(-t * 45) * 0.42
    if kind == "j":  # бубен
        n = int(0.22 * SR); t = np.arange(n) / SR
        return hp(RNG.normal(0, 1, n), 5200) * np.exp(-t * 20) * 0.25 * (1 + 0.5 * np.sin(2 * np.pi * 28 * t))
    if kind == "c":  # тарелка
        n = int(2.2 * SR); t = np.arange(n) / SR
        return hp(RNG.normal(0, 1, n), 3500) * np.exp(-t * 2.2) * 0.35
    raise KeyError(kind)


# ------------------------------------------------------------------ сборка

class Song:
    def __init__(self, bpm, beats):
        self.b = 60 / bpm
        self.n = int(beats * self.b * SR)
        self.tail = int(3.0 * SR)
        self.dry = np.zeros((2, self.n + self.tail))
        self.wet = np.zeros((2, self.n + self.tail))

    def put(self, sig, at, pan=0.0, send=0.3, vol=1.0):
        i = int(max(0, at) * self.b * SR)
        sig = sig[: self.n + self.tail - i] * vol
        l, r = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        for ch, g in ((0, l), (1, r)):
            self.dry[ch, i:i + len(sig)] += sig * g
            self.wet[ch, i:i + len(sig)] += sig * g * send

    def melody(self, inst, seq, at=0.0, vol=1.0, pan=0.0, send=0.35, shift=0, legato=0.96, human=0.008):
        pos = at
        for k, tok in enumerate(seq.replace("|", " ").split()):
            note, d = tok.split(":")
            d = float(d)
            if note != "R":
                strong = 1.0 if abs((pos - at) % 1) < 1e-6 else 0.86
                j = RNG.normal(0, human) / self.b
                self.put(inst(midi(note) + shift, d * self.b * legato, strong * RNG.uniform(0.92, 1.0)), pos + j, pan, send, vol)
            pos += d
        return pos

    def arp(self, inst, chords, pattern, step, beats, at=0.0, vol=1.0, pan=0.0, send=0.3, octave=3, hold=None):
        """Перебор: на каждый аккорд — рисунок из номеров нот (4+ — октавой выше)."""
        for ci, name in enumerate(chords):
            notes = chord(name, octave)
            for k in range(int(beats / step)):
                p = pattern[k % len(pattern)]
                if p is None:
                    continue
                m = notes[p % len(notes)] + 12 * (p // len(notes))
                self.put(inst(m, hold or step * self.b * 1.5, (1.0 if k % 4 == 0 else 0.78) * RNG.uniform(0.9, 1.0)),
                         at + ci * beats + k * step + RNG.normal(0, 0.006), pan + 0.12 * ((k % 3) - 1), send, vol)

    def pad(self, inst, chords, beats, at=0.0, vol=1.0, octave=3, send=0.5):
        for ci, name in enumerate(chords):
            for k, m in enumerate(chord(name, octave)):
                self.put(inst(m, beats * self.b, 0.9), at + ci * beats, (-0.5, 0.5, 0.0, 0.3)[k % 4], send, vol)

    def bassline(self, chords, pattern, beats, at=0.0, vol=1.0, inst=bass, octave=2):
        """pattern: (доля, ступень 0/5/8, длительность)."""
        for ci, name in enumerate(chords):
            r = chord(name, octave)[0]
            for pos, iv, d in pattern:
                self.put(inst(r + {0: 0, 5: 7, 8: 12, 1: 1, -1: -1, 3: 3}[iv], d * self.b * 0.95), at + ci * beats + pos, 0, 0.08, vol)

    def drums(self, pattern, step, bars, beats, at=0.0, vol=1.0, send=0.18):
        """pattern — строки «инструмент: рисунок», X — сильно, x — слабо."""
        for kind, row in pattern:
            row = row.replace(" ", "").replace("|", "")
            for bar in range(bars):
                for k in range(int(beats / step)):
                    ch = row[(bar * int(beats / step) + k) % len(row)]
                    if ch in "xXo":
                        g = {"X": 1.0, "x": 0.6, "o": 0.35}[ch] * RNG.uniform(0.9, 1.0)
                        self.put(dr(kind), at + bar * beats + k * step + RNG.normal(0, 0.004), {"h": 0.4, "j": -0.4, "t": 0.2}.get(kind, 0), send, vol * g)

    def render(self, room=1.6, wet=0.9, loud=0.89):
        """Зал + бесшовная петля: хвост последней ноты уходит в начало."""
        n = int(room * SR)
        t = np.arange(n) / SR
        out = np.zeros((2, self.n))
        for ch in (0, 1):
            ir = RNG.normal(0, 1, n) * np.exp(-t * (6.9 / room))
            ir = lp(hp(ir, 200), 5200)
            ir /= np.sqrt(np.sum(ir ** 2))
            y = self.dry[ch] + wet * fftconvolve(self.wet[ch], ir)[: len(self.dry[ch])]
            body, tail = y[: self.n].copy(), y[self.n:]
            body[: len(tail)] += tail
            out[ch] = body
        # мягкое ограничение пиков
        rms = np.sqrt(np.mean(out ** 2)) or 1
        out = np.tanh(out / rms * 0.125 * 1.15) / 1.15
        peak = np.max(np.abs(out))
        return out * min(1.0, loud / peak)


def save(folder, name, data, kbps="72k"):
    data = np.atleast_2d(data)
    pcm = (np.clip(data, -1, 1).T * 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        w = os.path.join(tmp, "a.wav")
        with wave.open(w, "wb") as f:
            f.setnchannels(data.shape[0])
            f.setsampwidth(2)
            f.setframerate(SR)
            f.writeframes(pcm.tobytes())
        dst = os.path.join(folder, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", w, "-c:a", "libvorbis", "-b:a", kbps, dst], check=True)
    print(f"{name}: {data.shape[1] / SR:.1f} с, {os.path.getsize(dst) // 1024} КБ")


# ------------------------------------------------------------------ пьесы

CHILD = ("B4:1 D5:1 G5:1.5 F#5:0.5 | A5:1.5 F#5:0.5 D5:2 | E5:1 G5:1 B5:1.5 A5:0.5 | G5:1 E5:1 C5:2 | "
         "D5:1 B4:1 D5:1 G5:1 | F#5:1.5 E5:0.5 D5:1 A4:1 | C5:1 E5:1 G5:1 E5:1 | D5:3 R:1 | "
         "E5:1.5 F#5:0.5 G5:1 B5:1 | A5:1 G5:1 E5:2 | D5:1 G5:1 B5:1 D6:1 | A5:3 F#5:1 | "
         "E5:1 G5:1 C6:1 B5:1 | B5:1.5 A5:0.5 G5:2 | C5:1 E5:1 A5:1 G5:1 | F#5:2 A5:1 F#5:1")
CHILD_CH = "G D Em C G D C D Em C G D C G Am D".split()


def childhood():
    """Буэна: гитара и флейта. Детство, где всё ещё впереди."""
    s = Song(94, 128)
    for rep in (0, 1):
        o = rep * 64
        s.arp(lambda m, d, v: pluck(m, d, v, 0.45), CHILD_CH, [0, 2, 3, 4, 5, 4, 3, 2], 0.5, 4, at=o, vol=0.4, pan=-0.25)
        s.bassline(CHILD_CH, [(0, 0, 1.8), (2, 5, 1.6)], 4, at=o, vol=0.5)
        s.pad(strings, CHILD_CH, 4, at=o, vol=0.16 + 0.07 * rep, octave=4)
    s.melody(flute, CHILD, 0, vol=0.62, pan=0.15)
    # второй раз: мелодию ведёт гитара, флейта отвечает
    s.melody(lambda m, d, v: pluck(m, d, v, 0.6, 1.2), CHILD, 64, vol=0.75, pan=0.1)
    s.melody(flute, "R:4 | R:2 D5:1 F#5:1 | G5:3 R:1 | R:4 | R:4 | R:2 A5:1 G5:1 | E5:3 R:1 | R:1 F#5:1 A5:2 | R:4 | R:2 C6:1 B5:1 | G5:3 R:1 | R:4 | R:4 | R:2 D5:1 E5:1 | R:4 | A5:2 D6:2",
             64, vol=0.4, pan=0.35)
    s.drums([("h", "o.x.o.x."), ("t", "x...x.o.")], 0.5, 16, 4, at=64, vol=0.35)
    return s.render(1.8)


def home_night():
    """Та же мелодия, что днём, но ночью: колокольчики и тихие струнные."""
    s = Song(68, 64)
    s.melody(bell, CHILD, 0, vol=0.55, shift=0, send=0.6)
    s.pad(strings, CHILD_CH, 4, vol=0.22, octave=3, send=0.7)
    s.arp(lambda m, d, v: pluck(m, d, v, 0.25), CHILD_CH, [0, None, 2, None, 3, None, 2, None], 0.5, 4, vol=0.32, pan=-0.3)
    return s.render(2.6)


LULL = ("A4:1 D5:1 F5:1 | E5:2 D5:1 | C5:1 E5:1 G5:1 | F5:2 E5:1 | D5:1 F5:1 Bb5:1 | A5:2 G5:1 | E5:1 F5:1 E5:1 | A4:3 | "
        "C5:1 F5:1 A5:1 | G5:2 F5:1 | E5:1 G5:1 C6:1 | Bb5:2 A5:1 | F5:1 D5:1 F5:1 | G5:2 F5:1 | E5:1 C#5:1 E5:1 | D5:3")
LULL_CH = "Dm Dm C F Bb F A A F F C C Bb Gm A Dm".split()


def lullaby():
    """Песня соседей — колыбельная супердов. Сначала один голос, потом два."""
    s = Song(76, 96)
    s.melody(voice, LULL, 0, vol=0.7, pan=-0.1, send=0.6)
    s.arp(lambda m, d, v: pluck(m, d, v, 0.3, 2.0), LULL_CH, [0, 2, 3], 1, 3, vol=0.4, pan=0.25, send=0.45)
    s.melody(voice, LULL, 48, vol=0.62, pan=-0.2, send=0.6)
    s.melody(voice, LULL, 48, vol=0.6, pan=0.3, shift=-12, send=0.6)
    s.arp(lambda m, d, v: pluck(m, d, v, 0.35, 2.0), LULL_CH, [0, 2, 3, 4, 3, 2], 0.5, 3, at=48, vol=0.36, pan=0.25, send=0.45)
    s.pad(strings, LULL_CH, 3, at=48, vol=0.24, octave=3, send=0.6)
    s.bassline(LULL_CH, [(0, 0, 2.6)], 3, at=48, vol=0.42)
    return s.render(2.8)


HOL_A = ("B4:1 D5:1 G5:1 | F#5:2 D5:1 | E5:1 G5:1 B5:1 | A5:3 | G5:1 F#5:1 E5:1 | D5:2 B4:1 | C5:1 E5:1 G5:1 | F#5:3 | "
         "B4:1 D5:1 G5:1 | F#5:1 G5:1 A5:1 | B5:2 G5:1 | E5:3 | C5:1 E5:1 A5:1 | G5:1 F#5:1 E5:1 | D5:1 E5:1 F#5:1 | G5:3")
HOL_B = ("D6:1 B5:1 G5:1 | C6:2 A5:1 | B5:1 G5:1 E5:1 | A5:3 | G5:1 A5:1 B5:1 | C6:1 B5:1 A5:1 | G5:2 E5:1 | D5:3 | "
         "D6:1 B5:1 G5:1 | C6:2 A5:1 | B5:1 A5:1 G5:1 | E5:3 | C5:1 E5:1 G5:1 | B5:1 A5:1 F#5:1 | G5:3 | G5:2 R:1")
HOL_ACH = "G D Em D C G Am D G D Em C Am C D G".split()
HOL_BCH = "G Am Em D C Am Em G G Am Em C Am D G G".split()


def holiday():
    """Праздник из прошлой жизни: вальс колокольчиков. Начинается той же мелодией, что и детство в Буэне."""
    s = Song(132, 192)
    box = lambda m, d, v: kalimba(m, d, v)
    gtr = lambda m, d, v: pluck(m, d, v, 0.4, 1.8)
    # первый круг: шкатулка и гитара
    s.melody(bell, HOL_A, 0, vol=0.5, pan=0.1, send=0.6)
    s.arp(gtr, HOL_ACH, [0, 2, 3, 4, 3, 2], 0.5, 3, vol=0.34, pan=-0.25)
    s.pad(strings, HOL_ACH, 3, vol=0.12, octave=4, send=0.6)
    s.melody(flute, HOL_B, 48, vol=0.5, pan=0.15)
    s.melody(box, HOL_B, 48, vol=0.24, pan=-0.3, shift=-12)
    s.arp(gtr, HOL_BCH, [0, 2, 3, 4, 3, 2], 0.5, 3, at=48, vol=0.36, pan=-0.25)
    s.pad(strings, HOL_BCH, 3, at=48, vol=0.18, octave=4, send=0.6)
    s.bassline(HOL_BCH, [(0, 0, 1.6)], 3, at=48, vol=0.42)
    # второй круг: вся семья за столом
    s.melody(voice, HOL_A, 96, vol=0.5, pan=-0.12, send=0.6)
    s.melody(bell, HOL_A, 96, vol=0.34, pan=0.3, shift=12, send=0.65)
    s.arp(gtr, HOL_ACH, [0, 2, 3, 4, 5, 4], 0.5, 3, at=96, vol=0.38, pan=-0.25)
    s.pad(strings, HOL_ACH, 3, at=96, vol=0.24, octave=4, send=0.6)
    s.bassline(HOL_ACH, [(0, 0, 0.9), (1, 5, 0.8), (2, 8, 0.8)], 3, at=96, vol=0.42)
    s.melody(flute, HOL_B, 144, vol=0.42, pan=0.2)
    s.melody(voice, HOL_B, 144, vol=0.4, pan=-0.2, shift=-12, send=0.6)
    s.melody(bell, HOL_B, 144, vol=0.26, pan=0.4, send=0.65)
    s.arp(gtr, HOL_BCH, [0, 2, 3, 4, 5, 4], 0.5, 3, at=144, vol=0.36, pan=-0.25)
    s.pad(strings, HOL_BCH, 3, at=144, vol=0.24, octave=4, send=0.6)
    s.bassline(HOL_BCH, [(0, 0, 0.9), (1, 5, 0.8), (2, 8, 0.8)], 3, at=144, vol=0.42)
    s.drums([("h", "xooxoo"), ("t", "o.....")], 0.5, 32, 3, at=96, vol=0.3)
    return s.render(2.2)


def city_dance():
    """Рынок большого города: лютня, дудочка и бубен, 6/8."""
    s = Song(126, 96)
    ch = "D A Bm G D A G A D A Bm F#m G D A D".split()
    mel = ("F#5:1 A5:0.5 F#5:1 D5:0.5 | E5:1 C#5:0.5 A4:1.5 | B4:1 D5:0.5 F#5:1 E5:0.5 | D5:1.5 B4:1.5 | "
           "F#5:1 A5:0.5 F#5:1 D5:0.5 | E5:1 F#5:0.5 A5:1.5 | B5:1 A5:0.5 G5:1 B5:0.5 | A5:3 | "
           "D6:1 A5:0.5 F#5:1 A5:0.5 | C#6:1 A5:0.5 E5:1.5 | B5:1 F#5:0.5 D5:1 F#5:0.5 | A5:1.5 C#5:1.5 | "
           "B4:1 D5:0.5 G5:1 B5:0.5 | A5:1 F#5:0.5 D5:1.5 | E5:1 G5:0.5 F#5:1 E5:0.5 | D5:3")
    for rep in (0, 1):
        o = rep * 48
        s.arp(lambda m, d, v: pluck(m, d, v, 0.7, 0.9), ch, [0, 2, 3, 1, 3, 2], 0.5, 3, at=o, vol=0.5, pan=-0.3)
        s.bassline(ch, [(0, 0, 1.4), (1.5, 5, 1.3)], 3, at=o, vol=0.55)
        s.drums([("t", "X.x.x.x.x.x."), ("j", "..x..xX.x..x"), ("h", "o.oo.oo.oo.o")], 0.25, 16, 3, at=o, vol=0.45)
    s.melody(lambda m, d, v: pluck(m, d, v, 0.75, 0.8), mel, 0, vol=0.8, pan=0.2)
    s.melody(flute, mel, 48, vol=0.55, pan=0.2, shift=0, legato=0.8)
    s.melody(lambda m, d, v: pluck(m, d, v, 0.6, 0.8), mel, 48, vol=0.42, pan=-0.1, shift=-12)
    return s.render(1.3)


def wastes():
    """Пустоши: гул земли, рамочный барабан, дудук."""
    s = Song(80, 96)
    for i in range(12):
        s.put(strings(midi("A2"), 8 * s.b, 0.8, 1.2, 700), i * 8, -0.3, 0.5, 0.55)
        s.put(strings(midi("E3"), 8 * s.b, 0.6, 1.6, 900), i * 8, 0.3, 0.5, 0.36)
    mel = ("A4:3 Bb4:1 | C5:2 Bb4:1 A4:1 | G4:3 A4:1 | A4:4 | R:4 | C5:2 D5:1 E5:1 | F5:3 E5:1 | D5:1 C5:1 Bb4:2 | A4:4 | R:4 | "
           "E5:3 F5:1 | E5:1 D5:1 C5:2 | D5:2 Bb4:2 | C5:1 Bb4:1 A4:2 | G4:2 Bb4:2 | A4:4 | R:4 | R:4 | "
           "A5:3 G5:1 | F5:2 E5:2 | D5:1 E5:1 F5:1 D5:1 | E5:4 | C5:2 Bb4:2 | A4:4")
    s.melody(reed, mel, 0, vol=0.62, send=0.6, pan=0.1)
    s.drums([("T", "X.......x......."), ("t", "....x.x...x...xo"), ("h", "o...o...o...o...")], 0.25, 24, 4, vol=0.5, send=0.35)
    s.arp(lambda m, d, v: pluck(m, d, v, 0.35, 1.5), ["Am", "Am", "Bb", "Am"] * 6, [0, None, None, 2, None, 3, None, None], 0.5, 4, vol=0.4, pan=-0.35, octave=3)
    return s.render(2.6)


def rainwood():
    """Великий лес: калимба, капли и мягкие барабаны."""
    s = Song(104, 128)
    ch = "C Am F G C Em F G Am F C G F Em F G".split()
    a = "E5:1 G5:0.5 C6:0.5 R:1 A5:1 | G5:1 E5:1 R:2 | F5:1 A5:0.5 C6:0.5 R:1 A5:1 | G5:2 D5:1 E5:1 | " \
        "E5:1 G5:0.5 C6:0.5 R:1 D6:1 | B5:1 G5:1 E5:2 | A5:1 G5:1 F5:1 E5:1 | D5:3 R:1 | " \
        "C6:1.5 B5:0.5 A5:1 E5:1 | F5:1 A5:1 C6:2 | G5:1.5 E5:0.5 C5:1 E5:1 | D5:1 G5:1 B5:2 | " \
        "A5:1 C6:1 A5:1 F5:1 | G5:1 B5:1 G5:1 E5:1 | F5:1 E5:1 D5:1 C5:1 | D5:2 G5:2"
    for rep in (0, 1):
        o = rep * 64
        s.arp(kalimba, ch, [0, 3, 2, 4, 1, 3, 2, 5], 0.5, 4, at=o, vol=0.42, pan=-0.3, octave=4)
        s.bassline(ch, [(0, 0, 1.4), (1.5, 0, 0.4), (2, 5, 1.6)], 4, at=o, vol=0.5)
        s.drums([("t", "x..x..x.x..x.x.."), ("h", "o.xoo.xoo.xoo.xo")], 0.25, 16, 4, at=o, vol=0.4)
        s.pad(strings, ch, 4, at=o, vol=0.14, octave=3)
    s.melody(kalimba, a, 0, vol=0.75, pan=0.2, send=0.5)
    s.melody(flute, a, 64, vol=0.5, pan=0.15, send=0.5)
    s.melody(kalimba, a, 64, vol=0.4, pan=-0.1, shift=12, send=0.5)
    return s.render(2.0)


def battle_wild():
    """Бой на диких землях: тайко, низкие струны, шалмей."""
    s = Song(144, 128)
    ch = "Em Em F Em Em G F Em Am Em F Em Am C F E".split()
    ost = [0, 0, 3, 0, 1, 0, 3, 2]
    mel = ("E5:1.5 F5:0.5 E5:1 D5:1 | E5:3 R:1 | F5:1.5 G5:0.5 F5:1 C5:1 | E5:3 R:1 | "
           "G5:1.5 A5:0.5 B5:1 G5:1 | A5:1 G5:1 D5:2 | F5:1 E5:1 D5:1 C5:1 | E5:3 B4:1 | "
           "C6:1.5 B5:0.5 A5:1 E5:1 | G5:1 E5:1 B4:2 | A5:1 G5:1 F5:1 A5:1 | G5:1 F5:0.5 E5:0.5 E5:2 | "
           "A5:1 C6:1 E6:1 C6:1 | G5:1 C6:1 E5:2 | F5:1 A5:1 C6:1 A5:1 | G#5:2 B5:2")
    for rep in (0, 1):
        o = rep * 64
        s.arp(stacc, ch, ost, 0.5, 4, at=o, vol=0.7, octave=3, send=0.2, hold=0.1)
        s.bassline(ch, [(0, 0, 0.9), (1, 0, 0.4), (1.5, 0, 0.9), (2.5, 8, 0.4), (3, 5, 0.9)], 4, at=o, vol=0.75)
        s.drums([("T", "X..x..X...x.X.x."), ("t", "..x..x..x..x..xx"), ("j", "....X.......X..."), ("h", "xoxoxoxoxoxoxoxo")], 0.25, 16, 4, at=o, vol=0.62)
        s.put(dr("c"), o, 0, 0.4, 0.5)
        s.put(dr("c"), o + 32, 0, 0.4, 0.4)
    s.melody(reed, mel, 0, vol=0.7, pan=0.1)
    s.melody(brass, mel, 64, vol=0.6, pan=-0.05, shift=-12)
    s.melody(reed, mel, 64, vol=0.42, pan=0.25)
    s.pad(strings, ch, 4, at=64, vol=0.2, octave=4)
    return s.render(1.2, 0.7)


def battle_steel():
    """Бой взрослых глав: быстрые струнные и медь."""
    s = Song(156, 128)
    ch = "Cm Cm Ab Bb Cm Eb Fm G Ab Bb Cm Cm Ab Bb G G".split()
    mel = ("G5:1.5 Eb5:0.5 C5:1 D5:1 | Eb5:1.5 F5:0.5 G5:2 | Ab5:1.5 G5:0.5 Eb5:1 C5:1 | D5:1 F5:1 Bb5:2 | "
           "G5:1.5 Eb5:0.5 C5:1 G5:1 | Bb5:1.5 Ab5:0.5 G5:2 | Ab5:1 G5:1 F5:1 Eb5:1 | D5:3 G4:1 | "
           "C5:1 Eb5:1 Ab5:1.5 G5:0.5 | F5:1 Bb5:1 D6:2 | C6:1.5 Bb5:0.5 G5:1 Eb5:1 | G5:3 R:1 | "
           "C6:1 Ab5:1 Eb5:1 Ab5:1 | D6:1 Bb5:1 F5:1 Bb5:1 | B5:1.5 C6:0.5 D6:1 B5:1 | G5:4")
    for rep in (0, 1):
        o = rep * 64
        s.arp(stacc, ch, [0, 2, 3, 2, 0, 2, 3, 2], 0.5, 4, at=o, vol=0.62, octave=4, pan=-0.25, send=0.2, hold=0.1)
        s.arp(stacc, ch, [0, 0, 0, 0], 0.5, 4, at=o, vol=0.6, octave=3, pan=0.25, send=0.15, hold=0.1)
        s.bassline(ch, [(k * 0.5, 0 if k % 4 else 0, 0.45) for k in range(8)], 4, at=o, vol=0.62)
        s.drums([("k", "X...x.x.X...x..."), ("s", "....X.......X..x"), ("h", "x.xox.xox.xox.xo"), ("T", "X.............x.")], 0.25, 16, 4, at=o, vol=0.6)
        s.put(dr("c"), o, 0, 0.4, 0.55)
        s.put(dr("c"), o + 32, 0, 0.4, 0.45)
    s.melody(brass, mel, 0, vol=0.72, pan=0.05, shift=-12)
    s.melody(strings, mel, 64, vol=0.62, pan=0.1)
    s.melody(brass, mel, 64, vol=0.55, pan=-0.1, shift=-12)
    s.pad(strings, ch, 4, vol=0.18, octave=4)
    s.pad(voice, ch, 4, at=64, vol=0.16, octave=4)
    return s.render(1.3, 0.75)


def boss_dread():
    """Большой враг: хор, тайко, медь."""
    s = Song(138, 128)
    ch = "Dm Dm Bb A Dm F Gm A Bb C Dm Dm Gm Bb A A".split()
    mel = ("D5:3 C5:0.5 D5:0.5 | F5:2 E5:1 D5:1 | D5:1.5 F5:0.5 Bb5:2 | A5:3 R:1 | "
           "A5:1.5 G5:0.5 F5:1 D5:1 | C5:1 F5:1 A5:2 | Bb5:1 A5:1 G5:1 Bb5:1 | A5:3 C#5:1 | "
           "D5:1 F5:1 Bb5:1 D6:1 | C6:1.5 Bb5:0.5 A5:1 G5:1 | F5:1 A5:1 D6:2 | A5:3 R:1 | "
           "G5:1 Bb5:1 D6:1.5 C6:0.5 | Bb5:1 F5:1 D5:2 | E5:1 A5:1 C#6:1 E6:1 | C#6:4")
    for rep in (0, 1):
        o = rep * 64
        s.pad(voice, ch, 4, at=o, vol=0.3, octave=3, send=0.7)
        s.arp(stacc, ch, [0, 3, 2, 3, 1, 3, 2, 3], 0.5, 4, at=o, vol=0.6, octave=3, send=0.25, hold=0.1)
        s.bassline(ch, [(0, 0, 1.4), (1.5, 0, 0.45), (2, 0, 1.4), (3.5, 8, 0.45)], 4, at=o, vol=0.8)
        s.drums([("T", "X.....x.X...x.x."), ("k", "X.......X......."), ("s", "............X..."), ("t", "..x.x..x..x.x.xx")], 0.25, 16, 4, at=o, vol=0.66, send=0.3)
        for q in (0, 32):
            s.put(dr("c"), o + q, 0, 0.5, 0.55)
    s.melody(brass, mel, 0, vol=0.75, shift=-12, send=0.45)
    s.melody(brass, mel, 64, vol=0.66, shift=-12, send=0.45, pan=-0.15)
    s.melody(strings, mel, 64, vol=0.5, pan=0.2, send=0.45)
    s.melody(voice, mel, 64, vol=0.32, pan=0.0, send=0.6)
    return s.render(1.9, 0.85)


def journey():
    """Дорога: гитара боем, флейта, шаг за шагом."""
    s = Song(112, 128)
    ch = "C G Am F C G F G Am Em F C Dm Am F G".split()
    mel = ("G4:1 C5:1 E5:1.5 D5:0.5 | D5:2 B4:1 G4:1 | C5:1 E5:1 A5:1.5 G5:0.5 | F5:3 E5:1 | "
           "E5:1 G5:1 C6:1.5 B5:0.5 | B5:1 G5:1 D5:2 | A5:1 G5:1 F5:1 A5:1 | G5:3 R:1 | "
           "C6:1.5 B5:0.5 A5:2 | G5:1 E5:1 B4:2 | A4:1 C5:1 F5:1 A5:1 | G5:3 E5:1 | "
           "F5:1.5 E5:0.5 D5:1 F5:1 | E5:1 A5:1 C6:2 | A5:1 F5:1 C5:1 F5:1 | D5:2 G5:2")
    for rep in (0, 1):
        o = rep * 64
        for ci, name in enumerate(ch):
            for k, (pos, v) in enumerate(((0, 1), (1, 0.7), (1.5, 0.55), (2, 0.85), (3, 0.7), (3.5, 0.55))):
                for q, m in enumerate(chord(name, 3) + [chord(name, 3)[0] + 12]):
                    s.put(pluck(m, 0.5, v * 0.8, 0.55, 0.7), o + ci * 4 + pos + q * 0.018 * (1 if k % 2 == 0 else -1) + 0.03, -0.25, 0.2, 0.26)
        s.bassline(ch, [(0, 0, 0.9), (2, 5, 0.9), (3, 0, 0.5)], 4, at=o, vol=0.55)
        s.drums([("t", "X...x.x.x...x..o"), ("h", "..x...x...x...xo")], 0.25, 16, 4, at=o, vol=0.42)
    s.melody(flute, mel, 0, vol=0.6, pan=0.15)
    s.melody(strings, mel, 64, vol=0.5, pan=0.1)
    s.melody(flute, mel, 64, vol=0.36, pan=0.3, shift=12)
    return s.render(1.5)


# ------------------------------------------------------------------ природа

def loopable(y, fade=1.5):
    """Склеить конец с началом без щелчка."""
    k = int(fade * SR)
    out = y[:-k].copy()
    w = np.linspace(0, 1, k)
    out[:k] = y[:k] * np.sqrt(w) + y[-k:] * np.sqrt(1 - w)
    return out / (np.max(np.abs(out)) or 1) * 0.7


def crickets():
    n = 14 * SR
    t = np.arange(n) / SR
    y = np.zeros(n)
    for f, rate, ph, a in ((4300, 2.1, 0.0, 1.0), (4700, 1.7, 0.4, 0.7), (3900, 2.6, 0.8, 0.5), (5200, 1.3, 0.2, 0.35)):
        gate = (np.sin(2 * np.pi * rate * t + ph * 6) > 0.35).astype(float)
        gate = lp(gate, 30)
        trill = 0.5 + 0.5 * np.sin(2 * np.pi * 34 * t + ph)
        y += a * np.sin(2 * np.pi * f * t) * gate * trill
    return loopable(y * 0.4 + lp(RNG.normal(0, 1, n), 500) * 0.12)


def campfire():
    n = 12 * SR
    y = lp(RNG.normal(0, 1, n), 420) * 0.5 * (1 + 0.4 * lp(RNG.normal(0, 1, n), 2) * 60)
    for _ in range(150):
        i = RNG.integers(0, n - 4000)
        k = int(RNG.integers(200, 1400))
        y[i:i + k] += bp(RNG.normal(0, 1, k + 64), 900, 6000)[:k] * np.exp(-np.arange(k) / (k * 0.18)) * RNG.uniform(0.3, 1.6)
    return loopable(y)


def blizzard():
    n = 16 * SR
    t = np.arange(n) / SR
    base = RNG.normal(0, 1, n)
    y = bp(base, 250, 900) * (0.6 + 0.4 * np.sin(2 * np.pi * t / 8)) + bp(base, 900, 2200) * 0.5 * (0.5 + 0.5 * np.sin(2 * np.pi * t / 5.3 + 1)) ** 2
    whistle = np.sin(2 * np.pi * np.cumsum(760 + 120 * np.sin(2 * np.pi * t / 8)) / SR) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 8 - 1)) ** 4 * 0.05
    return loopable(y + whistle)


def cave_drip():
    n = 15 * SR
    y = lp(RNG.normal(0, 1, n), 160) * 0.6
    for _ in range(16):
        i = RNG.integers(0, n - SR)
        k = SR // 2
        t = np.arange(k) / SR
        f = RNG.uniform(900, 1900)
        d = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.5 * np.exp(-t * 60))) / SR) * np.exp(-t * 22) * RNG.uniform(0.3, 0.9)
        for e, g in ((0, 1), (0.13, 0.4), (0.27, 0.18)):
            j = i + int(e * SR)
            if j + k < n:
                y[j:j + k] += d * g
    return loopable(y)


def crowd():
    n = 16 * SR
    y = np.zeros(n)
    for v in range(14):
        f0 = RNG.uniform(95, 230)
        t = np.arange(n) / SR
        syl = lp((lp(RNG.normal(0, 1, n), 3.2) > 0).astype(float), 9)
        ph = np.cumsum(f0 * (1 + 0.08 * lp(RNG.normal(0, 1, n), 2) * 40)) / SR
        saw = 2 * (ph % 1) - 1
        a, b = RNG.uniform(320, 700), RNG.uniform(1000, 1900)
        y += (bp(saw, a * 0.85, a * 1.2) + 0.5 * bp(saw, b * 0.9, b * 1.12)) * syl * RNG.uniform(0.4, 1)
    return loopable(lp(y, 2400) + lp(RNG.normal(0, 1, n), 700) * 0.25)


def chapter_sting():
    """Короткая заставка главы: арфа вверх, колокол и струнные."""
    s = Song(100, 8)
    for k, nn in enumerate("D4 A4 D5 F#5 A5 D6".split()):
        s.put(pluck(midi(nn), 1.2, 0.9, 0.5, 2.0), k * 0.14, -0.4 + k * 0.16, 0.5, 0.8)
    for m in ("D3", "A3", "D4", "F#4"):
        s.put(strings(midi(m), 3.2, 0.9, 0.5), 0.5, 0, 0.6, 0.55)
    s.put(bell(midi("D5"), 2.5), 0.95, 0.2, 0.6, 0.6)
    s.put(bell(midi("A5"), 2.5), 1.4, -0.2, 0.6, 0.35)
    y = s.dry[:, :int(5 * SR)] + 0.0
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    out = []
    for c in (0, 1):
        ir = lp(RNG.normal(0, 1, n) * np.exp(-t * 2.9), 5000)
        ir /= np.sqrt(np.sum(ir ** 2))
        out.append(y[c] + fftconvolve(s.wet[c], ir)[: y.shape[1]] * 0.9)
    m = (out[0] + out[1]) / 2
    m[-SR:] *= np.linspace(1, 0, SR)
    return m / np.max(np.abs(m)) * 0.8


def card():
    """Карта скользнула по столу."""
    n = int(0.16 * SR)
    t = np.arange(n) / SR
    x = bp(RNG.normal(0, 1, n), 1800, 7000) * np.exp(-((t - 0.035) / 0.028) ** 2)
    x += bp(RNG.normal(0, 1, n), 300, 1200) * np.exp(-((t - 0.075) / 0.012) ** 2) * 0.8  # шлепок о дерево
    return x / np.max(np.abs(x)) * 0.7


def bubble():
    """Пузырь лопнул в котле."""
    n = int(0.22 * SR)
    t = np.arange(n) / SR
    f = 260 + 700 * (t / 0.12) ** 1.6
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-((t - 0.06) / 0.035) ** 2)
    x += 0.5 * np.roll(x, int(0.07 * SR)) * 0.8
    return x / np.max(np.abs(x)) * 0.6


def page():
    """Шелест страницы."""
    n = int(0.34 * SR)
    t = np.arange(n) / SR
    env = np.exp(-((t - 0.09) / 0.05) ** 2) + 0.7 * np.exp(-((t - 0.21) / 0.04) ** 2)
    x = bp(RNG.normal(0, 1, n), 2500, 9000) * env * (0.6 + 0.4 * np.abs(lp(RNG.normal(0, 1, n), 90)) / 0.05).clip(0, 1.6)
    return x / np.max(np.abs(x)) * 0.5


TRACKS = {f.__name__: f for f in (childhood, home_night, lullaby, holiday, city_dance, wastes, rainwood, battle_wild, battle_steel, boss_dread, journey)}
NATURE = {f.__name__: f for f in (crickets, campfire, blizzard, cave_drip, crowd, chapter_sting, card, bubble, page)}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, f in TRACKS.items():
        if not want or name in want:
            save(MUSIC, name, f())
    for name, f in NATURE.items():
        if not want or name in want:
            save(SFX, name, f(), "64k")
