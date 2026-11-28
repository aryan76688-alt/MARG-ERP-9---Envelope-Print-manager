#!/data/data/com.termux/files/usr/bin/bash
# ==============================================================================
# Shreeji Healthcare Unified Service Manager - Stop Script (Termux)
# ==============================================================================

GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BOLD='\033[1m'
NC='\033[0m'

PREFIX_DIR="${PREFIX:-/data/data/com.termux/files/usr}"
BASE_DIR="${HOME}/shreeji"
PG_DATA="${PREFIX_DIR}/var/lib/postgresql"

echo -e "${YELLOW}${BOLD}==============================================================================${NC}"
echo -e "${YELLOW}${BOLD}             STOPPING ALL SHREEJI HEALTHCARE SERVICES...                     ${NC}"
echo -e "${YELLOW}${BOLD}==============================================================================${NC}"

# 0. Stop Watchdog Daemon
echo -e "\n${BLUE}[1/5] Stopping 24/7 Watchdog Daemon...${NC}"
pkill -f "watchdog.sh" 2>/dev/null || true
rm -f "${BASE_DIR}/pids/watchdog.pid"
echo -e "${GREEN}    [✓] Watchdog daemon stopped.${NC}"

# 1. Stop Public Web Tunnels (Cloudflare)
echo -e "\n${BLUE}[2/5] Stopping Public Web Tunnels...${NC}"
pkill -f "cloudflared tunnel" 2>/dev/null || true
rm -f "${BASE_DIR}/pids/tunnel_*.pid"
rm -f "${BASE_DIR}/pids/tunnel.pid"
echo -e "${GREEN}    [✓] Public tunnels closed.${NC}"

# 2. Stop Envelope Manager (FastAPI - Port 8080)
echo -e "\n${BLUE}[2/4] Stopping MARG Envelope Print Manager (Port 8080)...${NC}"
if [ -f "${BASE_DIR}/pids/envelope.pid" ]; then
    PID=$(cat "${BASE_DIR}/pids/envelope.pid" 2>/dev/null)
    if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
        kill "$PID" 2>/dev/null
        sleep 1
    fi
    rm -f "${BASE_DIR}/pids/envelope.pid"
fi
pkill -f "uvicorn main:app.*8080" 2>/dev/null || true
echo -e "${GREEN}    [✓] Envelope Print Manager stopped.${NC}"

# 3. Stop Order Book (Next.js - Port 3000)
echo -e "\n${BLUE}[3/4] Stopping Shreeji Order Book (Port 3000)...${NC}"
if [ -f "${BASE_DIR}/pids/orderbook.pid" ]; then
    PID=$(cat "${BASE_DIR}/pids/orderbook.pid" 2>/dev/null)
    if [ -n "$PID" ] && kill -0 "$PID" 2>/dev/null; then
        kill "$PID" 2>/dev/null
        sleep 1
    fi
    rm -f "${BASE_DIR}/pids/orderbook.pid"
fi
pkill -9 -f "next-server" 2>/dev/null || true
pkill -9 -f "next.*(dev|start)" 2>/dev/null || true
pkill -9 -f "node.*next" 2>/dev/null || true
if command -v lsof >/dev/null 2>&1; then
    kill -9 $(lsof -t -i:3000 2>/dev/null) 2>/dev/null || true
fi
echo -e "${GREEN}    [✓] Order Book stopped.${NC}"

# 4. Stop PostgreSQL Database
echo -e "\n${BLUE}[4/4] Stopping PostgreSQL Database...${NC}"
if pg_isready -q 2>/dev/null; then
    pg_ctl -D "${PG_DATA}" stop -m fast >/dev/null 2>&1
    sleep 1
fi
echo -e "${GREEN}    [✓] PostgreSQL server stopped.${NC}"

# 5. Release Android Wake Lock
if command -v termux-wake-unlock >/dev/null 2>&1; then
    termux-wake-unlock
    echo -e "${GREEN}[*] Android Wake-Lock released.${NC}"
fi

echo -e "\n${GREEN}${BOLD}==============================================================================${NC}"
echo -e "${GREEN}${BOLD}             ALL SERVICES SUCCESSFULLY STOPPED                               ${NC}"
echo -e "${GREEN}${BOLD}==============================================================================${NC}\n"
