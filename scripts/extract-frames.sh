#!/usr/bin/env bash
# Builds the frame sequence for canvas scrubbing from the six source clips.
# Output: frames/desktop/0001.webp … and frames/mobile/0001.webp …
# Usage: ./scripts/extract-frames.sh [fps]   (default 10 → ~480 frames for 48 s)
# Source clips are 1280x720, so desktop frames stay at 1280w (upscaling only adds bytes).
# Measured: 1280w q70 ≈ 80 KB/frame (~38 MB @10fps); 720w q75 ≈ 40 KB/frame (~18 MB).
set -euo pipefail
cd "$(dirname "$0")/.."
FPS="${1:-10}"
LIST=$(mktemp); for n in 1 2 3 4 5 6; do echo "file '$PWD/source/step-$n.mp4'" >> "$LIST"; done
rm -rf frames && mkdir -p frames/desktop frames/mobile
# Full-quality intermediate: 1920x1080, padded, no audio, lossless-ish
ffmpeg -y -v error -f concat -safe 0 -i "$LIST" \
  -vf "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=$FPS" \
  -an -c:v libx264 -crf 12 -preset slow -pix_fmt yuv420p /tmp/master.mp4
ffmpeg -y -v error -i /tmp/master.mp4 -vf "scale=1280:-2" -c:v libwebp -quality 70 -compression_level 6 frames/desktop/%04d.webp
ffmpeg -y -v error -i /tmp/master.mp4 -vf "scale=720:-2" -c:v libwebp -quality 75 -compression_level 6 frames/mobile/%04d.webp
# Posters
ffmpeg -y -v error -i /tmp/master.mp4 -frames:v 1 -q:v 3 poster.jpg
ffmpeg -y -v error -sseof -0.2 -i /tmp/master.mp4 -frames:v 1 -q:v 3 last.jpg
echo "desktop: $(ls frames/desktop | wc -l) frames, $(du -sh frames/desktop | cut -f1)"
echo "mobile:  $(ls frames/mobile | wc -l) frames, $(du -sh frames/mobile | cut -f1)"
