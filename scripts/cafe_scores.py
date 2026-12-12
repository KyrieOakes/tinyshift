"""Four original TinyShift lead sheets. A dash leaves space for the previous note.

Each line is one bar. The first column names a voicing, followed by the melody
in eighth notes. Arrangement, instruments and the performed timing live in
compose_audio.py. These patterns are never interpreted by the running app.
"""
from __future__ import annotations

from dataclasses import dataclass

from carols import CHORDS


@dataclass(frozen=True)
class Song:
    bar: float
    slots: int
    shift: int
    chords: dict[str, str]
    phrases: tuple[str, ...]
    dynamics: tuple[float, ...]
    seed: int
    tail: float
    wet: float


# 窗台晨光 — slow waltz in A flat. Leave the pickup on the previous bar, so
# the last two notes of the loop are also the way back into the opening.
WINDOW = """
C6   E5 - - G5 - E5
G/B  D5 - - - B4 -
Am7  C5 - E5 - G5 -
Em/G B4 - - - - -
Fmaj A4 - C5 E5 - D5
C/E  G4 - - - A4 -
Dm7  F4 - A4 D5 - C5
G7   B4 - - - G4 B4
"""

WINDOW_B = """
C    E5 - - G5 A5 -
G/B  D5 - - B4 - G4
Am7  C5 - D5 E5 - C5
Em   B4 - - - G4 -
F6   A4 - - F5 - D5
C/G  E5 - - G4 - A4
G7   B4 - C5 D5 - B4
C    C5 - - - - -
"""

PAGES = """
Fmaj - C5 - A4 - G4
Em   B4 - - G4 - E4
Dm7  A4 - C5 - D5 -
C/E  E5 - G5 - E5 -
F6   D5 - - A4 - C5
Am7  E5 - - - G5 -
D7   F#5 - E5 - D5 -
Gs   C5 - - - A4 G4
"""

GARDEN = """
Am7  E5 - - - C5 E5
Em   G5 - E5 B4 - -
Fmaj C5 - - - A4 B4
C/E  G4 - - - - -
Dm7  F4 - A4 C5 - A4
Em   G4 - E4 - B4 -
F6   A4 - - D5 - A4
G7   B4 - - - G4 D5
"""

RETURN = """
Fmaj E5 - - C5 - G4
C/E  - - E4 G4 - -
Dm7  F4 - - A4 C5 -
Am7  E5 - - - C5 -
F6   D5 - A4 - - -
C/G  G4 - - E4 - G4
Gs   A4 - - C5 - -
G7   B4 - - - G4 D5
"""

# 麦田小径 — fretted voicings in D with open strings left ringing.
STRINGS = {
    "D": "D3 A3 D4 F#4", "D9": "D3 A3 E4 F#4", "D/F#": "F#2 A3 D4 F#4",
    "A": "A2 E3 A3 C#4", "A7": "A2 E3 G3 C#4", "A/C#": "C#3 E3 A3 C#4",
    "As": "A2 E3 A3 D4", "G": "G2 D3 B3 G4", "G6": "G2 D3 B3 E4",
    "Bm7": "B2 F#3 A3 D4", "F#m": "F#2 C#3 A3 C#4", "Em": "E2 B2 G3 E4",
    "Em7": "E2 B2 G3 D4", "Gm6": "G2 E3 Bb3 D4", "E7": "E2 B2 G#3 D4",
}

FIELDS = """
D9    - - F#4 A4 - - E4 -
A/C#  C#4 - - E4 - - - -
Bm7   D4 - F#4 - A4 - B4 -
G6    G4 - - - E4 - - -
D/F#  F#4 - - A4 - - D5 -
Em7   B4 - A4 G4 - - - E4
As    D4 - - - E4 - F#4 -
A7    G4 - E4 - - - - A3
"""

MEADOW = """
G     B4 - - A4 - - G4 -
D/F#  A4 - - - F#4 - D4 -
Em    E4 - G4 - B4 - - -
A7    - - C#5 B4 A4 - - -
F#m   F#4 - A4 - - - C#5 -
Bm7   D5 - - - B4 A4 - -
Em7   G4 - B4 A4 - G4 - -
A     E4 - - - - - - -
"""

PATH = """
Bm7   - - B3 D4 - - F#4 -
F#m   A4 - - - F#4 - - -
G6    G4 - E4 - D4 - - B3
D     A3 - - - - - - -
G     D4 - - G4 - - B4 -
Gm6   Bb4 - - - G4 - E4 -
D9    F#4 - E4 D4 - - - E4
A     C#4 - - - - - E4 A4
"""

WHEAT_END = """
G6    B4 - - E5 - - D5 -
D/F#  A4 - - - F#4 - - -
Em7   G4 - A4 B4 - - A4 -
Bm7   F#4 - - D4 - - - -
G     B3 - D4 - G4 - - -
E7    G#4 - - - B4 - - -
As    A4 - - D4 - - E4 -
A7    C#4 - - - - - - -
"""

# 街角拿铁 — root + three upper tones. Short, syncopated electric-piano
# answers alternate with open space for the double bass and brushed snare.
LOUNGE = {
    "F6": "F2 A3 D4 G4", "F9": "F2 A3 C4 G4", "F/A": "A2 F3 C4 E4",
    "Bb9": "Bb2 A3 C4 D4", "Bbm6": "Bb2 Ab3 Db4 G4", "Bb6": "Bb2 F3 C4 G4",
    "Gm9": "G2 Bb3 F4 A4", "C13": "C3 Bb3 E4 A4", "C7": "C3 E3 Bb3 D4",
    "Am7": "A2 G3 C4 E4", "A7": "A2 G3 C#4 F#4", "Aalt": "A2 G3 Bb3 C#4",
    "Dm9": "D3 F3 C4 E4", "D7": "D3 F#3 C4 E4", "Dalt": "D3 F#3 C4 Eb4",
    "Eb9": "Eb3 G3 Db4 F4", "G13": "G2 F3 B3 E4", "Cm9": "C3 Eb3 Bb3 D4",
    "F13": "F2 Eb3 A3 D4", "Em7b5": "E2 G3 Bb3 D4",
}

LATTE = """
F6    - A4 C5 - D5 - - C5
Am7   - - G4 - - - E4 -
Gm9   F4 - - A4 - Bb4 - -
C13   - G4 - E4 - - - -
F/A   A4 - - C5 - - G4 -
Dalt  F#4 - - - Eb4 - - -
Gm9   D4 - F4 - - A4 - C5
C7    Bb4 - - G4 - - - -
"""

CORNER = """
F9    - A4 C5 - G5 - - E5
Dm9   - - C5 - - - A4 -
Gm9   Bb4 - - D5 - - A4 -
C13   G4 - E4 - - - - F4
Am7   E4 - G4 - C5 - - -
D7    B4 - - A4 - - F#4 -
Gm9   G4 - - Bb4 - A4 - -
C13   - G4 - - - - E4 G4
"""

BRUSH = """
Cm9   Bb4 - - G4 - - Eb4 -
F13   - A4 - C5 D5 - - -
Bb9   F5 - - - - D5 - C5
Bbm6  Db5 - - Bb4 - - - -
Am7   C5 - - - G4 - E4 -
Dm9   F4 - - A4 - - - C5
G13   B4 - D5 - - A4 - -
C7    G4 - - - - - - -
"""

CAFE_CLOSE = """
Bb9   D5 - - F5 - - C5 -
Bbm6  Db5 - - Bb4 - - G4 -
F/A   A4 - C5 - - - - E4
Dalt  F#4 - - A4 - - - -
Gm9   D4 - F4 - - A4 - -
C13   G4 - - - - - E4 -
F6    F4 - - - - - - -
C7    - - - - - - G4 -
"""

# 云朵慢行 — suspended harmonies in a slow, almost pulseless landscape.
SKY = {
    "E": "E2 B3 F#4 G#4", "E/G#": "G#2 B3 E4 F#4",
    "B": "B2 F#3 C#4 D#4", "Bs": "B2 F#3 C#4 E4",
    "A": "A2 E3 B3 C#4", "A9": "A2 E3 C#4 G#4",
    "F#m": "F#2 A3 C#4 E4", "C#m": "C#3 G#3 B3 E4",
    "G#m": "G#2 F#3 B3 D#4", "D": "D3 A3 E4 F#4",
}
CLOUD = """
E     - - B4 - - - - -
Bs    - - - - F#4 - - -
A9    E5 - - - - - C#5 -
E/G#  - - - - - - - -
F#m   - - A4 - - - B4 -
C#m   G#4 - - - - - - -
A     - - - - E4 - F#4 -
Bs    - - - - - - - -
"""

DRIFT = """
C#m   - - - - E5 - - -
G#m   - - D#5 - - - B4 -
A9    C#5 - - - - - - -
E     - - B4 - - - F#4 -
D     - - - - A4 - - -
A     - - E4 - - - - -
F#m   - - - - - - C#5 -
Bs    B4 - - - - - - -
"""

HORIZON = """
A9    - - G#4 - - - E4 -
B     - - F#4 - - - - -
E/G#  - - - - B4 - E5 -
A     C#5 - - - - - - -
F#m   - - A4 - - - - -
C#m   - - - - G#4 - - -
A9    E4 - - - - - - -
Bs    - - - - - - - -
"""

SONGS = {
    "MorningPages": Song(2.56, 6, -4, CHORDS, (WINDOW, WINDOW_B, PAGES, WINDOW_B,
                         GARDEN, PAGES, WINDOW, RETURN),
                         (.80, .95, .88, 1, .77, .96, 1, .76), 3221, 2.7, .32),
    "WheatPath": Song(3.072, 8, 0, STRINGS, (FIELDS, MEADOW, FIELDS, PATH, MEADOW, WHEAT_END),
                      (.83, .95, .92, .78, 1, .86), 4421, 1.25, .21),
    "CornerLatte": Song(2.88, 8, 0, LOUNGE, (LATTE, CORNER, BRUSH, LATTE, BRUSH, CAFE_CLOSE),
                        (.85, .97, .92, .82, 1, .78), 1799, 1.37, .24),
    "CloudDrift": Song(5.12, 8, 0, SKY, (CLOUD, DRIFT, CLOUD, HORIZON),
                       (.81, .97, 1, .80), 938, 4.2, .46),
}
