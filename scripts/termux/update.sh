#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare Unified Service Manager - Zero-Downtime Update Script
# ==============================================================================

GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m'

BASE_DIR="${HOME}/shreeji"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
mkdir -p "${BASE_DIR}/logs" "${BASE_DIR}/pids"

if [ -f "${BASE_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${BASE_DIR}/common.sh"
elif [ -f "${SCRIPT_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${SCRIPT_DIR}/common.sh"
fi

load_server_config
UPDATE_BRANCH="${SERVER_UPDATE_BRANCH:-main}"
FORCE_FULL_RESTART=0
FORCE_DEPS=0
for arg in "$@"; do
    case "${arg}" in
        --full-restart) FORCE_FULL_RESTART=1 ;;
        --force-deps) FORCE_DEPS=1 ;;
    esac
done

LOCK_DIR="${BASE_DIR}/pids/update.lock"
if ! acquire_lock_dir "${LOCK_DIR}" 600; then
    echo -e "${YELLOW}[!] Another server update is already in progress. Exiting cleanly.${NC}"
    exit 0
fi
trap 'release_lock_dir "${LOCK_DIR}"' EXIT

if [ -t 1 ]; then clear; fi
echo -e "${CYAN}${BOLD}==============================================================================${NC}"
echo -e "${CYAN}${BOLD}      UPDATING SHREEJI HEALTHCARE APPLICATIONS (ZERO-DOWNTIME MODE)           ${NC}"
echo -e "${CYAN}${BOLD}==============================================================================${NC}"

git config --global --add safe.directory "*" 2>/dev/null || true

ENVELOPE_CHANGED=0
ORDERBOOK_CHANGED=0

# 1. Update MARG Envelope Manager
echo -e "\n${BLUE}[1/2] Updating MARG Envelope Manager (branch: ${UPDATE_BRANCH})...${NC}"
ENVELOPE_DIR=$(resolve_envelope_dir)

if [ -n "${ENVELOPE_DIR}" ] && [ -d "${ENVELOPE_DIR}/.git" ]; then
    echo -e "    [*] Found Envelope repository at: ${ENVELOPE_DIR}"
    cd "${ENVELOPE_DIR}" || exit 1

    if [ -f "${ENVELOPE_DIR}/backend/.env" ]; then
        cp "${ENVELOPE_DIR}/backend/.env" "${BASE_DIR}/backend.env.bak" 2>/dev/null || true
    fi

    OLD_ENV_SHA=$(git rev-parse HEAD 2>/dev/null || echo "")
    echo -e "    [*] Fetching latest code from GitHub..."
    git fetch origin "${UPDATE_BRANCH}" 2>/dev/null || git fetch --all 2>/dev/null || true
    git stash 2>/dev/null || true
    git reset --hard "origin/${UPDATE_BRANCH}" 2>/dev/null || git pull --rebase origin "${UPDATE_BRANCH}" 2>/dev/null || true
    NEW_ENV_SHA=$(git rev-parse HEAD 2>/dev/null || echo "")

    if [ "${OLD_ENV_SHA}" != "${NEW_ENV_SHA}" ]; then
        ENVELOPE_CHANGED=1
    fi

    if [ -f "${BASE_DIR}/backend.env.bak" ] && [ ! -f "${ENVELOPE_DIR}/backend/.env" ]; then
        cp "${BASE_DIR}/backend.env.bak" "${ENVELOPE_DIR}/backend/.env" 2>/dev/null || true
    fi

    PYTHON_BIN=$(resolve_python_bin "${ENVELOPE_DIR}")
    REQS_FILE="${ENVELOPE_DIR}/backend/requirements.txt"
    REQS_HASH_FILE="${BASE_DIR}/pids/env_reqs.sha256"
    if [ -f "${REQS_FILE}" ]; then
        NEW_REQS_HASH=$(sha256sum "${REQS_FILE}" 2>/dev/null | awk '{print $1}')
        OLD_REQS_HASH=$(cat "${REQS_HASH_FILE}" 2>/dev/null || echo "")
        if [ "${FORCE_DEPS}" -eq 1 ] || [ "${SERVER_SKIP_UNCHANGED_DEPS}" -eq 0 ] || [ "${NEW_REQS_HASH}" != "${OLD_REQS_HASH}" ]; then
            echo -e "    [*] Updating Python backend packages (requirements changed)..."
            "${PYTHON_BIN}" -m pip install --extra-index-url https://termux-user-repository.github.io/pypi/ -r "${REQS_FILE}" pypdf --progress-bar on 2>&1 || true
            echo "${NEW_REQS_HASH}" > "${REQS_HASH_FILE}"
            echo -e "${GREEN}    [✓] Python backend packages updated.${NC}"
        else
            echo -e "${GREEN}    [✓] requirements.txt unchanged — skipped slow pip install.${NC}"
        fi
    fi

    echo -e "${GREEN}    [✓] Envelope Manager at $(git rev-parse --short HEAD 2>/dev/null || echo 'latest').${NC}"
else
    echo -e "${YELLOW}    [!] Warning: Envelope repository directory not found. Skipping.${NC}"
fi

# 2. Update Shreeji Order Book (Next.js)
echo -e "\n${BLUE}[2/2] Checking Shreeji Order Book (Next.js)...${NC}"
ORDERBOOK_DIR=$(resolve_orderbook_dir)

if [ -n "${ORDERBOOK_DIR}" ] && [ -d "${ORDERBOOK_DIR}/.git" ]; then
    echo -e "    [*] Found Order Book repository at: ${ORDERBOOK_DIR}"
    cd "${ORDERBOOK_DIR}" || exit 1

    if [ -f "${ORDERBOOK_DIR}/.env.local" ]; then
        cp "${ORDERBOOK_DIR}/.env.local" "${BASE_DIR}/orderbook.env.bak" 2>/dev/null || true
    fi

    OLD_OB_SHA=$(git rev-parse HEAD 2>/dev/null || echo "")
    echo -e "    [*] Fetching latest code from GitHub..."
    git fetch origin "${UPDATE_BRANCH}" 2>/dev/null || git fetch --all 2>/dev/null || true
    REMOTE_OB_SHA=$(git rev-parse "origin/${UPDATE_BRANCH}" 2>/dev/null || echo "${OLD_OB_SHA}")

    if [ "${OLD_OB_SHA}" != "${REMOTE_OB_SHA}" ]; then
        ORDERBOOK_CHANGED=1
        git stash 2>/dev/null || true
        git reset --hard "origin/${UPDATE_BRANCH}" 2>/dev/null || git pull --rebase origin "${UPDATE_BRANCH}" 2>/dev/null || true

        if [ -f "${BASE_DIR}/orderbook.env.bak" ]; then
            cp "${BASE_DIR}/orderbook.env.bak" "${ORDERBOOK_DIR}/.env.local" 2>/dev/null || true
        fi

        LOCK_HASH_FILE="${BASE_DIR}/pids/ob_lock.sha256"
        NEW_LOCK_HASH=$(sha256sum "${ORDERBOOK_DIR}/package-lock.json" 2>/dev/null | awk '{print $1}')
        OLD_LOCK_HASH=$(cat "${LOCK_HASH_FILE}" 2>/dev/null || echo "")
        if [ "${FORCE_DEPS}" -eq 1 ] || [ "${SERVER_SKIP_UNCHANGED_DEPS}" -eq 0 ] || [ "${NEW_LOCK_HASH}" != "${OLD_LOCK_HASH}" ]; then
            echo -e "    [*] Updating node modules..."
            npm install --no-audit --prefer-offline || npm install --no-audit || true
            npm install --no-audit --no-save @next/swc-wasm-nodejs@15.2.1 2>/dev/null || true
            echo "${NEW_LOCK_HASH}" > "${LOCK_HASH_FILE}"
        else
            echo -e "${GREEN}    [✓] package-lock.json unchanged — skipped npm install.${NC}"
        fi
        npm run db:migrate || true

        if [ -f ".next/BUILD_ID" ]; then
            echo -e "    [*] Rebuilding Order Book production bundle..."
            NODE_OPTIONS="--max-old-space-size=2048" npm run build 2>/dev/null || rm -rf .next
        fi
        echo -e "${GREEN}    [✓] Order Book updated to $(git rev-parse --short HEAD 2>/dev/null || echo 'latest').${NC}"
    else
        echo -e "${GREEN}    [✓] Order Book already at latest commit (${OLD_OB_SHA:0:7}) — skipped rebuild.${NC}"
    fi
else
    echo -e "${YELLOW}    [!] Warning: Order Book repository directory not found. Skipping.${NC}"
fi

# 3. Synchronize control scripts to $BASE_DIR
if [ -n "${ENVELOPE_DIR}" ] && [ -d "${ENVELOPE_DIR}/scripts/termux" ]; then
    cp -f "${ENVELOPE_DIR}/scripts/termux/"*.sh "${BASE_DIR}/" 2>/dev/null || true
    chmod +x "${BASE_DIR}"/*.sh 2>/dev/null || true
fi

# 4. Restart web processes cleanly (preserving PostgreSQL & Cloudflare tunnels when zero-downtime enabled)
if [ "${FORCE_FULL_RESTART}" -eq 1 ] || [ "${SERVER_ZERO_DOWNTIME_UPDATE}" -eq 0 ]; then
    echo -e "\n${YELLOW}[*] Performing full service restart...${NC}"
    bash "${BASE_DIR}/stop-all.sh"
    sleep 2
    bash "${BASE_DIR}/start-all.sh"
else
    echo -e "\n${YELLOW}[*] Performing zero-downtime app-only restart (PostgreSQL & Tunnels stay online)...${NC}"
    checkpoint_databases "${ENVELOPE_DIR}" "${BASE_DIR}/logs/server_update.log"

    if [ -n "${ENVELOPE_DIR}" ]; then
        graceful_stop_service "${BASE_DIR}/pids/envelope.pid" "uvicorn.*main:app" "8080"
        launch_envelope_server "${ENVELOPE_DIR}" "${BASE_DIR}/logs/envelope.log"
        echo -e "${GREEN}    [✓] Envelope Manager restarted on port 8080.${NC}"
    fi

    if [ "${ORDERBOOK_CHANGED}" -eq 1 ] && [ -n "${ORDERBOOK_DIR}" ]; then
        pkill -15 -f "next-server" 2>/dev/null || true
        graceful_stop_service "${BASE_DIR}/pids/orderbook.pid" "next.*(dev|start)|node.*next" "3000"
        launch_orderbook_server "${ORDERBOOK_DIR}" "${BASE_DIR}/logs/orderbook.log"
        echo -e "${GREEN}    [✓] Order Book restarted on port 3000.${NC}"
    fi

    # Reload watchdog cleanly if its script changed
    if [ "${ENVELOPE_CHANGED}" -eq 1 ] && pgrep -f "watchdog.sh" >/dev/null 2>&1; then
        pkill -15 -f "watchdog.sh" 2>/dev/null || true
        sleep 1
        nohup bash "${BASE_DIR}/watchdog.sh" >/dev/null 2>&1 &
        echo $! > "${BASE_DIR}/pids/watchdog.pid"
        echo -e "${GREEN}    [✓] Watchdog reloaded with latest script.${NC}"
    fi
fi

echo -e "\n${GREEN}${BOLD}[✓] UPDATE COMPLETE! Services running on latest version.${NC}\n"
