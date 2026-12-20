#!/usr/bin/env bash
# Keep a public TCP tunnel to the local Minecraft server alive and publish its address.
#
# Usage: tunnel.sh <local_port> <address_file>
#
# If PLAYIT_SECRET is set, the playit.gg agent is used (fixed address in the playit.gg
# dashboard). Otherwise a free Pinggy TCP tunnel is used; Pinggy closes a free session
# after 60 minutes, so this script opens a new one and publishes the new address.
set -u

PORT="${1:-25565}"
ADDR_FILE="${2:-tunnel-address.txt}"
BASE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="${RUNNER_TEMP:-/tmp}/tunnels"
mkdir -p "$LOG_DIR"
CHILD=""

cleanup() {
  if [ -n "$CHILD" ]; then kill "$CHILD" 2>/dev/null || true; fi
}
trap cleanup EXIT TERM INT

publish() {
  local addr="$1"
  printf '%s\n' "$addr" > "$ADDR_FILE"
  echo "ADDRESS=${addr}"
  if [ -n "${GH_TOKEN:-}" ] && [ -n "${GITHUB_REPOSITORY:-}" ] && [ -n "${GITHUB_SHA:-}" ]; then
    curl -s -o /dev/null -X POST \
      -H "Authorization: Bearer ${GH_TOKEN}" \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/repos/${GITHUB_REPOSITORY}/statuses/${GITHUB_SHA}" \
      -d "{\"state\":\"success\",\"context\":\"mc-server-address\",\"description\":\"${addr}\",\"target_url\":\"https://github.com/${GITHUB_REPOSITORY}/actions/runs/${GITHUB_RUN_ID}\"}" \
      || true
  fi
}

pinggy_loop() {
  local attempt=0
  while true; do
    attempt=$((attempt + 1))
    local log="$LOG_DIR/pinggy-${attempt}.log"
    echo "[tunnel $(date -u +%H:%M:%S)] starting Pinggy session ${attempt}"
    ssh -T \
      -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
      -o ServerAliveInterval=20 -o ServerAliveCountMax=3 \
      -o ConnectTimeout=15 -o LogLevel=ERROR \
      -p 443 -R0:127.0.0.1:${PORT} tcp@a.pinggy.io > "$log" 2>&1 < /dev/null &
    CHILD=$!

    local addr=""
    for _ in $(seq 1 40); do
      addr=$(grep -oE 'tcp://[A-Za-z0-9.-]+:[0-9]+' "$log" 2>/dev/null | head -n 1 | sed 's|tcp://||')
      [ -n "$addr" ] && break
      kill -0 "$CHILD" 2>/dev/null || break
      sleep 1
    done

    if [ -z "$addr" ]; then
      echo "[tunnel] Pinggy gave no address; retrying in 5s"
      tail -n 4 "$log" 2>/dev/null || true
      kill "$CHILD" 2>/dev/null || true
      wait "$CHILD" 2>/dev/null || true
      sleep 5
      continue
    fi

    # Check that the public address really reaches the Minecraft server.
    local ok=""
    for _ in 1 2 3 4 5; do
      if python3 "$BASE/scripts/mcping.py" "${addr%:*}" "${addr##*:}" 20 > "$LOG_DIR/ping-last.txt" 2>&1; then
        ok=1
        break
      fi
      sleep 4
    done
    if [ -z "$ok" ]; then
      echo "[tunnel] Public ping failed for ${addr}; retrying"
      cat "$LOG_DIR/ping-last.txt" 2>/dev/null || true
      kill "$CHILD" 2>/dev/null || true
      wait "$CHILD" 2>/dev/null || true
      sleep 5
      continue
    fi

    publish "$addr"
    # Keep this session until Pinggy closes it (free sessions last about 60 minutes).
    while kill -0 "$CHILD" 2>/dev/null; do sleep 15; done
    echo "[tunnel $(date -u +%H:%M:%S)] Pinggy session ${attempt} ended; reconnecting"
    wait "$CHILD" 2>/dev/null || true
    sleep 3
  done
}

playit_loop() {
  local bin="$LOG_DIR/playit"
  if [ ! -x "$bin" ]; then
    curl -fsSL --retry 3 -o "$bin" \
      "https://github.com/playit-cloud/playit-agent/releases/download/v2.1.1/playit-linux-amd64" || exit 1
    chmod +x "$bin"
  fi
  # The tunnel address is fixed, so publish it right away when it is known.
  local published=""
  if [ -n "${PLAYIT_ADDRESS:-}" ]; then
    publish "${PLAYIT_ADDRESS}"
    published=1
  else
    publish "playit.gg (open your playit.gg dashboard for the tunnel address)"
  fi
  while true; do
    echo "[tunnel $(date -u +%H:%M:%S)] starting playit.gg agent"
    rm -f "$LOG_DIR/playit.sock"
    "$bin" --secret="${PLAYIT_SECRET}" --platform-docker --socket-path="$LOG_DIR/playit.sock" \
      > "$LOG_DIR/playit.log" 2>&1 < /dev/null &
    CHILD=$!
    while kill -0 "$CHILD" 2>/dev/null; do
      if [ -z "$published" ]; then
        addr=$(grep -oE '[A-Za-z0-9.-]+\.(ply\.gg|joinmc\.link)(:[0-9]+)?' "$LOG_DIR/playit.log" 2>/dev/null | head -n 1)
        if [ -n "$addr" ]; then
          publish "$addr"
          published=1
        fi
      fi
      sleep 5
    done
    wait "$CHILD" 2>/dev/null || true
    echo "[tunnel $(date -u +%H:%M:%S)] playit.gg agent exited; restarting in 5s"
    sleep 5
  done
}

if [ -n "${PLAYIT_SECRET:-}" ]; then
  playit_loop
else
  pinggy_loop
fi
