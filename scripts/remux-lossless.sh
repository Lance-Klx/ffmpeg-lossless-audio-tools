#!/usr/bin/env bash
set -euo pipefail

# Losslessly swap a video file's audio track with a cleaned 48 kHz audio file
# using stream copy (-c:v copy) — zero video re-encoding, zero 4K/HDR or screen-share blur.
#
# Production safeguards built in:
# 1. Explicit stream mapping (-map 0:v:0 -map 1:a:0) avoids GoPro gpmd telemetry mux crashes.
# 2. Auto-detects codec_name via ffprobe and adds -tag:v hvc1 ONLY for HEVC -> MP4
#    (preventing macOS QuickTime black screens without corrupting H.264/avc1 streams).
# 3. Passes -shortest and -movflags +faststart to avoid AAC priming overhang and enable instant web playback.

if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1; then
  echo "Error: both ffmpeg and ffprobe are required." >&2
  exit 1
fi

if [[ $# -lt 2 || $# -gt 3 ]]; then
  echo "Usage: $0 <original_video.mp4|mov> <cleaned_audio.wav> [output_video.mp4|mov]" >&2
  exit 1
fi

video="$1"
audio="$2"

if [[ ! -f "$video" || ! -f "$audio" ]]; then
  echo "Error: input video and audio files must exist." >&2
  exit 1
fi

ext="${video##*.}"
ext_lower="$(printf '%s' "$ext" | tr '[:upper:]' '[:lower:]')"
base="${video%.*}"
output="${3:-${base}_clean_lossless.${ext_lower}}"
out_ext_lower="$(printf '%s' "${output##*.}" | tr '[:upper:]' '[:lower:]')"

codec_name="$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of default=nw=1:nk=1 "$video" | head -n 1)"

extra_vflags=()
if [[ "$codec_name" == "hevc" && "$out_ext_lower" == "mp4" ]]; then
  extra_vflags=(-tag:v hvc1)
fi

echo "Detected video codec: ${codec_name:-unknown} -> output container: .${out_ext_lower}"

if [[ "$out_ext_lower" == "mov" ]]; then
  ffmpeg -y -v warning \
    -i "$video" -i "$audio" \
    -map 0:v:0 -map 1:a:0 \
    -map_metadata 0 -map_metadata:s:v:0 0:s:v:0 \
    -c:v copy \
    -c:a aac -ar 48000 -b:a 256k \
    -shortest -movflags +faststart \
    "$output"
else
  ffmpeg -y -v warning \
    -i "$video" -i "$audio" \
    -map 0:v:0 -map 1:a:0 \
    -map_metadata 0 \
    -c:v copy "${extra_vflags[@]}" \
    -c:a aac -ar 48000 -b:a 256k \
    -shortest -movflags +faststart \
    "$output"
fi

echo "Saved lossless remux: $output"
