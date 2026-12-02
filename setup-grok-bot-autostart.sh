#!/usr/bin/env bash
#
# setup-grok-bot-autostart.sh
# Make Grok Bot start automatically on login.
#
# Usage:
#   bash setup-grok-bot-autostart.sh
#   bash setup-grok-bot-autostart.sh --remove

set -euo pipefail

AUTOSTART_DIR="${HOME}/.config/autostart"
DESKTOP="${AUTOSTART_DIR}/grok-bot.desktop"
REMOVE=false

for arg in "$@"; do
  case "$arg" in
    --remove) REMOVE=true ;;
    -h|--help)
      echo "Usage: $0 [--remove]"
      exit 0
      ;;
  esac
done

if $REMOVE; then
  if [[ -f "$DESKTOP" ]]; then
    rm -f "$DESKTOP"
    echo "Removed $DESKTOP"
  else
    echo "Nothing to remove."
  fi
  exit 0
fi

# Prefer the installed desktop file's Exec line, fall back to the binary name
EXEC_CMD="grok-bot"
ICON="grok-bot"
NAME="Grok Bot"

if [[ -f /usr/share/applications/grok-bot.desktop ]]; then
  # Pull Exec= and Icon= if present
  sys_exec=$(grep -E '^Exec=' /usr/share/applications/grok-bot.desktop | head -n1 | cut -d= -f2- || true)
  sys_icon=$(grep -E '^Icon=' /usr/share/applications/grok-bot.desktop | head -n1 | cut -d= -f2- || true)
  sys_name=$(grep -E '^Name=' /usr/share/applications/grok-bot.desktop | head -n1 | cut -d= -f2- || true)
  [[ -n "$sys_exec" ]] && EXEC_CMD="$sys_exec"
  [[ -n "$sys_icon" ]] && ICON="$sys_icon"
  [[ -n "$sys_name" ]] && NAME="$sys_name"
fi

if ! command -v grok-bot >/dev/null 2>&1 && [[ ! -x /opt/Grok\ Bot/grok-bot ]] && [[ ! -f /usr/share/applications/grok-bot.desktop ]]; then
  echo "WARNING: grok-bot does not appear to be installed."
  echo "         Run install-grok-bot.sh first, then re-run this script."
  echo "         Continuing anyway with Exec=$EXEC_CMD"
fi

mkdir -p "$AUTOSTART_DIR"

cat > "$DESKTOP" <<EOF
[Desktop Entry]
Type=Application
Name=${NAME}
Comment=Start Grok Bot on login
Exec=${EXEC_CMD}
Icon=${ICON}
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
StartupNotify=false
Terminal=false
EOF

chmod 644 "$DESKTOP"

echo "Done."
echo "  Autostart: $DESKTOP"
echo "  Command:   $EXEC_CMD"
echo
echo "Grok Bot will start on next login."
echo "You can also toggle it in Linux Mint's Startup Applications tool."
echo
echo "To remove: bash $0 --remove"
