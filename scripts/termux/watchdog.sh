#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare 24/7 Watchdog, Auto-Healer & Live Code Auto-Updater
# Runs continuously in background on Android (Termux):
#   1. Keeps phone awake (Android Wake Lock)
#   2. Heals PostgreSQL, Order Book, Envelope Manager & Cloudflare Tunnels
#   3. Supports both Named Cloudflare Tunnel (Zero 429) and Quick Tunnel fallback
#   4. Smart memory/daily recycling with lockfile (prevents cron race conditions)
#   5. Auto-updates code from GitHub (respecting UI config & update.lock)
#   6. Automatically rotates logs to protect phone flash storage
# ==============================================================================

BASE_DIR="${HOME}/shreeji"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
LOG_FILE="${BASE_DIR}/logs/watchdog.log"
mkdir -p "${BASE_DIR}/logs" "${BASE_DIR}/pids"

if [ -f "${BASE_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${BASE_DIR}/common.sh"
elif [ -f "${SCRIPT_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${SCRIPT_DIR}/common.sh"
fi

echo $$ > "${BASE_DIR}/pids/watchdog.pid"

CF_ACCOUNT_ID="da2ddb95fbea2434c8ac0a1a65b7f721"
CF_API_TOKEN="$(resolve_cf_api_token)"

ORDERBOOK_DIR=$(resolve_orderbook_dir)
ENVELOPE_DIR=$(resolve_envelope_dir)

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Watchdog 24/7 Auto-Healer activated (PID $$)" >> "${LOG_FILE}"

# Hold Android wake-lock so CPU never sleeps
if command -v termux-wake-lock >/dev/null 2>&1; then
    termux-wake-lock
fi

sync_worker_proxy() {
    local worker_name="$1"
    local target_url="$2"
    [ -z "${target_url}" ] && return 0

    local script_payload="addEventListener('fetch', event => { event.respondWith(handleRequest(event.request)); });
const TARGET_BASE = \"${target_url}\";
async function handleRequest(request) {
  const url = new URL(request.url);
  const targetUrl = new URL(url.pathname + url.search, TARGET_BASE);
  const headers = new Headers(request.headers);
  headers.set('host', new URL(TARGET_BASE).host);
  headers.set('x-forwarded-host', url.host);
  headers.set('x-forwarded-proto', 'https');
  try {
    const res = await fetch(targetUrl.toString(), {
      method: request.method,
      headers: headers,
      body: ['GET', 'HEAD'].includes(request.method) ? undefined : request.body,
      redirect: 'manual'
    });
    const newHeaders = new Headers(res.headers);
    newHeaders.set('Access-Control-Allow-Origin', '*');
    const loc = newHeaders.get('location');
    if (loc) {
      try {
        const locUrl = new URL(loc, TARGET_BASE);
        if (locUrl.host === new URL(TARGET_BASE).host) {
          newHeaders.set('location', locUrl.pathname + locUrl.search);
        }
      } catch (e) {}
    }
    return new Response(res.body, { status: res.status, headers: newHeaders });
  } catch(e) {
    return new Response('<html><head><title>Connecting to Mobile Server</title><meta http-equiv=\"refresh\" content=\"3\"></head><body style=\"font-family:system-ui;text-align:center;padding:50px;background:#0f172a;color:#f8fafc;\"><div style=\"max-width:500px;margin:0 auto;background:#1e293b;padding:30px;border-radius:16px;\"><h2>Connecting to Shreeji Healthcare Server...</h2><p style=\"color:#94a3b8;font-size:14px;\">Phone server is establishing connection. Refreshing in 3 seconds...</p></div></body></html>', { status: 502, headers: { 'Content-Type': 'text/html' } });
  }
}"

    curl -s -X PUT -H "Authorization: Bearer ${CF_API_TOKEN}" \
      -H "Content-Type: application/javascript" \
      --data-binary "${script_payload}" \
      "https://api.cloudflare.com/client/v4/accounts/${CF_ACCOUNT_ID}/workers/scripts/${worker_name}" >/dev/null 2>&1
}

check_and_heal_quick_tunnel() {
    local port="$1"
    local name="$2"
    local log_file="${BASE_DIR}/logs/tunnel_${name}.log"
    local pid_file="${BASE_DIR}/pids/tunnel_${name}.pid"
    local backoff_file="${BASE_DIR}/pids/cf_backoff_${name}"
    local started_file="${BASE_DIR}/pids/cf_started_${name}"
    local fail_file="${BASE_DIR}/pids/cf_fail_${name}"
    local worker_name="shreeji-${name}"
    local now_ts
    now_ts=$(date +%s)
    local needs_restart=0

    if [ -f "${backoff_file}" ]; then
        local retry_after
        retry_after=$(cat "${backoff_file}" 2>/dev/null || echo 0)
        if [ "${now_ts}" -lt "${retry_after}" ] 2>/dev/null; then
            return 0
        fi
        rm -f "${backoff_file}"
    fi

    if ! pgrep -f "cloudflared tunnel.*${port}" >/dev/null 2>&1; then
        needs_restart=1
    elif tail -n 20 "${log_file}" 2>/dev/null | grep -E -q "Unauthorized: Tunnel not found|control stream error|failed to request quick Tunnel"; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Cloudflare expired quick tunnel for ${name} (Port ${port})! Reconnecting fresh..." >> "${LOG_FILE}"
        needs_restart=1
    elif [ $((loop_count % 4)) -eq 0 ]; then
        local started_ts
        started_ts=$(cat "${started_file}" 2>/dev/null || echo 0)
        if [ $((now_ts - started_ts)) -ge 60 ] && curl -s -m 2 "http://127.0.0.1:${port}" >/dev/null 2>&1; then
            local http_code
            http_code=$(curl -s -o /dev/null -w "%{http_code}" -m 6 -H "User-Agent: Mozilla/5.0" "https://${worker_name}.aryan76688.workers.dev" 2>/dev/null || echo "000")
            if [ "${http_code}" = "530" ] || [ "${http_code}" = "000" ]; then
                local fails
                fails=$(cat "${fail_file}" 2>/dev/null || echo 0)
                fails=$((fails + 1))
                echo "${fails}" > "${fail_file}"
                if [ "${fails}" -ge 2 ]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Worker ${worker_name} returned HTTP ${http_code} twice while local port ${port} is UP! Re-establishing tunnel..." >> "${LOG_FILE}"
                    needs_restart=1
                    rm -f "${fail_file}"
                fi
            else
                rm -f "${fail_file}"
            fi
        fi
    fi

    if [ ${needs_restart} -eq 1 ]; then
        pkill -9 -f "cloudflared tunnel.*${port}" 2>/dev/null || true
        sleep 1
        > "${log_file}"
        nohup cloudflared tunnel --no-autoupdate --protocol http2 --url "http://127.0.0.1:${port}" > "${log_file}" 2>&1 &
        echo $! > "${pid_file}"
        date +%s > "${started_file}"

        local fresh_url=""
        for _ in $(seq 1 25); do
            fresh_url=$(grep -o 'https://[-a-zA-Z0-9.]*\.trycloudflare\.com' "${log_file}" 2>/dev/null | tail -n 1)
            if [ -n "${fresh_url}" ]; then
                break
            fi
            if grep -q "429 Too Many Requests" "${log_file}" 2>/dev/null; then
                break
            fi
            sleep 1
        done

        if [ -n "${fresh_url}" ]; then
            sync_worker_proxy "${worker_name}" "${fresh_url}"
            rm -f "${fail_file}" "${backoff_file}"
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Cloudflare Worker '${worker_name}' re-linked -> ${fresh_url}" >> "${LOG_FILE}"
        else
            pkill -9 -f "cloudflared tunnel.*${port}" 2>/dev/null || true
            echo $(( $(date +%s) + 180 )) > "${backoff_file}"
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN] Quick Tunnel for ${name} (Port ${port}) hit cooldown/error; backing off 180s." >> "${LOG_FILE}"
        fi
    fi
}

check_and_heal_named_tunnel() {
    local token_val="$1"
    local log_file="${BASE_DIR}/logs/tunnel_named.log"
    if ! pgrep -f "cloudflared tunnel.*run" >/dev/null 2>&1; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Named Cloudflare Tunnel is down! Reconnecting..." >> "${LOG_FILE}"
        pkill -9 -f "cloudflared tunnel" 2>/dev/null || true
        sleep 1
        nohup cloudflared tunnel --no-autoupdate --protocol http2 run --token "${token_val}" >> "${log_file}" 2>&1 &
        echo $! > "${BASE_DIR}/pids/tunnel_named.pid"
    fi
}

loop_count=0

while true; do
    sleep 15
    loop_count=$((loop_count + 1))

    # Reload UI-synced config dynamically
    load_server_config
    ORDERBOOK_DIR="${ORDERBOOK_DIR:-$(resolve_orderbook_dir)}"
    ENVELOPE_DIR="${ENVELOPE_DIR:-$(resolve_envelope_dir)}"

    # Rotate logs every ~15 minutes (60 loops * 15s) to prevent storage bloat
    if [ $((loop_count % 60)) -eq 0 ]; then
        MAX_MB="${SERVER_LOG_MAX_MB:-5}"
        for lf in "${LOG_FILE}" "${BASE_DIR}/logs/envelope.log" "${BASE_DIR}/logs/orderbook.log" "${BASE_DIR}/logs/server_update.log" "${BASE_DIR}/logs/auto-restart.log" "${BASE_DIR}/logs/tunnel_named.log"; do
            rotate_log_if_needed "${lf}" "${MAX_MB}"
        done
        if command -v termux-wake-lock >/dev/null 2>&1; then
            termux-wake-lock 2>/dev/null || true
        fi
    fi

    # Smart memory/daily recycle check every 15 minutes (60 loops * 15s); lock-protected against crond
    if [ $((loop_count % 60)) -eq 0 ]; then
        if [ -f "${BASE_DIR}/auto-restart-30m.sh" ]; then
            bash "${BASE_DIR}/auto-restart-30m.sh" >> "${LOG_FILE}" 2>&1 || true
        fi
    fi

    # 0. Health Check: SSH Server (Port 8022)
    if ! pgrep -f "sshd" >/dev/null 2>&1; then
        sshd 2>/dev/null || true
    fi

    # 1. Health Check: PostgreSQL Database (Port 5432)
    if ! pg_isready -q 2>/dev/null; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] PostgreSQL is down! Restarting..." >> "${LOG_FILE}"
        pg_ctl -D "${PG_DATA}" -l "${BASE_DIR}/logs/postgres.log" start >/dev/null 2>&1 || true
    fi

    # 2. Health Check: Shreeji Order Book (Next.js - Port 3000)
    if [ -n "${ORDERBOOK_DIR}" ] && [ -d "${ORDERBOOK_DIR}" ]; then
        OB_NEEDS_RESTART=0
        OB_FAIL_FILE="${BASE_DIR}/pids/ob_http500_count"
        if ! is_port_alive 3000; then
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Order Book (Port 3000) is down! Restarting..." >> "${LOG_FILE}"
            OB_NEEDS_RESTART=1
        elif [ $((loop_count % 2)) -eq 0 ]; then
            OB_HTTP=$(curl -s -o /dev/null -w "%{http_code}" -m 4 http://127.0.0.1:3000/login 2>/dev/null || echo "000")
            if [ "${OB_HTTP}" = "500" ]; then
                OB_FAILS=$(cat "${OB_FAIL_FILE}" 2>/dev/null || echo 0)
                OB_FAILS=$((OB_FAILS + 1))
                echo "${OB_FAILS}" > "${OB_FAIL_FILE}"
                if [ "${OB_FAILS}" -ge 2 ]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Order Book (Port 3000) returned HTTP 500 twice! Restarting..." >> "${LOG_FILE}"
                    OB_NEEDS_RESTART=1
                    rm -f "${OB_FAIL_FILE}"
                fi
            else
                rm -f "${OB_FAIL_FILE}"
            fi
        fi

        if [ ${OB_NEEDS_RESTART} -eq 1 ] && [ ! -d "${BASE_DIR}/pids/update.lock" ] && [ ! -d "${BASE_DIR}/pids/recycle.lock" ]; then
            pkill -9 -f "next-server" 2>/dev/null || true
            graceful_stop_service "${BASE_DIR}/pids/orderbook.pid" "next.*(dev|start)|node.*next" "3000"
            launch_orderbook_server "${ORDERBOOK_DIR}" "${BASE_DIR}/logs/orderbook.log"
        fi
    fi

    # 3. Health Check: MARG Envelope Print Manager (FastAPI - Port 8080)
    if [ -n "${ENVELOPE_DIR}" ] && [ -d "${ENVELOPE_DIR}" ]; then
        if ! is_port_alive 8080 && [ ! -d "${BASE_DIR}/pids/update.lock" ] && [ ! -d "${BASE_DIR}/pids/recycle.lock" ]; then
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Envelope Manager (Port 8080) is down! Restarting..." >> "${LOG_FILE}"
            launch_envelope_server "${ENVELOPE_DIR}" "${BASE_DIR}/logs/envelope.log"
        fi
    fi

    # 4. Health Check: Cloudflare Tunnel (Named Tunnel or Quick Tunnel fallback)
    if command -v cloudflared >/dev/null 2>&1; then
        CF_TUNNEL_TOKEN_VAL=$(resolve_cf_tunnel_token "${ENVELOPE_DIR}")
        if [ "${SERVER_TUNNEL_MODE:-auto}" != "quick_tunnel" ] && [ -n "${CF_TUNNEL_TOKEN_VAL}" ]; then
            check_and_heal_named_tunnel "${CF_TUNNEL_TOKEN_VAL}"
        else
            check_and_heal_quick_tunnel "3000" "order"
            check_and_heal_quick_tunnel "8080" "envelope"
        fi
    fi

    # 5. Auto Code Update Check from GitHub (configured interval; default 2 min = 8 cycles)
    UPDATE_CYCLES=$(( ${SERVER_UPDATE_INTERVAL_MINUTES:-2} * 4 ))
    [ "${UPDATE_CYCLES}" -lt 4 ] && UPDATE_CYCLES=4
    UPDATE_BRANCH="${SERVER_UPDATE_BRANCH:-main}"

    if [ $((loop_count % UPDATE_CYCLES)) -eq 0 ] && [ ! -f "${BASE_DIR}/.auto_update_disabled" ] && [ "${SERVER_AUTO_UPDATE_ENABLED:-1}" -eq 1 ]; then
        if acquire_lock_dir "${BASE_DIR}/pids/update.lock" 600; then
            # Check Order Book repo
            if [ -n "${ORDERBOOK_DIR}" ] && [ -d "${ORDERBOOK_DIR}/.git" ]; then
                cd "${ORDERBOOK_DIR}" || true
                git fetch origin "${UPDATE_BRANCH}" >/dev/null 2>&1 || true
                LOCAL_B2B=$(git rev-parse HEAD 2>/dev/null)
                REMOTE_B2B=$(git rev-parse "origin/${UPDATE_BRANCH}" 2>/dev/null)
                if [ -n "${LOCAL_B2B}" ] && [ -n "${REMOTE_B2B}" ] && [ "${LOCAL_B2B}" != "${REMOTE_B2B}" ]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] New commit detected for Order Book! Updating..." >> "${LOG_FILE}"
                    git config --global --add safe.directory "*" 2>/dev/null || true
                    git stash 2>/dev/null || true
                    git reset --hard "origin/${UPDATE_BRANCH}" >> "${LOG_FILE}" 2>&1 || git pull origin "${UPDATE_BRANCH}" >> "${LOG_FILE}" 2>&1 || true
                    npm run db:migrate >> "${LOG_FILE}" 2>&1 || true
                    pkill -9 -f "next-server" 2>/dev/null || true
                    graceful_stop_service "${BASE_DIR}/pids/orderbook.pid" "next.*(dev|start)|node.*next" "3000"
                    launch_orderbook_server "${ORDERBOOK_DIR}" "${BASE_DIR}/logs/orderbook.log"
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Order Book updated and restarted." >> "${LOG_FILE}"
                fi
            fi

            # Check Envelope Manager repo
            RELOAD_WATCHDOG=0
            if [ -n "${ENVELOPE_DIR}" ] && [ -d "${ENVELOPE_DIR}/.git" ]; then
                cd "${ENVELOPE_DIR}" || true
                git fetch origin "${UPDATE_BRANCH}" >/dev/null 2>&1 || true
                LOCAL_ENV=$(git rev-parse HEAD 2>/dev/null)
                REMOTE_ENV=$(git rev-parse "origin/${UPDATE_BRANCH}" 2>/dev/null)
                if [ -n "${LOCAL_ENV}" ] && [ -n "${REMOTE_ENV}" ] && [ "${LOCAL_ENV}" != "${REMOTE_ENV}" ]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] New commit detected for Envelope Manager (${LOCAL_ENV:0:7} -> ${REMOTE_ENV:0:7})! Updating..." >> "${LOG_FILE}"
                    git config --global --add safe.directory "*" 2>/dev/null || true
                    git stash 2>/dev/null || true
                    git reset --hard "origin/${UPDATE_BRANCH}" >> "${LOG_FILE}" 2>&1 || git pull origin "${UPDATE_BRANCH}" >> "${LOG_FILE}" 2>&1 || true

                    if [ -d "${ENVELOPE_DIR}/scripts/termux" ]; then
                        cp -f "${ENVELOPE_DIR}/scripts/termux/"*.sh "${BASE_DIR}/" 2>/dev/null || true
                        chmod +x "${BASE_DIR}"/*.sh 2>/dev/null || true
                    fi

                    PYTHON_BIN=$(resolve_python_bin "${ENVELOPE_DIR}")
                    REQS_FILE="${ENVELOPE_DIR}/backend/requirements.txt"
                    REQS_HASH_FILE="${BASE_DIR}/pids/env_reqs.sha256"
                    if [ -f "${REQS_FILE}" ]; then
                        NEW_REQS_HASH=$(sha256sum "${REQS_FILE}" 2>/dev/null | awk '{print $1}')
                        OLD_REQS_HASH=$(cat "${REQS_HASH_FILE}" 2>/dev/null || echo "")
                        if [ "${SERVER_SKIP_UNCHANGED_DEPS:-1}" -eq 0 ] || [ "${NEW_REQS_HASH}" != "${OLD_REQS_HASH}" ]; then
                            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] requirements.txt changed — updating Python packages..." >> "${LOG_FILE}"
                            "${PYTHON_BIN}" -m pip install --extra-index-url https://termux-user-repository.github.io/pypi/ -r "${REQS_FILE}" pypdf --progress-bar on >> "${LOG_FILE}" 2>&1 || true
                            echo "${NEW_REQS_HASH}" > "${REQS_HASH_FILE}"
                        else
                            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] requirements.txt unchanged — skipped pip install." >> "${LOG_FILE}"
                        fi
                    fi

                    checkpoint_databases "${ENVELOPE_DIR}" "${LOG_FILE}"
                    graceful_stop_service "${BASE_DIR}/pids/envelope.pid" "uvicorn.*main:app" "8080"
                    launch_envelope_server "${ENVELOPE_DIR}" "${BASE_DIR}/logs/envelope.log"
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Envelope Manager updated and restarted." >> "${LOG_FILE}"

                    if [ -f "${BASE_DIR}/watchdog.sh" ]; then
                        RELOAD_WATCHDOG=1
                    fi
                fi
            fi

            release_lock_dir "${BASE_DIR}/pids/update.lock"
            if [ "${RELOAD_WATCHDOG}" -eq 1 ]; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Reloading updated watchdog.sh cleanly via exec..." >> "${LOG_FILE}"
                exec bash "${BASE_DIR}/watchdog.sh"
            fi
        fi
    fi
done
