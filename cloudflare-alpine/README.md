======================================
   Alpine Cloudflare Tunnel Installer
======================================

# alpine专用交互式安装脚本

wget https://raw.githubusercontent.com/lhnanyang/tool_script/refs/heads/main/cloudflare-alpine/install-cloudflared-alpine.sh
chmod +x install-cloudflared-alpine.sh
bash install-cloudflared-alpine.sh


wget https://raw.githubusercontent.com/lhnanyang/tool_script/refs/heads/main/cloudflare-alpine/install-cloudflared.sh
chmod +x install-cloudflared.sh
bash install-cloudflared.sh

======================================
   Cloudflare Tunnel Installer
======================================

[INFO] 系统架构: x86_64



# 交互式安装
sh install-cloudflared.sh

请输入 Cloudflare Tunnel Token:   

# Token 一键安装
sh install-cloudflared.sh -token '你的TunnelToken'

# 查看帮助
sh install-cloudflared.sh -h


# 安装后的管理命令
功能	Alpine	Debian / Ubuntu	OpenWrt
启动	rc-service cloudflared start	systemctl start cloudflared	/etc/init.d/cloudflared start
停止	rc-service cloudflared stop	systemctl stop cloudflared	/etc/init.d/cloudflared stop
重启	rc-service cloudflared restart	systemctl restart cloudflared	/etc/init.d/cloudflared restart
日志	tail -f /var/log/cloudflared.log	journalctl -u cloudflared -f	logread -e cloudflared


/usr/local/bin/
    cloudflared

/etc/cloudflared/
    token

/etc/init.d/
    cloudflared

/var/log/
    cloudflared.log
    cloudflared.err
