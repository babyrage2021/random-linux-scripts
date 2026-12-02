#!/usr/bin/env bash
#
# check-hdds.sh
# Run SMART health checks on every spinning hard drive (skips SSDs).
#
# Usage:
#   bash check-hdds.sh              # quick health summary
#   bash check-hdds.sh --full       # longer SMART self-test (short)
#   bash check-hdds.sh --long       # longest SMART self-test
#   bash check-hdds.sh --badblocks  # non-destructive surface scan (slow)

set -euo pipefail

FULL=false
LONG=false
BADBLOCKS=false

for arg in "$@"; do
  case "$arg" in
    --full) FULL=true ;;
    --long) LONG=true ;;
    --badblocks) BADBLOCKS=true ;;
    -h|--help)
      echo "Usage: $0 [--full|--long|--badblocks]"
      echo "  (default)     Quick SMART health status"
      echo "  --full        Run short SMART self-test"
      echo "  --long        Run long SMART self-test (can take hours)"
      echo "  --badblocks   Non-destructive badblocks scan (very slow)"
      exit 0
      ;;
  esac
done

if ! command -v smartctl >/dev/null 2>&1; then
  echo "smartctl not found. Install it with:"
  echo "  sudo apt install smartmontools"
  exit 1
fi

echo "=== Finding spinning hard drives (skipping SSDs) ==="
echo

# ROTA=1 means rotational = HDD
mapfile -t HDDS < <(lsblk -d -o NAME,ROTA,TYPE,SIZE,MODEL --noheadings | awk '$2==1 && $3=="disk" {print $1}')

if [[ ${#HDDS[@]} -eq 0 ]]; then
  echo "No spinning hard drives found."
  exit 0
fi

echo "Found ${#HDDS[@]} hard drive(s):"
for d in "${HDDS[@]}"; do
  model=$(lsblk -d -o MODEL -n "/dev/$d" 2>/dev/null || echo "unknown")
  size=$(lsblk -d -o SIZE -n "/dev/$d" 2>/dev/null || echo "?")
  echo "  /dev/$d  ($size)  $model"
done
echo

for d in "${HDDS[@]}"; do
  dev="/dev/$d"
  echo "========================================"
  echo "Checking $dev"
  echo "========================================"

  # Quick health
  echo "--- SMART health ---"
  sudo smartctl -H "$dev" || true

  echo
  echo "--- Key SMART attributes ---"
  sudo smartctl -A "$dev" | grep -E 'Reallocated_Sector|Current_Pending|Offline_Uncorrectable|UDMA_CRC|Power_On_Hours|Temperature|Airflow' || true

  if $FULL; then
    echo
    echo "--- Starting short SMART self-test ---"
    sudo smartctl -t short "$dev" || true
    echo "Short test started. Check results later with:"
    echo "  sudo smartctl -l selftest $dev"
  fi

  if $LONG; then
    echo
    echo "--- Starting long SMART self-test (this can take hours) ---"
    sudo smartctl -t long "$dev" || true
    echo "Long test started. Check results later with:"
    echo "  sudo smartctl -l selftest $dev"
  fi

  if $BADBLOCKS; then
    echo
    echo "--- Non-destructive badblocks scan (very slow) ---"
    echo "This reads every sector. It can take many hours on a large drive."
    read -r -p "Continue with badblocks on $dev? [y/N] " ans
    if [[ "${ans,,}" == "y" ]]; then
      sudo badblocks -sv -n "$dev" || true
    else
      echo "Skipped."
    fi
  fi

  echo
done

echo "=== Done ==="
echo
echo "Tip: If you hear clicking or the drive is failing, look for non-zero"
echo "Reallocated_Sector_Ct, Current_Pending_Sector, or Offline_Uncorrectable."
echo "Back up important data before the drive dies."
