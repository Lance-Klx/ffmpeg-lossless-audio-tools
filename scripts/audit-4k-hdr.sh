#!/usr/bin/env bash
set -euo pipefail

# Audit 4K/10-bit HDR, HEVC codec tag (hvc1 vs hev1), bitrate, and rotation/HDR side data
# before and after audio cleanup to verify zero video re-encoding occurred.

if ! command -v ffprobe >/dev/null 2>&1; then
  echo "Error: ffprobe is required. Install FFmpeg first (e.g., brew install ffmpeg)." >&2
  exit 1
fi

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage:" >&2
  echo "  $0 <video_file>                   # Inspect a single video's 4K/HDR stream metadata" >&2
  echo "  $0 <original_video> <clean_video> # Diff key video fields before vs. after audio cleanup" >&2
  exit 1
fi

inspect_video() {
  local file="$1"
  local meta
  if [[ ! -f "$file" ]]; then
    echo "Error: file not found: $file" >&2
    exit 1
  fi
  meta="$(ffprobe -v error -select_streams v:0 \
    -show_entries stream=codec_name,codec_tag_string,pix_fmt,width,height,r_frame_rate,bit_rate,color_space,color_transfer,color_primaries:stream_side_data \
    -of default=noprint_wrappers=1 \
    "$file")"
  if [[ -z "$meta" ]]; then
    echo "Error: no video stream found in: $file" >&2
    exit 1
  fi
  printf '%s\n' "$meta"
}

if [[ $# -eq 1 ]]; then
  echo "=== Video Stream Metadata: $1 ==="
  inspect_video "$1"
  exit 0
fi

orig="$1"
cleaned="$2"
tmp_orig="$(mktemp)"
tmp_clean="$(mktemp)"
cleanup() {
  rm -f "$tmp_orig" "$tmp_clean"
}
trap cleanup EXIT

inspect_video "$orig" > "$tmp_orig"
inspect_video "$cleaned" > "$tmp_clean"

echo "=== Comparing Video Stream Metadata ==="
echo "Original: $orig"
echo "Cleaned : $cleaned"
echo ""

if diff -u "$tmp_orig" "$tmp_clean"; then
  echo "PASS: Video stream metadata is identical (codec, pixel format, HDR color, bitrate, side data untouched)."
else
  echo ""
  echo "WARNING: Differences detected above. Check whether your pipeline re-encoded the video stream or altered container tags."
  exit 2
fi
