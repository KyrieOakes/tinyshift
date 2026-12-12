"""Two original 6/8 scores for TinyShift. Each group is two dotted-quarter beats.

The note names use scientific pitch. An empty slot lets the previous note ring.
Both scores share the closing celesta motif.
"""
from __future__ import annotations

# Bass followed by three open right-hand notes. The third is often quite high
# to leave some room for the lower notes of the melody.
CHORDS = {
    "C":    "C3 G3 C4 E4",
    "C6":   "C3 A3 E4 G4",
    "C/E":  "E3 G3 C4 E4",
    "C/G":  "G2 G3 C4 E4",
    "C7":   "C3 G3 Bb3 E4",
    "Am":   "A2 E3 C4 E4",
    "Am7":  "A2 G3 C4 E4",
    "A7":   "A2 G3 C#4 E4",
    "Dm7":  "D3 A3 C4 F4",
    "D7":   "D3 A3 C4 F#4",
    "F":    "F2 A3 C4 F4",
    "F6":   "F2 A3 C4 D4",
    "Fmaj": "F2 A3 C4 E4",
    "Fm":   "Ab2 Ab3 C4 F4",
    "G":    "G2 G3 B3 D4",
    "G/B":  "B2 G3 B3 D4",
    "G7":   "G2 F3 B3 D4",
    "Gs":   "G2 G3 C4 F4",
    "Em":   "E3 G3 B3 E4",
    "Em/G": "G2 G3 B3 E4",
}

# One bar per line, six eighth-note slots per bar. A section is eight bars.
OPEN = """
C6   E5 - - - - -
G/B  - - - D5 - -
Am7  C5 - - - - -
Em/G - - - B4 - -
Fmaj A4 - - C5 - -
C/E  G4 - - - - E4
Dm7  F4 - A4 C5 - -
G7   - - - G4 - A4
"""
CANDLES = """
C    E5 - - D5 - C5
G/B  B4 - D5 G4 - -
Am7  A4 - B4 C5 - E5
Em/G D5 - - B4 - -
Fmaj A4 - - G4 - A4
C/E  C5 - D5 E5 - -
Dm7  D5 - - A4 - C5
G7   B4 - - G4 - A4
"""
RIBBON = """
C6   E5 - - D5 - C5
Em   G5 - - E5 - -
Am7  C5 - B4 A4 - C5
C7   Bb4 - - G4 - -
F    A4 - C5 F5 - -
Fm   - - F5 Eb5 - C5
C/G  E5 - D5 G4 - B4
C    C5 - - - - -
"""
SNOW = """
Fmaj C5 - - - - A4
Em   B4 - - G4 - -
Dm7  A4 - - - - F4
C    E4 - - - - -
F6   F4 - A4 D5 - -
Am7  C5 - - E5 - -
D7   - - D5 C5 - A4
G    B4 - - - - -
"""
ROOF = """
Am7  E5 - - C5 - A4
Em/G B4 - - G4 - B4
Fmaj A4 - C5 E5 - -
C/E  G5 - - - - -
Dm7  F5 - E5 D5 - A4
A7   C#5 - - E5 - -
Dm7  A4 - C5 D5 - -
G7   - - - B4 - D5
"""
MORNING = """
C    E5 - D5 C5 - G4
G/B  D5 - - B4 - G4
Am7  A4 - B4 C5 - -
Em   G4 - - - - E4
F    F4 - G4 A4 - C5
Fm   Ab4 - - - - F4
C/G  G4 - C5 E5 - -
G7   D5 - - G4 - A4
"""
WINDOW = """
C    G4 - - - - E4
G/B  D4 - - G4 - -
Am7  E4 - - - - -
Em/G - - - G4 - A4
Fmaj C5 - - A4 - -
C/E  G4 - - - - E4
Dm7  D4 - F4 A4 - -
Gs   - - - G4 - -
"""
STAR = """
C6   C5 - - G4 - A4
G/B  B4 - - D5 - -
Am7  E5 - D5 C5 - -
Em/G B4 - - - - G4
Fmaj A4 - - E5 - D5
C/E  C5 - - G4 - -
Dm7  F4 - A4 D5 - -
G7   B4 - - - - -
"""
CLOSING = """
C    C5 - - - - G4
Em   B4 - - D5 - -
Am7  E5 - - - - C5
C7   Bb4 - - - - G4
F    F4 - A4 C5 - -
Fm   Ab4 - - F4 - -
C/G  G4 - - E4 - G4
C    C4 - - - - -
"""
EMBERS = """
Dm7  F4 - - C5 - A4
G7   B4 - - - - -
C    G4 - - E4 - G4
A7   C#5 - - E5 - -
Dm7  D5 - - - - C5
Em   B4 - - G4 - -
Fmaj A4 - C5 E5 - -
G    D5 - - - - -
"""
CODA = """
C    E5 - - - - D5
G/B  G4 - - - - -
Am   A4 - - C5 - -
Em/G B4 - - - - -
F    F4 - A4 C5 - -
Fm   - - - Ab4 - -
C/G  G4 - - - - -
G7   - - - - - -
"""

# Each section also specifies the lead instrument, dynamics and accompaniment.
SPRING = [
    (OPEN,    "box",   0.83, "light"),
    (CANDLES, "felt",  1.00, "roll"),
    (RIBBON,  "box",   0.85, "sway"),
    (SNOW,    "felt",  0.76, "light"),
    (ROOF,    "felt",  0.96, "roll"),
    (MORNING, "pluck", 1.00, "sway"),
    (RIBBON,  "felt",  1.02, "roll"),
    (CODA,    "box",   0.72, "light"),
]
EVENING = [
    (WINDOW,  "felt",  0.90, "light"),
    (STAR,    "box",   0.77, "sway"),
    (CLOSING, "felt",  0.90, "roll"),
    (EMBERS,  "pluck", 0.84, "light"),
    (SNOW,    "box",   0.75, "sway"),
    (STAR,    "felt",  0.94, "roll"),
    (CLOSING, "box",   0.71, "sway"),
    (CODA,    "felt",  0.73, "light"),
]
