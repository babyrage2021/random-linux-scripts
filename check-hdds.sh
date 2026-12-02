#!/usr/bin/env bash
#
# check-hdds.sh
# Run SMART health checks on every spinning hard drive (skips SSDs)
# and report any that are failing or showing warning signs.
#
# Usage:
#   bash check-hdds.sh              # quick health summary + failure report
#   bash check-hdds.sh --full       # also start short SMART self-test
#   bash check-hdds.sh --long       # also start long SMART self-test
#   bash check-hdds.sh --badblocks  # also offer non-destructive surface scan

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
      echo "  (default)     Quick SMART health status + failure report"
      echo "  --full        Also run short SMART self-test"
      echo "  --long        Also run long SMART self-test (can take hours)"
      echo "  --badblocks   Also offer non-destructive badblocks scan (very slow)"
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

# Arrays to collect report
declare -a FAILING=()
declare -a WARNINGS=()
declare -a OK=()

for d in "${HDDS[@]}"; do
  dev="/dev/$d"
  echo "========================================"
  echo "Checking $dev"
  echo "========================================"

  model=$(lsblk -d -o MODEL -n "$dev" 2>/dev/null || echo "unknown")
  size=$(lsblk -d -o SIZE -n "$dev" 2>/dev/null || echo "?")

  # SMART overall health
  health_out=$(sudo smartctl -H "$dev" 2>&1 || true)
  echo "--- SMART health ---"
  echo "$health_out"

  # Extract key attributes
  attr_out=$(sudo smartctl -A "$dev" 2>&1 || true)
  echo
  echo "--- Key SMART attributes ---"
  echo "$attr_out" | grep -E 'Reallocated_Sector|Current_Pending|Offline_Uncorrectable|UDMA_CRC|Power_On_Hours|Temperature|Airflow' || echo "(none of the key attributes found)"

  # Current power-on hours (for "past month" window)
  current_hours=$(echo "$attr_out" | awk '/Power_On_Hours/ {print $NF}' | head -1)
  current_hours=${current_hours:-0}
  month_ago=$((current_hours - 720))   # ~30 days
  [[ $month_ago -lt 0 ]] && month_ago=0

  # Recent self-test log
  selftest_out=$(sudo smartctl -l selftest "$dev" 2>&1 || true)
  echo
  echo "--- Recent SMART self-tests (past ~30 days) ---"
  recent_tests=$(echo "$selftest_out" | awk -v cutoff="$month_ago" '
    /^#/ {
      # columns: #, desc, status..., remaining, lifetime, lba
      # Lifetime hours is usually the second-to-last or we grab numeric fields
      hours=$0
      gsub(/.*[[:space:]]/, "", hours)  # crude; better parse below
    }
  ')
  # More reliable parse: lines starting with # and a number
  echo "$selftest_out" | grep -E '^#[[:space:]]*[0-9]' || echo "(no self-test log entries)"

  # Decide status
  status="ok"
  reasons=()

  if echo "$health_out" | grep -qiE 'FAILED|FAILING'; then
    status="fail"
    reasons+=("SMART overall-health: FAILED")
  fi

  # Parse critical attributes (raw value is usually the last field)
  reallocated=$(echo "$attr_out" | awk '/Reallocated_Sector_Ct/ {print $NF}' | head -1)
  pending=$(echo "$attr_out" | awk '/Current_Pending_Sector/ {print $NF}' | head -1)
  offline=$(echo "$attr_out" | awk '/Offline_Uncorrectable/ {print $NF}' | head -1)
  crc=$(echo "$attr_out" | awk '/UDMA_CRC_Error_Count/ {print $NF}' | head -1)

  [[ -n "$reallocated" && "$reallocated" != "0" && "$reallocated" != "-" ]] && { status="fail"; reasons+=("Reallocated_Sector_Ct=$reallocated"); }
  [[ -n "$pending" && "$pending" != "0" && "$pending" != "-" ]] && { status="fail"; reasons+=("Current_Pending_Sector=$pending"); }
  [[ -n "$offline" && "$offline" != "0" && "$offline" != "-" ]] && { status="fail"; reasons+=("Offline_Uncorrectable=$offline"); }
  [[ -n "$crc" && "$crc" != "0" && "$crc" != "-" && "$crc" -gt 10 ]] && { status="warn"; reasons+=("UDMA_CRC_Error_Count=$crc (possible cable)"); }

  # Check recent self-tests (past month)
  while IFS= read -r line; do
    [[ "$line" =~ ^#[[:space:]]*[0-9] ]] || continue
    # Extract lifetime hours (usually 5th-from-end or so). Grab all numbers and take a likely one.
    hours=$(echo "$line" | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+$/) last=$i} END{print last}')
    status_text=$(echo "$line" | sed -E 's/^#[[:space:]]*[0-9]+[[:space:]]+[^[:space:]]+[[:space:]]+//; s/[[:space:]]+[0-9]+%.*//')
    if [[ -n "$hours" && "$hours" -ge "$month_ago" ]]; then
      if ! echo "$status_text" | grep -qiE 'Completed without error|Completed successfully'; then
        if echo "$status_text" | grep -qiE 'progress|Interrupted'; then
          status="warn"
          reasons+=("Self-test in progress or interrupted (${hours}h)")
        else
          status="fail"
          reasons+=("Self-test failed: $status_text (${hours}h)")
        fi
      fi
    fi
  done <<< "$(echo "$selftest_out" | grep -E '^#[[:space:]]*[0-9]')"

  case "$status" in
    fail)
      FAILING+=("$dev ($size) $model — ${reasons[*]}")
      ;;
    warn)
      WARNINGS+=("$dev ($size) $model — ${reasons[*]}")
      ;;
    *)
      OK+=("$dev ($size) $model")
      ;;
  esac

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

echo "========================================"
echo "          FAILURE REPORT"
echo "========================================"
echo

if [[ ${#FAILING[@]} -gt 0 ]]; then
  echo "FAILING DRIVES (${#FAILING[@]}):"
  for line in "${FAILING[@]}"; do
    echo "  !! $line"
  done
  echo
  echo "  → Back up important data immediately. These drives are at risk of failure."
  echo
else
  echo "No failing drives detected."
  echo
fi

if [[ ${#WARNINGS[@]} -gt 0 ]]; then
  echo "WARNING DRIVES (${#WARNINGS[@]}):"
  for line in "${WARNINGS[@]}"; do
    echo "  !  $line"
  done
  echo
fi

if [[ ${#OK[@]} -gt 0 ]]; then
  echo "OK DRIVES (${#OK[@]}):"
  for line in "${OK[@]}"; do
    echo "  OK $line"
  done
  echo
fi

echo "Tip: Non-zero Reallocated_Sector_Ct, Current_Pending_Sector, or"
echo "Offline_Uncorrectable means the drive is developing bad sectors."
echo "Back up before it dies completely."
