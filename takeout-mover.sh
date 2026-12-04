#!/bin/bash
# Moves finished Google Takeout zips out of a browser download folder to another drive
# as soon as each one completes (waits until Firefox/Chrome partial files are gone).
# Stops on its own after 30 minutes with no active or new downloads.
#
# Usage: bash takeout-mover.sh <destination-folder> [source-folder] [name-pattern]
#   source defaults to ~/Downloads, pattern defaults to "takeout-*.zip"
# Run in background: nohup bash takeout-mover.sh "/mnt/bigdrive/takeout" >/dev/null 2>&1 &

DEST="${1:?Usage: takeout-mover.sh <destination-folder> [source-folder] [name-pattern]}"
SRC="${2:-$HOME/Downloads}"
PATTERN="${3:-takeout-*.zip}"
LOG="$HOME/.takeout-mover.log"

mkdir -p "$DEST" || exit 1
shopt -s nullglob

has_partial() {
  # Firefox: name.XXXX.zip.part   Chrome: name.zip.crdownload
  local base="${1%.zip}"
  local parts=( "$base".*.zip.part "$1".part "$1".crdownload )
  [ ${#parts[@]} -gt 0 ]
}

idle=0
while [ $idle -lt 120 ]; do
  active=0
  for f in "$SRC"/$PATTERN; do
    if has_partial "$f"; then active=1; continue; fi
    [ -s "$f" ] || continue          # skip 0-byte placeholders
    sleep 3
    has_partial "$f" && { active=1; continue; }
    if mv -n "$f" "$DEST/"; then
      echo "$(date '+%F %T') moved $(basename "$f")" >> "$LOG"
    else
      echo "$(date '+%F %T') FAILED $(basename "$f")" >> "$LOG"
    fi
    active=1
  done
  compgen -G "$SRC/*.part" >/dev/null || compgen -G "$SRC/*.crdownload" >/dev/null && active=1
  if [ $active -eq 1 ]; then idle=0; else idle=$((idle+1)); fi
  sleep 15
done
echo "$(date '+%F %T') mover exiting (idle 30 min)" >> "$LOG"
