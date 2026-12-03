#!/usr/bin/env bash
# Re-encode the Riyad us-Saliheen lessons for the app.
#
#   tools/encode.sh sample        # listening-test clips + one full lesson per variant
#   tools/encode.sh all [JOBS]    # batch-convert every lesson (default 4 parallel jobs)
#
# Output (next to Audio/, never touches the originals):
#   out/sample/    test clips:  <lesson>_<variant>.<ext>
#   out/lessons/   001.mp4 ... 355.mp4   Opus 16k mono in MP4 (faststart) - one file for iOS + Android
#   out/manifest.json   [{lesson, file, duration_s, bytes, page}]   (page filled in later, step 3)

set -euo pipefail

ROOT="${RIYAD_MEDIA:-/c/Users/Admin/Music/رياض الصالحين}"   # media folder: Audio/, out/
SRC="${SRC:-$ROOT/Audio}"
OUT="${OUT:-$ROOT/out}"
FFMPEG="${FFMPEG:-/d/_Setups/ffmpeg/bin/ffmpeg.exe}"
FFPROBE="${FFPROBE:-/d/_Setups/ffmpeg/bin/ffprobe.exe}"

# Speech cleanup shared by every variant:
#  - highpass 70 Hz removes mic rumble/hum
#  - loudnorm brings every lesson to the same perceived volume (-16 LUFS, podcast standard)
FILTER="highpass=f=70,loudnorm=I=-16:TP=-1.5:LRA=11"

# Strip all tags and the embedded cover art (~300 KB per file).
COMMON=(-hide_banner -loglevel error -y -map 0:a:0 -map_metadata -1 -vn -ac 1 -af "$FILTER")

opus() { # $1 in, $2 out, $3 bitrate
  "$FFMPEG" -i "$1" "${COMMON[@]}" -c:a libopus -b:a "$3" -vbr on \
    -application voip -compression_level 10 "$2"
}
heaac() { # $1 in, $2 out, $3 bitrate  (native aac encoder has no HE profile; use LC as reference)
  "$FFMPEG" -i "$1" "${COMMON[@]}" -c:a aac -b:a "$3" "$2"
}
to_mp4() { # remux Opus -> MP4 container without re-encoding (iOS candidate)
  "$FFMPEG" -hide_banner -loglevel error -y -i "$1" -c copy -f mp4 -movflags +faststart "$2"
}

lesson_no() { # "113- رياض..." / "243_رياض..." -> 113 / 243
  basename "$1" | grep -o '^[0-9]\+' | head -1
}

find_lesson() { # 3-digit number -> source path
  ls "$SRC"/"$1"[-_]*.mp3 | head -1
}

check_tools() {
  [[ -x "$FFMPEG" ]] || { echo "ffmpeg not found at $FFMPEG (set FFMPEG=...)"; exit 1; }
  "$FFMPEG" -hide_banner -encoders 2>/dev/null | grep -q libopus || { echo "this ffmpeg has no libopus"; exit 1; }
}

cmd_sample() {
  local dir="$OUT/sample"; mkdir -p "$dir"
  # Early, middle and latest lessons (different recording periods).
  for n in 001 150 355; do
    local src; src="$(find_lesson "$n")"
    local clip="$dir/${n}_clip_src.wav"
    # 3-minute excerpt starting 10 min in, decoded once so every variant gets identical input.
    "$FFMPEG" -hide_banner -loglevel error -y -ss 600 -t 180 -i "$src" -vn "$clip"
    opus  "$clip" "$dir/${n}_opus16.opus" 16k
    opus  "$clip" "$dir/${n}_opus12.opus" 12k
    opus  "$clip" "$dir/${n}_opus24.opus" 24k
    heaac "$clip" "$dir/${n}_aac32.m4a"   32k
    to_mp4 "$dir/${n}_opus16.opus" "$dir/${n}_opus16.mp4"
    rm "$clip"
    # The original excerpt for A/B comparison, without re-encoding.
    "$FFMPEG" -hide_banner -loglevel error -y -ss 600 -t 180 -i "$src" -map 0:a:0 -c copy "$dir/${n}_original.mp3"
  done

  # One full lesson at the chosen setting, to measure real size and encode speed.
  local full="$(find_lesson 150)"
  local t0=$SECONDS
  opus "$full" "$dir/150_FULL_opus16.opus" 16k
  echo "full lesson 150 encoded in $((SECONDS - t0)) s"
  echo
  ls -l "$dir" | awk 'NR>1 {printf "%10.1f KB  %s\n", $5/1024, $9}'
  printf '\noriginal 150: %.1f MB\n' "$(stat -c %s "$full" | awk '{print $1/1048576}')"
}

encode_one() { # worker for xargs
  local src="$1" n; n="$(printf '%03d' "$((10#$(lesson_no "$src")))")"
  local o="$OUT/lessons/$n.mp4" tmp="$OUT/lessons/$n.part.opus"
  [[ -s "$o" ]] && return 0          # resumable: skip finished files
  opus "$src" "$tmp" 16k
  to_mp4 "$tmp" "$o.part.mp4" && mv "$o.part.mp4" "$o"
  rm -f "$tmp"
  echo "done $n"
}

cmd_all() {
  local jobs="${1:-4}"
  mkdir -p "$OUT/lessons"
  export -f encode_one opus to_mp4 lesson_no
  export FFMPEG FILTER OUT
  # Bash arrays don't export; rebuild COMMON inside the worker.
  find "$SRC" -maxdepth 1 -name '*.mp3' -print0 | sort -z |
    xargs -0 -P "$jobs" -I{} bash -c \
      'COMMON=(-hide_banner -loglevel error -y -map 0:a:0 -map_metadata -1 -vn -ac 1 -af "$FILTER"); encode_one "$1"' _ {}
  write_manifest
}

write_manifest() {
  local m="$OUT/manifest.json" first=1
  echo "[" > "$m"
  for f in "$OUT"/lessons/[0-9][0-9][0-9].mp4; do
    local n; n="$(basename "$f" .mp4)"
    local d; d="$("$FFPROBE" -v error -show_entries format=duration -of csv=p=0 "$f")"
    local b; b="$(stat -c %s "$f")"
    [[ $first -eq 1 ]] && first=0 || echo "," >> "$m"
    printf '  {"lesson": %d, "file": "%s.mp4", "duration_s": %.0f, "bytes": %d, "page": null}' \
      "$((10#$n))" "$n" "$d" "$b" >> "$m"
  done
  printf '\n]\n' >> "$m"
  local total; total="$(du -sb "$OUT/lessons" | cut -f1)"
  echo "manifest: $m  ($(ls "$OUT"/lessons/[0-9][0-9][0-9].mp4 | wc -l) lessons, $((total / 1048576)) MB)"
}

check_tools
case "${1:-}" in
  sample) cmd_sample ;;
  all)    cmd_all "${2:-4}" ;;
  *) sed -n '2,12p' "$0"; exit 1 ;;
esac
