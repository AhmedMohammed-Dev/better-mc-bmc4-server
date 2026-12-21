#!/usr/bin/env bash
# Set up the Better MC [FORGE] BMC4 (Minecraft 1.20.1, Forge 47.3.7, pack v31.5) server on a
# fresh Oracle Cloud Always Free Ubuntu 22.04/24.04 VM.
#
# Run as root on the VM:   sudo bash setup.sh
# Optional env: MEMORY (default 8G), SERVER_PORT (25565), MAX_PLAYERS (10),
#               ONLINE_MODE (true), MOTD, SKIP_START=1 (do not start the service).
set -euo pipefail

PACK_URL="https://www.curseforge.com/api/v1/mods/876781/files/5694119/download"
MC_USER="mc"
MC_HOME="/opt/minecraft"
MC_DIR="$MC_HOME/server"
MEMORY="${MEMORY:-8G}"
SERVER_PORT="${SERVER_PORT:-25565}"
MAX_PLAYERS="${MAX_PLAYERS:-10}"
ONLINE_MODE="${ONLINE_MODE:-true}"
MOTD="${MOTD:-Better MC [FORGE] BMC4}"
JVM_OPTS="-XX:+UnlockExperimentalVMOptions -XX:+UseG1GC -XX:MaxGCPauseMillis=200 -XX:G1NewSizePercent=20 -XX:G1ReservePercent=20 -XX:G1HeapRegionSize=32M"

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo bash setup.sh"
  exit 1
fi

echo "== 1/7 Install packages =="
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y curl unzip tar ca-certificates python3 cron iptables openjdk-17-jre-headless

echo "== 2/7 Create user, folders and swap =="
id "$MC_USER" >/dev/null 2>&1 || useradd -r -m -d "$MC_HOME" -s /bin/bash "$MC_USER"
mkdir -p "$MC_DIR" "$MC_HOME/backups"
if [ ! -f /swapfile ] && [ "$(free -m | awk '/^Swap:/ {print $2}')" -lt 1024 ]; then
  fallocate -l 2G /swapfile || dd if=/dev/zero of=/swapfile bs=1M count=2048
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null
  swapon /swapfile
  grep -q '^/swapfile ' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

echo "== 3/7 Download server pack (Better MC BMC4 v31.5) =="
if [ ! -f "$MC_DIR/run.sh" ] && [ ! -f "$MC_DIR/start.sh" ] && [ ! -f "$MC_DIR/startserver.sh" ]; then
  curl -fL --retry 5 --retry-delay 5 --retry-all-errors \
    -A "Mozilla/5.0 (X11; Linux x86_64)" \
    -o /tmp/server-pack.zip "$PACK_URL"
  unzip -q -o /tmp/server-pack.zip -d "$MC_DIR"
  rm -f /tmp/server-pack.zip
fi
ls -la "$MC_DIR" | head -n 25

echo "== 4/7 Configure the server =="
cd "$MC_DIR"
echo "eula=true" > eula.txt
touch server.properties
set_prop() { # key value
  if grep -qE "^$1=" server.properties; then
    sed -i -E "s|^$1=.*|$1=$2|" server.properties
  else
    echo "$1=$2" >> server.properties
  fi
}
set_prop server-port "$SERVER_PORT"
set_prop max-players "$MAX_PLAYERS"
set_prop online-mode "$ONLINE_MODE"
set_prop motd "$MOTD"
# v31.5 starts with start.sh, which reads memory and Java settings from variables.txt.
if [ -f variables.txt ]; then
  sed -i -E \
    -e "s|^JAVA_ARGS=.*|JAVA_ARGS=\"-Xmx${MEMORY} -Xms${MEMORY} ${JVM_OPTS}\"|" \
    -e "s/^SKIP_JAVA_CHECK=.*/SKIP_JAVA_CHECK=true/" \
    variables.txt || true
  grep -E '^(JAVA_ARGS|JAVA|SKIP_JAVA_CHECK|WAIT_FOR_USER_INPUT)=' variables.txt || true
fi
if [ -f user_jvm_args.txt ]; then
  sed -i -E \
    -e "s/^-Xmx[0-9]+[GgMm]?/-Xmx${MEMORY}/g" \
    -e "s/^-Xms[0-9]+[GgMm]?/-Xms${MEMORY}/g" \
    user_jvm_args.txt
  grep -q -- '-XX:+UseG1GC' user_jvm_args.txt || printf '%s\n' "-Xms${MEMORY} -Xmx${MEMORY} ${JVM_OPTS}" >> user_jvm_args.txt
else
  printf '%s\n' "-Xms${MEMORY} -Xmx${MEMORY} ${JVM_OPTS}" >> user_jvm_args.txt
fi
echo "--- user_jvm_args.txt ---"
tail -n 5 user_jvm_args.txt
echo "--- server.properties (selected) ---"
grep -E '^(server-port|max-players|online-mode|motd|level-name)=' server.properties || true
SCRIPT=""
for f in startserver.sh start.sh run.sh; do
  if [ -f "$f" ]; then SCRIPT="$f"; break; fi
done
if [ -z "$SCRIPT" ]; then
  echo "No start script found in the server pack"
  exit 1
fi
echo "Start script: $SCRIPT"
chown -R "$MC_USER":"$MC_USER" "$MC_HOME"

echo "== 5/7 systemd service =="
cat > /etc/systemd/system/minecraft.service <<EOF
[Unit]
Description=Better MC [FORGE] BMC4 Minecraft server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$MC_USER
WorkingDirectory=$MC_DIR
ExecStart=/bin/bash $MC_DIR/$SCRIPT nogui
Restart=always
RestartSec=20
SuccessExitStatus=0 143
TimeoutStopSec=180
KillMode=control-group
StandardInput=null

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable minecraft.service
if [ "${SKIP_START:-0}" != "1" ]; then
  systemctl restart minecraft.service
fi

echo "== 6/7 Daily world backups (keep 7) =="
cat > "$MC_HOME/backup.sh" <<'EOF'
#!/usr/bin/env bash
MC_DIR="/opt/minecraft/server"
BACKUP_DIR="/opt/minecraft/backups"
mkdir -p "$BACKUP_DIR"
cd "$MC_DIR" || exit 0
ITEMS=$(ls -d world world_* 2>/dev/null || true)
[ -z "$ITEMS" ] && exit 0
tar -czf "$BACKUP_DIR/world-$(date -u +%Y%m%d-%H%M%S).tar.gz" $ITEMS
ls -1t "$BACKUP_DIR"/world-*.tar.gz | tail -n +8 | xargs -r rm -f
EOF
chmod +x "$MC_HOME/backup.sh"
echo "15 4 * * * root $MC_HOME/backup.sh >/dev/null 2>&1" > /etc/cron.d/minecraft-backup
chmod 644 /etc/cron.d/minecraft-backup
systemctl enable cron >/dev/null 2>&1 || systemctl enable crond >/dev/null 2>&1 || true

echo "== 7/7 Open TCP port ${SERVER_PORT} in the VM firewall =="
if command -v iptables >/dev/null 2>&1; then
  iptables -C INPUT -p tcp --dport "$SERVER_PORT" -j ACCEPT 2>/dev/null || iptables -I INPUT 1 -p tcp --dport "$SERVER_PORT" -j ACCEPT || true
  if command -v ip6tables >/dev/null 2>&1; then
    ip6tables -C INPUT -p tcp --dport "$SERVER_PORT" -j ACCEPT 2>/dev/null || ip6tables -I INPUT 1 -p tcp --dport "$SERVER_PORT" -j ACCEPT || true
  fi
  if [ -d /etc/iptables ]; then
    iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
    [ -f /etc/iptables/rules.v6 ] && ip6tables-save > /etc/iptables/rules.v6 2>/dev/null || true
  fi
  if command -v netfilter-persistent >/dev/null 2>&1; then netfilter-persistent save >/dev/null 2>&1 || true; fi
fi
if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
  firewall-cmd --permanent --add-port="${SERVER_PORT}/tcp" || true
  firewall-cmd --reload || true
fi

echo
echo "Done. Server files: $MC_DIR"
echo "Service status:      systemctl status minecraft"
echo "Live log:            journalctl -u minecraft -f"
echo "First start installs Forge 47.3.7. It can take 5-15 minutes."
cat <<EOF

NEXT STEP IN THE ORACLE CONSOLE (required, one time):
  Networking -> VCNs -> your VCN -> Security Lists -> Default Security List
  -> Add Ingress Rule:
       Source CIDR: 0.0.0.0/0
       IP Protocol: TCP
       Destination Port Range: ${SERVER_PORT}
EOF
