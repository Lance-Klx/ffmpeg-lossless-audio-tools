#!/usr/bin/env bash
set -euo pipefail

# Parallel Dry/Wet mixer for sample-aligned 48 kHz voice tracks.
# Blending 75%-92% Wet with 8%-25% Dry removes robotic "dead vacuum" AI artifacts
# while preserving natural vocal air and consonants.
#
# CRITICAL:
# - Uses normalize=0 so FFmpeg's amix filter does NOT halve output gain (-6 dB).
# - Both inputs MUST be exact sample-aligned (even a 0.5 ms offset causes a 1 kHz comb notch).

if ! command -v ffmpeg >/dev/null 2>&1; then
  echo "Error: ffmpeg is required. Install FFmpeg first (e.g., brew install ffmpeg)." >&2
  exit 1
fi

if [[ $# -lt 2 || $# -gt 4 ]]; then
  echo "Usage: $0 <dry_48k.wav> <wet_48k.wav> [wet_percent: 0-100, default 82] [output.wav]" >&2
  exit 1
fi

dry="$1"
wet="$2"
wet_pct_raw="${3:-82}"

if [[ ! -f "$dry" || ! -f "$wet" ]]; then
  echo "Error: dry and wet input files must exist." >&2
  exit 1
fi

if ! [[ "$wet_pct_raw" =~ ^[0-9]+$ ]] || (( 10#$wet_pct_raw < 0 || 10#$wet_pct_raw > 100 )); then
  echo "Error: wet_percent must be an integer between 0 and 100." >&2
  exit 1
fi

wet_pct=$((10#$wet_pct_raw))
dry_pct=$((100 - wet_pct))
output="${4:-blended_${wet_pct}pct_48k.wav}"

if [[ -e "$output" ]] && { [[ "$dry" -ef "$output" ]] || [[ "$wet" -ef "$output" ]]; }; then
  echo "Error: output path cannot overwrite an input file: $output" >&2
  exit 1
fi

# Force C locale so awk always emits dot decimals (0.8200) regardless of system LC_NUMERIC.
wet_gain="$(LC_ALL=C awk -v w="$wet_pct" 'BEGIN { printf "%.4f", w / 100.0 }')"
dry_gain="$(LC_ALL=C awk -v w="$wet_pct" 'BEGIN { printf "%.4f", (100 - w) / 100.0 }')"

ffmpeg -y -v warning \
  -i "$dry" -i "$wet" \
  -filter_complex "[0:a]volume=${dry_gain}[d];[1:a]volume=${wet_gain}[w];[d][w]amix=inputs=2:duration=first:normalize=0" \
  -ar 48000 -c:a pcm_s24le \
  "$output"

echo "Saved ${wet_pct}% Wet / ${dry_pct}% Dry blend: $output"
