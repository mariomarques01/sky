"""Generate only the jump, coin and crystal WAVs with the Python standard library."""

from math import exp, sin, tau
from pathlib import Path
from struct import pack
import wave

RATE = 32000
SFX = Path(__file__).resolve().parents[1] / "sfx"

# Seconds, attack, gain, and type-specific timbre parameters. Each base
# sound is a separate take so the fallback is distinct from the numbered WAVs.
JUMPS = (
    (.096, .008, .36, 248, 300, .23),
    (.086, .010, .35, 225, 305, .18),
    (.101, .007, .36, 275, 265, .27),
    (.092, .012, .35, 256, 350, .12),
)
COINS = (
    (.090, .004, .40, 2.74, .19, 57),
    (.085, .003, .38, 2.19, .28, 64),
    (.099, .006, .40, 3.01, .13, 46),
)
CRYSTALS = (
    (.117, .007, .39, 1.994, .25, 28),
    (.110, .008, .38, 2.011, .32, 32),
    (.126, .005, .39, 2.002, .19, 25),
    (.119, .010, .38, 1.987, .29, 35),
)


def smooth(value):
    value = min(1.0, max(0.0, value))
    return value * value * (3.0 - 2.0 * value)


def jump(t, duration, start_pitch, rise, harmonics):
    # The ascending pitch flattens into the decay.
    phase = tau * (start_pitch * t + rise * t**2 / (2 * duration)
                   - rise * t**3 / (6 * duration**2))
    return (sin(phase) * exp(-29 * t)
            + harmonics * sin(2 * phase) * exp(-54 * t)
            + .10 * sin(3 * phase) * exp(-91 * t))


def coin(t, _duration, ratio, brightness, decay):
    phase = tau * 1046.5 * t
    return (sin(phase) * exp(-decay * t)
            + brightness * sin(ratio * phase) * exp(-98 * t)
            + .10 * sin(4.17 * phase) * exp(-150 * t))


def crystal(t, _duration, ratio, brightness, decay):
    phase = tau * 740.0 * t
    second = sin(ratio * phase) * exp(-49 * t)
    shimmer = sin(3.002 * phase) * exp(-66 * t) * smooth(t / .014)
    return sin(phase) * exp(-decay * t) + brightness * second + .19 * shimmer


def write_takes(name, signal, takes):
    for index, (duration, attack, gain, *timbre) in enumerate(takes):
        count = round(duration * RATE)
        samples = []
        for sample in range(count):
            t = sample / RATE
            envelope = smooth(t / attack) * smooth((count - 1 - sample) / (.018 * RATE))
            samples.append(signal(t, duration, *timbre) * envelope)
        scale = 32767 * gain / max(map(abs, samples))
        filename = f"{name}_{index}.wav" if index else f"{name}.wav"
        with wave.open(str(SFX / filename), "wb") as output:
            output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
            output.writeframes(pack(f"<{count}h", *(round(sample * scale) for sample in samples)))


def bake():
    write_takes("jump", jump, JUMPS)
    write_takes("coin", coin, COINS)
    write_takes("crystal", crystal, CRYSTALS)


if __name__ == "__main__":
    bake()
