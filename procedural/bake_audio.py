"""Bake Skybound's original score and effects. Requires NumPy."""
import argparse
from pathlib import Path
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[1] / "audio"
RATE = 32000
RNG = np.random.default_rng(19)


def write(path, samples):
    path = ROOT / path
    path.parent.mkdir(exist_ok=True, parents=True)
    with wave.open(str(path), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes((np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes())


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def sweep(t, start, finish):
    phase = start * t + (finish - start) * t**2 / (2 * max(t[-1], 1 / RATE))
    return np.sin(2 * np.pi * phase)


def noise(size):
    return RNG.uniform(-1, 1, size)


def effect(name, duration, signal, gain=0.65):
    t = time(duration)
    samples = signal(t) * np.minimum(t * 440, 1) * np.minimum((duration - t) * 260, 1)
    write(f"sfx/{name}.wav", samples * gain / max(np.max(np.abs(samples)), 0.01))


def bandpass(samples, low, high):
    frequencies = np.fft.rfftfreq(samples.size, 1 / RATE)
    lower = frequencies**2 / (frequencies**2 + low**2)
    upper = 1 / (1 + (frequencies / high)**4)
    return np.fft.irfft(np.fft.rfft(samples) * lower * upper, n=samples.size)


def bake_pickups_and_jumps():
    rng = np.random.default_rng(42)

    def jump(duration, pitch, air, fabric, gain):
        def signal(t):
            breath = bandpass(rng.uniform(-1, 1, t.size), 390, air)
            cloth = bandpass(rng.uniform(-1, 1, t.size), 110, 660)
            phase = pitch * (t + 0.18 * t**3 / duration**2)
            rise = 1 - np.exp(-95 * t)
            return (.40 * np.sin(2 * np.pi * phase) * rise * np.exp(-30 * t)
                    + .76 * breath * rise * np.exp(-38 * t)
                    + fabric * cloth * np.exp(-105 * t))
        return signal, gain

    jumps = (
        ("jump_1", .136, 196, 2050, .36, .26),
        ("jump_2", .144, 183, 1920, .39, .26),
        ("jump_3", .130, 208, 2260, .33, .25),
        ("double_jump", .143, 245, 2340, .33, .26),
        ("triple_jump", .152, 294, 2620, .30, .26),
        ("wall_kick", .128, 224, 2150, .54, .27),
    )
    for name, duration, pitch, air, fabric, gain in jumps:
        effect(name, duration, *jump(duration, pitch, air, fabric, gain))

    def metal(brightness):
        def signal(t):
            partials = ((1, .80, 10), (2.76, .42 * brightness, 51), (5.4, .22 * brightness, 92))
            return sum(weight * np.sin(2 * np.pi * 936 * ratio * t) * np.exp(-decay * t)
                       for ratio, weight, decay in partials)
        return signal

    # Match both short hits at about 4 dB below the old clip's RMS.
    for index, (duration, brightness, peak) in enumerate(((.142, 1.0, .57), (.156, .72, .53)), 1):
        effect(f"coin_{index}", duration, metal(brightness), peak)

    def glass(pitch, opaque=False):
        def signal(t):
            click = bandpass(rng.uniform(-1, 1, t.size), 650, 2200 if opaque else 5200)
            partials = ((1, .75, 24), (1.997, .24, 38), (3.012, .11, 55), (4.021, .06, 76))
            tone = sum(weight * (.65 if opaque and ratio > 1 else 1)
                       * np.sin(2 * np.pi * pitch * ratio * t) * np.exp(-decay * t)
                       for ratio, weight, decay in partials)
            return tone + .65 * click * np.exp(-260 * t)
        return signal

    # C6, E6, G6. The shell uses a separate, darker resonance.
    for index, pitch in enumerate((1046.50, 1318.51, 1567.98), 1):
        effect(f"crystal_{index}", .185, glass(pitch), .53)
    effect("crystal_shell", .161, glass(575, opaque=True), .43)
    for name in ("jump", "coin", "crystal"):
        (ROOT / f"sfx/{name}.wav").write_bytes((ROOT / f"sfx/{name}_1.wav").read_bytes())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--effects-only", action="store_true", help="refaz apenas pulo, moeda e cristais")
    parser.add_argument("--synthetic-only", action="store_true", help="ignora as amostras locais nesta execução")
    args = parser.parse_args()
    bake_pickups_and_jumps()
    if not args.synthetic_only:
        from import_samples import import_samples
        if not import_samples():
            raise SystemExit(1)
    if args.effects_only:
        raise SystemExit(0)


effect("land", .14, lambda t: (.8 * sweep(t, 115, 43) + .23 * noise(t.size)) * np.exp(-28*t))
effect("punch", .15, lambda t: (.75 * noise(t.size) * np.sin(np.pi*t/.15)**2
                              + .6 * sweep(t, 190, 68)) * np.exp(-17*t))
effect("pound", .28, lambda t: (sweep(t, 112, 38) + .32 * sweep(t, 310, 76)
                              + .35 * noise(t.size) * np.exp(-22*t)) * np.exp(-11*t))
effect("stomp", .20, lambda t: (.72 * sweep(t, 280, 88) + .24 * noise(t.size)) * np.exp(-18*t)
       + .33 * sweep(t, 305, 560) * np.exp(-46*(t-.075)**2/.20))
effect("hurt", .28, lambda t: (sweep(t, 420, 165) + .45 * sweep(t, 872, 333)
                              + .28 * sweep(t, 627, 241)) * np.exp(-9*t))
effect("heal", .33, lambda t: np.sin(2*np.pi*(523*t + 136*np.maximum(0, t-.07)
       + 125*np.maximum(0, t-.14))) * np.exp(-7*t))
effect("checkpoint", .38, lambda t: (np.sin(2*np.pi*523*t) + .45*np.sin(2*np.pi*784*t)
       + .28*np.sin(2*np.pi*1046*t)) * np.exp(-7.5*t))
effect("crate", .19, lambda t: (.58 * noise(t.size) + sweep(t, 350, 138)
       + .29 * sweep(t, 950, 326)) * np.exp(-23*t))
effect("ui", .10, lambda t: (.7 * sweep(t, 720, 509) + .26 * sweep(t, 980, 710))
       * np.exp(-30*t))

# A repeating cloth-and-gravel texture with two soft contacts per loop.
roll_time = time(.4)
roll_pulse = np.sin(2 * np.pi * 2.5 * roll_time) ** 4
roll_grit = np.sin(2 * np.pi * 85 * roll_time) + .4 * np.sin(2 * np.pi * 137.5 * roll_time)
write("sfx/roll.wav", (.16 * roll_grit + .22 * noise(roll_time.size)) * roll_pulse)

# Two bars of intro and an eight-bar loop at 100 BPM, with a soft plucked lead,
# bass, chord voicings and brushed percussion.
BEAT = .60
INTRO = 8
LOOP = 32
samples = np.zeros(round((INTRO + LOOP) * BEAT * RATE), dtype=np.float64)
loop_start = round(INTRO * BEAT * RATE)


def add(beat, phrase):
    start = round(beat * BEAT * RATE)
    end = min(loop_start if beat < INTRO else len(samples), start + len(phrase))
    samples[start:end] += phrase[:end-start]
    if beat >= INTRO and start + len(phrase) > len(samples):
        tail = phrase[end-start:]
        samples[loop_start:loop_start+len(tail)] += tail


def note(beat, midi, duration, gain, instrument):
    seconds = duration * BEAT
    t = time(seconds)
    f = 440 * 2**((midi - 69)/12)
    phase = 2*np.pi*f*t
    attack = np.minimum(t*75, 1)
    release = np.minimum((seconds-t)*25, 1)
    if instrument == "lead":
        tone = np.sin(phase) + .32*np.sin(2*phase)*np.exp(-8*t) + .12*np.sin(3*phase)*np.exp(-17*t)
        envelope = np.exp(-4.4*t)
    elif instrument == "bass":
        tone = np.sin(phase) + .18*np.sin(2*phase)
        envelope = np.exp(-2.7*t)
    else:
        tone = .8*np.sin(phase) + .19*np.sin(2*np.pi*(f+.42)*t) + .15*np.sin(2*phase)
        envelope = np.exp(-2*t)
    add(beat, gain * tone * envelope * attack * release)


chords = [
    (55, 59, 62, 66), (57, 61, 64, 67),
    (50, 54, 57, 64), (54, 57, 61, 64), (55, 59, 62, 66), (52, 55, 59, 66),
    (50, 54, 57, 61), (47, 50, 54, 57), (55, 59, 62, 64), (57, 61, 64, 67),
]
melody = [
    [None, 71, 74, 78, 76, None, 74, None],
    [73, None, 76, 79, 76, 73, None, 69],
    [74, None, 76, 78, 81, None, 78, 76],
    [73, None, 76, 78, 81, 83, 81, None],
    [79, 78, 74, None, 71, 74, 78, None],
    [76, None, 78, 79, 83, None, 81, 79],
    [78, 76, 74, None, 69, 73, 74, None],
    [71, None, 74, 78, 81, None, 78, 74],
    [79, 78, 76, None, 74, 71, 74, 76],
    [73, None, 76, 79, 81, 79, 76, 73],
]
for bar, (chord, notes) in enumerate(zip(chords, melody)):
    start = bar*4
    for i, pitch in enumerate(chord * 2):
        note(start+i*.5, pitch+12, .9, .042, "pluck")
    for beat, pitch in ((0, chord[0]-12), (1.5, chord[2]-12), (2.5, chord[0]-12)):
        note(start+beat, pitch, 1.3, .12, "bass")
    for i, pitch in enumerate(notes):
        if pitch is not None:
            note(start+i*.5, pitch, .85, .15, "lead")
    if bar >= 2:
        for i in range(8):
            t = time(.065)
            brush = noise(t.size)
            add(start+i*.5, .027 * np.diff(brush, prepend=0) * np.exp(-75*t) * np.minimum(t*850, 1))
        for beat in (0, 2.5):
            t = time(.15)
            add(start+beat, .073 * sweep(t, 93, 42) * np.exp(-27*t) * np.minimum(t*350, 1))

# Taper the intro ends. The loop begins on its own downbeat with the previous bar's tails.
fade_in = round(.045*RATE)
fade_out = round(.018*RATE)
samples[:fade_in] *= np.linspace(0, 1, fade_in)
samples[loop_start-fade_out:loop_start] *= np.linspace(1, 0, fade_out)
write("music/celestial_gardens_intro.wav", samples[:loop_start]*.88)
write("music/celestial_gardens_loop.wav", samples[loop_start:]*.88)


def phrase(t, pitches, spacing):
    result = np.zeros_like(t)
    for index, midi in enumerate(pitches):
        start = round(index * spacing * RATE)
        elapsed = t[:len(t) - start]
        phase = 2 * np.pi * 440 * 2**((midi - 69) / 12) * elapsed
        result[start:] += (np.sin(phase) + .28 * np.sin(phase * 2)) * np.exp(-8 * elapsed) * np.minimum(elapsed * 200, 1)
    return result


# Keep the original shared RNG sequence for the unrelated effects and score.
noise(round(.18 * RATE))  # The former wall-kick noise draw.
effect("dive", .27, lambda t: (.53 * noise(t.size) + .68 * sweep(t, 620, 130)) * np.sin(np.pi*t/.27), .43)
effect("boss_hit", .26, lambda t: (sweep(t, 185, 48) + .38 * noise(t.size)) * np.exp(-13*t), .55)
effect("boss_defeat", .68, lambda t: phrase(t, (55, 59, 62, 67), .115) + .5 * sweep(t, 135, 39) * np.exp(-10*t), .58)
effect("victory", 1.55, lambda t: phrase(t, (69, 74, 78, 81, 86), .17)
       + .48 * phrase(t, (50, 57, 62, 66, 74), .17), .62)

# Eight bars at 150 BPM, with alternating bass and a minor-key ostinato.
BEAT = .40
INTRO = 0
loop_start = 0
samples = np.zeros(round(32 * BEAT * RATE), dtype=np.float64)
for bar, chord in enumerate(((50, 53, 57), (46, 50, 53), (48, 52, 55), (45, 49, 52)) * 2):
    for step in range(8):
        beat = bar * 4 + step * .5
        note(beat, chord[(0, 2, 1, 2)[step % 4]] + 12, .64, .13, "lead")
        if step % 2 == 0:
            note(beat, chord[0] - (12 if step % 4 == 0 else 0), .88, .19, "bass")
        drum = time(.12)
        hit = sweep(drum, 122, 46) if step % 4 == 0 else .35 * noise(drum.size)
        add(beat, .15 * hit * np.exp(-30 * drum) * np.minimum(drum * 400, 1))
write("music/guardian_loop.wav", samples)

# Short, dry footsteps for the three terrain groups.
step_rng = np.random.default_rng(19)
effect("step_grass", .11, lambda t: (.76 * step_rng.uniform(-1, 1, t.size) + .24 * sweep(t, 145, 59)) * np.exp(-37*t), .42)
effect("step_stone", .09, lambda t: (.44 * step_rng.uniform(-1, 1, t.size) + .56 * sweep(t, 430, 120)) * np.exp(-52*t), .45)
effect("step_wood", .13, lambda t: (.18 * step_rng.uniform(-1, 1, t.size) + .65 * sweep(t, 222, 151)
                                   + .17 * sweep(t, 730, 540)) * np.exp(-29*t), .42)
