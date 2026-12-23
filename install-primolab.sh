
#!/bin/bash

# ==================================================
# PRIMOLAB AUTO INSTALLER - ARMBIAN STB ARM64
# Auto CPU Threads | Auto Startup | Live Mining
# ==================================================

set -e

INSTALL_DIR="/root/primolab"
SERVICE_FILE="/etc/systemd/system/primolab.service"
RUN_FILE="$INSTALL_DIR/run.sh"
LOG_FILE="/var/log/primolab.log"

WALLET="RQDmLkZbRKs51qVnKcPHQeDtPcBZ2Favvk"
POOL="stratum+tcp://sg.vipor.net:5040"
ALGO="verus"

clear

echo "=========================================="
echo "       PRIMOLAB AUTO INSTALLER"
echo "          ARMBIAN STB ARM64"
echo "=========================================="

# Root check
if [ "$(id -u)" != "0" ]; then
    echo "ERROR: Jalankan sebagai root!"
    exit 1
fi

# Architecture check
ARCH=$(uname -m)

if [ "$ARCH" != "aarch64" ]; then
    echo "ERROR: Sistem harus ARM64!"
    exit 1
fi

# CPU detection
THREADS=$(nproc)
WORKER=$(hostname | tr ' ' '-')

echo "Architecture : $ARCH"
echo "CPU Threads  : $THREADS"
echo "Worker       : $WORKER"
echo "Pool         : $POOL"
echo "=========================================="

# 1. Install dependencies
echo ""
echo "[1/7] Installing dependencies..."

apt-get update
apt-get install -y curl wget ca-certificates \
    libcurl4 libjansson4

# 2. Install PRIMOLAB
echo ""
echo "[2/7] Installing PRIMOLAB..."

curl -fsSL https://primolab.dev/install.sh | sh

# Detect miner
MINER_PATH=$(command -v primo-arm-miner || true)

if [ -z "$MINER_PATH" ] && [ -x /root/primo-arm-miner ]; then
    MINER_PATH="/root/primo-arm-miner"
fi

if [ -z "$MINER_PATH" ]; then
    echo "ERROR: PRIMOLAB executable not found!"
    exit 1
fi

chmod +x "$MINER_PATH"

# 3. Create directory
echo ""
echo "[3/7] Creating PRIMOLAB directory..."

mkdir -p "$INSTALL_DIR"

# 4. Create mining script
echo ""
echo "[4/7] Creating mining configuration..."

cat > "$RUN_FILE" <<EOF
#!/bin/bash

MINER_PATH="$MINER_PATH"
WALLET="$WALLET"
POOL="$POOL"
ALGO="$ALGO"

WORKER=\$(hostname | tr ' ' '-')
THREADS=\$(nproc)

echo "=========================================="
echo "          PRIMOLAB ARM MINER"
echo "=========================================="
echo "Miner   : \$MINER_PATH"
echo "Pool    : \$POOL"
echo "Worker  : \$WORKER"
echo "Threads : \$THREADS"
echo "Priority: 3"
echo "=========================================="

exec "\$MINER_PATH" \\
    -a "\$ALGO" \\
    -o "\$POOL" \\
    -u "\${WALLET}.\${WORKER}" \\
    -p x \\
    -t "\$THREADS" \\
    --cpu-priority 3 \\
    -r -1
EOF

chmod +x "$RUN_FILE"

# 5. Create Systemd service
echo ""
echo "[5/7] Creating startup service..."

cat > "$SERVICE_FILE" <<EOF
[Unit]
Description=PRIMOLAB ARM CPU Miner
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=$INSTALL_DIR
ExecStart=$RUN_FILE
Restart=always
RestartSec=10
Nice=0
LimitNOFILE=65535
StandardOutput=append:$LOG_FILE
StandardError=append:$LOG_FILE

[Install]
WantedBy=multi-user.target
EOF

# 6. Remove old CCMiner startup
echo ""
echo "[6/7] Removing old CCMiner startup..."

systemctl disable --now ccminer.service 2>/dev/null || true
rm -f /etc/systemd/system/ccminer.service
rm -f /lib/systemd/system/ccminer.service

# 7. Enable and start PRIMOLAB
echo ""
echo "[7/7] Enabling PRIMOLAB startup..."

systemctl daemon-reload
systemctl enable primolab.service

# Start miner
systemctl restart primolab.service

# Wait for miner startup
sleep 5

# Installation summary
clear

echo "=========================================="
echo "     PRIMOLAB INSTALLATION COMPLETED"
echo "=========================================="
echo "Miner    : PRIMOLAB"
echo "Threads  : $THREADS"
echo "Pool     : $POOL"
echo "Worker   : $WORKER"
echo "Directory: $INSTALL_DIR"
echo "Startup  : ENABLED"
echo "=========================================="

echo ""
echo "PRIMOLAB SERVICE STATUS:"
systemctl is-enabled primolab.service
systemctl is-active primolab.service

echo ""
echo "=========================================="
echo "       LIVE MINING PROCESS"
echo "=========================================="
echo "Menampilkan proses mining PRIMOLAB..."
echo "Tekan CTRL+C untuk keluar dari monitor."
echo "Miner tetap berjalan di background."
echo ""

# Live mining log
journalctl -u primolab.service -f -o cat
