"""Validate the original references and the pixel-space atlas recipe without changing any art."""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
ART = ROOT / "Sources/BakeryScene/Resources/Art"


def check_atlas(name: str, frames: list[list[int]]) -> int:
    with Image.open(ART / f"{name}.png") as image:
        assert image.mode == "RGBA", f"{name} needs an alpha channel"
        alpha = np.asarray(image)[:, :, 3]
        for index, definition in enumerate(frames):
            assert len(definition) in (4, 6, 8)
            x, y, end_x, end_y = definition[:4]
            assert 0 <= x < end_x <= image.width, (name, index, "horizontal frame")
            assert 0 <= y < end_y <= image.height, (name, index, "vertical frame")
            for px, py in zip(definition[4::2], definition[5::2]):
                assert x <= px < end_x and y <= py < end_y, (name, index, "anchor")
            opacity = alpha[y:end_y, x:end_x]
            assert opacity.max() >= 200, (name, index, "empty")
            assert opacity.min() <= 8, (name, index, "missing transparency")
        print(f"{name:12} {image.width:4} x {image.height:4}  {len(frames):2} regions")
    return len(frames)


def main() -> None:
    recipes = json.loads((ART / "Frames.json").read_text())
    count = sum(check_atlas(name, frames) for name, frames in recipes.items())
    # Apron pivots, two sleeves, a bag opening, both paws and the tongs' hinge.
    aprons = recipes["Aprons"]
    assert list(map(len, aprons)) == [8, 6, 8, 8, 8, 8, 6, 6, 8]
    assert all(aprons[i][7] > aprons[i][5] for i in (3, 4)), "inverted sleeve"
    assert aprons[8][6] - aprons[8][4] == 305, "wrong tong span"
    for arm in recipes["Puppets"][1::3]:
        assert len(arm) == 8 and arm[7] > arm[5], "customer paw must be below shoulder"
    for name in ("Glance", "StreetGaze"):
        assert list(map(len, recipes[name])) == [8, 8, 6] * 4, (name, "eye anchors")
        for x, y, right, bottom, _, _, eye_x, eye_y in recipes[name][1::3]:
            assert x + 19 <= eye_x <= right - 19 and y + 19 <= eye_y <= bottom - 19
    for name in ("Strollers", "Neighbors"):
        frames = recipes[name]
        # Four walkers per sheet. Each needs a hip, shoulder, sleeve pivot and sole.
        assert list(map(len, frames)) == [8, 6, 6] * 4
        for body in frames[::3]:
            assert body[6] > body[4] and body[7] < body[5], (name, "shoulder")
    # Notices are SwiftUI portraits split vertically at the midpoint.
    count += check_atlas("Notices", [[0, 0, 887, 887], [887, 0, 1774, 887]])
    count += check_atlas("DeveloperFox", [[0, 0, 1254, 1254]])
    # The music panel uses six full-bleed, opaque square covers in reading order.
    with Image.open(ART / "MusicCovers.png") as covers:
        assert covers.size == (1536, 1024) and covers.mode == "RGB"
        tiles = np.asarray(covers).reshape(2, 512, 3, 512, 3).transpose(0, 2, 1, 3, 4)
        assert np.all(tiles.std(axis=(2, 3)).max(axis=2) > 12), "blank music cover"
        assert len({tile.tobytes() for row in tiles for tile in row}) == 6, "duplicate music cover"
        count += 6
    expected = set(recipes) | {
        "AppIcon", "Spring", "Evening", "StudyCard", "RestCard", "Notices", "MusicCovers",
        "DeveloperFox",
    }
    actual = {file.stem for file in ART.glob("*.png")}
    assert expected <= actual, f"Missing images: {expected - actual}"
    assert len(list((ROOT / "docs/references").glob("*.png"))) == 2
    for folder in (ROOT / "docs/references", ART):
        for path in sorted(folder.glob("*.png")):
            with Image.open(path) as png:
                if folder != ART:
                    assert png.size == (1586, 992)
                if path.stem in ("Spring", "Evening"):
                    assert png.size == (1585, 992)
                if path.stem in ("FoxCarry", "BunnyLift"):
                    assert png.size == (1536, 1024)
                if path.stem in ("Aprons", "DeveloperFox"):
                    assert png.size == (1254, 1254)
                if path.stem == "Notices":
                    assert png.size == (1774, 887)
                if path.stem == "AppIcon":
                    assert png.width == png.height and png.width >= 1024
                png.verify()
    print(f"Validated {count} regions. PNG integrity OK.")


if __name__ == "__main__":
    main()
