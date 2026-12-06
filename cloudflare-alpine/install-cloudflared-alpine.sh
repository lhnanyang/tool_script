
#!/bin/sh
#
# Alpine Linux Cloudflare Tunnel 一键安装
# 支持 x86_64 / aarch64
# OpenRC + HTTP/2 + Token File
#

set -eu

INSTALL_PATH="/usr/local/bin/cloudflared"
CONFIG_DIR="/etc/cloudflared"
TOKEN_FILE="${CONFIG_DIR}/token"
SERVICE_FILE="/etc/init.d/cloudflared"
LOG_FILE="/var/log/cloudflared.log"
ERR_FILE="/var/log/cloudflared.err"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

info() {
    printf "${GREEN}[INFO]${NC} %s\n" "$1"
}

warn() {
    printf "${YELLOW}[WARN]${NC} %s\n" "$1"
}

error() {
    printf "${RED}[ERROR]${NC} %s\n" "$1"
    exit 1
}

# 检查 root
[ "$(id -u)" = "0" ] || error "请使用 root 用户运行"

# 检查 Alpine
[ -f /etc/alpine-release ] || error "此脚本仅支持 Alpine Linux"

echo
echo "======================================"
echo "   Alpine Cloudflare Tunnel Installer"
echo "======================================"
echo

# 检查 CPU 架构
ARCH="$(uname -m)"

case "$ARCH" in
    x86_64)
        DOWNLOAD_ARCH="amd64"
        ;;
    aarch64)
        DOWNLOAD_ARCH="arm64"
        ;;
    *)
        error "暂不支持架构: $ARCH"
        ;;
esac

info "系统架构: $ARCH"

# 输入 Token
printf "请输入 Cloudflare Tunnel Token: "

if [ ! -t 0 ]; then
    error "请在交互式终端运行此脚本"
fi

if [ -t 1 ]; then
    stty -echo
    trap 'stty echo 2>/dev/null || true' EXIT HUP INT TERM
fi

IFS= read -r TOKEN

if [ -t 1 ]; then
    stty echo
    trap - EXIT HUP INT TERM
fi

echo

[ -n "$TOKEN" ] || error "Token 不能为空"

case "$TOKEN" in
    *[!A-Za-z0-9_-]*)
        error "Token 格式包含异常字符，请重新检查"
        ;;
esac

info "Token 已接收"

# 安装依赖
info "安装必要依赖..."

apk add --no-cache ca-certificates wget >/dev/null

# 创建目录
mkdir -p "$CONFIG_DIR"

chmod 700 "$CONFIG_DIR"

# 备份旧配置
BACKUP_DIR="/root/cloudflared-backup-$(date +%Y%m%d-%H%M%S)"

if [ -f "$INSTALL_PATH" ] || [ -f "$TOKEN_FILE" ] || [ -f "$SERVICE_FILE" ]; then
    mkdir -p "$BACKUP_DIR"

    [ ! -f "$INSTALL_PATH" ] || cp -p "$INSTALL_PATH" "$BACKUP_DIR/"
    [ ! -f "$TOKEN_FILE" ] || cp -p "$TOKEN_FILE" "$BACKUP_DIR/"
    [ ! -f "$SERVICE_FILE" ] || cp -p "$SERVICE_FILE" "$BACKUP_DIR/"

    info "旧配置已备份: $BACKUP_DIR"
fi

# 下载最新版
DOWNLOAD_URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${DOWNLOAD_ARCH}"

info "正在下载 Cloudflare 最新稳定版..."

wget -q --show-progress -O /tmp/cloudflared.new "$DOWNLOAD_URL" ||
    error "cloudflared 下载失败"

[ -s /tmp/cloudflared.new ] || error "下载文件为空"

chmod +x /tmp/cloudflared.new

# 验证程序
/tmp/cloudflared.new --version ||
    error "cloudflared 程序验证失败"

# 安装程序
install -m 755 /tmp/cloudflared.new "$INSTALL_PATH"

rm -f /tmp/cloudflared.new

info "cloudflared 安装完成"

# 写入 Token
umask 077
printf '%s\n' "$TOKEN" > "$TOKEN_FILE"
chmod 600 "$TOKEN_FILE"

unset TOKEN

info "Token 已安全保存"

# 创建 OpenRC 服务
cat > "$SERVICE_FILE" <<'EOF'
#!/sbin/openrc-run

description="Cloudflare Tunnel client"

: "${cloudflared_user:=root}"

command="/usr/local/bin/cloudflared"

command_args="tunnel --protocol http2 run --token-file /etc/cloudflared/token"

command_user="${cloudflared_user}"

pidfile="/run/${RC_SVCNAME}.pid"

output_log="/var/log/cloudflared.log"
error_log="/var/log/cloudflared.err"

supervisor="supervise-daemon"
respawn_delay=5
respawn_max=0

depend() {
    need net
    use dns logger
    after net firewall
}
EOF

chmod 755 "$SERVICE_FILE"

# 创建日志文件
touch "$LOG_FILE" "$ERR_FILE"
chmod 640 "$LOG_FILE" "$ERR_FILE"

# 注册开机启动
rc-update add cloudflared default

# 停止旧服务
rc-service cloudflared stop >/dev/null 2>&1 || true

# 启动服务
info "正在启动 Cloudflare Tunnel..."

if rc-service cloudflared start; then
    info "Cloudflare Tunnel 启动命令已执行"
else
    warn "服务启动失败，请检查日志"
fi

echo
echo "======================================"
echo "          安装结果"
echo "======================================"

cloudflared --version

echo
rc-service cloudflared status || true

echo
echo "日志文件:"
echo "  $LOG_FILE"
echo "  $ERR_FILE"

echo
echo "常用命令:"
echo "  rc-service cloudflared start"
echo "  rc-service cloudflared stop"
echo "  rc-service cloudflared restart"
echo "  rc-service cloudflared status"
echo "  tail -f $LOG_FILE"

echo
echo "HTTP/2: 已固定启用"
echo "开机启动: 已配置"
echo
