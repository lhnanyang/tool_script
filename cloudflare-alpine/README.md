wget https://raw.githubusercontent.com/lhnanyang/tool_script/refs/heads/main/cloudflare-alpine/install-cloudflared.sh


chmod +x install-cloudflared.sh
bash install-cloudflared.sh

======================================
   Alpine Cloudflare Tunnel Installer
======================================

[INFO] 系统架构: x86_64

请输入 Cloudflare Tunnel Token:   


安装完成后的管理命令
操作	命令
启动	rc-service cloudflared start
停止	rc-service cloudflared stop
重启	rc-service cloudflared restart
状态	rc-service cloudflared status
查看日志	tail -f /var/log/cloudflared.log
查看错误	tail -f /var/log/cloudflared.err
查看版本	cloudflared --version


/usr/local/bin/
    cloudflared

/etc/cloudflared/
    token

/etc/init.d/
    cloudflared

/var/log/
    cloudflared.log
    cloudflared.err
