"""Sintetiza toda a trilha e os efeitos do Skybound. Requer NumPy.

Tudo usa a mesma paleta (marimba, kalimba, ocarina, baixo e percussão de mão) e o
campo harmônico de ré maior / si menor, para os efeitos soarem dentro da música.

    python3 procedural/bake_score.py            refaz tudo
    python3 procedural/bake_score.py sfx        só os efeitos
    python3 procedural/bake_score.py music      só as músicas
"""
import sys
import wave
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "audio"
SFX_RATE, MUSIC_RATE = 32000, 22050
RATE = SFX_RATE
RNG = np.random.default_rng(27)
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    if isinstance(name, (int, float)):
        return name
    step = NAMES[name[0]] + (1 if "#" in name else 0) - (1 if "b" in name else 0)
    return step + 12 * (int(name[-1]) + 1)


def hz(name):
    return 440 * 2 ** ((midi(name) - 69) / 12)


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def noise(size):
    return RNG.uniform(-1, 1, size)


def band(samples, low, high):
    f = np.fft.rfftfreq(samples.size, 1 / RATE)
    shape = f**2 / (f**2 + low**2) / (1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(samples) * shape, n=samples.size)


def edges(samples, attack=.002, release=.012):
    a, r = max(1, round(attack * RATE)), max(1, round(release * RATE))
    samples = samples.copy()
    samples[:a] *= np.linspace(0, 1, a)
    samples[-r:] *= np.linspace(1, 0, r)
    return samples


def glide(t, points):
    """Phase of a pitch curve given as (seconds, hertz) points."""
    freq = np.interp(t, [p[0] for p in points], [p[1] for p in points])
    return 2 * np.pi * np.cumsum(freq) / RATE


def mix(*layers):
    out = np.zeros(max(round(at * RATE) + s.size for at, s in layers))
    for at, s in layers:
        start = round(at * RATE)
        out[start:start + s.size] += s
    return out


def save(path, samples, peak):
    path = ROOT / path
    path.parent.mkdir(parents=True, exist_ok=True)
    samples = samples - samples.mean()
    samples = samples * peak / max(np.abs(samples).max(), 1e-6)
    with wave.open(str(path), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes((np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes())


# ---------------------------------------------------------------- instruments
def marimba(f, d, bright=1.0):
    t = clock(d)
    p = 2 * np.pi * f * t
    body = np.sin(p) * np.exp(-5.2 * t) + .30 * bright * np.sin(3.93 * p) * np.exp(-19 * t)
    body += .10 * bright * np.sin(9.2 * p) * np.exp(-48 * t)
    return edges(body + .22 * band(noise(t.size), 500, 2600) * np.exp(-120 * t))


def kalimba(f, d):
    t = clock(d)
    p = 2 * np.pi * f * t
    return edges(np.sin(p) * np.exp(-4.0 * t) + .26 * np.sin(2.01 * p) * np.exp(-9 * t)
                 + .14 * np.sin(5.4 * p) * np.exp(-34 * t))


def ocarina(f, d):
    t = clock(d)
    vibrato = .006 * np.sin(2 * np.pi * 5.3 * t) * np.clip((t - .16) * 5, 0, 1)
    p = 2 * np.pi * f * np.cumsum(1 + vibrato) / RATE
    tone = np.sin(p) + .16 * np.sin(2 * p) + .07 * np.sin(3 * p) + .05 * band(noise(t.size), f, f * 3)
    return edges(tone * (.86 + .14 * np.exp(-9 * t)), .022, min(.07, d * .3))


def brass(f, d):
    t = clock(d)
    p = 2 * np.pi * f * t
    tone = sum(np.sin(k * p) / k * np.exp(-(k - 1) * 1.4 * t - (k - 1) * .12) for k in range(1, 8))
    return edges(tone * (.8 + .2 * np.exp(-7 * t)), .012, min(.05, d * .3))


def pluck(f, d):
    t = clock(d)
    p = 2 * np.pi * f * t
    return edges(sum(np.sin(k * p) / k**1.15 * np.exp(-(3.6 + 2.6 * k) * t) for k in range(1, 7)))


def bass(f, d):
    t = clock(d)
    p = 2 * np.pi * f * t
    return edges((np.sin(p) + .34 * np.sin(2 * p) * np.exp(-6 * t) + .13 * np.sin(3 * p) * np.exp(-12 * t))
                 * np.exp(-2.4 * t), .005, .03)


def pad(f, d):
    t = clock(d)
    return edges(sum(np.sin(2 * np.pi * f * m * t) for m in (.9975, 1, 1.0025)) / 3
                 + .12 * np.sin(4 * np.pi * f * t), min(.12, d * .3), min(.2, d * .3))


def kick(level=1.0):
    t = clock(.17)
    return edges(np.sin(glide(t, [(0, 128), (.045, 62), (.17, 44)])) * np.exp(-19 * t)) * level


def shaker(d=.06):
    t = clock(d)
    return edges(band(noise(t.size), 5200, 9500) * np.exp(-52 * t), .006)


def brush():
    t = clock(.15)
    return edges(.8 * band(noise(t.size), 1300, 6500) * np.exp(-26 * t) + .35 * np.sin(2 * np.pi * 196 * t) * np.exp(-40 * t))


def wood(f=880):
    t = clock(.08)
    return edges((np.sin(2 * np.pi * f * t) + .4 * np.sin(2 * np.pi * f * 2.42 * t)) * np.exp(-62 * t), .001)


def conga(f=196, slap=False):
    t = clock(.2)
    tone = np.sin(glide(t, [(0, f * 1.16), (.03, f), (.2, f * .97)])) * np.exp(-(27 if slap else 17) * t)
    return edges(tone + (.5 if slap else .16) * band(noise(t.size), 700, 3600) * np.exp(-85 * t))


def triangle(d=.5):
    t = clock(d)
    return edges((np.sin(2 * np.pi * 4186 * t) + .6 * np.sin(2 * np.pi * 6271 * t)) * np.exp(-9 * t))


# ---------------------------------------------------------------- sequencer
class Song:
    def __init__(self, bpm, beats, swing=.5):
        self.beat, self.beats, self.swing = 60 / bpm, beats, swing
        self.out = np.zeros(round(beats * self.beat * RATE))

    def at(self, beat):
        """Swing pushes the off-beat eighths."""
        whole, part = divmod(beat, 1)
        warped = part / .5 * self.swing if part <= .5 else self.swing + (part - .5) / .5 * (1 - self.swing)
        return (whole + warped) * self.beat

    def add(self, beat, sound, level):
        # Tails wrap to the first bar, so the loop has no seam.
        index = (round(self.at(beat % self.beats) * RATE) + np.arange(sound.size)) % self.out.size
        np.add.at(self.out, index, sound * level)

    def line(self, start, text, voice, level, step=.5, octave=0, hold=.95, ring=0.0):
        """Tokens are notes, '.' for a rest and '-' to hold the previous note."""
        tokens = text.split()
        for i, token in enumerate(tokens):
            if token in ".-":
                continue
            length = 1
            while i + length < len(tokens) and tokens[i + length] == "-":
                length += 1
            seconds = max(.08, length * step * self.beat * hold) + ring
            for note in token.split("+"):
                self.add(start + i * step, voice(hz(note) * 2**octave, seconds), level)


CHORDS = {
    "D": "D F# A", "Bm": "B D F#", "G": "G B D", "A": "A C# E", "A7": "A C# G", "F#m": "F# A C#", "Em": "E G B",
    "F#": "F# A# C#", "Em7": "E G D", "E": "E G# B", "Gm": "G Bb D", "C": "C E G", "Bb": "Bb D F",
}


def voicing(name, floor):
    notes = []
    for note in CHORDS[name].split():
        value = midi(note + "4")
        while value < floor:
            value += 12
        while value >= floor + 12:
            value -= 12
        notes.append(value)
    return sorted(notes)


def root(name, floor=38):
    value = midi(CHORDS[name].split()[0] + "2")
    while value < floor:
        value += 12
    while value >= floor + 12:
        value -= 12
    return value


def bounce_band(song, start, chords, level=1.0, off=pluck):
    """Bass on the beat, chord on the off-beat: the hop of the whole soundtrack."""
    for bar, name in enumerate(chords):
        parts = name.split("/")
        for half in range(2):
            chord = parts[min(half, len(parts) - 1)]
            beat = start + bar * 4 + half * 2
            low = root(chord)
            song.add(beat, bass(hz(low if half == 0 or len(parts) > 1 else low + 7 - (12 if low > 42 else 0)), song.beat * .95), .30 * level)
            for offset in (.5, 1.5):
                for note in voicing(chord, 57):
                    song.add(beat + offset, off(hz(note), .2), .052 * level)
            if half == 1:
                song.add(beat + 1.5, bass(hz(low + 4 if chord not in ("Bm", "Em", "F#m") else low + 3), song.beat * .4), .15 * level)


GARDEN_A = """F#5 . A5 . B5 A5 . F#5  D5 . F#5 . E5 D5 . B4  G5 . B5 . D6 B5 . G5  E5 . C#5 . E5 G5 F#5 E5
F#5 . A5 . D6 . C#6 A5  C#6 A5 . F#5 . A5 F#5 .  G5 . F#5 G5 E5 . C#5 E5  D5 - . A4 D5 - . ."""
GARDEN_B = """B5 - . D6 . B5 . G5  A5 - . C#6 . A5 . E5  A5 . F#5 . C#5 . F#5 A5  B5 - - . F#5 . D5 .
G5 A5 B5 . D6 . B5 .  C#6 B5 A5 . E5 . G5 .  F#5 . D5 . F#5 . A5 .  D6 - . A5 B5 C#6 . ."""
GARDEN_CHORDS_A = ["D", "Bm", "G", "A", "D", "F#m", "G/A", "D"]
GARDEN_CHORDS_B = ["G", "A", "F#m", "Bm", "G", "A", "D", "D/A7"]


def garden():
    intro = Song(138, 8, .6)
    bounce_band(intro, 0, ["G", "A7"])
    intro.line(0, "D5 . G5 . B5 . D6 .  C#6 . A5 . G5 E5 C#5 .", marimba, .22, ring=.2)
    for i in range(16):
        intro.add(i * .5, shaker(), .05 if i % 2 else .08)
    song = Song(138, 96, .6)
    bounce_band(song, 0, GARDEN_CHORDS_A * 2 + GARDEN_CHORDS_B)
    song.line(0, GARDEN_A, marimba, .25, ring=.2)
    song.line(32, GARDEN_A, marimba, .22, ring=.2)
    song.line(32, "A5 - - - F#5 - D5 -  F#5 - - - D5 - - -  B5 - - - G5 - - -  C#6 - - - A5 - - - "
                  "A5 - - - F#5 - - -  A5 - - - C#5 - - -  B5 - - - C#6 - - -  D6 - - - - - . .", ocarina, .085)
    song.line(64, GARDEN_B, ocarina, .16)
    song.line(64, GARDEN_B, kalimba, .09, octave=0, ring=.25)
    # Answers in the gaps of the second pass.
    song.line(60, ". . . . . A5 B5 C#6", kalimba, .11, ring=.3)
    for beat in range(96):
        song.add(beat, kick(), .20 if beat % 2 == 0 else .0)
        if beat % 2:
            song.add(beat, brush(), .085)
        song.add(beat, shaker(), .055)
        song.add(beat + .5, shaker(), .085)
        if beat % 8 == 7:
            song.add(beat + .5, wood(1174), .07)
            song.add(beat, wood(880), .06)
    for bar in (0, 8, 16):
        song.add(bar * 4, triangle(), .035)
    layer = Song(138, 96, .6)
    for beat in range(96):
        pattern = {0: (196, False), 1.5: (247, True), 2.5: (247, False), 3: (196, True), 3.5: (247, False)}
        for offset, (f, slap) in pattern.items():
            if beat % 4 == 0:
                layer.add(beat + offset, conga(f, slap), .42)
        layer.add(beat + .5, wood(1480), .10)
        layer.add(beat + .75, shaker(), .14)
    return intro.out, song.out, layer.out


def dusk():
    song = Song(116, 80, .54)
    chords = ["Bm", "G", "D", "A", "Bm", "G", "Em", "F#", "Em", "A", "D", "Bm", "Em", "G", "F#", "F#",
              "Bm", "G", "D", "A"]
    for bar, name in enumerate(chords):
        low, tones = root(name), voicing(name, 59)
        for beat, note, long in ((0, low, .9), (1.5, low, .45), (2.5, low + 7 - (12 if low > 43 else 0), .8)):
            song.add(bar * 4 + beat, bass(hz(note), song.beat * long), .30)
        order = [0, 1, 2, 1, 2, 1, 0, 1]
        for i, pick in enumerate(order):
            song.add(bar * 4 + i * .5, kalimba(hz(tones[pick] + 12), .55), .075 if i % 2 else .10)
        for note in tones:
            song.add(bar * 4, pad(hz(note), song.beat * 3.9), .022)
    song.line(0, """F#5 - - . D5 E5 F#5 .  G5 - F#5 . D5 - B4 .  A5 - - . F#5 G5 A5 .  E5 - - - . C#5 D5 E5
F#5 - - . B5 - A5 F#5  G5 - F#5 G5 B5 - G5 .  E5 - G5 . B5 - A5 G5  F#5 - - - A#5 - C#5 .""", ocarina, .17)
    song.line(32, """B5 . G5 . E5 . G5 B5  C#6 . A5 . E5 . A5 .  D6 . A5 . F#5 . A5 D6  B5 - . F#5 . D5 . .
G5 . B5 . G5 E5 . G5  B5 . D6 . B5 G5 . B5  C#6 . A#5 . F#5 . A#5 C#6  F#5 - - - . E5 D5 C#5""", marimba, .23, ring=.25)
    song.line(64, """B4 . D5 . F#5 . B5 .  A5 - G5 . D5 . G5 .  F#5 - D5 . A4 . D5 F#5  E5 - . C#5 . E5 F#5 .""", ocarina, .15)
    song.line(64, """D5 . F#5 . B5 . D6 .  B5 - . . G5 . B5 .  A5 - . . F#5 . A5 .  C#5 - . A4 . C#5 A#4 .""", kalimba, .08, ring=.3)
    for beat in range(80):
        if beat % 4 == 0:
            for offset, (f, slap) in {0: (165, False), 1: (247, True), 1.5: (196, False), 2.5: (196, False), 3: (247, True), 3.5: (196, False)}.items():
                song.add(beat + offset, conga(f, slap), .115)
            song.add(beat, kick(), .16)
            song.add(beat + 2.5, kick(), .11)
        song.add(beat + .5, shaker(), .07)
    layer = Song(116, 80, .54)
    for beat in range(80):
        layer.add(beat, kick(), .5)
        layer.add(beat + .5, wood(988), .15)
        if beat % 2:
            layer.add(beat, brush(), .28)
        layer.add(beat + .25, shaker(), .12)
        layer.add(beat + .75, shaker(), .16)
    return song.out, layer.out


def guardian():
    song = Song(164, 64)
    chords = ["Bm", "Bm", "G", "F#", "Bm", "D", "Em", "F#"] * 2
    for bar, name in enumerate(chords):
        low, tones = root(name, 35), voicing(name, 59)
        for i in range(8):
            song.add(bar * 4 + i * .5, bass(hz(low + (12 if i % 4 == 3 else 0)), song.beat * .46), .27)
        for offset in (0, 1.5, 3):
            for note in tones:
                song.add(bar * 4 + offset, pluck(hz(note), .22), .06)
    song.line(0, """B4 . D5 . F#5 . D5 F#5  B5 . A5 F#5 . D5 . .  G5 . B5 . G5 D5 . G5  F#5 . A#5 . C#6 . A#5 F#5
B5 . F#5 . D5 . F#5 B5  D6 . C#6 A5 . F#5 . .  E5 . G5 . B5 . A5 G5  F#5 - - . A#5 - - .""", brass, .125)
    song.line(32, """B5 - - - F#5 - D5 -  B4 - D5 - F#5 - B5 -  D6 - - - B5 - G5 -  C#6 - - - A#5 - F#5 -
B5 F#5 D5 F#5 B5 F#5 D5 F#5  A5 F#5 D5 F#5 A5 F#5 D5 F#5  B5 G5 E5 G5 B5 G5 E5 G5  A#5 C#6 F#5 A#5 C#6 - F#5 -""", marimba, .23, ring=.12)
    song.line(32, "B4 - - - - - - -  D5 - - - - - - -  G4 - - - - - - -  F#4 - - - - - - - "
                  "B4 - - - - - - -  A4 - - - - - - -  E5 - - - - - - -  C#5 - - - - - - -", brass, .055)
    for beat in range(64):
        song.add(beat, kick(), .27)
        if beat % 2:
            song.add(beat, brush(), .17)
        song.add(beat + .5, shaker(), .09)
        if beat % 8 >= 6:
            song.add(beat + .5, conga(165 + 40 * (beat % 2), True), .17)
    return song.out


def burrow_theme():
    song = Song(176, 48, .58)
    bounce_band(song, 0, ["D", "G", "D", "A", "G", "D/Bm", "Em/A", "D", "G", "A", "D/Bm", "Em/A7"], 1.0)
    song.line(0, """D5 F#5 A5 D6 . A5 . F#5  G5 B5 D6 . B5 . G5 .  A5 F#5 D5 F#5 . A5 D6 .  C#6 . A5 . E5 . A5 .
B5 . G5 B5 . D6 B5 .  A5 . F#5 A5 B5 . F#5 .  G5 E5 . G5 A5 . C#6 .  D6 - . D5 . A5 D6 .
B5 B5 . G5 . B5 D6 .  C#6 C#6 . A5 . C#6 E6 .  D6 . A5 . B5 . F#5 .  G5 . E5 . C#5 E5 G5 A5""", pluck, .20, ring=.1)
    song.line(32, "D6 - - - B5 - - -  E6 - - - C#6 - - -  F#6 - - - D6 - - -  B5 - - - C#6 - - -", kalimba, .10, ring=.2)
    for beat in range(48):
        song.add(beat, wood(784 if beat % 2 else 587), .12)
        song.add(beat + .5, wood(1174), .07)
        if beat % 2 == 0:
            song.add(beat, kick(), .2)
    return song.out


def comet_theme():
    song = Song(192, 32)
    for bar, name in enumerate(["D", "C", "G", "A", "D", "C", "G", "A7"]):
        tones, low = voicing(name, 62), root(name)
        run = tones + [tones[0] + 12]
        for i in range(8):
            song.add(bar * 4 + i * .5, pluck(hz(run[[0, 1, 2, 3, 2, 3, 2, 1][i]] + (12 if bar % 4 > 1 else 0)), .16), .15)
            song.add(bar * 4 + i * .5, bass(hz(low + (12 if i % 2 else 0)), song.beat * .45), .24)
        for beat in range(4):
            song.add(bar * 4 + beat, kick(), .22)
            song.add(bar * 4 + beat + .5, shaker(), .13)
        song.add(bar * 4 + 1, brush(), .15)
        song.add(bar * 4 + 3, brush(), .15)
    song.line(0, "A5 - F#5 A5 - D6 - -  G5 - E5 G5 - C6 - -  B5 - G5 B5 - D6 - -  C#6 - A5 C#6 - E6 - - "
                 "F#6 - D6 F#6 - A5 - -  E6 - C6 E6 - G5 - -  D6 - B5 D6 - G5 - -  E6 - C#6 A5 C#6 E6 G5 -", marimba, .23)
    return song.out


def title_theme():
    song = Song(100, 32)
    for bar, name in enumerate(["D", "Bm", "G", "A", "D", "F#m", "G", "A"]):
        tones = voicing(name, 59)
        for note in tones:
            song.add(bar * 4, pad(hz(note), song.beat * 3.95), .045)
        song.add(bar * 4, bass(hz(root(name)), song.beat * 1.9), .24)
        song.add(bar * 4 + 2, bass(hz(root(name) + 7 - (12 if root(name) > 42 else 0)), song.beat * 1.8), .17)
        for i, pick in enumerate((0, 1, 2, 1, 0, 2, 1, 2)):
            song.add(bar * 4 + i * .5, kalimba(hz(tones[pick] + 12), .8), .07)
    song.line(0, """F#5 - A5 - B5 A5 - F#5  D5 - F#5 - E5 D5 - -  G5 - B5 - D6 - B5 G5  E5 - - - - - . .
F#5 - A5 - D6 - C#6 A5  C#6 - A5 - F#5 - - -  G5 - F#5 G5 B5 - G5 -  E5 - - - C#5 - E5 -""", ocarina, .15)
    for beat in range(32):
        song.add(beat + .5, shaker(), .03)
    return song.out


def music():
    global RATE
    RATE = MUSIC_RATE
    intro, loop, layer = garden()
    # The intro must not carry a wrapped tail or a click into the loop.
    level = .62 / np.abs(loop).max()
    save("music/celestial_gardens_intro.wav", edges(intro, .004, .008), np.abs(intro).max() * level)
    save("music/celestial_gardens_loop.wav", loop, .62)
    save("music/celestial_gardens_percussion.wav", layer, .5)
    loop, layer = dusk()
    save("music/dusk_isles_loop.wav", loop, .62)
    save("music/dusk_isles_percussion.wav", layer, .5)
    save("music/guardian_loop.wav", guardian(), .66)
    save("music/burrow_loop.wav", burrow_theme(), .6)
    save("music/comet_loop.wav", comet_theme(), .64)
    save("music/title_loop.wav", title_theme(), .55)


# ---------------------------------------------------------------- effects
def tone_run(voice, notes, spacing, length, levels=None):
    return mix(*[(i * spacing, voice(hz(n), length) * (levels[i] if levels else 1)) for i, n in enumerate(notes)])


def hop(start, end, seconds, body=.3, air=.10, bend=.55):
    """The bunny's voice: a rounded upward chirp with a little fur in it."""
    t = clock(seconds)
    p = glide(t, [(0, start), (seconds * bend, end), (seconds, end * 1.02)])
    tone = np.sin(p) + body * np.sin(2 * p) * np.exp(-22 * t) + .08 * np.sin(3 * p) * np.exp(-40 * t)
    return edges(tone * np.exp(-3.2 * t / seconds) + air * band(noise(t.size), 900, 4200) * np.exp(-60 * t), .004, .03)


def thump(start, end, seconds, grit=.3, low=140, high=1800):
    t = clock(seconds)
    return edges(np.sin(glide(t, [(0, start), (seconds * .3, end), (seconds, end * .9)])) * np.exp(-5.5 * t / seconds)
                 # Phone speakers need the octaves above a deep hit.
                 + .45 * np.sin(2 * glide(t, [(0, start), (seconds * .3, end * 1.5), (seconds, end * 1.4)])) * np.exp(-8 * t / seconds)
                 + grit * band(noise(t.size), low, high) * np.exp(-9 * t / seconds), .002, .02)


def crack(seconds, low, high, decay):
    t = clock(seconds)
    return edges(band(noise(t.size), low, high) * np.exp(-decay * t), .001)


def effects():
    global RATE
    RATE = SFX_RATE
    # Movement: chirps land on chord tones, higher jumps reach higher notes.
    for i, (a, b, d) in enumerate((("D4", "A4", .125), ("D4", "A4", .115), ("E4", "B4", .122), ("D4", "F#4", .118))):
        save(f"sfx/jump{'_%d' % i if i else ''}.wav", hop(hz(a), hz(b), d, .28 + .03 * i, .08 + .02 * i), .36)
    save("sfx/double_jump.wav", mix((0, hop(hz("A4"), hz("D5"), .10)), (.055, hop(hz("D5"), hz("F#5"), .13))), .34)
    save("sfx/triple_jump.wav", mix((0, hop(hz("A4"), hz("D5"), .08)), (.05, hop(hz("D5"), hz("A5"), .16))), .36)
    save("sfx/golden_jump.wav", mix((0, hop(hz("D5"), hz("A5"), .14)),
                                   (.05, tone_run(kalimba, ["D6", "F#6", "A6"], .045, .28) * .5)), .36)
    save("sfx/wall_kick.wav", mix((0, conga(294, True) * .8), (.02, hop(hz("B4"), hz("F#5"), .13))), .36)
    save("sfx/ear_glide.wav", edges(band(noise(round(.42 * RATE)), 500, 2300) * np.sin(np.linspace(0, np.pi, round(.42 * RATE))) ** 2), .16)
    save("sfx/land.wav", thump(150, 62, .12, .28), .42)
    save("sfx/pound.wav", mix((0, thump(170, 41, .34, .5, 90, 1500)), (0, conga(98) * .6)), .72)
    t = clock(.4)
    beat = np.sin(2 * np.pi * 2.5 * t) ** 4
    save("sfx/roll.wav", beat * (band(noise(t.size), 260, 1500) + .3 * np.sin(2 * np.pi * 147.5 * t)), .32)
    for name, low, high, f, share in (("step_grass", 900, 3600, 150, .2), ("step_stone", 1500, 5200, 460, .5)):
        t = clock(.08)
        save(f"sfx/{name}.wav", edges((1 - share) * band(noise(t.size), low, high) * np.exp(-60 * t)
                                     + share * np.sin(2 * np.pi * f * t) * np.exp(-75 * t), .003), .30)
    save("sfx/step_wood.wav", conga(330, True)[: round(.1 * RATE)] * np.linspace(1, 0, round(.1 * RATE)), .32)
    save("sfx/step.wav", crack(.08, 700, 3000, 60), .3)

    # Rewards: kalimba, always from the D major pentatonic.
    for i, (first, second, length) in enumerate((("F#6", "A6", .24), ("F#6", "A6", .22), ("F#6", "A6", .26))):
        grace = kalimba(hz(first), .06 + .004 * i) * (.55 + .06 * i)
        save(f"sfx/coin{'_%d' % i if i else ''}.wav", mix((0, grace), (.036, kalimba(hz(second), length))), .36)
    for i, spread in enumerate((.018, .022, .015, .026)):
        save(f"sfx/crystal{'_%d' % i if i else ''}.wav",
             mix((0, kalimba(hz("D6"), .26)), (spread, kalimba(hz("A6"), .22) * .5), (0, triangle(.18) * .10)), .36)
    save("sfx/medal.wav", mix((0, tone_run(marimba, ["D5", "A5", "D6"], .07, .5)), (.21, kalimba(hz("F#6"), .55)), (.21, triangle(.5) * .14)), .5)
    save("sfx/heal.wav", tone_run(kalimba, ["A5", "B5", "D6", "F#6"], .06, .42), .44)
    save("sfx/reward.wav", mix((0, tone_run(marimba, ["D5", "F#5", "A5", "D6", "F#6"], .055, .4)), (.27, triangle(.5) * .16)), .5)
    save("sfx/carrot.wav", mix((0, crack(.05, 1200, 5000, 70) * .5), (.05, crack(.05, 1200, 5000, 80) * .4),
                              (.09, tone_run(marimba, ["D5", "G5", "B5", "D6", "G6"], .055, .42))), .5)
    save("sfx/checkpoint.wav", mix((0, tone_run(marimba, ["A4", "D5", "F#5"], .08, .45)), (.24, ocarina(hz("A5"), .34) * .6)), .5)
    save("sfx/crystal_shell.wav", mix((0, marimba(hz("B5"), .2)), (.01, triangle(.22) * .3)), .42)
    save("sfx/wind_feather.wav", mix((0, edges(band(noise(round(.34 * RATE)), 700, 3000) * np.sin(np.linspace(0, np.pi, round(.34 * RATE)))) * .5),
                                    (.04, tone_run(ocarina, ["A5", "D6"], .1, .16) * .5)), .36)
    save("sfx/barrel_graze.wav", tone_run(kalimba, ["B5", "D6"], .05, .22), .34)

    # World.
    save("sfx/lantern.wav", mix((0, marimba(hz("D5"), .2, 1.6)), (0, wood(1174) * .7)), .46)
    save("sfx/spring.wav", mix((0, conga(220) * .4), (0, hop(hz("D4"), hz("D5"), .26, .5, .04, .8)), (.1, hop(hz("A4"), hz("A5"), .18, .2) * .4)), .46)
    save("sfx/switch_on.wav", mix((0, thump(196, 98, .1, .3)), (.04, tone_run(marimba, ["D5", "E5", "F#5", "A5", "B5", "D6"], .042, .32))), .5)
    save("sfx/tick.wav", wood(988), .34)
    save("sfx/tock.wav", wood(1318), .42)
    save("sfx/crate.wav", mix((0, conga(262, True)), (.012, crack(.15, 700, 3800, 30) * .8), (.04, wood(620) * .5), (.075, wood(494) * .35)), .56)
    save("sfx/cannon_load.wav", mix((0, conga(147, True)), (.07, wood(740) * .7)), .46)
    save("sfx/cannon.wav", mix((0, thump(210, 48, .36, .7, 90, 2400)), (.03, hop(hz("A4"), hz("A5"), .24) * .35)), .68)
    save("sfx/burrow.wav", mix(*[(i * .075, hop(hz(n) * 1.2, hz(n), .085, .4, .2)) for i, n in enumerate(["D5", "A4", "F#4", "D4"])]), .44)
    save("sfx/burrow_out.wav", mix(*[(i * .07, hop(hz(n), hz(n) * 1.2, .085, .4, .2)) for i, n in enumerate(["D4", "F#4", "A4", "D5"])]), .44)
    t = clock(1.2)
    turn = 2 * np.pi * t / 1.2
    rumble = np.sin(2 * np.pi * 45 * t) + .6 * np.sin(2 * np.pi * 67.5 * t)
    grit = band(noise(t.size), 80, 520)
    grit /= np.abs(grit).max()
    # The noise is blended with its own shifted copy so the loop closes.
    fade = np.linspace(0, 1, t.size)
    grit = grit * np.sqrt(fade) + np.roll(grit, t.size // 2) * np.sqrt(1 - fade)
    grit[-400:] = grit[-400:] * np.linspace(1, 0, 400) + grit[0] * np.linspace(0, 1, 400)
    save("sfx/rumble.wav", (.5 * rumble + grit) * (.75 + .25 * np.sin(4 * turn)), .6)

    # Fights.
    save("sfx/stomp.wav", mix((0, thump(240, 95, .1, .25)), (.02, hop(hz("A3"), hz("D5"), .15, .45, .05, .9))), .52)
    save("sfx/hurt.wav", mix((0, conga(196, True) * .6), (0, edges(np.sin(glide(clock(.3), [(0, hz("F#5")), (.1, hz("D5")), (.3, hz("B3"))])) * np.exp(-6 * clock(.3)))),
                            (.0, marimba(hz("B3"), .3) * .5)), .5)
    save("sfx/hop.wav", hop(hz("D3"), hz("B3"), .13, .5, .03), .30)
    save("sfx/boss_warning.wav", mix((0, brass(hz("B3"), .11)), (.12, brass(hz("F#4"), .19))), .46)
    save("sfx/boss_roar.wav", mix((0, brass(hz("B2"), .75)), (0, brass(hz("F3"), .75) * .7),
                                 (0, edges(band(noise(round(.75 * RATE)), 90, 700), .08, .3) * 1.1)), .6)
    save("sfx/boss_land.wav", mix((0, thump(150, 38, .4, .6, 70, 900)), (.02, conga(82) * .7)), .72)
    save("sfx/boss_hit.wav", mix((0, thump(260, 70, .22, .4)), (.03, brass(hz("F#4"), .1) * .5), (.12, brass(hz("B3"), .16) * .5)), .62)
    save("sfx/shard.wav", mix((0, crack(.12, 1800, 7000, 45)), (0, tone_run(kalimba, ["F#6", "D6", "B5"], .03, .14) * .6)), .42)
    save("sfx/boss_defeat.wav", mix((0, thump(200, 40, .5, .5)), (.1, tone_run(brass, ["B3", "D4", "F#4", "B4"], .1, .24) * .6),
                                   (.5, marimba(hz("D5"), .5)), (.5, marimba(hz("F#5"), .5)), (.5, marimba(hz("A5"), .5))), .66)
    save("sfx/fall.wav", mix((0, edges(np.sin(glide(clock(.42), [(0, hz("A5")), (.42, hz("D4"))])) * .8)),
                            (.44, tone_run(marimba, ["B4", "G4", "D4"], .13, .4))), .46)
    save("sfx/ui.wav", mix((0, wood(1174) * .5), (0, kalimba(hz("A5"), .12))), .42)
    save("sfx/pause.wav", tone_run(kalimba, ["A5", "D5"], .075, .2), .44)

    # An original fanfare on the garden motif.
    lead = tone_run(marimba, ["F#5", "A5", "B5", "A5", "D6"], .115, .5)
    chords = [(0, "D"), (.23, "G"), (.46, "D"), (.76, "G"), (1.02, "A"), (1.30, "D")]
    layers = [(0, lead), (.76, ocarina(hz("B5"), .24) * .7), (1.02, ocarina(hz("C#6"), .26) * .7), (1.30, ocarina(hz("D6"), .75) * .8)]
    for at, name in chords:
        layers.append((at, bass(hz(root(name)), .3 if at < 1.2 else .9) * .8))
        layers += [(at, pluck(hz(n), .25 if at < 1.2 else .8) * .3) for n in voicing(name, 57)]
        layers.append((at, brush() * .3))
    layers.append((1.30, triangle(.7) * .15))
    save("sfx/victory.wav", mix(*layers), .62)
    # New sounds go last: the noise of every earlier one depends on the order.
    save("sfx/alert.wav", mix((0, marimba(hz("B4"), .12, 1.3)), (.06, marimba(hz("F#5"), .2, 1.3))), .36)
    save("sfx/pounce.wav", mix((0, conga(196) * .5), (.01, hop(hz("B2"), hz("F#4"), .2, .5, .14, .8))), .42)
    save("sfx/dash.wav", mix((0, thump(170, 90, .08, .3)), (.0, hop(hz("D4"), hz("A5"), .22, .5, .05, .7))), .40)
    save("sfx/spin.wav", mix(*[(i * .055, hop(hz(n), hz(n) * 1.3, .08, .4, .15)) for i, n in enumerate(["A4", "D5", "F#5"])]), .38)
    save("sfx/kick.wav", mix((0, conga(330, True) * .7), (0, thump(320, 130, .07, .3)), (.015, wood(988) * .4)), .50)


if __name__ == "__main__":
    wanted = sys.argv[1:] or ["sfx", "music"]
    if "sfx" in wanted:
        effects()
    if "music" in wanted:
        music()
