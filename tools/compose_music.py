"""Своя чиптюн-музыка: синтез в духе 8-бит, без внешних сэмплов.
Глава 14 (Асура): asura, asura_battle, sky. Глава 15 (Демонический континент): demon_land, immortal. Финал: finale, epilogue.

Запуск: python3 tools/compose_music.py  → assets/audio/music/*.ogg

Каналы как у старых приставок: два «квадрата» (мелодия и гармония), «треугольник» (бас) и шум (барабаны).
Ноты записаны строками «НОТА:длительность» (в долях такта-четверти), R — пауза.
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "audio", "music")

NAMES = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
         "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def freq(note):
    name, octave = note[:-1], int(note[-1])
    n = NAMES[name] + (octave + 1) * 12
    return 440.0 * 2 ** ((n - 69) / 12)


def parse(seq):
    out = []
    for tok in seq.split():
        n, d = tok.split(":")
        out.append((None if n == "R" else n, float(d)))
    return out


def env(n, a=0.01, d=0.08, s=0.6, r=0.06):
    t = np.arange(n) / SR
    e = np.ones(n) * s
    ai = int(a * SR)
    di = int(d * SR)
    ri = int(r * SR)
    if ai > 0:
        e[:ai] = np.linspace(0, 1, ai)
    if di > 0 and ai + di < n:
        e[ai:ai + di] = np.linspace(1, s, di)
    if ri > 0 and ri < n:
        e[-ri:] *= np.linspace(1, 0, ri)
    return e


def square(f, n, duty=0.25):
    t = np.arange(n) / SR
    return np.where((t * f) % 1.0 < duty, 1.0, -1.0)


def triangle(f, n):
    t = np.arange(n) / SR
    return 2 * np.abs(2 * ((t * f) % 1.0) - 1) - 1


def render(notes, bpm, wave_fn, vol, envelope=None, vibrato=0.0):
    beat = 60.0 / bpm
    total = int(sum(d for _, d in notes) * beat * SR) + SR
    buf = np.zeros(total)
    pos = 0
    for note, d in notes:
        n = int(d * beat * SR)
        if note:
            f = freq(note)
            if vibrato:
                # лёгкое вибрато на длинных нотах
                t = np.arange(n) / SR
                f = f * (1 + vibrato * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.25, 0, 1))
                ph = np.cumsum(f) / SR
                if wave_fn is triangle:
                    sig = 2 * np.abs(2 * (ph % 1.0) - 1) - 1
                else:
                    sig = np.where(ph % 1.0 < 0.25, 1.0, -1.0)
            else:
                sig = wave_fn(f, n)
            e = (envelope or env)(n)
            buf[pos:pos + n] += sig * e * vol
        pos += n
    return buf[:pos]


def drums(pattern, bpm, bars, vol=0.22, seed=7):
    """pattern: строка из 16 символов на такт: k — бочка, s — малый, h — хэт, . — пусто."""
    rng = np.random.default_rng(seed)
    step = 60.0 / bpm / 4
    n = int(step * SR)
    out = []
    for _ in range(bars):
        for ch in pattern:
            seg = np.zeros(n)
            if ch == "k":
                t = np.arange(n) / SR
                f = 120 * np.exp(-t * 30) + 45
                seg = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 18) * 1.2
            elif ch == "s":
                seg = rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / SR * 22) * 0.9
            elif ch == "h":
                seg = rng.uniform(-1, 1, n) * np.exp(-np.arange(n) / SR * 70) * 0.35
            out.append(seg * vol)
    return np.concatenate(out)


def mix(*tracks):
    n = max(len(t) for t in tracks)
    out = np.zeros(n)
    for t in tracks:
        out[:len(t)] += t
    peak = np.max(np.abs(out)) or 1
    return out / peak * 0.85


def save(name, data):
    os.makedirs(OUT, exist_ok=True)
    pcm = (np.clip(data, -1, 1) * 32767).astype(np.int16)
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, name + ".wav")
        with wave.open(wav, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        dst = os.path.join(OUT, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-b:a", "64k", dst], check=True)
    print(name, round(len(data) / SR, 1), "c")


def arp(chords, pattern, octave_shift=0, dur=0.5):
    """Арпеджио по аккордам: chords — список нот аккорда на такт, pattern — индексы нот."""
    out = []
    for ch in chords:
        for i in pattern:
            note = ch[i % len(ch)]
            if octave_shift:
                note = note[:-1] + str(int(note[-1]) + octave_shift)
            out.append(f"{note}:{dur}")
    return " ".join(out)


# ---------------------------------------------------------------------- Асура: торжественная тема столицы

def asura():
    bpm = 104
    lead = (
        # A: величаво
        "D5:1 F#5:0.5 A5:0.5 D6:1.5 C#6:0.5 "
        "B5:1 G5:1 A5:1.5 R:0.5 "
        "A5:1 B5:0.5 A5:0.5 G5:1 F#5:1 "
        "E5:1.5 F#5:0.5 D5:2 "
        "F#5:1 A5:0.5 F#5:0.5 B5:1.5 A5:0.5 "
        "G5:1 B5:1 E6:1.5 D6:0.5 "
        "C#6:1 A5:0.5 B5:0.5 C#6:1 E6:1 "
        "D6:3 R:1 "
        # B: средняя часть, мягче
        "B5:1 A5:0.5 G5:0.5 F#5:1 E5:1 "
        "A5:1.5 G5:0.5 F#5:2 "
        "G5:1 F#5:0.5 E5:0.5 D5:1 B4:1 "
        "C#5:1.5 E5:0.5 A5:2 "
        "B5:1 C#6:0.5 D6:0.5 E6:1 D6:1 "
        "C#6:1 B5:1 A5:1.5 G5:0.5 "
        "F#5:1 E5:0.5 F#5:0.5 G5:1 C#5:1 "
        "D5:3 R:1"
    )
    chords = [
        ["D4", "F#4", "A4"], ["G3", "B3", "D4"], ["A3", "C#4", "E4"], ["D4", "F#4", "A4"],
        ["B3", "D4", "F#4"], ["G3", "B3", "E4"], ["A3", "C#4", "E4"], ["D4", "F#4", "A4"],
        ["E4", "G4", "B4"], ["D4", "F#4", "A4"], ["G3", "B3", "D4"], ["A3", "C#4", "E4"],
        ["G3", "B3", "E4"], ["A3", "C#4", "E4"], ["G3", "B3", "C#4"], ["D4", "F#4", "A4"],
    ]
    bass_notes = ["D3", "G2", "A2", "D3", "B2", "G2", "A2", "D3", "E3", "D3", "G2", "A2", "E2", "A2", "A2", "D3"]
    bass = " ".join(f"{b}:1 {b}:0.5 {b[:-1] + str(int(b[-1]) + 1)}:0.5 {b}:1 {b}:1" for b in bass_notes)
    harmony = arp(chords, [0, 1, 2, 1, 0, 1, 2, 1], dur=0.5)
    l = render(parse(lead), bpm, square, 0.32, envelope=lambda n: env(n, 0.01, 0.1, 0.55, 0.05), vibrato=0.004)
    h = render(parse(harmony), bpm, lambda f, n: square(f, n, 0.125), 0.12, envelope=lambda n: env(n, 0.005, 0.05, 0.4, 0.03))
    b = render(parse(bass), bpm, triangle, 0.45)
    d = drums("k...s...k.k.s...", bpm, 16, 0.2)
    song = mix(l, h, b, d)
    save("asura", np.concatenate([song, song]))


# ---------------------------------------------------------------------- бой в Асуре: Обер, Рейда, рыцари

def asura_battle():
    bpm = 150
    lead = (
        "E5:0.5 E5:0.5 G5:0.5 E5:0.5 B5:1 A5:0.5 G5:0.5 "
        "C6:1 B5:0.5 A5:0.5 G5:1 E5:1 "
        "D5:0.5 F#5:0.5 A5:0.5 D6:0.5 C6:1 B5:1 "
        "D#5:1 F#5:1 B5:1.5 R:0.5 "
        "E5:0.5 G5:0.5 B5:0.5 E6:0.5 D6:1 B5:1 "
        "C6:0.5 B5:0.5 A5:0.5 G5:0.5 A5:1 E5:1 "
        "F#5:0.5 G5:0.5 A5:0.5 B5:0.5 C6:1 D#6:1 "
        "E6:2 B5:1 R:1 "
        "A5:1 C6:0.5 E6:0.5 D6:1 C6:1 "
        "B5:1 G5:0.5 E5:0.5 G5:1 B5:1 "
        "A5:0.5 B5:0.5 C6:0.5 A5:0.5 F#5:1 D#5:1 "
        "E5:3 R:1"
    )
    bass_roots = ["E2", "C2", "D2", "B1", "E2", "A1", "B1", "E2", "A1", "E2", "B1", "E2"]
    bass = " ".join(" ".join(f"{r}:0.5 {r[:-1] + str(int(r[-1]) + 1)}:0.5" for _ in range(4)) for r in bass_roots)
    chords = [["E4", "G4", "B4"], ["C4", "E4", "G4"], ["D4", "F#4", "A4"], ["B3", "D#4", "F#4"],
              ["E4", "G4", "B4"], ["A3", "C4", "E4"], ["B3", "D#4", "F#4"], ["E4", "G4", "B4"],
              ["A3", "C4", "E4"], ["E4", "G4", "B4"], ["B3", "D#4", "F#4"], ["E4", "G4", "B4"]]
    harmony = arp(chords, [0, 2, 1, 2, 0, 2, 1, 2], dur=0.5)
    l = render(parse(lead), bpm, square, 0.3, envelope=lambda n: env(n, 0.005, 0.06, 0.6, 0.03))
    h = render(parse(harmony), bpm, lambda f, n: square(f, n, 0.5), 0.09, envelope=lambda n: env(n, 0.003, 0.04, 0.3, 0.02))
    b = render(parse(bass), bpm, triangle, 0.5)
    d = drums("k.h.s.h.k.k.s.hh", bpm, 12, 0.24)
    song = mix(l, h, b, d)
    save("asura_battle", np.concatenate([song, song]))


# ---------------------------------------------------------------------- Небесная крепость: воздух и облака

def sky():
    bpm = 80
    chords = [["A3", "C#4", "E4", "B4"], ["D4", "F#4", "A4", "C#5"], ["F#3", "A3", "C#4", "E4"], ["E3", "G#3", "B3", "D#4"],
              ["A3", "C#4", "E4", "G#4"], ["D4", "F#4", "A4", "E5"], ["B3", "D4", "F#4", "A4"], ["E3", "G#3", "B3", "E4"]]
    arpeg = arp(chords, [0, 1, 2, 3, 2, 1, 2, 3], octave_shift=1, dur=0.5)
    lead = (
        "E6:2 C#6:1 B5:1 A5:3 R:1 "
        "F#6:2 E6:1 C#6:1 E6:3 R:1 "
        "C#6:1.5 B5:0.5 A5:1 C#6:1 B5:2 G#5:2 "
        "A5:3 R:1 B5:2 E5:2"
    )
    bass = " ".join(f"{c[0][:-1] + str(int(c[0][-1]) - 1)}:4" for c in chords)
    soft = lambda n: env(n, 0.25, 0.3, 0.7, 0.5)
    a = render(parse(arpeg), bpm, triangle, 0.28, envelope=lambda n: env(n, 0.005, 0.15, 0.35, 0.1))
    echo = np.concatenate([np.zeros(int(0.375 * SR)), a * 0.45])
    l = render(parse(lead), bpm, lambda f, n: square(f, n, 0.125), 0.16, envelope=soft, vibrato=0.006)
    b = render(parse(bass), bpm, triangle, 0.32, envelope=soft)
    song = mix(a, echo, l, b)
    save("sky", np.concatenate([song, song]))


# ---------------------------------------------------------------------- Демонический континент: мрачный марш

def demon_land():
    bpm = 92
    lead = (
        # A
        "D5:1.5 E5:0.5 F5:1 A5:1 "
        "Bb5:2 A5:1 G5:1 "
        "G5:1 F5:0.5 E5:0.5 D5:1 Bb4:1 "
        "C#5:2 E5:1 A4:1 "
        "D5:1 F5:1 A5:1.5 D6:0.5 "
        "Eb6:2 D6:1 Bb5:1 "
        "C6:1 Bb5:0.5 A5:0.5 G5:1 E5:1 "
        "D5:3 R:1 "
        # B
        "F5:1 G5:0.5 A5:0.5 Bb5:1 A5:1 "
        "G5:1.5 F5:0.5 E5:2 "
        "F5:1 E5:0.5 D5:0.5 C5:1 A4:1 "
        "Bb4:1 C5:1 D5:2 "
        "E5:1 F5:0.5 G5:0.5 A5:1 C#6:1 "
        "D6:1.5 C6:0.5 Bb5:2 "
        "A5:1 G5:0.5 F5:0.5 E5:1 C#5:1 "
        "D5:3 R:1"
    )
    chords = [
        ["D4", "F4", "A4"], ["Bb3", "D4", "F4"], ["G3", "Bb3", "D4"], ["A3", "C#4", "E4"],
        ["D4", "F4", "A4"], ["Eb4", "G4", "Bb4"], ["C4", "E4", "G4"], ["A3", "C#4", "E4"],
        ["Bb3", "D4", "F4"], ["C4", "E4", "G4"], ["D4", "F4", "A4"], ["Bb3", "D4", "F4"],
        ["A3", "C#4", "E4"], ["G3", "Bb3", "D4"], ["A3", "C#4", "E4"], ["D4", "F4", "A4"],
    ]
    roots = ["D3", "Bb2", "G2", "A2", "D3", "Eb3", "C3", "A2", "Bb2", "C3", "D3", "Bb2", "A2", "G2", "A2", "D3"]
    bass = " ".join(f"{r}:1 R:0.5 {r}:0.5 {r}:1 {r[:-1] + str(int(r[-1]) - 1)}:1" for r in roots)
    harmony = arp(chords, [0, 1, 2, 1, 0, 2, 1, 2], dur=0.5)
    l = render(parse(lead), bpm, lambda f, n: square(f, n, 0.25), 0.27, envelope=lambda n: env(n, 0.02, 0.12, 0.5, 0.08),
               vibrato=0.005)
    h = render(parse(harmony), bpm, triangle, 0.2, envelope=lambda n: env(n, 0.005, 0.08, 0.35, 0.05))
    b = render(parse(bass), bpm, triangle, 0.45)
    d = drums("k.......s..k.s..", bpm, 16, 0.18)
    song = mix(l, h, b, d)
    save("demon_land", np.concatenate([song, song]))


# ---------------------------------------------------------------------- бой с Бессмертной Королевой Атофе

def immortal():
    bpm = 160
    lead = (
        "C5:0.5 C5:0.5 Eb5:0.5 G5:0.5 C6:1 Bb5:1 "
        "Ab5:1 G5:0.5 F5:0.5 Eb5:1 C5:1 "
        "D5:0.5 F5:0.5 Bb5:0.5 D6:0.5 C6:1 Bb5:1 "
        "B4:1 D5:1 G5:1.5 R:0.5 "
        "C5:0.5 Eb5:0.5 G5:0.5 C6:0.5 Eb6:1 D6:1 "
        "C6:0.5 Bb5:0.5 Ab5:0.5 G5:0.5 Ab5:1 Eb5:1 "
        "F5:0.5 G5:0.5 Ab5:0.5 C6:0.5 F6:1 Eb6:1 "
        "D6:1 B5:1 G5:1 R:1 "
        "Ab5:1 C6:0.5 Eb6:0.5 D6:1 C6:1 "
        "Bb5:1 D6:0.5 F6:0.5 Eb6:1 D6:1 "
        "B5:0.5 C6:0.5 D6:0.5 B5:0.5 G5:1 D5:1 "
        "C5:3 R:1"
    )
    roots = ["C2", "Ab1", "Bb1", "G1", "C2", "Ab1", "F1", "G1", "Ab1", "Bb1", "G1", "C2"]
    bass = " ".join(" ".join(f"{r}:0.5 {r[:-1] + str(int(r[-1]) + 1)}:0.5" for _ in range(4)) for r in roots)
    chords = [["C4", "Eb4", "G4"], ["Ab3", "C4", "Eb4"], ["Bb3", "D4", "F4"], ["G3", "B3", "D4"],
              ["C4", "Eb4", "G4"], ["Ab3", "C4", "Eb4"], ["F3", "Ab3", "C4"], ["G3", "B3", "D4"],
              ["Ab3", "C4", "Eb4"], ["Bb3", "D4", "F4"], ["G3", "B3", "D4"], ["C4", "Eb4", "G4"]]
    harmony = arp(chords, [0, 2, 1, 2, 0, 2, 1, 2], dur=0.5)
    l = render(parse(lead), bpm, lambda f, n: square(f, n, 0.5), 0.26, envelope=lambda n: env(n, 0.004, 0.05, 0.6, 0.03))
    h = render(parse(harmony), bpm, lambda f, n: square(f, n, 0.125), 0.1, envelope=lambda n: env(n, 0.003, 0.04, 0.3, 0.02))
    b = render(parse(bass), bpm, triangle, 0.5)
    d = drums("k.hsk.hsk.hsk.ss", bpm, 12, 0.24)
    song = mix(l, h, b, d)
    save("immortal", np.concatenate([song, song]))


# ---------------------------------------------------------------------- финальная битва в Бихейриле

def finale():
    bpm = 168
    lead = (
        # A: тревожный разгон
        "A4:0.5 A4:0.5 C5:0.5 E5:0.5 A5:1 G5:1 "
        "F5:1 E5:0.5 D5:0.5 E5:1 A4:1 "
        "G4:0.5 B4:0.5 D5:0.5 G5:0.5 F5:1 E5:1 "
        "E5:1 G#5:1 B5:1.5 R:0.5 "
        "A5:0.5 B5:0.5 C6:0.5 A5:0.5 E6:1 D6:1 "
        "C6:0.5 B5:0.5 A5:0.5 G5:0.5 F5:1 D5:1 "
        "E5:0.5 F5:0.5 G#5:0.5 B5:0.5 D6:1 C6:1 "
        "B5:2 E5:1 R:1 "
        # B: героическая тема (мажор)
        "C5:1 E5:0.5 G5:0.5 C6:1.5 B5:0.5 "
        "A5:1 F5:1 C6:1.5 R:0.5 "
        "D5:1 F5:0.5 A5:0.5 D6:1.5 C6:0.5 "
        "B5:1 G5:1 D6:1.5 R:0.5 "
        "E6:1 D6:0.5 C6:0.5 B5:1 A5:1 "
        "F5:1 A5:0.5 C6:0.5 D6:1 F6:1 "
        "E6:0.5 D6:0.5 C6:0.5 B5:0.5 G#5:1 B5:1 "
        "A5:3 R:1"
    )
    roots = ["A1", "F1", "G1", "E1", "A1", "F1", "E1", "E1", "C2", "F1", "D2", "G1", "C2", "F1", "E1", "A1"]
    bass = " ".join(" ".join(f"{r}:0.5 {r[:-1] + str(int(r[-1]) + 1)}:0.5" for _ in range(4)) for r in roots)
    chords = [["A3", "C4", "E4"], ["F3", "A3", "C4"], ["G3", "B3", "D4"], ["E3", "G#3", "B3"],
              ["A3", "C4", "E4"], ["F3", "A3", "D4"], ["E3", "G#3", "D4"], ["E3", "G#3", "B3"],
              ["C4", "E4", "G4"], ["F3", "A3", "C4"], ["D4", "F4", "A4"], ["G3", "B3", "D4"],
              ["C4", "E4", "G4"], ["F3", "A3", "C4"], ["E3", "G#3", "B3"], ["A3", "C4", "E4"]]
    harmony = arp(chords, [0, 1, 2, 1, 0, 2, 1, 2], dur=0.5)
    l = render(parse(lead), bpm, lambda f, n: square(f, n, 0.25), 0.28, envelope=lambda n: env(n, 0.004, 0.05, 0.6, 0.03),
               vibrato=0.003)
    h = render(parse(harmony), bpm, lambda f, n: square(f, n, 0.125), 0.1, envelope=lambda n: env(n, 0.003, 0.04, 0.3, 0.02))
    b = render(parse(bass), bpm, triangle, 0.5)
    d = drums("k.hsk.hsk.hsk.ss", bpm, 16, 0.24)
    song = mix(l, h, b, d)
    save("finale", np.concatenate([song, song]))


# ---------------------------------------------------------------------- эпилог: тёплая тема дома

def epilogue():
    bpm = 76
    lead = (
        "E5:1.5 D5:0.5 C5:1 G4:1 "
        "A4:1.5 B4:0.5 C5:2 "
        "D5:1 E5:0.5 F5:0.5 E5:1 C5:1 "
        "D5:3 R:1 "
        "E5:1.5 D5:0.5 C5:1 E5:1 "
        "A5:1.5 G5:0.5 F5:2 "
        "E5:1 D5:0.5 C5:0.5 D5:1 B4:1 "
        "C5:3 R:1 "
        "F5:1.5 E5:0.5 D5:1 C5:1 "
        "E5:1.5 D5:0.5 C5:2 "
        "D5:1 C5:0.5 B4:0.5 A4:1 C5:1 "
        "B4:2 G4:2 "
        "C5:1 E5:1 G5:1.5 F5:0.5 "
        "E5:1 C5:1 A5:2 "
        "G5:1 F5:0.5 E5:0.5 D5:1 G4:1 "
        "C5:4"
    )
    chords = [["C4", "E4", "G4"], ["A3", "C4", "E4"], ["F3", "A3", "C4"], ["G3", "B3", "D4"],
              ["C4", "E4", "G4"], ["F3", "A3", "C4"], ["G3", "B3", "D4"], ["C4", "E4", "G4"],
              ["F3", "A3", "C4"], ["C4", "E4", "G4"], ["D4", "F4", "A4"], ["G3", "B3", "D4"],
              ["C4", "E4", "G4"], ["A3", "C4", "E4"], ["G3", "B3", "D4"], ["C4", "E4", "G4"]]
    arpeg = arp(chords, [0, 1, 2, 1, 0, 1, 2, 1], dur=0.5)
    bass = " ".join(f"{c[0][:-1] + str(int(c[0][-1]) - 1)}:2 {c[2][:-1] + str(int(c[2][-1]) - 1)}:2" for c in chords)
    soft = lambda n: env(n, 0.15, 0.25, 0.65, 0.35)
    a = render(parse(arpeg), bpm, triangle, 0.24, envelope=lambda n: env(n, 0.005, 0.12, 0.35, 0.1))
    l = render(parse(lead), bpm, lambda f, n: square(f, n, 0.125), 0.2, envelope=soft, vibrato=0.006)
    b = render(parse(bass), bpm, triangle, 0.32, envelope=soft)
    song = mix(a, l, b)
    save("epilogue", np.concatenate([song, song]))


if __name__ == "__main__":
    import sys

    only = set(sys.argv[1:])
    for fn in (asura, asura_battle, sky, demon_land, immortal, finale, epilogue):
        if not only or fn.__name__ in only:
            fn()
