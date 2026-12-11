#!/usr/bin/env bash
#
# download-uncensored-models.sh
# Download 8 GB VRAM-friendly GGUF quants of the uncensored models
# from the 0x0SojalSec list, targeted at an RX 5700 XT (Vulkan / llama.cpp).
#
# Target: /mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/models
#
# Only pulls quants that can realistically fit on 8 GB (roughly ≤ 6.5 GB file).
# Full weights and huge MoE GGUFs are skipped.
#
# Usage:
#   bash download-uncensored-models.sh
#   bash download-uncensored-models.sh --list
#   bash download-uncensored-models.sh --model NAME
#
# Requires: huggingface-cli or hf (pip install -U huggingface_hub)

set -euo pipefail

MODELS_DIR="/mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/models"
LIST_ONLY=false
ONLY_MODEL=""

# Friendly name -> "repo|include-pattern"
# Patterns prefer Q4_K_M / Q3 / IQ3 that fit in 8 GB.
declare -A MODELS=(
  # Small / medium models that have usable GGUFs
  ["Inkling-2-Mini-Uncensored-Q4"]="benthecarman/Inkling-2-Mini-uncensored-GGUF|Inkling-2-Mini-uncensored-Q4_K_M.gguf"
  ["Inkling-2-Mini-Uncensored-IQ4"]="benthecarman/Inkling-2-Mini-uncensored-GGUF|Inkling-2-Mini-uncensored-IQ4_XS.gguf"
  ["Qwen4-35B-A3B-Uncensored-Q4"]="OpenUncensored/Qwen4-35B-A3B-Uncensored-GGUF|Qwen4-35B-A3B-Uncensored-Q4_K_M.gguf"
  # Add more small GGUFs as you find them:
  # ["Qwen3.8-27B-Abliterated-Q3"]="guideboardlabs/Qwen3.8-27B-Q3-DOWN-XS-GGUF|*.gguf"
)

for arg in "$@"; do
  case "$arg" in
    --list) LIST_ONLY=true ;;
    --model)
      shift
      ONLY_MODEL="${1:-}"
      ;;
    -h|--help)
      echo "Usage: $0 [--list] [--model NAME]"
      exit 0
      ;;
  esac
done

if ! command -v huggingface-cli >/dev/null 2>&1 && ! command -v hf >/dev/null 2>&1; then
  echo "huggingface-cli / hf not found."
  echo "Install:  pip install -U huggingface_hub"
  exit 1
fi

HF_CMD="huggingface-cli"
command -v hf >/dev/null 2>&1 && HF_CMD="hf"

mkdir -p "$MODELS_DIR"

echo "=== 5700 XT uncensored GGUF downloader ==="
echo "Destination: $MODELS_DIR"
echo "Only small quants that fit in 8 GB VRAM."
echo

if $LIST_ONLY; then
  echo "Models configured:"
  for name in "${!MODELS[@]}"; do
    IFS='|' read -r repo pattern <<< "${MODELS[$name]}"
    echo "  $name"
    echo "    repo: $repo"
    echo "    file: $pattern"
  done
  exit 0
fi

download_one() {
  local name="$1"
  local entry="$2"
  IFS='|' read -r repo pattern <<< "$entry"
  local dest="$MODELS_DIR/$name"

  echo "----------------------------------------"
  echo "Downloading: $name"
  echo "  Repo:    $repo"
  echo "  Include: $pattern"
  echo "  Dest:    $dest"
  echo "----------------------------------------"

  mkdir -p "$dest"

  $HF_CMD download "$repo" \
    --include "$pattern" \
    --local-dir "$dest" \
    --resume-download \
    --local-dir-use-symlinks False || {
      echo "WARNING: download failed for $name"
      return 1
    }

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
echo "GGUFs are under: $MODELS_DIR"
echo
echo "To run on the 5700 XT (Vulkan llama.cpp):"
echo "  GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM=1 llama-server \\"
echo "    -m /path/to/model.gguf -c 8192 -ngl 999 --jinja --port 8080"
echo
echo "Or drop the .gguf into your local-ai models folder and add it to grok-models.toml."
