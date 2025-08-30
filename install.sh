#!/usr/bin/env bash
set -e

# === 用户参数（可通过环境变量覆盖） ===
WALLET="${WALLET:-YOUR_XMR_WALLET_ADDRESS}"   # 必填：换成你的钱包地址
WORKER="${WORKER:-$(hostname)}"              # 默认为当前主机名，可改成自定义名
POOL1="pool.supportxmr.com:443"
POOL2="pool.supportxmr.com:3333"

echo "=== XMRig Installer ==="
echo "Wallet : $WALLET"
echo "Worker : $WORKER"
echo "Pool1  : $POOL1"
echo "Pool2  : $POOL2"

# === 安装依赖 ===
apt update
apt install -y git build-essential cmake libuv1-dev libssl-dev libhwloc-dev curl

# === 下载源码并编译 ===
cd /root
if [ ! -d xmrig ]; then
    git clone https://github.com/xmrig/xmrig.git
fi
cd xmrig
mkdir -p build && cd build
cmake ..
make -j$(nproc)

# === 安装到 /opt/xmrig ===
mkdir -p /opt/xmrig
cp xmrig /opt/xmrig/xmrig
chmod +x /opt/xmrig/xmrig

# === 写配置文件 ===
cat >/opt/xmrig/config.json <<JSON
{
  "autosave": true,
  "background": false,
  "colors": true,
  "title": true,
  "randomx": { "mode": "auto", "1gb-pages": false, "numa": true },
  "cpu": { "enabled": true, "huge-pages": true, "max-threads-hint": 75, "asm": true, "yield": true },
  "donate-level": 1,
  "pools": [
    { "url": "$POOL1", "user": "$WALLET.$WORKER", "pass": "x", "keepalive": true, "tls": true },
    { "url": "$POOL2", "user": "$WALLET.$WORKER", "pass": "x", "keepalive": true, "tls": false }
  ]
}
JSON

# === 写 systemd 服务 ===
cat >/etc/systemd/system/xmrig.service <<UNIT
[Unit]
Description=XMRig Monero Miner
After=network-online.target
Wants=network-online.target

[Service]
User=root
Group=root
WorkingDirectory=/opt/xmrig
ExecStart=/opt/xmrig/xmrig -c /opt/xmrig/config.json
Restart=always
RestartSec=10
ProtectHome=false
Nice=10

[Install]
WantedBy=multi-user.target
UNIT

# === 启动并开机自启 ===
systemctl daemon-reload
systemctl enable --now xmrig

echo "✅ XMRig 已安装并在后台运行"
echo "👉 查看日志: journalctl -u xmrig -f"
