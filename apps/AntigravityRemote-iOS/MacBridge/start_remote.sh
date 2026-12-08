#!/usr/bin/env bash
set -euo pipefail

TOKEN="${ANTIGRAVITY_BRIDGE_TOKEN:-ag_secret_$(openssl rand -hex 6)}"
PORT="${PORT:-8765}"

echo "=========================================="
echo " 启动 Antigravity Mac 远程桥接服务"
echo " 监听端口: ${PORT}"
echo " Bearer Token: ${TOKEN}"
echo "=========================================="
echo "外网蜂窝网络远程访问建议："
echo "  方式 1 (推荐): 安装 Tailscale，在 iOS 设置中填 http://<Mac的Tailscale_IP>:${PORT}"
echo "  方式 2: 运行 cloudflared tunnel --url http://localhost:${PORT} 获取临时 HTTPS 域名"
echo ""

python3 "$(dirname "$0")/antigravity_bridge.py" --host 0.0.0.0 --port "${PORT}" --token "${TOKEN}"
