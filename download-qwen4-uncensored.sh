#!/usr/bin/env bash
set -euo pipefail

# Change this if your random-linux-scripts repo lives somewhere else under git
REPO_DIR="${HOME}/git/random-linux-scripts"

MODEL_REPO="AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF"
QUANT="AD-IQ4_XS"   # AD-IQ2_XS, AD-IQ3_S, AD-Q4_K_M, etc.

DEST_DIR="/mnt/cfb6cbe3-9833-4d8e-81c6-0cee69576cac/scripts"

mkdir -p "$DEST_DIR"
cd "$DEST_DIR"

echo "Downloading ${QUANT} to ${DEST_DIR} ..."

hf download "$MODEL_REPO" \
  --include "*${QUANT}*" \
  --include "mmproj-*" \
  --local-dir . \
  --local-dir-use-symlinks False

echo "Download complete:"
ls -lh "$DEST_DIR"/*"${QUANT}"* "$DEST_DIR"/mmproj-* 2>/dev/null || true

# Copy this script into the git repo and push it
if [[ -d "$REPO_DIR/.git" ]]; then
  SCRIPT_NAME="download-qwen4-uncensored.sh"
  cp "$0" "$REPO_DIR/$SCRIPT_NAME"
  cd "$REPO_DIR"
  git add "$SCRIPT_NAME"
  git commit -m "Add Qwen4-35B-A3B Uncensored GGUF downloader" || true
  git push
  echo "Script pushed to $REPO_DIR"
else
  echo "Repo not found at $REPO_DIR — model is still downloaded to $DEST_DIR"
fi
