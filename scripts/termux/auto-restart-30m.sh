#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare - Smart Memory & Scheduled Server Recycle (Termux)
# Runs on cron/watchdog OR manually via `--force`.
# Respects SERVER_RECYCLE_MODE from ~/shreeji/server_config.env:
#   off | memory_or_daily | every_30m | every_2h | every_6h | daily_3am
# Keeps PostgreSQL & Cloudflare tunnels alive (0 data loss).
# ==============================================================================

BASE_DIR="${HOME}/shreeji"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
LOG_FILE="${BASE_DIR}/logs/auto-restart.log"
mkdir -p "${BASE_DIR}/logs" "${BASE_DIR}/pids"

if [ -f "${BASE_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${BASE_DIR}/common.sh"
elif [ -f "${SCRIPT_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${SCRIPT_DIR}/common.sh"
fi

load_server_config
rotate_log_if_needed "${LOG_FILE}" "${SERVER_LOG_MAX_MB:-5}"

FORCE_RUN=0
for arg in "$@"; do
    if [ "${arg}" = "--force" ]; then
        FORCE_RUN=1
    fi
done

# Skip recycle if another update is actively running
if [ -d "${BASE_DIR}/pids/update.lock" ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [RECYCLE] Skipped because update is currently in progress." >> "${LOG_FILE}"
    exit 0
fi

LOCK_DIR="${BASE_DIR}/pids/recycle.lock"
if ! acquire_lock_dir "${LOCK_DIR}" 180; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [RECYCLE] Recycle already running; skipping overlapping trigger." >> "${LOG_FILE}"
    exit 0
fi
trap 'release_lock_dir "${LOCK_DIR}"' EXIT

ENVELOPE_DIR=$(resolve_envelope_dir)
ORDERBOOK_DIR=$(resolve_orderbook_dir)

should_recycle() {
    [ "${FORCE_RUN}" -eq 1 ] && return 0
    local mode="${SERVER_RECYCLE_MODE:-memory_or_daily}"
    local now_ts today_str now_hhmm last_ts last_day
    now_ts=$(date +%s)
    today_str=$(date +%Y-%m-%d)
    now_hhmm=$(date +%H:%M)
    last_ts=$(cat "${BASE_DIR}/pids/last_recycle_ts" 2>/dev/null || echo 0)
    last_day=$(cat "${BASE_DIR}/pids/last_daily_recycle" 2>/dev/null || echo "")

    case "${mode}" in
        off)
            return 1
            ;;
        every_30m)
            [ $((now_ts - last_ts)) -ge 1650 ] && return 0
            return 1
            ;;
        every_2h)
            [ $((now_ts - last_ts)) -ge 7000 ] && return 0
            return 1
            ;;
        every_6h)
            [ $((now_ts - last_ts)) -ge 21400 ] && return 0
            return 1
            ;;
        daily_3am)
            local target_time="${SERVER_RECYCLE_TIME:-03:00}"
            if [ "${last_day}" != "${today_str}" ] && [ "${now_hhmm}" \> "${target_time}" -o "${now_hhmm}" = "${target_time}" ]; then
                return 0
            fi
            return 1
            ;;
        memory_or_daily|*)
            local rss_env rss_ob total_rss limit_mb target_time
            rss_env=$(get_pattern_rss_mb "uvicorn.*main:app")
            rss_ob=$(get_pattern_rss_mb "next-server|node.*next")
            total_rss=$((rss_env + rss_ob))
            limit_mb="${SERVER_RECYCLE_MEMORY_MB:-450}"
            if [ "${total_rss}" -ge "${limit_mb}" ] 2>/dev/null; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [RECYCLE] Combined RAM ${total_rss}MB >= ${limit_mb}MB threshold — recycling." >> "${LOG_FILE}"
                return 0
            fi
            target_time="${SERVER_RECYCLE_TIME:-03:00}"
            if [ "${last_day}" != "${today_str}" ] && [ "${now_hhmm}" \> "${target_time}" -o "${now_hhmm}" = "${target_time}" ]; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [RECYCLE] Daily quiet window (${target_time}) reached — recycling." >> "${LOG_FILE}"
                return 0
            fi
            return 1
            ;;
    esac
}

if ! should_recycle; then
    exit 0
fi

echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-RESTART] Starting safe server recycling (mode=${SERVER_RECYCLE_MODE}, force=${FORCE_RUN})..." >> "${LOG_FILE}"

# 1. Flush databases cleanly before restarting app servers
checkpoint_databases "${ENVELOPE_DIR}" "${LOG_FILE}"

# 2. Gracefully stop web processes (PostgreSQL and cloudflared stay running)
if [ -n "${ORDERBOOK_DIR}" ]; then
    pkill -15 -f "next-server" 2>/dev/null || true
    graceful_stop_service "${BASE_DIR}/pids/orderbook.pid" "next.*(dev|start)|node.*next" "3000"
fi
if [ -n "${ENVELOPE_DIR}" ]; then
    graceful_stop_service "${BASE_DIR}/pids/envelope.pid" "uvicorn.*main:app" "8080"
fi

# 3. Relaunch web services with production tuning
if [ -n "${ORDERBOOK_DIR}" ] && [ -d "${ORDERBOOK_DIR}" ]; then
    launch_orderbook_server "${ORDERBOOK_DIR}" "${BASE_DIR}/logs/orderbook.log"
fi
if [ -n "${ENVELOPE_DIR}" ] && [ -d "${ENVELOPE_DIR}" ]; then
    launch_envelope_server "${ENVELOPE_DIR}" "${BASE_DIR}/logs/envelope.log"
fi

date +%s > "${BASE_DIR}/pids/last_recycle_ts"
date +%Y-%m-%d > "${BASE_DIR}/pids/last_daily_recycle"
echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-RESTART] Safe recycling complete. Servers refreshed with 0 data loss." >> "${LOG_FILE}"
