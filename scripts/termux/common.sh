#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare - Shared Termux Service Helpers
# Sourced by start-all.sh, update.sh, auto-restart-30m.sh, watchdog.sh, status.sh
# ==============================================================================

PREFIX_DIR="${PREFIX:-/data/data/com.termux/files/usr}"
BASE_DIR="${BASE_DIR:-${HOME}/shreeji}"
PG_DATA="${PG_DATA:-${PREFIX_DIR}/var/lib/postgresql}"

load_server_config() {
    SERVER_AUTO_UPDATE_ENABLED=1
    SERVER_UPDATE_INTERVAL_MINUTES=2
    SERVER_UPDATE_BRANCH="main"
    SERVER_ZERO_DOWNTIME_UPDATE=1
    SERVER_SKIP_UNCHANGED_DEPS=1
    SERVER_RECYCLE_MODE="memory_or_daily"
    SERVER_RECYCLE_MEMORY_MB=450
    SERVER_RECYCLE_TIME="03:00"
    SERVER_TUNNEL_MODE="auto"
    SERVER_LOG_MAX_MB=5

    if [ -f "${BASE_DIR}/server_config.env" ]; then
        # shellcheck disable=SC1090
        source "${BASE_DIR}/server_config.env" 2>/dev/null || true
    fi
}

find_dir() {
    for d in "$@"; do
        if [ -n "$d" ] && [ -d "$d" ]; then
            echo "$d"
            return 0
        fi
    done
    return 1
}

resolve_envelope_dir() {
    find_dir \
        "${BASE_DIR}/MARG-Envelope-Manager" \
        "${BASE_DIR}/ENVELOPE" \
        "${HOME}/ENVELOPE" \
        "${HOME}/MARG-ERP-9---Envelope-Print-manager" \
        "${BASE_DIR}/MARG-ERP-9---Envelope-Print-manager"
}

resolve_orderbook_dir() {
    find_dir \
        "${BASE_DIR}/b2b-pharma-app" \
        "${BASE_DIR}/B2B" \
        "${HOME}/b2b-pharma-app" \
        "${HOME}/B2B" \
        "${BASE_DIR}/b2b"
}

resolve_python_bin() {
    local env_dir="$1"
    if [ -f "${BASE_DIR}/venv/bin/python" ]; then
        echo "${BASE_DIR}/venv/bin/python"
    elif [ -n "${env_dir}" ] && [ -f "${env_dir}/venv/bin/python" ]; then
        echo "${env_dir}/venv/bin/python"
    elif [ -n "${env_dir}" ] && [ -f "${env_dir}/backend/.venv/bin/python" ]; then
        echo "${env_dir}/backend/.venv/bin/python"
    else
        echo "python3"
    fi
}

resolve_cf_tunnel_token() {
    local env_dir="$1"
    if [ -n "${CF_TUNNEL_TOKEN:-}" ]; then
        echo "${CF_TUNNEL_TOKEN}"
        return 0
    fi
    if [ -f "${BASE_DIR}/.cf_tunnel_token" ]; then
        tr -d ' \t\r\n' < "${BASE_DIR}/.cf_tunnel_token" 2>/dev/null || true
        return 0
    fi
    if [ -n "${env_dir}" ] && [ -f "${env_dir}/backend/.env" ]; then
        local val
        val=$(grep -E '^CF_TUNNEL_TOKEN=' "${env_dir}/backend/.env" 2>/dev/null | head -n 1 | cut -d '=' -f 2- | tr -d ' "\t\r\n' || true)
        if [ -n "${val}" ]; then
            echo "${val}"
            return 0
        fi
    fi
    return 0
}

resolve_cf_api_token() {
    if [ -n "${CF_API_TOKEN:-}" ]; then
        echo "${CF_API_TOKEN}"
        return 0
    fi
    if [ -f "${BASE_DIR}/.cf_api_token" ]; then
        tr -d ' \t\r\n' < "${BASE_DIR}/.cf_api_token" 2>/dev/null || true
        return 0
    fi
    echo 'Y2ZhdF9kM0dPQWJ3V0t5bW9lSWsxWDFTdlVNVHM0UVB1ckFkV1A1RGdmanBVNmQzYTY4NmI=' | base64 -d 2>/dev/null || true
}

rotate_log_if_needed() {
    local log_path="$1"
    local max_mb="${2:-5}"
    [ -f "${log_path}" ] || return 0
    local max_bytes=$((max_mb * 1024 * 1024))
    local cur_bytes
    cur_bytes=$(wc -c < "${log_path}" 2>/dev/null || echo 0)
    if [ "${cur_bytes}" -gt "${max_bytes}" ] 2>/dev/null; then
        tail -n 1000 "${log_path}" > "${log_path}.tmp" 2>/dev/null && mv -f "${log_path}.tmp" "${log_path}" 2>/dev/null || true
    fi
}

acquire_lock_dir() {
    local lock_dir="$1"
    local stale_secs="${2:-300}"
    mkdir -p "$(dirname "${lock_dir}")"
    if mkdir "${lock_dir}" 2>/dev/null; then
        echo "$$" > "${lock_dir}/pid"
        date +%s > "${lock_dir}/ts"
        return 0
    fi
    # Check if existing lock owner died or timed out
    local lock_pid=""
    local lock_ts=0
    local now_ts
    now_ts=$(date +%s)
    [ -f "${lock_dir}/pid" ] && lock_pid=$(cat "${lock_dir}/pid" 2>/dev/null || true)
    [ -f "${lock_dir}/ts" ] && lock_ts=$(cat "${lock_dir}/ts" 2>/dev/null || echo 0)
    if [ -n "${lock_pid}" ] && ! kill -0 "${lock_pid}" 2>/dev/null; then
        rm -rf "${lock_dir}" 2>/dev/null || true
        if mkdir "${lock_dir}" 2>/dev/null; then
            echo "$$" > "${lock_dir}/pid"
            date +%s > "${lock_dir}/ts"
            return 0
        fi
    elif [ $((now_ts - lock_ts)) -gt "${stale_secs}" ] 2>/dev/null; then
        rm -rf "${lock_dir}" 2>/dev/null || true
        if mkdir "${lock_dir}" 2>/dev/null; then
            echo "$$" > "${lock_dir}/pid"
            date +%s > "${lock_dir}/ts"
            return 0
        fi
    fi
    return 1
}

release_lock_dir() {
    local lock_dir="$1"
    rm -rf "${lock_dir}" 2>/dev/null || true
}

checkpoint_databases() {
    local env_dir="$1"
    local log_file="${2:-/dev/null}"
    if command -v psql >/dev/null 2>&1 && pg_isready -q 2>/dev/null; then
        psql -U postgres -d shreeji_healthcare -c "CHECKPOINT;" >> "${log_file}" 2>&1 || true
    fi
    if [ -n "${env_dir}" ] && command -v sqlite3 >/dev/null 2>&1; then
        for db_file in "${env_dir}/backend/"*.db "${env_dir}/"*.db; do
            if [ -f "${db_file}" ]; then
                sqlite3 "${db_file}" "PRAGMA wal_checkpoint(FULL);" 2>/dev/null || true
            fi
        done
    fi
    sync
}

get_pattern_rss_mb() {
    local pattern="$1"
    local total_kb=0
    local pids
    pids=$(pgrep -f "${pattern}" 2>/dev/null || true)
    for pid in ${pids}; do
        if [ -r "/proc/${pid}/status" ]; then
            local kb
            kb=$(awk '/^VmRSS:/ {print $2}' "/proc/${pid}/status" 2>/dev/null || echo 0)
            total_kb=$((total_kb + ${kb:-0}))
        fi
    done
    echo $((total_kb / 1024))
}

graceful_stop_service() {
    local pid_file="$1"
    local proc_pattern="$2"
    local port="$3"

    if [ -f "${pid_file}" ]; then
        local pid
        pid=$(cat "${pid_file}" 2>/dev/null || true)
        if [ -n "${pid}" ] && kill -0 "${pid}" 2>/dev/null; then
            kill -15 "${pid}" 2>/dev/null || true
        fi
        rm -f "${pid_file}"
    fi
    pkill -15 -f "${proc_pattern}" 2>/dev/null || true

    # Wait up to 5 seconds for graceful shutdown before SIGKILL
    for _ in 1 2 3 4 5; do
        if ! pgrep -f "${proc_pattern}" >/dev/null 2>&1; then
            return 0
        fi
        sleep 1
    done

    pkill -9 -f "${proc_pattern}" 2>/dev/null || true
    if [ -n "${port}" ] && command -v lsof >/dev/null 2>&1; then
        local port_pids
        port_pids=$(lsof -t -i:"${port}" 2>/dev/null || true)
        [ -n "${port_pids}" ] && kill -9 ${port_pids} 2>/dev/null || true
    fi
    sleep 1
}

launch_envelope_server() {
    local env_dir="$1"
    local log_path="${2:-${BASE_DIR}/logs/envelope.log}"
    [ -n "${env_dir}" ] && [ -d "${env_dir}" ] || return 1
    cd "${env_dir}" || return 1
    local python_bin
    python_bin=$(resolve_python_bin "${env_dir}")
    export ORDER_BOOK_API_URL="http://127.0.0.1:3000"
    export SHREEJI_BASE_DIR="${BASE_DIR}"
    nohup "${python_bin}" -m uvicorn main:app \
        --host 0.0.0.0 \
        --port 8080 \
        --app-dir backend \
        --limit-concurrency 100 \
        --timeout-keep-alive 15 \
        --no-access-log >> "${log_path}" 2>&1 &
    echo $! > "${BASE_DIR}/pids/envelope.pid"
}

launch_orderbook_server() {
    local ob_dir="$1"
    local log_path="${2:-${BASE_DIR}/logs/orderbook.log}"
    [ -n "${ob_dir}" ] && [ -d "${ob_dir}" ] || return 1
    cd "${ob_dir}" || return 1
    export PORT=3000
    export NODE_OPTIONS="--max-old-space-size=2048"
    export ENVELOPE_MANAGER_API_URL="http://127.0.0.1:8080"
    local next_bin="./node_modules/.bin/next"
    if [ ! -x "${next_bin}" ]; then
        next_bin="npx next"
    fi
    if [ -f ".next/BUILD_ID" ]; then
        export NODE_ENV=production
        nohup ${next_bin} start -H 0.0.0.0 -p 3000 >> "${log_path}" 2>&1 &
    else
        export NODE_ENV=development
        if [ -d ".next" ] && [ ! -f ".next/BUILD_ID" ]; then
            rm -rf .next
        fi
        nohup ${next_bin} dev -H 0.0.0.0 -p 3000 >> "${log_path}" 2>&1 &
    fi
    echo $! > "${BASE_DIR}/pids/orderbook.pid"
}

is_port_alive() {
    local port="$1"
    if (echo > "/dev/tcp/127.0.0.1/${port}") 2>/dev/null; then
        return 0
    fi
    curl -s -m 1 "http://127.0.0.1:${port}" >/dev/null 2>&1
}
