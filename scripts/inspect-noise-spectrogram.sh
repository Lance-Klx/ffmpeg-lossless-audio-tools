#!/usr/bin/env bash
set -euo pipefail

# Generate a logarithmic-frequency spectrogram PNG to visually diagnose microphone noise:
# - Continuous horizontal lines at 50/60 Hz + harmonics (120/180/240 Hz) = electrical/USB hum
# - Thin vertical spikes across 2-7 kHz = mechanical keyboard transients
# - Dense low-end bursts (20-250 Hz) + broadband rushing (250 Hz-2 kHz) = outdoor wind buffeting

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "Error: ffmpeg is required. Install FFmpeg first (e.g., brew install ffmpeg)." >&2
  exit 1
fi

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 <input_audio_or_video> [output_spectrogram.png]" >&2
  exit 1
fi

input="$1"
if [[ ! -f "$input" ]]; then
  echo "Error: file not found: $input" >&2
  exit 1
fi

base="${input%.*}"
output="${2:-${base}_spectrogram.png}"

if [[ -e "$output" && "$input" -ef "$output" ]]; then
  echo "Error: output path cannot be the same file as input: $output" >&2
  exit 1
fi

# scale=log sets logarithmic amplitude (dB); fscale=log sets logarithmic frequency axis
# so 50/60/120/180 Hz hum lines are clearly separated instead of crushed at the bottom edge.
ffmpeg -y -v warning -i "$input" \
  -lavfi "showspectrumpic=s=1280x640:mode=combined:color=intensity:scale=log:fscale=log:legend=1" \
  "$output"

echo "Saved spectrogram: $output"
echo "Tip: Horizontal bottom lines = 50/60 Hz hum; vertical 2-7 kHz needles = keyboard clicks."
