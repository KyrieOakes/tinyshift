#!/bin/bash
# Developer-only proof of real SpriteKit poses. ffmpeg is not part of the application.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$#" != 4 ]] || [[ "$1" != spring && "$1" != evening ]] ||
    [[ "$2" != first && "$2" != last && "$2" != minute ]] || [[ ! "$3" =~ ^[0-3]$ ]] || [[ "$4" != *.mp4 ]]; then
    echo "Usage: $0 spring|evening first|last|minute 0-3 path.mp4" >&2
    exit 64
fi
if ! command -v ffmpeg >/dev/null; then
    echo "Exporting a video preview requires ffmpeg on PATH." >&2
    exit 69
fi
if [[ -e "$4" || -L "$4" ]]; then
    echo "Choose a new file. This output already exists: $4" >&2
    exit 73
fi
swift build --product ScenePreview
bin=$(swift build --show-bin-path)
mkdir -p "$(dirname "$4")"
temp=$(mktemp -d "${TMPDIR:-/tmp}/TinyShift-preview.XXXXXX")
trap 'rm -f "$temp/mix.wav"; rmdir "$temp"' EXIT
"$bin/ScenePreview" --market "$1" --trial "$2" --guest "$3" --whole --fps 24 --audio "$temp/mix.wav"
"$bin/ScenePreview" --market "$1" --trial "$2" --guest "$3" --whole --raw --fps 24 --rate 24 |
    ffmpeg -v error -n -f rawvideo -pixel_format bgra -video_size 1586x992 -framerate 24 -i - \
        -i "$temp/mix.wav" -map 0:v -map 1:a -c:a aac -b:a 160k -vcodec libx264 -preset medium -crf 16 -pix_fmt yuv420p -movflags +faststart "$4"
