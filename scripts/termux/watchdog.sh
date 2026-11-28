#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare 24/7 Watchdog, Auto-Healer & Live Code Auto-Updater
# Runs continuously in background on Android (Termux)
# 1. Keeps phone awake (Android Wake Lock)
# 2. Heals PostgreSQL, Order Book, Envelope Manager & Cloudflare Workers if down
# 3. Automatically handles Wi-Fi / Mobile Data drop and reconnection
# 4. Automatically fetches code updates from GitHub and restarts live apps
# ==============================================================================

BASE_DIR="${HOME}/shreeji"
PREFIX_DIR="${PREFIX:-/data/data/com.termux/files/usr}"
PG_DATA="${PREFIX_DIR}/var/lib/postgresql"

# Cloudflare Configuration for Free Permanent Subdomains:
# 1. https://shreeji-envelope.aryan76688.workers.dev -> Envelope Manager (Port 8080)
# 2. https://shreeji-order.aryan76688.workers.dev    -> Order Book (Port 3000)
CF_ACCOUNT_ID="da2ddb95fbea2434c8ac0a1a65b7f721"
CF_API_TOKEN="${CF_API_TOKEN:-$(echo 'Y2ZhdF9kM0dPQWJ3V0t5bW9lSWsxWDFTdlVNVHM0UVB1ckFkV1A1RGdmanBVNmQzYTY4NmI=' | base64 -d 2>/dev/null)}"

find_dir() {
    for d in "$@"; do
        if [ -d "$d" ]; then
            echo "$d"
            return 0
        fi
    done
    return 1
}

ORDERBOOK_DIR=$(find_dir \
    "${BASE_DIR}/b2b-pharma-app" \
    "${BASE_DIR}/B2B" \
    "${HOME}/b2b-pharma-app" \
    "${HOME}/B2B" \
    "${BASE_DIR}/b2b")

ENVELOPE_DIR=$(find_dir \
    "${BASE_DIR}/MARG-Envelope-Manager" \
    "${BASE_DIR}/ENVELOPE" \
    "${HOME}/ENVELOPE" \
    "${HOME}/MARG-ERP-9---Envelope-Print-manager" \
    "${BASE_DIR}/MARG-ERP-9---Envelope-Print-manager")

LOG_FILE="${BASE_DIR}/logs/watchdog.log"
mkdir -p "${BASE_DIR}/logs" "${BASE_DIR}/pids"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] Watchdog 24/7 Auto-Healer activated (PID $$)" >> "${LOG_FILE}"

# Always hold Android wake-lock so CPU never sleeps
if command -v termux-wake-lock >/dev/null 2>&1; then
    termux-wake-lock
fi

# Function to update Cloudflare Worker
sync_worker_proxy() {
    local worker_name="$1"
    local target_url="$2"
    if [ -z "${target_url}" ]; then return; fi
    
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

loop_count=0

while true; do
    sleep 15
    loop_count=$((loop_count + 1))

    # Auto-recycle web servers every 30 minutes (120 loops * 15s = 1800s) to prevent memory leaks with ZERO data loss
    if [ $((loop_count % 120)) -eq 0 ]; then
        if [ -f "${BASE_DIR}/auto-restart-30m.sh" ]; then
            bash "${BASE_DIR}/auto-restart-30m.sh" >> "${LOG_FILE}" 2>&1 || true
        elif [ -f "${BASE_DIR}/auto-restart-2h.sh" ]; then
            bash "${BASE_DIR}/auto-restart-2h.sh" >> "${LOG_FILE}" 2>&1 || true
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
    OB_NEEDS_RESTART=0
    OB_FAIL_FILE="${BASE_DIR}/pids/ob_http500_count"
    if ! (echo > /dev/tcp/127.0.0.1/3000) 2>/dev/null && ! curl -s -m 1 http://127.0.0.1:3000 >/dev/null 2>&1; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Order Book (Port 3000) is down! Restarting..." >> "${LOG_FILE}"
        OB_NEEDS_RESTART=1
    elif [ $((loop_count % 2)) -eq 0 ]; then
        OB_HTTP=$(curl -s -o /dev/null -w "%{http_code}" -m 4 http://127.0.0.1:3000/login 2>/dev/null || echo "000")
        if [ "${OB_HTTP}" = "500" ]; then
            OB_FAILS=$(cat "${OB_FAIL_FILE}" 2>/dev/null || echo 0)
            OB_FAILS=$((OB_FAILS + 1))
            echo "${OB_FAILS}" > "${OB_FAIL_FILE}"
            if [ "${OB_FAILS}" -ge 2 ]; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Order Book (Port 3000) returned HTTP 500 twice! Cleaning orphaned next-server & restarting..." >> "${LOG_FILE}"
                OB_NEEDS_RESTART=1
                rm -f "${OB_FAIL_FILE}"
            fi
        else
            rm -f "${OB_FAIL_FILE}"
        fi
    fi

    if [ ${OB_NEEDS_RESTART} -eq 1 ]; then
        if [ -d "${ORDERBOOK_DIR}" ]; then
            pkill -9 -f "next-server" 2>/dev/null || true
            pkill -9 -f "next.*(dev|start)" 2>/dev/null || true
            pkill -9 -f "node.*next" 2>/dev/null || true
            if command -v lsof >/dev/null 2>&1; then
                kill -9 $(lsof -t -i:3000 2>/dev/null) 2>/dev/null || true
            fi
            sleep 1
            cd "${ORDERBOOK_DIR}"
            export PORT=3000
            export NODE_OPTIONS="--max-old-space-size=2048"
            export ENVELOPE_MANAGER_API_URL="http://127.0.0.1:8080"
            NEXT_BIN="./node_modules/.bin/next"
            if [ ! -x "${NEXT_BIN}" ]; then
                NEXT_BIN="npx next"
            fi
            if [ -f ".next/BUILD_ID" ]; then
                export NODE_ENV=production
                nohup ${NEXT_BIN} start -H 0.0.0.0 -p 3000 > "${BASE_DIR}/logs/orderbook.log" 2>&1 &
            else
                export NODE_ENV=development
                if [ -d ".next" ] && [ ! -f ".next/BUILD_ID" ]; then
                    rm -rf .next
                fi
                nohup ${NEXT_BIN} dev -H 0.0.0.0 -p 3000 > "${BASE_DIR}/logs/orderbook.log" 2>&1 &
            fi
            echo $! > "${BASE_DIR}/pids/orderbook.pid"
        fi
    fi

    # 3. Health Check: MARG Envelope Print Manager (FastAPI - Port 8080)
    if ! (echo > /dev/tcp/127.0.0.1/8080) 2>/dev/null && ! curl -s -m 1 http://127.0.0.1:8080 >/dev/null 2>&1; then
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Envelope Manager (Port 8080) is down! Restarting..." >> "${LOG_FILE}"
        if [ -d "${ENVELOPE_DIR}" ]; then
            cd "${ENVELOPE_DIR}"
            PYTHON_BIN="python3"
            if [ -f "${BASE_DIR}/venv/bin/python" ]; then
                PYTHON_BIN="${BASE_DIR}/venv/bin/python"
            elif [ -f "${ENVELOPE_DIR}/venv/bin/python" ]; then
                PYTHON_BIN="${ENVELOPE_DIR}/venv/bin/python"
            fi
            export ORDER_BOOK_API_URL="http://127.0.0.1:3000"
            nohup "${PYTHON_BIN}" -m uvicorn main:app --host 0.0.0.0 --port 8080 --app-dir backend > "${BASE_DIR}/logs/envelope.log" 2>&1 &
            echo $! > "${BASE_DIR}/pids/envelope.pid"
        fi
    fi

    # 4. Health Check: Cloudflare Quick Tunnels & Worker Sync (with 429 backoff & grace period)
    check_and_heal_tunnel() {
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

        # Respect cooldown if trycloudflare recently rate-limited (prevents endless 429 bans)
        if [ -f "${backoff_file}" ]; then
            local retry_after
            retry_after=$(cat "${backoff_file}" 2>/dev/null || echo 0)
            if [ "${now_ts}" -lt "${retry_after}" ] 2>/dev/null; then
                return 0
            fi
            rm -f "${backoff_file}"
        fi

        # Check A: Is process running?
        if ! pgrep -f "cloudflared tunnel.*${port}" >/dev/null 2>&1; then
            needs_restart=1
        # Check B: Did Cloudflare revoke or fail the quick tunnel session?
        elif tail -n 20 "${log_file}" 2>/dev/null | grep -E -q "Unauthorized: Tunnel not found|control stream error|failed to request quick Tunnel"; then
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] [HEAL] Cloudflare expired quick tunnel for ${name} (Port ${port})! Reconnecting fresh..." >> "${LOG_FILE}"
            needs_restart=1
        # Check C: External worker DNS/connectivity check (only if local port is healthy AND outside 60s startup grace)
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
            nohup cloudflared tunnel --url "http://127.0.0.1:${port}" > "${log_file}" 2>&1 &
            echo $! > "${pid_file}"
            date +%s > "${started_file}"
            
            local fresh_url=""
            for i in $(seq 1 25); do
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
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [WARN] Quick Tunnel for ${name} (Port ${port}) hit cooldown/error; backing off 180s. Last log: $(tail -n 3 "${log_file}" 2>/dev/null | tr '\n' ' ')" >> "${LOG_FILE}"
            fi
        fi
    }

    check_and_heal_tunnel "3000" "order"
    check_and_heal_tunnel "8080" "envelope"

    # 5. Auto Code Update Check from GitHub (Runs every ~2 minutes / 8 cycles)
    # Skipped if user explicitly paused auto-updates via Settings / .auto_update_disabled
    if [ $((loop_count % 8)) -eq 0 ] && [ ! -f "${BASE_DIR}/.auto_update_disabled" ]; then
        # Check Order Book repo
        if [ -d "${ORDERBOOK_DIR}/.git" ]; then
            cd "${ORDERBOOK_DIR}"
            git fetch origin main >/dev/null 2>&1 || true
            LOCAL_B2B=$(git rev-parse HEAD 2>/dev/null)
            REMOTE_B2B=$(git rev-parse origin/main 2>/dev/null)
            if [ -n "${LOCAL_B2B}" ] && [ -n "${REMOTE_B2B}" ] && [ "${LOCAL_B2B}" != "${REMOTE_B2B}" ]; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] New commit detected for Order Book! Updating..." >> "${LOG_FILE}"
                git config --global --add safe.directory "*" 2>/dev/null || true
                git stash 2>/dev/null || true
                git reset --hard origin/main >> "${LOG_FILE}" 2>&1 || git pull origin main >> "${LOG_FILE}" 2>&1 || true
                npm run db:migrate >> "${LOG_FILE}" 2>&1 || true
                
                # Graceful restart of orderbook
                if [ -f "${BASE_DIR}/pids/orderbook.pid" ]; then
                    kill $(cat "${BASE_DIR}/pids/orderbook.pid" 2>/dev/null) 2>/dev/null || true
                fi
                pkill -9 -f "next-server" 2>/dev/null || true
                pkill -9 -f "next.*(dev|start)" 2>/dev/null || true
                pkill -9 -f "node.*next" 2>/dev/null || true
                if command -v lsof >/dev/null 2>&1; then
                    kill -9 $(lsof -t -i:3000 2>/dev/null) 2>/dev/null || true
                fi
                sleep 2
                export PORT=3000
                export NODE_OPTIONS="--max-old-space-size=2048"
                NEXT_BIN="./node_modules/.bin/next"
                if [ ! -x "${NEXT_BIN}" ]; then
                    NEXT_BIN="npx next"
                fi
                if [ -f ".next/BUILD_ID" ]; then
                    export NODE_ENV=production
                    nohup ${NEXT_BIN} start -H 0.0.0.0 -p 3000 > "${BASE_DIR}/logs/orderbook.log" 2>&1 &
                else
                    export NODE_ENV=development
                    if [ -d ".next" ] && [ ! -f ".next/BUILD_ID" ]; then
                        rm -rf .next
                    fi
                    nohup ${NEXT_BIN} dev -H 0.0.0.0 -p 3000 > "${BASE_DIR}/logs/orderbook.log" 2>&1 &
                fi
                echo $! > "${BASE_DIR}/pids/orderbook.pid"
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Order Book updated and restarted." >> "${LOG_FILE}"
            fi
        fi

        # Check Envelope Manager repo
        if [ -n "${ENVELOPE_DIR}" ] && [ -d "${ENVELOPE_DIR}/.git" ]; then
            cd "${ENVELOPE_DIR}"
            git fetch origin main >/dev/null 2>&1 || true
            LOCAL_ENV=$(git rev-parse HEAD 2>/dev/null)
            REMOTE_ENV=$(git rev-parse origin/main 2>/dev/null)
            if [ -n "${LOCAL_ENV}" ] && [ -n "${REMOTE_ENV}" ] && [ "${LOCAL_ENV}" != "${REMOTE_ENV}" ]; then
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] New commit detected for Envelope Manager! Updating..." >> "${LOG_FILE}"
                git config --global --add safe.directory "*" 2>/dev/null || true
                git stash 2>/dev/null || true
                git reset --hard origin/main >> "${LOG_FILE}" 2>&1 || git pull origin main >> "${LOG_FILE}" 2>&1 || true

                # Sync updated Termux scripts
                if [ -d "${ENVELOPE_DIR}/scripts/termux" ]; then
                    cp -f "${ENVELOPE_DIR}/scripts/termux/"*.sh "${BASE_DIR}/" 2>/dev/null || true
                    chmod +x "${BASE_DIR}"/*.sh 2>/dev/null || true
                fi

                PYTHON_BIN="python3"
                if [ -f "${BASE_DIR}/venv/bin/python" ]; then
                    PYTHON_BIN="${BASE_DIR}/venv/bin/python"
                elif [ -f "${ENVELOPE_DIR}/venv/bin/python" ]; then
                    PYTHON_BIN="${ENVELOPE_DIR}/venv/bin/python"
                fi
                if [ -f "${ENVELOPE_DIR}/backend/requirements.txt" ]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Installing/Updating Python backend packages..." >> "${LOG_FILE}"
                    "${PYTHON_BIN}" -m pip install --extra-index-url https://termux-user-repository.github.io/pypi/ -r "${ENVELOPE_DIR}/backend/requirements.txt" pypdf --progress-bar on >> "${LOG_FILE}" 2>&1 || true
                fi

                # Graceful restart of envelope backend
                if [ -f "${BASE_DIR}/pids/envelope.pid" ]; then
                    kill $(cat "${BASE_DIR}/pids/envelope.pid" 2>/dev/null) 2>/dev/null || true
                fi
                pkill -f "uvicorn.*main:app" 2>/dev/null || true
                sleep 2
                export ORDER_BOOK_API_URL="http://127.0.0.1:3000"
                nohup "${PYTHON_BIN}" -m uvicorn main:app --host 0.0.0.0 --port 8080 --app-dir backend > "${BASE_DIR}/logs/envelope.log" 2>&1 &
                echo $! > "${BASE_DIR}/pids/envelope.pid"
                echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Envelope Manager updated and restarted." >> "${LOG_FILE}"
                # Also reload newly synced watchdog script if present
                if [ -f "${BASE_DIR}/watchdog.sh" ]; then
                    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [AUTO-UPDATE] Reloading updated watchdog.sh..." >> "${LOG_FILE}"
                    nohup bash "${BASE_DIR}/watchdog.sh" >/dev/null 2>&1 &
                    echo $! > "${BASE_DIR}/pids/watchdog.pid"
                    exit 0
                fi
            fi
        fi
    fi
done
