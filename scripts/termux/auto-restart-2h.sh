#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare - 2-Hour Graceful Server Recycle (Delegates to Smart Recycle)
# ==============================================================================

BASE_DIR="${HOME}/shreeji"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"

if [ -f "${BASE_DIR}/auto-restart-30m.sh" ]; then
    exec bash "${BASE_DIR}/auto-restart-30m.sh" --force
elif [ -f "${SCRIPT_DIR}/auto-restart-30m.sh" ]; then
    exec bash "${SCRIPT_DIR}/auto-restart-30m.sh" --force
fi
