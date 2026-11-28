#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare Unified Service Manager - Status Check (Termux)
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
if [ -f "${BASE_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${BASE_DIR}/common.sh"
elif [ -f "${SCRIPT_DIR}/common.sh" ]; then
    # shellcheck disable=SC1091
    source "${SCRIPT_DIR}/common.sh"
fi
load_server_config

if [ -t 1 ]; then clear; fi
echo -e "${CYAN}${BOLD}==============================================================================${NC}"
echo -e "${CYAN}${BOLD}     SHREEJI HEALTHCARE - LIVE MOBILE SERVER STATUS (TERMUX)                  ${NC}"
echo -e "${CYAN}${BOLD}==============================================================================${NC}"

# 1. PostgreSQL Status
echo -e "\n${BOLD}[1] PostgreSQL Database (Port 5432):${NC}"
if pg_isready -q 2>/dev/null; then
    echo -e "    Status:   ${GREEN}🟢 ONLINE / RUNNING${NC}"
    echo -e "    Database: shreeji_healthcare (localhost:5432)"
else
    echo -e "    Status:   ${RED}🔴 OFFLINE / STOPPED${NC}"
fi

# 2. Shreeji Order Book Status
echo -e "\n${BOLD}[2] Shreeji Order Book (Next.js - Port 3000):${NC}"
if is_port_alive 3000; then
    PID=$(cat "${BASE_DIR}/pids/orderbook.pid" 2>/dev/null || echo "Active")
    OB_RSS=$(get_pattern_rss_mb "next-server|node.*next")
    OB_CODE=$(curl -s -o /dev/null -w "%{http_code}" -m 3 http://127.0.0.1:3000/login 2>/dev/null || echo "000")
    if [ "${OB_CODE}" = "500" ]; then
        echo -e "    Status:   ${YELLOW}🟡 DEGRADED / HTTP 500${NC} (PID: ${PID}, RAM: ${OB_RSS} MB)"
    else
        echo -e "    Status:   ${GREEN}🟢 ONLINE / RUNNING${NC} (PID: ${PID}, HTTP ${OB_CODE}, RAM: ${OB_RSS} MB)"
    fi
    echo -e "    Local:    ${CYAN}http://localhost:3000${NC}"
else
    echo -e "    Status:   ${RED}🔴 OFFLINE / STOPPED${NC}"
fi

# 3. MARG Envelope Print Manager Status
echo -e "\n${BOLD}[3] MARG ERP Envelope Print Manager (FastAPI - Port 8080):${NC}"
if is_port_alive 8080; then
    PID=$(cat "${BASE_DIR}/pids/envelope.pid" 2>/dev/null || echo "Active")
    ENV_RSS=$(get_pattern_rss_mb "uvicorn.*main:app")
    echo -e "    Status:   ${GREEN}🟢 ONLINE / RUNNING${NC} (PID: ${PID}, RAM: ${ENV_RSS} MB)"
    echo -e "    Local:    ${CYAN}http://localhost:8080${NC}"
else
    echo -e "    Status:   ${RED}🔴 OFFLINE / STOPPED${NC}"
fi

# 4. Cloudflare Tunnel Status
echo -e "\n${BOLD}[4] Permanent Public Web Domains (Cloudflare Edge Network):${NC}"
if pgrep -f "cloudflared tunnel.*run" >/dev/null 2>&1; then
    echo -e "    • Mode:             ${GREEN}🟢 NAMED TUNNEL ACTIVE (Zero 429 limits)${NC}"
    echo -e "    • Order Book:       ${GREEN}${BOLD}https://shreeji-order.aryan76688.workers.dev${NC}"
    echo -e "    • Envelope Manager: ${GREEN}${BOLD}https://shreeji-envelope.aryan76688.workers.dev${NC}"
else
    ORDER_TUN_UP=0
    ENV_TUN_UP=0
    pgrep -f "cloudflared tunnel.*3000" >/dev/null 2>&1 && ORDER_TUN_UP=1
    pgrep -f "cloudflared tunnel.*8080" >/dev/null 2>&1 && ENV_TUN_UP=1

    if [ ${ORDER_TUN_UP} -eq 1 ]; then
        echo -e "    • Order Book:       ${GREEN}🟢 QUICK TUNNEL ONLINE${NC} -> ${GREEN}${BOLD}https://shreeji-order.aryan76688.workers.dev${NC}"
    else
        echo -e "    • Order Book:       ${RED}🔴 TUNNEL STOPPED${NC} -> https://shreeji-order.aryan76688.workers.dev"
    fi
    if [ ${ENV_TUN_UP} -eq 1 ]; then
        echo -e "    • Envelope Manager: ${GREEN}🟢 QUICK TUNNEL ONLINE${NC} -> ${GREEN}${BOLD}https://shreeji-envelope.aryan76688.workers.dev${NC}"
    else
        echo -e "    • Envelope Manager: ${RED}🔴 TUNNEL STOPPED${NC} -> https://shreeji-envelope.aryan76688.workers.dev"
    fi
fi

# 5. 24/7 Watchdog & Policy Summary
echo -e "\n${BOLD}[5] 24/7 Auto-Healer & Auto-Updater Watchdog:${NC}"
if pgrep -f "watchdog.sh" >/dev/null 2>&1; then
    PID=$(cat "${BASE_DIR}/pids/watchdog.pid" 2>/dev/null || pgrep -f "watchdog.sh" | head -n 1)
    echo -e "    Status:   ${GREEN}🟢 ACTIVE${NC} (PID: ${PID} | Branch: ${SERVER_UPDATE_BRANCH} | Check: ${SERVER_UPDATE_INTERVAL_MINUTES}m | Recycle: ${SERVER_RECYCLE_MODE})"
    echo -e "    Log:      ${CYAN}tail -f ~/shreeji/logs/watchdog.log${NC}"
else
    echo -e "    Status:   ${YELLOW}🟡 INACTIVE (Run 'start' to activate)${NC}"
fi

# 6. Local Wi-Fi IP
WIFI_IP=$(ip -4 addr show wlan0 2>/dev/null | grep -oP '(?<=inet\s)\d+(\.\d+){3}' | head -n 1)
if [ -z "${WIFI_IP}" ]; then
    WIFI_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
fi
if [ -n "${WIFI_IP}" ]; then
    echo -e "\n${BOLD}📡 Office Wi-Fi Access (for PC & other phones):${NC}"
    echo -e "    • Envelope Manager: ${YELLOW}http://${WIFI_IP}:8080${NC}"
    echo -e "    • Order Book:       ${YELLOW}http://${WIFI_IP}:3000${NC}"
fi

echo -e "\n${CYAN}${BOLD}==============================================================================${NC}\n"
