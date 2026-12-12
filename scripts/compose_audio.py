"""Bake TinyShift's six music loops, counter effects and completion cue offline on macOS.

Only NumPy and the system AAC encoder are needed. The app reads the finished
assets, never the synthesis code. No third-party samples or network calls.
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
from cafe_scores import SONGS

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


@lru_cache(maxsize=112)
def instrument(voice, key):
    """Original struck, plucked and sustained sounds. Cache pitches for offline use only."""
    hz = 440 * 2 ** ((key - 69) / 12)
    length = {"ivory": 4.8, "nylon": 2.85, "keys": 3.2, "wood": 1.95, "air": 8.75}[voice]
    t = seconds(length)
    rng = RNG(1777 + 108 * key + len(voice))
    phase = TAU * hz * t
    register = np.clip((320 / hz) ** .24, .64, 1.3)
    if voice == "air":
        # Small stereo differences come from separately panned chord tones.
        # A slow swell lets one harmony overlap the next without clicks.
        wave = np.zeros_like(t)
        for rate, level_ in [(1, .5), (1.0021, .26), (.9974, .28), (2.001, .135),
                             (3.004, .067), (4.99, .021)]:
            drift = .19 * np.sin(TAU * rng.uniform(.09, .26) * t)
            wave += level_ * np.sin(phase * rate + drift + rng.uniform(-3, 3))
        wave *= (.84 + .16 * np.sin(1.45 * t + rng.uniform(-3, 3)))
        return (wave * envelope(t, length, 1.68, 4.8) * register).astype(np.float32)
    if voice == "keys":
        # The tine is bright only at the attack. A slow tremolo opens the sustain.
        mod = (.1 + .67 * np.exp(-6 * t)) * np.sin(phase * 2.002)
        wave = (.82 * np.sin(phase + mod) + .18 * np.sin(phase * .9983 + mod)
                + .17 * np.sin(phase * 2.001) * np.exp(-4 * t))
        wave *= (.93 + .07 * np.sin(TAU * 3.7 * t)) * np.exp(-t / (.77 * register))
        attack = .009
    elif voice == "nylon":
        # A short initial pitch bend, string nodes and a resonant wooden body.
        wave = np.zeros_like(t)
        point = rng.uniform(.165, .225)
        bent = phase + .108 * (1 - np.exp(-43 * t))
        for k in range(1, 14):
            weight = np.sin(k * np.pi * point) / (np.sin(np.pi * point) * k ** 1.42)
            body = 1 + .35 * np.exp(-((hz * k - 200) / 43) ** 2)
            life = .77 * register / (1 + .31 * (k - 1))
            wave += weight * body * np.sin(bent * k * (1 + k * k * .000011)) * np.exp(-t / life)
        attack = .0038
    elif voice == "wood":
        bent = phase + .3 * (1 - np.exp(-23 * t))
        wave = (np.sin(bent) + .77 * np.sin(bent * 2.001) * np.exp(-1.95 * t)
                + .32 * np.sin(bent * 3.002) * np.exp(-4 * t))
        wave *= np.exp(-t * 2.33)
        attack = .016
    else:
        # A close-miked upright, with soft unisons and shorter high partials.
        wave = np.zeros_like(t)
        for k, weight in enumerate([1, .41, .176, .12, .063, .035, .024, .013], 1):
            base = phase * k * (1 + .000073 * k * k)
            phase0 = rng.uniform(-.9, .9)
            pair = .69 * np.sin(base + phase0) + .31 * np.sin(base * 1.00135 - phase0)
            fall = (1 + .49 * (k - 1)) / (1.09 * register)
            wave += weight * pair * (.79 * np.exp(-t * fall) + .21 * np.exp(-t * fall * 3.1))
        attack = .010
    onset = seconds(.18)
    finger = noise(onset, rng, 160, 3100 if voice == "nylon" else 1450)
    wave[:len(onset)] += (.108 if voice == "nylon" else .046) * finger * np.exp(-onset * 51)
    return (wave * envelope(t, length, attack, .35) * register).astype(np.float32)


@lru_cache(maxsize=16)
def brush(stroke, variation):
    rng = RNG(900 + variation)
    t = seconds(.69)
    if stroke == "kick":
        pulse = np.sin(TAU * (58 * t + .78 * (1 - np.exp(-42 * t))))
        return (pulse * np.exp(-13 * t) * envelope(t, .69, .006, .15)).astype(np.float32)
    if stroke == "swish":
        sweep = noise(t, rng, 580, 4100) * envelope(t, .69, .23, .45)
        return (.75 * sweep + .25 * np.roll(sweep, 41)).astype(np.float32)
    return (noise(t, rng, 1000, 6100) * np.exp(-21 * t)
            * envelope(t, .69, .013, .13)).astype(np.float32)


def cafe_score(name):
    song = SONGS[name]
    length = round(8 * len(song.phrases) * song.bar * RATE)
    assert length % 1024 == 0  # no partial AAC frame at the wrap
    bus = np.zeros((length, 2), dtype=np.float32)
    rng = RNG(song.seed)
    for section, (sheet, power) in enumerate(zip(song.phrases, song.dynamics, strict=True)):
        lines = sheet.strip().splitlines()
        assert len(lines) == 8
        for bar, line in enumerate(lines):
            chord, *melody = line.split()
            assert len(melody) == song.slots
            start = song.bar * (section * 8 + bar)
            beat = song.bar / song.slots
            root, low, mid, top = (pitch(k) + song.shift for k in song.chords[chord].split())

            def note(voice, key, grid, gain, pan=0, hold=None):
                swing = .19 if name == "CornerLatte" and int(grid) % 2 == 1 else 0
                at = start + (grid + swing) * beat + rng.uniform(-.010, .010)
                sound = instrument(voice, key)
                if hold is not None and hold < len(sound) / RATE:
                    # Dampen the string or release the key before the next change.
                    sound = sound[:round(hold * RATE)].copy()
                    fade = min(len(sound), round(.18 * RATE))
                    sound[-fade:] *= np.linspace(1, 0, fade) ** 2
                add(bus, sound, at, gain * power * rng.uniform(.927, 1.068), pan)

            def tune(voice, gain, pan, duration):
                for i, key in enumerate(melody):
                    if key == "-":
                        continue
                    accent = 1 if i == 0 else .91 if i % 2 == 0 else .75
                    note(voice, pitch(key) + song.shift, i, gain * accent, pan, duration)

            if name == "MorningPages":
                # Wavering three-beat accompaniment, opening up in the middle eight.
                tune("ivory", .88, .14, 2.12)
                note("ivory", root, .025, .33, -.24, 2.33)
                if section in (0, 4, 7):
                    for i, key in enumerate([low, mid, top]):
                        note("ivory", key, 1.96 + .073 * i, .235, -.13 + .075 * i, 1.72)
                    if bar % 2 == 0:
                        note("ivory", mid, 4.11, .168, -.28, 1.22)
                else:
                    for i, key in enumerate([low, mid, top, mid, low]):
                        if i == 4 and bar % 2 == 1:
                            continue
                        note("ivory", key, 1 + i + .036 * (i % 2), .20 + .056 * (i == 2),
                             -.23 + .054 * i, 1.61)
                    if section in (2, 5) and bar in (0, 2, 4, 6):
                        note("ivory", root + 12, 3.04, .26, -.17, 1.32)
                if section in (3, 5, 6) and bar in (1, 3, 6):
                    note("ivory", top + 12, 4.15, .19, .36, 1.55)
            elif name == "WheatPath":
                tune("nylon", .90, .23, 1.47)
                note("nylon", root, .015, .50, -.20, 1.54)
                # Alternate the thumb between the root and an open lower string.
                fingers = [(1, mid), (2, low), (3, top), (4, low), (5, mid), (7, low)]
                if section in (1, 3, 5):
                    fingers = [(1, low), (2, mid), (3, low), (4, root), (5, top), (6, mid)]
                for step, key in fingers:
                    if step >= 5 and bar in (3, 7):
                        continue
                    gain = .29 if step != 4 else .37
                    note("nylon", key, step, gain, -.30 + .023 * step, 1.22)
                if section in (1, 2, 4):
                    note("wood", root, .054, .175, 0, 1.12)
                    if bar % 2 == 0:
                        for j, key in enumerate([low, mid, top]):
                            note("nylon", key, 5.02 + .049 * j, .156, .37, .62)
                if bar == 7 and section in (0, 2, 3):
                    note("nylon", top + 12, 5.22, .205, -.25, 1.56)
            elif name == "CornerLatte":
                tune("keys", .76, .13, 1.34)
                note("wood", root, .023, .54, -.10, 1.45)
                note("wood", root + (7 if bar % 2 == 0 else 12), 4.05, .34, -.10, 1.04)
                strokes = [(1, .82), (4, .67)] if bar % 2 == 0 else [(0, .95), (5, .58)]
                if section == 2:
                    strokes = [(0, .64), (3, .73), (6, .51)]
                for step, hold in strokes:
                    for i, key in enumerate([low, mid, top]):
                        note("keys", key, step + .036 * i, .246, -.29 + .048 * i, hold)
                # Soft heel and brush, no bright cymbal or counter bell.
                for hit in (0, 4):
                    add(bus, brush("kick", 0), start + hit * beat, .18 * power, -.055)
                for hit in (2, 6):
                    if section == 5 and bar > 5:
                        continue
                    at = start + hit * beat + rng.uniform(-.007, .011)
                    add(bus, brush("swish", bar % 4), at - .143, .030 * power, -.26)
                    add(bus, brush("tap", bar % 4), at, .072 * power, .23)
            else:
                # Long overlapping swells. Two sides answer at different delays.
                for key, grid, weight, pan in [(root, -.82, .21, -.09), (low, -.64, .19, -.54),
                                               (mid, -.33, .176, .49), (top, -.22, .118, .07)]:
                    note("air", key, grid, weight, pan)
                for i, key in enumerate(melody):
                    if key == "-":
                        continue
                    n = pitch(key)
                    note("ivory", n, i, .29, .10)
                    note("keys", n, i + 1.47, .082, -.54)
                    note("keys", n, i + 3.0, .039, .48)
                if section in (1, 2) and bar % 2 == 0:
                    note("air", mid + 12, 2.18, .065, -.13)
    mixed = room(bus, song.tail, song.wet)
    return level(mixed, -23.3, .55)


def encode_music(destination, name, data):
    with tempfile.TemporaryDirectory() as staging:
        source = Path(staging) / (name + ".wav")
        encoded = Path(staging) / (name + ".m4a")
        write(source, data)
        subprocess.run(["/usr/bin/afconvert", "-f", "m4af", "-d", "aac", "-b", "128000",
                        "-q", "127", str(source), str(encoded)], check=True)
        (destination / encoded.name).write_bytes(encoded.read_bytes())
        print(f"{name}  {len(data) / RATE:.2f}s  stereo")


def effects(name, seed):
    rng = RNG(seed)
    bus = np.zeros(round(RATE * .62))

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
    else:
        folds = [(0, .19, .86), (.13, .27, 1), (.32, .13, .55)] if name == "Paper" else [
            (0, .19, 1), (.104, .20, .48)]
        for start, duration, power in folds:
            rustle(start, duration, 1600, 6120, .33 * power)
            rustle(start + .02, duration, 340, 1840, .65 * power)
            hit(start + .047, [205, 293, 415], [1, .45, .21], .037, .01, .21 * power)
    return bus


def sounds(destination):
    # Short reflections keep all the countertop sounds in the same room.
    recipe = {"Tongs": (125, -32), "Tray": (126, -32), "Paper": (127, -31), "HandOver": (129, -33)}
    for name, (seed, volume) in recipe.items():
        raw = effects(name, seed)
        wet = room(np.column_stack([raw, raw]).astype(np.float32), .42, .113).mean(axis=1)
        wet *= envelope(seconds(len(wet) / RATE), len(wet) / RATE, .0015, .04)
        sound = level(wet, volume, .45)
        write(destination / (name + ".wav"), sound)
        print(f"{name:16} {len(raw) / RATE:.3f}s  peak {np.max(np.abs(sound)):.3f}")


def completion(destination):
    """A short, rising three-note cadence. Separate from the looping score and counter mix."""
    duration = 2.18
    dry = seconds(duration) * 0
    for at, note, velocity in [(0.025, "G4", 0.93), (0.295, "D5", 0.83), (0.665, "G5", 1.0)]:
        n = pitch(note)
        # A felt hammer and a quieter octave below give each note a rounded start.
        for voice, key, gain, decay in [("felt", n, 1.0, 0.54), ("felt", n - 12, 0.30, 0.65),
                                        ("box", n, 0.20, 0.33)]:
            start = round(at * RATE)
            sample = tone(voice, key)[:len(dry) - start]
            t = np.arange(len(sample)) / RATE
            dry[start:start + len(sample)] += velocity * gain * sample * np.exp(-t / decay)
    wet = room(np.column_stack([dry, dry]), .68, .18).mean(axis=1)
    wet *= envelope(seconds(duration), duration, .022, .38)
    cue = level(wet, -22.5, .45)
    write(destination / "Completion.wav", cue)
    print(f"Completion       {duration:.3f}s  peak {np.max(np.abs(cue)):.3f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--only", choices=("music", "sounds", "completion", "carols", "cafe", *SONGS))
    parser.add_argument("--output", type=Path, default=SOUND)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    if args.only in (None, "completion"):
        completion(args.output)
    if args.only in (None, "sounds"):
        sounds(args.output)
    if args.only in (None, "music", "carols"):
        for evening in (False, True):
            encode_music(args.output, "Lamplight" if evening else "SugarSnow", score(evening))
    for name in SONGS:
        if args.only in (None, "music", "cafe", name):
            encode_music(args.output, name, cafe_score(name))


if __name__ == "__main__":
    main()
