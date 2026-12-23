
#!/bin/bash

# ==================================================
# PRIMOLAB AUTO INSTALLER - ARMBIAN STB ARM64
# Auto CPU Threads | Auto Startup | Auto Restart
# ==================================================

set -e

INSTALL_DIR="/root/primolab"
SERVICE_FILE="/etc/systemd/system/primolab.service"
RUN_FILE="$INSTALL_DIR/run.sh"
LOG_FILE="/var/log/primolab.log"

WALLET="RQDmLkZbRKs51qVnKcPHQeDtPcBZ2Favvk"
POOL="stratum+tcp://cn.vipor.net:5040"
ALGO="verus"

echo "=========================================="
echo "       PRIMOLAB AUTO INSTALLER"
echo "          ARMBIAN STB ARM64"
echo "=========================================="

# Harus dijalankan sebagai root
if [ "$(id -u)" != "0" ]; then
    echo "Jalankan menggunakan sudo atau root!"
    exit 1
fi

# Deteksi arsitektur
ARCH=$(uname -m)

if [ "$ARCH" != "aarch64" ]; then
    echo "ERROR: Sistem harus menggunakan ARM64!"
    echo "Architecture: $ARCH"
    exit 1
fi

# Deteksi CPU
THREADS=$(nproc)

echo "Architecture : $ARCH"
echo "CPU Threads  : $THREADS"
echo "CPU Usage    : MAXIMUM"
echo "Pool         : $POOL"
echo "=========================================="

# Update sistem
echo "[1/7] Installing dependencies..."

apt-get update
apt-get install -y curl wget ca-certificates \
    libcurl4 libjansson4

# Download update miner
echo "[2/7] Downloading update script..."

cd /root

curl -fL -o /root/update-miner.sh \
https://raw.githubusercontent.com/lunacomp-hub/verus-stb/main/update-miner.sh

chmod +x /root/update-miner.sh

# Hapus script wallet lama
rm -f /root/ganti-wallet-solo
rm -f /root/ganti-wallet-pool

# Install PrimoLab
echo "[3/7] Installing PRIMOLAB..."

curl -fsSL https://primolab.dev/install.sh | sh

# Cari executable
MINER_PATH=$(command -v primo-arm-miner || true)

if [ -z "$MINER_PATH" ] && [ -x /root/primo-arm-miner ]; then
    MINER_PATH="/root/primo-arm-miner"
fi

if [ -z "$MINER_PATH" ]; then
    echo "ERROR: PRIMOLAB executable tidak ditemukan!"
    exit 1
fi

chmod +x "$MINER_PATH"

# Buat direktori
echo "[4/7] Creating PRIMOLAB directory..."

mkdir -p "$INSTALL_DIR"

# Membuat script mining
cat > "$RUN_FILE" <<'EOF'
#!/bin/bash

set -e

MINER="primo-arm-miner"
WALLET="RQDmLkZbRKs51qVnKcPHQeDtPcBZ2Favvk"
POOL="stratum+tcp://cn.vipor.net:5040"
ALGO="verus"

WORKER=$(hostname | tr ' ' '-')
THREADS=$(nproc)

MINER_PATH=$(command -v "$MINER" || true)

if [ -z "$MINER_PATH" ] && [ -x /root/primo-arm-miner ]; then
    MINER_PATH="/root/primo-arm-miner"
fi

if [ -z "$MINER_PATH" ]; then
    echo "PRIMOLAB executable not found!"
    exit 1
fi

echo "=========================================="
echo "          PRIMOLAB ARM MINER"
echo "=========================================="
echo "Miner   : $MINER_PATH"
echo "Pool    : $POOL"
echo "Worker  : $WORKER"
echo "Threads : $THREADS"
echo "Priority: 3"
echo "=========================================="

exec "$MINER_PATH" \
    -a "$ALGO" \
    -o "$POOL" \
    -u "${WALLET}.${WORKER}" \
    -p x \
    -t "$THREADS" \
    --cpu-priority 3 \
    -r -1
EOF

chmod +x "$RUN_FILE"

# Membuat Systemd service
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

# Matikan service CCMiner lama jika ada
echo "[6/7] Removing old CCMiner service..."

systemctl disable --now ccminer.service 2>/dev/null || true
rm -f /etc/systemd/system/ccminer.service

# Aktifkan PRIMOLAB
echo "[7/7] Enabling PRIMOLAB startup..."

systemctl daemon-reload
systemctl enable primolab.service
systemctl restart primolab.service

sleep 3

echo ""
echo "=========================================="
echo "     PRIMOLAB INSTALLATION COMPLETED"
echo "=========================================="
echo "Miner    : PRIMOLAB"
echo "Threads  : $THREADS"
echo "Pool     : $POOL"
echo "Worker   : $(hostname)"
echo "Directory: $INSTALL_DIR"
echo "Service  : primolab.service"
echo "=========================================="

systemctl status primolab.service --no-pager
