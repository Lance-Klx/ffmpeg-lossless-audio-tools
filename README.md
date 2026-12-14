# ffmpeg-lossless-audio-tools

Lightweight Bash CLI scripts for **auditing 4K/10-bit HDR video metadata**, **diagnosing microphone hum vs. keyboard transients**, **parallel Dry/Wet audio blending (`normalize=0`)**, and **losslessly swapping cleaned 48 kHz audio back into MP4/MOV videos (`-c:v copy`)** without re-encoding a single video frame.

## Why This Repo Exists

Most quick online video audio cleaners—and plenty of naive FFmpeg one-liners—silently break footage in four predictable ways:

| Common Trap | What Breaks | How These Scripts Avoid It |
| :--- | :--- | :--- |
| **Blind video re-encoding** | Crushes 10-bit HDR (`yuv420p10le`) to 8-bit, strips Dolby Vision/rotation side data, and blurs Zoom/Loom screen-shared code | Uses pure stream copy (`-c:v copy`) + `audit-4k-hdr.sh` diff check |
| **Wrong `hvc1` tag on H.264 / missing `hvc1` on HEVC** | macOS QuickTime & Safari show a black screen on HEVC MP4s (`hev1`), or corrupt H.264 streams if `-tag:v hvc1` is applied blindly | Auto-probes `codec_name` with `ffprobe` and adds `-tag:v hvc1` **only** when `hevc` → `.mp4` |
| **GoPro / DJI telemetry crash (`-map 0`)** | Copying proprietary camera data streams (like GoPro `gpmd`) crashes MP4 muxers | Explicitly maps `-map 0:v:0 -map 1:a:0` |
| **FFmpeg `amix` `-6 dB` volume drop** | Default `amix` divides summed amplitude by input count `1/N` | Passes `:normalize=0` on sample-aligned parallel Dry/Wet mixes |

---

## Requirements

- `ffmpeg` and `ffprobe` (FFmpeg 5+ recommended; FFmpeg 6+ recommended for iPhone Dolby Vision `.mov` preservation)
- Bash 4+ / macOS or Linux shell

```bash
# macOS
brew install ffmpeg

# Ubuntu / Debian
sudo apt install ffmpeg
```

---

## Included Scripts

Make all scripts executable once:

```bash
chmod +x scripts/*.sh
```

### 1. `scripts/audit-4k-hdr.sh` — Audit 4K, 10-Bit HDR & Rotation Metadata
Inspects `codec_name`, `codec_tag_string`, `pix_fmt`, resolution, frame rate, `bit_rate`, color tags, and `:stream_side_data` (rotation display matrix & HDR side data). Pass two files to diff before vs. after audio cleanup.

```bash
# Inspect one file
./scripts/audit-4k-hdr.sh raw_iphone_4k.mov

# Verify zero video changes after audio cleanup
./scripts/audit-4k-hdr.sh raw_iphone_4k.mov cleaned_4k_lossless.mov
```

### 2. `scripts/inspect-noise-spectrogram.sh` — Visualize Hum vs. Keystrokes
Generates a 1280×640 logarithmic spectrogram PNG (`showspectrumpic`):
- **Continuous horizontal bottom lines (`50/60/120/180 Hz`)** → electrical / USB ground-loop hum
- **Thin vertical needles (`2–7 kHz`)** → mechanical keyboard clicks
- **Dense `20–250 Hz` bursts + `250 Hz–2 kHz` broadband roar** → outdoor wind buffeting

```bash
./scripts/inspect-noise-spectrogram.sh desk_mic_raw.wav spectrogram.png
```

### 3. `scripts/blend-dry-wet.sh` — Parallel Dry/Wet Mixing Without `-6 dB` Drop
Blends a sample-aligned `48 kHz` neural-denoised track (`wet`) with the original recording (`dry`) using `amix=inputs=2:duration=first:normalize=0`.

```bash
# 82% Wet / 18% Dry — removes hum/noise while preserving natural vocal air
./scripts/blend-dry-wet.sh dry_48k.wav wet_48k.wav 82 final_82pct_48k.wav
```

> **Phase alignment note**: `dry` and `wet` must have identical zero-offset sample alignment—even a `0.5 ms` delay creates a `1 kHz` comb-filter notch when summed.

### 4. `scripts/remux-lossless.sh` — Container-Safe Lossless Audio Swap (`-c:v copy`)
Replaces only the audio stream (`48 kHz AAC 256k`) while copying every compressed video frame bit-for-bit untouched. Automatically handles HEVC `hvc1` tagging for MP4, preserves `.mov` metadata boxes for iPhone HDR/Dolby Vision, maps primary streams safely for GoPro/DJI clips, and passes `-shortest -movflags +faststart`.

```bash
./scripts/remux-lossless.sh gopro_windy_4k.mp4 cleaned_48k.wav gopro_clean_4k.mp4
```

---

## Recommended Dry/Wet Starting Ranges

| Recording Scenario | Recommended Mix | Upper-Bound Floor Drop (`20·log10(1−w)`) |
| :--- | :---: | :---: |
| Close-mic podcast / mild room hiss | **75% – 82% Wet** | −12.0 to −14.9 dB |
| Steady 50/60 Hz USB hum + laptop fan whine | **82% – 88% Wet** | −14.9 to −18.4 dB |
| Mechanical keyboard (Blue/Brown) next to mic | **86% – 94% Wet** | −17.1 to −24.4 dB |
| Heavy outdoor wind / GoPro / ski & bike gusts | **88% – 95% Wet** | −18.4 to −26.0 dB |

---

## Browser Version (Zero Local CLI Setup)

I wrote these scripts while building [**ClearMyClip**](https://clearmyclip.com) — a browser-based 48 kHz AI audio & lossless 4K video denoiser (`DeepFilterNet3` + live `0–100%` Dry/Wet slider + `-c:v copy` remuxing + free 30-second live A/B preview with no signup).

Related deep-dive technical notes:
- [How to Remove Wind Noise from 4K iPhone & GoPro Videos Without Losing 4K Quality](https://clearmyclip.com/en/guides/remove-wind-noise-iphone-gopro-video)
- [How to Fix Blue Yeti Hissing, USB Mic Hum, PC Fan & Mechanical Keyboard Noise](https://clearmyclip.com/en/guides/fix-blue-yeti-usb-mic-hum-keyboard-noise)
- [Why AI Voice Enhancers Sound Robotic (And How the 75–85% Dry/Wet Rule Fixes It)](https://clearmyclip.com/en/guides/fix-robotic-ai-voice-dry-wet-rule)

## License

MIT — see [LICENSE](./LICENSE).
