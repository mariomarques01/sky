"""Import credited replacements as mono 32 kHz, 16-bit game effects."""
from pathlib import Path
import re
import subprocess
import sys
from tempfile import TemporaryDirectory
import wave

import numpy as np

PROJECT = Path(__file__).resolve().parents[1]
RATE = 32000
# Perceptually weighted RMS targets for these short effects.
TARGET_DB = {
    "jump": -26.0,
    "double_jump": -26.0,
    "triple_jump": -26.0,
    "wall_kick": -26.0,
    "coin": -17.0,
    "crystal": -20.0,
    "crystal_shell": -22.0,
}
LICENSES = {"CC0-1.0", "CC-BY-3.0", "CC-BY-4.0"}
EFFECT_NAME = re.compile(
    rf"(?P<effect>{'|'.join(TARGET_DB)})(?:_[1-9][0-9]*)?\.wav"
)


def credited_files():
    credits = (PROJECT / "docs/AUDIO_CREDITS.md").read_text(encoding="utf-8")
    for row in credits.splitlines():
        if not row.startswith("|"):
            continue
        fields = [field.strip() for field in row.strip("|").split("|")]
        if len(fields) >= 5 and fields[1] and fields[2] and fields[3] in LICENSES and "https://" in fields[4]:
            yield fields[0].strip("`")


def decode(*options, data=None):
    command = ["ffmpeg", "-nostdin", "-v", "error", *options,
               "-ac", "1", "-ar", str(RATE), "-f", "f32le", "pipe:1"]
    return np.frombuffer(subprocess.check_output(command, input=data), dtype="<f4")


def convert(source, target_db):
    samples = decode("-i", str(source))
    if not samples.size or not np.all(np.isfinite(samples)):
        raise ValueError("áudio vazio ou inválido")
    peak = np.max(np.abs(samples))
    active = np.flatnonzero(np.abs(samples) >= max(10 ** (-65 / 20), peak * 10 ** (-45 / 20)))
    if not active.size:
        raise ValueError("áudio silencioso")
    pad = round(.002 * RATE)
    samples = samples[max(0, active[0] - pad):active[-1] + pad + 1].copy()
    fade = min(round(.004 * RATE), len(samples) // 2)
    if fade >= 2:
        ramp = np.linspace(0.0, 1.0, fade)
        samples[:fade] *= ramp
        samples[-fade:] *= ramp[::-1]
    # Block-gated LUFS is unsuitable for clips below 400 ms. Use weighted RMS
    # with a low-cut and a high shelf as the loudness estimate for each effect.
    weighted = decode("-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
                      "-af", "highpass=f=80,treble=f=1682:g=4", data=samples.tobytes())
    rms = np.sqrt(np.mean(weighted ** 2))
    gain = min(10 ** (target_db / 20) / max(rms, 1e-7), .85 / np.max(np.abs(samples)))
    return (samples * gain * 32767).astype("<i2")


def import_samples():
    approved = set(credited_files())
    failure = False
    for source in sorted((PROJECT / "audio/source").glob("*.wav")):
        match = EFFECT_NAME.fullmatch(source.name)
        if not match:
            continue
        if source.name not in approved:
            print(f"{source.name}: registre fonte, autor, licença e link antes de importar.", file=sys.stderr)
            failure = True
            continue
        target = PROJECT / "audio/sfx" / source.name
        try:
            pcm = convert(source, TARGET_DB[match["effect"]])
            target.parent.mkdir(parents=True, exist_ok=True)
            with TemporaryDirectory(dir=target.parent) as directory:
                temporary = Path(directory) / target.name
                with wave.open(str(temporary), "wb") as output:
                    output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
                    output.writeframes(pcm.tobytes())
                temporary.replace(target)
        except (OSError, ValueError, subprocess.CalledProcessError) as error:
            print(f"{source.name}: {error}", file=sys.stderr)
            failure = True
            continue
        print(f"{source.relative_to(PROJECT)} → {target.relative_to(PROJECT)}")
    return not failure


if __name__ == "__main__":
    sys.exit(0 if import_samples() else 1)
