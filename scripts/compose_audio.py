"""Bake TinyShift's original Christmas music and tiny voices offline on macOS.

Only NumPy and the system AAC encoder are needed. The app reads the finished
assets, never the synthesis code. No recorded voices, samples or network calls.
"""
from __future__ import annotations

import argparse
from functools import lru_cache
from pathlib import Path
import subprocess
import tempfile
import wave

import numpy as np

from carols import CHORDS, EVENING, SPRING

SOUND = Path(__file__).resolve().parents[1] / "Sources/BakeryScene/Resources/Sound"
RATE = 48000
TAU = 2 * np.pi
RNG = np.random.default_rng


def seconds(duration):
    return np.arange(round(duration * RATE)) / RATE


def envelope(t, duration, attack=0.01, release=0.05):
    ramp = np.minimum(t / attack, (duration - t) / release)
    return np.sin(np.clip(ramp, 0, 1) * (np.pi / 2)) ** 2


def pitch(name):
    step = "C D EF G A B".index(name[0])
    return 12 * (int(name[-1]) + 1) + step + {"": 0, "b": -1, "#": 1}[name[1:-1]]


def level(signal, db, ceiling=0.55):
    # Match intensity with ample headroom for the three independently muted layers.
    rms = np.sqrt(np.mean(signal ** 2))
    gain = min(ceiling / np.abs(signal).max(), 10 ** (db / 20) / rms)
    return (signal * gain).astype(np.float32)


def write(path, data):
    pcm = (np.clip(data, -1, 1) * 32767).round().astype("<i2")
    with wave.open(str(path), "wb") as f:
        f.setparams((1 if pcm.ndim == 1 else pcm.shape[1], 2, RATE, len(pcm), "NONE", "PCM"))
        f.writeframes(pcm.tobytes())


def add(bus, sound, at, gain, pan=0):
    """Wrap a note's release into the next pass of the same musical phrase."""
    start = round(at * RATE) % len(bus)
    mono = sound * gain
    if bus.ndim == 2:
        mono = mono[:, None] * np.sqrt([1 - pan, 1 + pan])
    n = min(len(sound), len(bus) - start)
    bus[start:start + n] += mono[:n]
    if n < len(sound):
        bus[:len(sound) - n] += mono[n:]


def noise(t, rng, low, high):
    white = rng.normal(size=len(t))
    widths = np.fft.rfftfreq(len(t), 1 / RATE)
    band = np.exp(-(widths / high) ** 2) - np.exp(-(widths / low) ** 2)
    filtered = np.fft.irfft(np.fft.rfft(white) * band, n=len(t))
    return filtered / filtered.std()


# Attack, natural decay, ratios between partials and their strengths.
TIMBRE = {
    "felt": (0.009, 0.97, (1, 2.001, 3.005, 4.013, 5.029, 6.050), (1, .35, .13, .074, .026, .014)),
    "box": (0.004, 0.74, (1, 2.004, 3.973, 5.43, 8.79), (1, .24, .13, .070, .032)),
    "pluck": (0.005, 0.45, (1, 2, 3.001, 4.004, 5.011, 6.016), (1, .6, .18, .19, .07, .05)),
    "bass": (0.028, 0.57, (1, 2.001, 3.002, 4.004), (1, .56, .18, .05)),
    "veil": (0.28, 1.38, (1, 2, 3, 4, 5, 6), (1, .42, .20, .102, .035, .01)),
}


@lru_cache(maxsize=180)
def tone(kind, number):
    attack, life, ratios, amps = TIMBRE[kind]
    rng = RNG(number * 17 + len(kind) * 131)
    hz = 440 * 2 ** ((number - 69) / 12)
    life *= np.clip((360 / hz) ** 0.26, .78, 1.38)
    length = min(4.4, life * 5)
    t = seconds(length)
    y = np.zeros_like(t)
    for i, (partial, weight) in enumerate(zip(ratios, amps)):
        fall = np.exp(-t / life * (1 + i * (1.75 if kind == "box" else .53)))
        phase = rng.uniform(-1, 1)
        bend = (1 - np.exp(-65 * t)) * (0.012 if kind != "box" else 0)
        angle = (hz * t + bend) * TAU * partial
        main = np.sin(angle + phase)
        if kind in ("felt", "box", "veil"):
            # Slight unisons and a slow beating tail soften the struck notes.
            width = .0031 if kind == "veil" else .0011
            main = 0.71 * main + 0.29 * np.sin(angle * (1 + width) - phase)
            if kind == "veil":
                main += 0.45 * np.sin(angle * .996 + rng.uniform(-3, 3))
        y += weight * main * fall
    if kind != "veil":
        click = np.exp(-t * 99) * rng.normal(size=len(t))
        y += 0.052 * np.convolve(click, np.ones(13) / 3.61, mode="same")
    y *= envelope(t, length, attack, 0.5 if kind == "veil" else 0.26)
    return (y * np.clip((410 / hz) ** .24, .68, 1.38)).astype(np.float32)


@lru_cache(maxsize=8)
def jingle(index):
    """A few loose pellets in a ring of small sleigh bells, never a metronome."""
    rng = RNG(901 + index)
    t = seconds(0.58)
    out = np.zeros_like(t)
    for bell in (2310, 2871, 3420, 4400, 5183):
        base = bell * rng.uniform(.97, 1.04)
        for offset in (0, .042, .129, .183):
            x = np.maximum(0, t - offset - rng.uniform(0, .036))
            for ratio in (1, 1.552, 2.256):
                freq = base * ratio * rng.uniform(.976, 1.021)
                amp = (.92 - offset * 3) * rng.uniform(.35, 1.0) / ratio
                out += amp * np.sin(TAU * x * freq) * np.exp(-x * rng.uniform(22, 45))
    out += .55 * noise(t, rng, 2700, 7900) * np.exp(-9 * t)
    return level(out * envelope(t, .58), -24) * 3.8


def room(dry, tail, wet):
    """Independent early reflections and a soft diffuse tail. Circular for the score."""
    result = dry.copy()
    for side in range(2):
        rng = RNG(3001 + side * 809)
        t = seconds(tail)
        impulse = rng.normal(size=len(t)) * np.exp(-t * 6.4 / tail)
        impulse *= envelope(t, tail, .087, .09)
        impulse = np.convolve(impulse, np.ones(7) / 7, mode="same")
        impulse /= np.sqrt(np.sum(impulse ** 2))
        for time, amplitude in [(.022, .39), (.041, .25), (.076, .18), (.119, .17)]:
            impulse[round((time + rng.uniform(0, .008)) * RATE)] += amplitude
        kernel = np.fft.rfft(impulse.astype(np.float32), n=len(dry))
        feed = 0.67 * dry[:, side] + 0.33 * dry[:, 1-side]
        result[:, side] += wet * np.fft.irfft(np.fft.rfft(feed) * kernel, n=len(dry))
    return result


def score(evening):
    # Whole bars are an exact number of AAC frames at 48 kHz.
    bars, step, shift = (EVENING, 2.24, -2) if evening else (SPRING, 1.92, 2)
    bus = np.zeros((round(64 * step * RATE), 2), dtype=np.float32)
    rng = RNG(816 if evening else 510)
    for section, (sheet, lead, weight, pattern) in enumerate(bars):
        lines = sheet.strip().splitlines()
        assert len(lines) == 8
        for index, line in enumerate(lines):
            chord, *melody = line.split()
            assert len(melody) == 6
            bar = section * 8 + index
            start = bar * step
            bass, low, mid, high = (pitch(n) + shift for n in CHORDS[chord].split())

            def play(instrument, note, pulse, velocity, pan=0):
                time = start + step * pulse / 6 + rng.uniform(-.011, .011)
                gain = weight * velocity * rng.uniform(.93, 1.065)
                add(bus, tone(instrument, note), time, gain, pan)

            for i, name in enumerate(melody):
                if name == "-":
                    continue
                note = pitch(name) + shift
                velocity = [1, .69, .76, .91, .69, .74][i]
                play(lead, note, i, velocity, .095 if lead != "box" else -.14)
                if lead == "box":
                    play("felt", note - 12, i + .06, .34 * velocity, .12)
                if lead != "box" and i == 0 and index in (0, 4, 6):
                    play("box", note + 12, i + .016, .29, -.18)
            if bar < 64 - 1:
                play("bass", bass, .01, .46 if evening else .52, -.10)
            if pattern == "roll":
                for beat, note in enumerate([low, mid, high, mid, low], 1):
                    play("pluck", note, beat, .24 if beat != 3 else .32, -.32)
                play("felt", bass + 12, 3, .27, .17)
            elif pattern == "sway":
                for pulse in (1.55, 3.04):
                    for j, note in enumerate((low, mid, high)):
                        play("felt", note, pulse + j * .043, .21, .28 - .12 * j)
                play("pluck", high, 5, .19, -.3)
            elif index != 7:
                for beat, note in [(1, low), (2.08, mid), (3, high)]:
                    play("pluck", note, beat, .22, -.25)
            if pattern != "light" or index in (2, 3, 4, 5):
                for note, pan in [(low, .30), (high, -.24)]:
                    play("veil", note, .11, .132 if evening else .10, pan)
            if index == 7 and section in (0, 2, 4, 6):
                for k, note in enumerate([low, mid, high]):
                    play("box", note + 12, 3 + .73 * k, .31, -.29 + k * .22)
            if bar in (0, 7, 15, 31, 39, 47, 55) or (not evening and bar in (2, 11, 20, 34, 51)):
                for hit, gain, pan in [(0, .43, .32), (3, .32, -.33)]:
                    if evening and hit == 3:
                        continue
                    add(bus, jingle((bar + hit) % 8), start + step * hit / 6 + .01, gain * weight, pan)
    return level(room(bus, 2.0 if evening else 1.62, .27), -23.6 if evening else -23.0)


def music(destination, evening):
    name = "Lamplight" if evening else "SugarSnow"
    with tempfile.TemporaryDirectory() as staging:
        source = Path(staging) / (name + ".wav")
        encoded = Path(staging) / (name + ".m4a")
        data = score(evening)
        write(source, data)
        subprocess.run(["/usr/bin/afconvert", "-f", "m4af", "-d", "aac", "-b", "128000",
                        "-q", "127", str(source), str(encoded)], check=True)
        (destination / encoded.name).write_bytes(encoded.read_bytes())
        print(f"{name}  {len(data) / RATE:.2f}s  stereo")


# Each syllable describes a start, duration, pitch contour in Hz and the
# fraction of the sound spent with the mouth open. No text-to-speech or samples.
VOICES = {
    "TomatoHello": [(0, .22, (252, 315, 339, 307), .24),
                    (.255, .34, (291, 342, 412, 386, 322), .78)],
    "TomatoReply": [(0, .16, (312, 372, 346), .22),
                    (.166, .305, (322, 350, 311, 252), .38)],
    "TomatoHum": [(0, .50, (260, 282, 320, 324, 315, 268), .08)],
    "BaiHello": [(0, .19, (404, 497, 531, 485), .51),
                 (.221, .325, (464, 578, 645, 610, 554), .86)],
    "BaiReply": [(0, .27, (410, 449, 538, 546, 502), .44),
                 (.29, .19, (446, 510, 465, 390), .28)],
    "BaiThanks": [(0, .153, (502, 611, 532), .67),
                  (.175, .148, (479, 575, 511), .62),
                  (.332, .252, (434, 477, 429, 389), .17)],
}


def syllable(duration, notes, openness, bunny, rng):
    t = seconds(duration)
    n = len(t)
    x = t / duration
    bend = np.linspace(0, len(notes)-1, n, endpoint=False)
    progress = bend % 1
    smoothed = np.floor(bend) + progress ** 2 * (3 - 2 * progress)
    base = np.interp(.60 * bend + .40 * smoothed, np.arange(len(notes)), notes)
    changes = np.arange(0, duration + .016, .016)
    flutter = np.interp(t, changes, rng.normal(scale=.006, size=len(changes)))
    freq = base * (1 + flutter + .011 * np.sin(TAU * 6.3 * t) * np.sqrt(x))
    angle = TAU * np.cumsum(freq) / RATE
    mouth = np.sin(np.pi * x ** 1.12) ** 1.8 * openness
    # Broad, sliding nasal and oral resonances. A little upper partial shines
    # through with an open mouth, but the breath always leads the voiced part.
    scale = 1.18 if bunny else 1
    formants = [
        (scale * (380 + 400 * mouth), 180, 1.2),
        (scale * (1080 + 290 * mouth), 215, .58 + .53 * mouth),
        (scale * (2210 + 590 * mouth), 255, .26 + .92 * mouth),
        (scale * (3390 - 310 * x), 315, .18 + .37 * mouth),
    ]
    signal = np.zeros_like(t)
    for harmonic in range(1, 18):
        hz = harmonic * freq
        power = .075 + sum(level_ * np.exp(-.5 * ((hz - center) / width) ** 2)
                            for center, width, level_ in formants)
        if harmonic == 1:
            power += .62
        signal += power * np.sin(harmonic * angle - .43 * harmonic) / harmonic ** 1.12
    # A soft consonant and a small breathy exhale at the end of each note.
    signal += noise(t, rng, 900, 4100) * (.014 + .033 * mouth + .07 * np.abs(2 * x - 1) ** 3)
    weight = envelope(t, duration, .044, min(.13, duration * .43))
    return signal * weight * (.75 + .25 * np.sin(np.pi * x) + .032 * np.sin(TAU * 19 * t))


def voice(name, index):
    rng = RNG(291 + index)
    line = VOICES[name]
    track = np.zeros(round(RATE * (line[-1][0] + line[-1][1] + .26)))
    for j, (start, span, notes, openness) in enumerate(line):
        part = syllable(span, notes, openness, name.startswith("Bai"), rng)
        add(track, part, start + .006, .78 if j == 0 and len(line) > 1 else 1)
    return track


def effects(name, index):
    rng = RNG(119 + index)
    bus = np.zeros(round(RATE * (.86 if name == "Coin" else .62)))

    def hit(start, freqs, amps, decay, attack, gain):
        span = min(decay * 5, len(bus) / RATE - start)
        t = seconds(span)
        sound = sum(amp * np.sin(TAU * hz * t) * np.exp(-t * (1 + .33 * i) / decay)
                    for i, (amp, hz) in enumerate(zip(amps, freqs)))
        add(bus, sound * envelope(t, span, attack, span / 5), start, gain)

    def rustle(at, length, bottom, top, gain):
        t = seconds(length)
        filt = noise(t, rng, bottom, top)
        ripples = np.linspace(0, length, round(140 * length) + 1)
        detail = np.interp(t, ripples, rng.uniform(.15, 1, len(ripples)) ** 2)
        add(bus, filt * detail * envelope(t, length, length * .16, length * .58), at, gain)

    if name == "Tongs":
        for start, power in [(0, .52), (.061, 1.0)]:
            hit(start, [884, 1831, 2981, 5110], [1, .62, .31, .22], .043, .0018, power)
            rustle(start, .038, 1400, 8400, power * .54)
    elif name == "Tray":
        hit(0, [174, 346, 493, 900], [1, .85, .34, .26], .055, .003, 1)
        hit(.052, [226, 487, 650], [.5, .22, .24], .046, .002, .75)
        rustle(.003, .12, 550, 3150, .36)
    elif name == "Coin":
        for start, power, span in [(0, .62, .066), (.074, 1, .132)]:
            hit(start, [1319, 1760, 2642, 3700, 5364], [1, .68, .22, .125, .064],
                span, .003, power)
            rustle(start, .036, 2100, 7200, .3)
    else:
        folds = [(0, .19, .86), (.13, .27, 1), (.32, .13, .55)] if name == "Paper" else [
            (0, .19, 1), (.104, .20, .48)]
        for start, duration, power in folds:
            rustle(start, duration, 1600, 6120, .33 * power)
            rustle(start + .02, duration, 340, 1840, .65 * power)
            hit(start + .047, [205, 293, 415], [1, .45, .21], .037, .01, .21 * power)
    return bus


def sounds(destination):
    # Use the same short room for the two voices and for the countertop.
    volume = {"Tongs": -32, "Tray": -32, "Paper": -31, "Coin": -32, "HandOver": -33}
    for index, name in enumerate([*VOICES, *volume]):
        raw = voice(name, index) if name in VOICES else effects(name, index)
        wet = room(np.column_stack([raw, raw]).astype(np.float32), .42, .113).mean(axis=1)
        wet *= envelope(seconds(len(wet) / RATE), len(wet) / RATE, .0015, .04)
        sound = level(wet, volume.get(name, -23.5), .45)
        write(destination / (name + ".wav"), sound)
        print(f"{name:16} {len(raw) / RATE:.3f}s  peak {np.max(np.abs(sound)):.3f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", choices=("music", "sounds"))
    parser.add_argument("--output", type=Path, default=SOUND)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.only != "music":
        sounds(args.output)
    if args.only != "sounds":
        for evening in (False, True):
            music(args.output, evening)


if __name__ == "__main__":
    main()
