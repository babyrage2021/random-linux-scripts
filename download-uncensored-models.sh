#!/usr/bin/env bash
#
# download-uncensored-models.sh
# Download GGUF (and some full-weight) uncensored models from the lists
# (0x0SojalSec + MiaAI_lab + ISTA-DASLab + Unsloth) plus related 8 GB-friendly ones.
#
# Destination: /mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/models
# (created if it does not exist)
#
# Usage:
#   bash download-uncensored-models.sh
#   bash download-uncensored-models.sh --list
#   bash download-uncensored-models.sh --model NAME
#   bash download-uncensored-models.sh --force
#
# Requires: huggingface-cli or hf
#   pip install -U huggingface_hub

set -euo pipefail

MODELS_DIR="/mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/models"
LIST_ONLY=false
ONLY_MODEL=""
FORCE=false
MIN_FREE_GB=50   # stop if less than this much free space remains before a download

# name -> "repo|include-pattern|fits_8gb"
# fits_8gb = yes means it can run on the RX 5700 XT (8 GB VRAM)
declare -A MODELS=(
  # ---- Fits on 5700 XT (8 GB) ----
  ["DeepSeek-V4-Pro-Qwen3.5-9B-Uncensored-Q4"]="yan2026/DeepSeek-V4-Pro-Qwen3.5-9B-UNCENSORED-heretic-GGUF|DeepSeek-V4-Pro-Qwen3.5-9B-UNCENSORED-heretic-Q4_K_M.gguf|yes"
  ["Qwen3.5-9B-abliterated-Q4"]="Abiray/Qwen3.5-9B-abliterated-GGUF|Qwen3.5-9B-abliterated-Q4_K_M.gguf|yes"
  ["Qwen3-8B-Abliterated-Q4"]="richardyoung/Qwen3-8B-Abliterated-GGUF|qwen3-8b-abliterated-Q4_K_M.gguf|yes"

  # ---- Too big for 5700 XT (download for the other PC) ----
  ["Qwen4-35B-A3B-Uncensored-Q4"]="bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF|OpenUncensored_Qwen4-35B-A3B-Uncensored-Q4_K_M.gguf|no"
  ["Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS"]="ISTA-DASLab/Qwen4-35B-A3B-GSQ-RCO-GGUF|Qwen4-35B-A3B-GSQ-RCO-IQ3_XXS*.gguf|no"
  ["Qwen4-35B-A3B-Unsloth-UD-IQ4_XS"]="unsloth/Qwen4-35B-A3B-GGUF|*UD-IQ4_XS*.gguf|no"
  ["DeepSeek-V4.1-Flash-1214-Unsloth-UD-IQ1_S"]="unsloth/DeepSeek-V4.1-Flash-1214-GGUF|*UD-IQ1_S*.gguf|no"
  ["Inkling-2-Mini-Uncensored-Q4"]="benthecarman/Inkling-2-Mini-uncensored-GGUF|Inkling-2-Mini-uncensored-Q4_K_M.gguf|no"
  ["Inkling-2-Mini-Uncensored-IQ4"]="benthecarman/Inkling-2-Mini-uncensored-GGUF|Inkling-2-Mini-uncensored-IQ4_XS.gguf|no"
  ["Qwen3.8-27B-abliterated-Q4"]="douyamv/Qwen3.8-27B-abliterated-GGUF|qwen3.8-27b-abliterated-q4_k_m.gguf|no"

  # ---- From the MiaAI_lab / larger list ----
  ["Ergo-Uncensored"]="OpenUncensored/Ergo-Uncensored|*.safetensors|no"
  ["GLM-5.3-Flash-Uncensored"]="orcarouter/GLM-5.3-Flash-Uncensored-GGUF|*.gguf|no"
  ["DeepSeek-V4.1-Flash-Uncensored"]="AtomicChat/DeepSeek-V4.1-Flash-1017-Uncensored-GGUF|*.gguf|no"
  ["Qwen3.8-Flash-Next-Uncensored"]="axi0mX/Qwen3.8-Flash-Next-Uncensored-GGUF|*.gguf|no"
)

while [[ $# -gt 0 ]]; do
  case "$1" in
    --list) LIST_ONLY=true ;;
    --force) FORCE=true ;;
    --model)
      shift
      ONLY_MODEL="${1:-}"
      ;;
    -h|--help)
      echo "Usage: $0 [--list] [--force] [--model NAME]"
      exit 0
      ;;
  esac
  shift
done

if ! command -v huggingface-cli >/dev/null 2>&1 && ! command -v hf >/dev/null 2>&1; then
  echo "huggingface-cli / hf not found."
  echo "Install:  pip install -U huggingface_hub"
  exit 1
fi

HF_CMD="huggingface-cli"
command -v hf >/dev/null 2>&1 && HF_CMD="hf"

mkdir -p "$MODELS_DIR"

echo "=== Uncensored model downloader ==="
echo "Destination: $MODELS_DIR"
echo

echo "=== 5700 XT (8 GB) capable models ==="
for name in "${!MODELS[@]}"; do
  IFS='|' read -r repo pattern fits <<< "${MODELS[$name]}"
  if [[ "$fits" == "yes" ]]; then
    echo "  ✓ $name"
    echo "      $repo / $pattern"
  fi
done
echo

echo "=== Too large for 5700 XT (for the other PC) ==="
for name in "${!MODELS[@]}"; do
  IFS='|' read -r repo pattern fits <<< "${MODELS[$name]}"
  if [[ "$fits" != "yes" ]]; then
    echo "  ✗ $name"
    echo "      $repo / $pattern"
  fi
done
echo

if $LIST_ONLY; then
  exit 0
fi

# Return free space in GB on the filesystem containing MODELS_DIR
free_space_gb() {
  df -BG --output=avail "$MODELS_DIR" 2>/dev/null | tail -1 | tr -d 'G ' || echo 0
}

download_one() {
  local name="$1"
  local entry="$2"
  IFS='|' read -r repo pattern fits <<< "$entry"
  local dest="$MODELS_DIR/$name"

  echo "----------------------------------------"
  echo "Downloading: $name"
  echo "  Repo:     $repo"
  echo "  File:     $pattern"
  echo "  5700 XT:  $([[ "$fits" == yes ]] && echo "yes" || echo "no")"
  echo "  Dest:     $dest"
  echo "----------------------------------------"

  mkdir -p "$dest"

  # Skip if something matching the pattern already exists (unless --force)
  if ! $FORCE && find "$dest" -name "$pattern" -type f 2>/dev/null | head -1 | grep -q .; then
    echo "Already present, skipping. Use --force to re-download."
    echo
    return 0
  fi

  # Space check
  local free
  free=$(free_space_gb)
  echo "Free space on destination: ${free}G (minimum required: ${MIN_FREE_GB}G)"
  if [[ "$free" -lt "$MIN_FREE_GB" ]]; then
    echo "ERROR: Not enough free space to continue."
    echo "Need at least ${MIN_FREE_GB}G free, have ${free}G."
    echo "Stopping."
    exit 1
  fi

  set +e
  $HF_CMD download "$repo" \
      --include "$pattern" \
      --local-dir "$dest"
  local rc=$?
  set -e

  if [[ $rc -ne 0 ]]; then
    echo "WARNING: download failed for $name (exit $rc)"
    echo "  Run manually to see the full error:"
    echo "    $HF_CMD download \"$repo\" --include \"$pattern\" --local-dir \"$dest\""
    return 1
  fi

  # quick check that something landed
  if ! find "$dest" -type f \( -name "*.gguf" -o -name "*.safetensors" \) | head -1 | grep -q .; then
    echo "WARNING: no model files found after download for $name"
    return 1
  fi

  echo "Done: $name"
  echo
}

if [[ -n "$ONLY_MODEL" ]]; then
  if [[ -z "${MODELS[$ONLY_MODEL]+x}" ]]; then
    echo "Unknown model: $ONLY_MODEL"
    echo "Available:"
    printf '  %s\n' "${!MODELS[@]}"
    exit 1
  fi
  download_one "$ONLY_MODEL" "${MODELS[$ONLY_MODEL]}"
else
  for name in "${!MODELS[@]}"; do
    download_one "$name" "${MODELS[$name]}" || true
  done
fi

echo "=== Finished ==="
echo "Files are under: $MODELS_DIR"
echo
echo "Check sizes:"
echo "  du -sh $MODELS_DIR/*"
echo
echo "5700 XT run example (for the ones marked yes):"
echo "  GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM=1 llama-server \\"
echo "    -m /path/to/model.gguf -c 8192 -ngl 999 --jinja --port 8080"
