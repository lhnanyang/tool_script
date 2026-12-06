
#!/bin/sh
#
# Cloudflare Tunnel Universal Installer
#
# Supported:
#   Alpine Linux  : OpenRC
#   Debian        : systemd
#   Ubuntu        : systemd
#   OpenWrt       : procd
#   iStoreOS      : procd
#
# Architectures:
#   x86_64 / amd64
#   aarch64 / arm64
#   armv7l / arm
#
# Features:
#   Interactive Token / -token TOKEN
#   HTTP/2
#   Token File
#   Auto startup
#   Auto restart
#   Backup existing installation
#
# Usage:
#   sh install-cloudflared.sh
#   sh install-cloudflared.sh -token 'TOKEN'
#   sh install-cloudflared.sh -h
#

set -eu

# ======================================
# Basic configuration
# ======================================

SERVICE_NAME="cloudflared"
CONFIG_DIR="/etc/cloudflared"
TOKEN_FILE="${CONFIG_DIR}/token"

LOG_FILE="/var/log/cloudflared.log"
ERR_FILE="/var/log/cloudflared.err"

INSTALL_PATH=""
SERVICE_FILE=""

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

TMP_FILE="/tmp/cloudflared.$$"

info() {
    printf "${GREEN}[INFO]${NC} %s\n" "$1"
}

warn() {
    printf "${YELLOW}[WARN]${NC} %s\n" "$1"
}

error() {
    printf "${RED}[ERROR]${NC} %s\n" "$1" >&2
    exit 1
}

cleanup() {
    stty echo 2>/dev/null || true
    rm -f "$TMP_FILE"
}

trap cleanup EXIT HUP INT TERM

usage() {
    cat <<EOF

Cloudflare Tunnel Universal Installer

Usage:
  sh $0
  sh $0 -token 'TOKEN'
  sh $0 -h

Options:
  -token TOKEN     Cloudflare Tunnel Token
  -h, --help       Show this help

Supported:
  Alpine / Debian / Ubuntu / OpenWrt / iStoreOS

EOF
    exit 0
}

# ======================================
# Parse arguments
# ======================================

TOKEN=""

while [ "$#" -gt 0 ]; do
    case "$1" in
        -token|--token)
            [ "$#" -ge 2 ] || error "请在 -token 后提供 Token"
            [ -n "$2" ] || error "Token 不能为空"
            TOKEN="$2"
            shift 2
            ;;
        -h|--help)
            usage
            ;;
        *)
            error "未知参数: $1"
            ;;
    esac
done

# ======================================
# Root check
# ======================================

[ "$(id -u)" = "0" ] || error "请使用 root 用户运行"

# ======================================
# Detect operating system
# ======================================

OS=""
INIT=""

if [ -f /etc/openwrt_release ] || [ -f /rom/etc/openwrt_release ]; then

    OS="openwrt"
    INIT="procd"

elif [ -f /etc/alpine-release ]; then

    OS="alpine"
    INIT="openrc"

elif [ -f /etc/os-release ]; then

    . /etc/os-release

    case "${ID:-}" in
        ubuntu)
            OS="ubuntu"
            INIT="systemd"
            ;;
        debian)
            OS="debian"
            INIT="systemd"
            ;;
        *)
            error "不支持的系统: ${ID:-unknown}"
            ;;
    esac

else
    error "无法识别操作系统"
fi

# ======================================
# Detect service manager
# ======================================

case "$INIT" in
    openrc)
        command -v rc-service >/dev/null 2>&1 ||
            error "未找到 OpenRC"
        INSTALL_PATH="/usr/local/bin/cloudflared"
        SERVICE_FILE="/etc/init.d/cloudflared"
        ;;
    systemd)
        command -v systemctl >/dev/null 2>&1 ||
            error "未找到 systemd"
        INSTALL_PATH="/usr/local/bin/cloudflared"
        SERVICE_FILE="/etc/systemd/system/cloudflared.service"
        ;;
    procd)
        [ -d /etc/rc.common ] || [ -f /etc/rc.common ] ||
            error "未找到 OpenWrt rc.common"
        INSTALL_PATH="/usr/bin/cloudflared"
        SERVICE_FILE="/etc/init.d/cloudflared"
        ;;
esac

echo
echo "=========================================="
echo "    Cloudflare Tunnel Universal Installer"
echo "=========================================="
echo

info "操作系统: $OS"
info "服务管理: $INIT"

# ======================================
# Detect CPU architecture
# ======================================

ARCH="$(uname -m)"

case "$ARCH" in
    x86_64|amd64)
        DOWNLOAD_ARCH="amd64"
        ;;
    aarch64|arm64)
        DOWNLOAD_ARCH="arm64"
        ;;
    armv7l|armv7|armhf)
        DOWNLOAD_ARCH="arm"
        ;;
    *)
        error "暂不支持 CPU 架构: $ARCH"
        ;;
esac

info "CPU 架构: $ARCH"
info "下载架构: $DOWNLOAD_ARCH"

# ======================================
# Get Token
# ======================================

if [ -z "$TOKEN" ]; then

    [ -t 0 ] || error "非交互环境，请使用 -token 参数"

    printf "请输入 Cloudflare Tunnel Token: "

    stty -echo
    IFS= read -r TOKEN || true
    stty echo
    echo

fi

[ -n "$TOKEN" ] || error "Token 不能为空"

case "$TOKEN" in
    *" "*|*"
"*|*"
"*)
        error "Token 包含空格或换行，请检查"
        ;;
esac

info "Token 已接收"

# ======================================
# Install dependencies
# ======================================

info "检查系统依赖..."

case "$OS" in

    alpine)
        apk add --no-cache ca-certificates wget
        ;;

    debian|ubuntu)
        export DEBIAN_FRONTEND=noninteractive

        apt-get update

        apt-get install -y \
            ca-certificates \
            wget
        ;;

    openwrt)

        if ! command -v wget >/dev/null 2>&1; then

            if command -v opkg >/dev/null 2>&1; then
                opkg update
                opkg install wget ca-bundle

            elif command -v apk >/dev/null 2>&1; then
                apk update
                apk add wget ca-bundle

            else
                error "未找到 opkg 或 apk 包管理器"
            fi

        fi

        if [ ! -s /etc/ssl/certs/ca-certificates.crt ] &&
           [ ! -s /etc/ssl/cert.pem ]; then

            if command -v opkg >/dev/null 2>&1; then
                opkg install ca-bundle
            elif command -v apk >/dev/null 2>&1; then
                apk add ca-bundle
            fi

        fi
        ;;
esac

command -v wget >/dev/null 2>&1 ||
    error "wget 不可用"

# ======================================
# Create configuration directory
# ======================================

mkdir -p "$CONFIG_DIR"
chmod 700 "$CONFIG_DIR"

# ======================================
# Backup old installation
# ======================================

BACKUP_DIR="/root/cloudflared-backup-$(date +%Y%m%d-%H%M%S)"

OLD_BINARY="$INSTALL_PATH"

OLD_SERVICE="$SERVICE_FILE"

if [ -f "$OLD_BINARY" ] ||
   [ -f "$TOKEN_FILE" ] ||
   [ -f "$OLD_SERVICE" ]; then

    mkdir -p "$BACKUP_DIR"

    [ ! -f "$OLD_BINARY" ] ||
        cp -p "$OLD_BINARY" "$BACKUP_DIR/"

    [ ! -f "$TOKEN_FILE" ] ||
        cp -p "$TOKEN_FILE" "$BACKUP_DIR/"

    [ ! -f "$OLD_SERVICE" ] ||
        cp -p "$OLD_SERVICE" "$BACKUP_DIR/"

    info "旧配置已备份: $BACKUP_DIR"
fi

# ======================================
# Stop old service
# ======================================

info "检查旧服务..."

case "$INIT" in

    openrc)
        rc-service cloudflared stop >/dev/null 2>&1 || true
        ;;

    systemd)
        systemctl stop cloudflared >/dev/null 2>&1 || true
        ;;

    procd)
        /etc/init.d/cloudflared stop >/dev/null 2>&1 || true
        ;;
esac

# ======================================
# Download latest cloudflared
# ======================================

DOWNLOAD_URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${DOWNLOAD_ARCH}"

info "下载 Cloudflare 最新稳定版..."
info "下载地址: $DOWNLOAD_URL"

rm -f "$TMP_FILE"

wget -q -O "$TMP_FILE" "$DOWNLOAD_URL" ||
    error "下载失败，请检查网络或 CPU 架构"

[ -s "$TMP_FILE" ] ||
    error "下载文件为空"

chmod 755 "$TMP_FILE"

# ======================================
# Verify binary
# ======================================

info "验证 cloudflared..."

if ! "$TMP_FILE" --version; then
    error "程序无法运行，可能存在架构或 libc 兼容性问题"
fi

# ======================================
# Install binary
# ======================================

mkdir -p "$(dirname "$INSTALL_PATH")"

install -m 755 "$TMP_FILE" "$INSTALL_PATH"

rm -f "$TMP_FILE"

info "cloudflared 安装完成"

# ======================================
# Save Token
# ======================================

umask 077

printf '%s\n' "$TOKEN" > "$TOKEN_FILE"

chmod 600 "$TOKEN_FILE"

unset TOKEN

info "Token 已保存: $TOKEN_FILE"

# ======================================
# Create Alpine OpenRC service
# ======================================

if [ "$INIT" = "openrc" ]; then

    cat > "$SERVICE_FILE" <<'EOF'
#!/sbin/openrc-run

description="Cloudflare Tunnel Client"

command="/usr/local/bin/cloudflared"

command_args="tunnel --protocol http2 run --token-file /etc/cloudflared/token"

command_user="root"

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

    touch "$LOG_FILE" "$ERR_FILE"
    chmod 640 "$LOG_FILE" "$ERR_FILE"

    rc-update add cloudflared default

    info "OpenRC 服务配置完成"

fi

# ======================================
# Create Debian / Ubuntu systemd service
# ======================================

if [ "$INIT" = "systemd" ]; then

    cat > "$SERVICE_FILE" <<'EOF'
[Unit]
Description=Cloudflare Tunnel Client
Wants=network-online.target
After=network-online.target

[Service]
Type=simple

User=root
ExecStart=/usr/local/bin/cloudflared tunnel --protocol http2 run --token-file /etc/cloudflared/token

Restart=always
RestartSec=5

NoNewPrivileges=true

StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable cloudflared

    info "systemd 服务配置完成"

fi

# ======================================
# Create OpenWrt / iStoreOS procd service
# ======================================

if [ "$INIT" = "procd" ]; then

    cat > "$SERVICE_FILE" <<'EOF'
#!/bin/sh /etc/rc.common

START=99
STOP=10

USE_PROCD=1

PROG="/usr/bin/cloudflared"
TOKEN_FILE="/etc/cloudflared/token"

start_service() {

    procd_open_instance

    procd_set_param command "$PROG" \
        tunnel \
        --protocol http2 \
        run \
        --token-file "$TOKEN_FILE"

    procd_set_param respawn 3600 5 5

    procd_set_param stdout 1
    procd_set_param stderr 1

    procd_close_instance
}
EOF

    chmod 755 "$SERVICE_FILE"

    /etc/init.d/cloudflared enable

    info "procd 服务配置完成"

fi

# ======================================
# Start service
# ======================================

echo
info "正在启动 Cloudflare Tunnel..."

START_OK=0

case "$INIT" in

    openrc)
        if rc-service cloudflared start; then
            START_OK=1
        fi
        ;;

    systemd)
        if systemctl start cloudflared; then
            START_OK=1
        fi
        ;;

    procd)
        if /etc/init.d/cloudflared start; then
            START_OK=1
        fi
        ;;
esac

if [ "$START_OK" = "1" ]; then
    info "服务启动命令执行成功"
else
    warn "服务启动失败，请检查日志"
fi

# ======================================
# Show installation result
# ======================================

echo
echo "=========================================="
echo "              安装结果"
echo "=========================================="

"$INSTALL_PATH" --version || true

echo
echo "系统: $OS"
echo "架构: $ARCH"
echo "服务管理: $INIT"
echo "协议: HTTP/2"
echo "程序: $INSTALL_PATH"
echo "Token: $TOKEN_FILE"
echo "Token 权限: 600"
echo "开机启动: 已配置"

echo

case "$INIT" in

    openrc)
        rc-service cloudflared status || true
        ;;

    systemd)
        systemctl status cloudflared --no-pager || true
        ;;

    procd)
        /etc/init.d/cloudflared status || true
        ;;
esac

echo
echo "=========================================="
echo "              常用命令"
echo "=========================================="

case "$INIT" in

    openrc)
        echo "启动:   rc-service cloudflared start"
        echo "停止:   rc-service cloudflared stop"
        echo "重启:   rc-service cloudflared restart"
        echo "状态:   rc-service cloudflared status"
        echo "日志:   tail -f $LOG_FILE"
        ;;

    systemd)
        echo "启动:   systemctl start cloudflared"
        echo "停止:   systemctl stop cloudflared"
        echo "重启:   systemctl restart cloudflared"
        echo "状态:   systemctl status cloudflared"
        echo "日志:   journalctl -u cloudflared -f"
        ;;

    procd)
        echo "启动:   /etc/init.d/cloudflared start"
        echo "停止:   /etc/init.d/cloudflared stop"
        echo "重启:   /etc/init.d/cloudflared restart"
        echo "状态:   /etc/init.d/cloudflared status"
        echo "日志:   logread -e cloudflared"
        ;;
esac

echo
echo "=========================================="
echo "       Cloudflare Tunnel 安装完成"
echo "=========================================="
