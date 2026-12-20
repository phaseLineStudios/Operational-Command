"""Make the radio jamming loop: a barrage jammer heard through a VHF set. A warbling tone sweeps
up and down the band over rasping noise, its strength surging irregularly. Synthesized, so it
needs no licence. Seeded: a rerun gives the same file.

Run from the repo root: python tools/audio/make_jamming.py. Writes
src/audio/sfx/sfx_radio_jamming_loop.wav (44.1 kHz, 16-bit mono, a seamless loop), as loud as
the radio's static loop.
"""

import wave
from pathlib import Path

import numpy as np

RATE = 44100
SECONDS = 8.0
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "audio" / "sfx" / "sfx_radio_jamming_loop.wav"
STATIC = ROOT / "src" / "audio" / "sfx" / "sfx_radio_noise_loop.wav"


def _band(x: np.ndarray, lo: float, hi: float) -> np.ndarray:
    """[lo, hi] Hz of [x], cut in the frequency domain: periodic, so the loop stays seamless."""
    f = np.fft.rfftfreq(x.size, 1.0 / RATE)
    spec = np.fft.rfft(x)
    spec[(f < lo) | (f > hi)] = 0.0
    return np.fft.irfft(spec, x.size)


def _smooth_random(rng: np.random.Generator, n: int, per_second: float) -> np.ndarray:
    """Random values eased between [per_second] points a second, wrapping round the loop."""
    points = int(SECONDS * per_second)
    knots = rng.random(points)
    pos = np.arange(n) / n * points
    i = pos.astype(int)
    t = pos - i
    t = t * t * (3 - 2 * t)
    return knots[i] * (1 - t) + knots[(i + 1) % points] * t


def _rms(x: np.ndarray) -> float:
    return float(np.sqrt(np.mean(x * x)))


def jamming() -> np.ndarray:
    rng = np.random.default_rng(1983)
    n = int(RATE * SECONDS)
    t = np.arange(n) / RATE
    # the warble: a tone swept 500-1400 Hz three times a second, with a slower drift, so the
    # phase comes round whole at the loop's end
    sweep = 0.5 - 0.5 * np.cos(2 * np.pi * 3.0 * t)
    drift = 0.5 - 0.5 * np.cos(2 * np.pi * t / SECONDS * 2)
    freq = 500 + 900 * sweep * (0.6 + 0.4 * drift)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    phase *= np.round(phase[-1] / (2 * np.pi)) * 2 * np.pi / phase[-1]
    tone = np.tanh(2.5 * np.sin(phase))  # clipped: a harsh, square-ish buzz
    # rasp: noise chopped at 60 Hz, as a pulse jammer
    rasp = rng.standard_normal(n) * (0.55 + 0.45 * np.sign(np.sin(2 * np.pi * 60 * t)))
    hiss = rng.standard_normal(n)
    surge = 0.35 + 0.65 * _smooth_random(rng, n, 1.5)  # the jammer's strength comes and goes
    mix = 0.55 * tone * surge + 0.35 * rasp * surge + 0.3 * hiss
    return _band(mix, 300.0, 3000.0)  # a voice radio's passband


def main() -> None:
    with wave.open(str(STATIC)) as w:
        raw = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float64) / 32768
    out = jamming()
    out *= _rms(raw) / _rms(out)
    out = np.clip(out, -0.98, 0.98)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((out * 32767).astype(np.int16).tobytes())
    print("wrote", OUT, f"{SECONDS:.0f} s")


if __name__ == "__main__":
    main()
