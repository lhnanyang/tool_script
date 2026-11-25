    $NEW_ENABLE_VMESS && { read -p "VMess TLS+WS 端口: " P_VMESS; P_VMESS="${P_VMESS:-$(rand_port)}"; read -p "WS 路径 [/vmess-ws]: " PATH_VMESS; PATH_VMESS="${PATH_VMESS:-/vmess-ws}"; [[ "$PATH_VMESS" != /* ]] && PATH_VMESS="/$PATH_VMESS"; UUID_VMESS=$(rand_uuid); }
    $NEW_ENABLE_VMESS_WS && { read -p "VMess WS 端口: " P_VMESS_WS; P_VMESS_WS="${P_VMESS_WS:-$(rand_port)}"; read -p "WS 路径 [/vmess-ws]: " PATH_VMESS_WS; PATH_VMESS_WS="${PATH_VMESS_WS:-/vmess-ws}"; [[ "$PATH_VMESS_WS" != /* ]] && PATH_VMESS_WS="/$PATH_VMESS_WS"; UUID_VMESS_WS=$(rand_uuid); }
    $NEW_ENABLE_VLESS_WS_TLS && { read -p "VLESS TLS+WS 端口: " P_VLESS_TLS; P_VLESS_TLS="${P_VLESS_TLS:-$(rand_port)}"; read -p "WS 路径 [/vless-ws]: " PATH_VLESS_TLS; PATH_VLESS_TLS="${PATH_VLESS_TLS:-/vless-ws}"; [[ "$PATH_VLESS_TLS" != /* ]] && PATH_VLESS_TLS="/$PATH_VLESS_TLS"; UUID_VLESS_TLS=$(rand_uuid); }
    $NEW_ENABLE_VLESS_WS && { read -p "VLESS WS 端口: " P_VLESS_WS; P_VLESS_WS="${P_VLESS_WS:-$(rand_port)}"; read -p "WS 路径 [/vless-ws]: " PATH_VLESS_WS; PATH_VLESS_WS="${PATH_VLESS_WS:-/vless-ws}"; [[ "$PATH_VLESS_WS" != /* ]] && PATH_VLESS_WS="/$PATH_VLESS_WS"; UUID_VLESS_WS=$(rand_uuid); }
    $NEW_ENABLE_SS && { read -p "SS 端口: " P_SS; P_SS="${P_SS:-$(rand_port)}"; PSK_SS=$(rand_pass); METHOD_SS="2022-blake3-aes-128-gcm"; }
    $NEW_ENABLE_ANYTLS && { read -p "AnyTLS Reality 端口: " P_ANYTLS; P_ANYTLS="${P_ANYTLS:-$(rand_port)}"; USER_ANYTLS=$(openssl rand -hex 4); PSK_ANYTLS=$(openssl rand -base64 16); }
    $NEW_ENABLE_ANYTLS_TLS && { read -p "AnyTLS TLS 端口: " P_ANYTLS_TLS; P_ANYTLS_TLS="${P_ANYTLS_TLS:-$(rand_port)}"; read -p "AnyTLS TLS 自定义 SNI 域名: " SNI_ANYTLS_TLS; [ -n "$SNI_ANYTLS_TLS" ] || { err "SNI 不能为空"; return 1; }; USER_ANYTLS_TLS=$(openssl rand -hex 4); PSK_ANYTLS_TLS=$(openssl rand -base64 16); openssl req -x509 -newkey rsa:2048 -nodes -keyout /etc/sing-box/anytls_tls.key -out /etc/sing-box/anytls_tls.crt -days 3650 -subj "/CN=${SNI_ANYTLS_TLS}" -addext "subjectAltName=DNS:${SNI_ANYTLS_TLS}" >/dev/null 2>&1 || return 1; chmod 600 /etc/sing-box/anytls_tls.key; chmod 644 /etc/sing-box/anytls_tls.crt; }

    local RPK="" RPUB="" RSID=""
    if $NEW_ENABLE_REALITY || $NEW_ENABLE_ANYTLS; then
        local rk; rk=$(sing-box generate reality-keypair 2>&1) || return 1
        RPK=$(echo "$rk"|grep PrivateKey|awk '{print $NF}'); RPUB=$(echo "$rk"|grep PublicKey|awk '{print $NF}'); RSID=$(sing-box generate rand 8 --hex 2>&1)
        echo -n "$RPUB" > /etc/sing-box/.reality_pub; echo -n "$RSID" > /etc/sing-box/.reality_sid
    fi

    service_stop || true
    cp "$CONFIG_PATH" "${CONFIG_PATH}.bak.$(date +%Y%m%d%H%M%S)" 2>/dev/null || true
    local T=/tmp/singbox_reinstall_$$.json; > "$T"; local comma=false
    add_comma(){ $comma && echo ',' >> "$T"; comma=true; }
    $NEW_ENABLE_REALITY && { add_comma; cat >>"$T" <<EOF
    {"type":"vless","tag":"vless-in","listen":"::","listen_port":$P_REALITY,"users":[{"uuid":"$UUID_REALITY","flow":"xtls-rprx-vision"}],"tls":{"enabled":true,"server_name":"$NEW_REALITY_SNI","reality":{"enabled":true,"handshake":{"server":"$NEW_REALITY_SNI","server_port":443},"private_key":"$RPK","short_id":["$RSID"]}}}
EOF
    }
    $NEW_ENABLE_VMESS && { add_comma; cat >>"$T" <<EOF
    {"type":"vmess","tag":"vmess-in","listen":"::","listen_port":$P_VMESS,"users":[{"name":"default","uuid":"$UUID_VMESS","alterId":0}],"transport":{"type":"ws","path":"$PATH_VMESS"},"tls":{"enabled":true,"server_name":"$TLS_SNI","certificate_path":"/etc/sing-box/vmess.crt","key_path":"/etc/sing-box/vmess.key"}}
EOF
    }
    $NEW_ENABLE_VMESS_WS && { add_comma; cat >>"$T" <<EOF
    {"type":"vmess","tag":"vmess-ws-in","listen":"::","listen_port":$P_VMESS_WS,"users":[{"name":"default","uuid":"$UUID_VMESS_WS","alterId":0}],"transport":{"type":"ws","path":"$PATH_VMESS_WS"}}
EOF
    }
    $NEW_ENABLE_VLESS_WS_TLS && { add_comma; cat >>"$T" <<EOF
    {"type":"vless","tag":"vless-ws-tls-in","listen":"::","listen_port":$P_VLESS_TLS,"users":[{"uuid":"$UUID_VLESS_TLS"}],"transport":{"type":"ws","path":"$PATH_VLESS_TLS"},"tls":{"enabled":true,"server_name":"$TLS_SNI","certificate_path":"/etc/sing-box/vmess.crt","key_path":"/etc/sing-box/vmess.key"}}
EOF
    }
    $NEW_ENABLE_VLESS_WS && { add_comma; cat >>"$T" <<EOF
    {"type":"vless","tag":"vless-ws-in","listen":"::","listen_port":$P_VLESS_WS,"users":[{"uuid":"$UUID_VLESS_WS"}],"transport":{"type":"ws","path":"$PATH_VLESS_WS"}}
EOF
    }
    $NEW_ENABLE_SS && { add_comma; cat >>"$T" <<EOF
    {"type":"shadowsocks","tag":"ss-in","listen":"::","listen_port":$P_SS,"method":"$METHOD_SS","password":"$PSK_SS"}
EOF
    }
    $NEW_ENABLE_ANYTLS && { add_comma; cat >>"$T" <<EOF
    {"type":"anytls","tag":"anytls-in","listen":"::","listen_port":$P_ANYTLS,"users":[{"name":"$USER_ANYTLS","password":"$PSK_ANYTLS"}],"padding_scheme":[],"tls":{"enabled":true,"server_name":"$NEW_REALITY_SNI","reality":{"enabled":true,"handshake":{"server":"$NEW_REALITY_SNI","server_port":443},"private_key":"$RPK","short_id":["$RSID"]}}}
EOF
    }
    $NEW_ENABLE_ANYTLS_TLS && { add_comma; cat >>"$T" <<EOF
    {"type":"anytls","tag":"anytls-tls-in","listen":"::","listen_port":$P_ANYTLS_TLS,"users":[{"name":"$USER_ANYTLS_TLS","password":"$PSK_ANYTLS_TLS"}],"padding_scheme":[],"tls":{"enabled":true,"server_name":"$SNI_ANYTLS_TLS","certificate_path":"/etc/sing-box/anytls_tls.crt","key_path":"/etc/sing-box/anytls_tls.key"}}
EOF
    }
    cat > "$CONFIG_PATH" <<EOF
{"log":{"level":"info","timestamp":true},"ntp":{"enabled":true,"server":"time.apple.com","server_port":123,"interval":"30m"},"inbounds":[
$(cat "$T")
],"outbounds":[{"type":"direct","tag":"direct-out"}]}
EOF
    rm -f "$T"

    cat > /etc/sing-box/.protocols <<EOF
ENABLE_REALITY=$NEW_ENABLE_REALITY
ENABLE_VMESS=$NEW_ENABLE_VMESS
ENABLE_VMESS_WS=$NEW_ENABLE_VMESS_WS
ENABLE_VLESS_WS_TLS=$NEW_ENABLE_VLESS_WS_TLS
ENABLE_VLESS_WS=$NEW_ENABLE_VLESS_WS
ENABLE_SS=$NEW_ENABLE_SS
ENABLE_ANYTLS=$NEW_ENABLE_ANYTLS
ENABLE_ANYTLS_TLS=$NEW_ENABLE_ANYTLS_TLS
EOF
    cat > "$CACHE_FILE" <<EOF
ENABLE_REALITY=$NEW_ENABLE_REALITY
ENABLE_VMESS=$NEW_ENABLE_VMESS
ENABLE_VMESS_WS=$NEW_ENABLE_VMESS_WS
ENABLE_VLESS_WS_TLS=$NEW_ENABLE_VLESS_WS_TLS
ENABLE_VLESS_WS=$NEW_ENABLE_VLESS_WS
ENABLE_SS=$NEW_ENABLE_SS
ENABLE_ANYTLS=$NEW_ENABLE_ANYTLS
ENABLE_ANYTLS_TLS=$NEW_ENABLE_ANYTLS_TLS
CUSTOM_IP=$NEW_CUSTOM_IP
REALITY_SNI=$NEW_REALITY_SNI
VMESS_SNI=$TLS_SNI
EOF
    $NEW_ENABLE_REALITY && cat >> "$CACHE_FILE" <<EOF
REALITY_PORT=$P_REALITY
REALITY_UUID=$UUID_REALITY
REALITY_PK=$RPK
REALITY_SID=$RSID
REALITY_PUB=$RPUB
EOF
    $NEW_ENABLE_VMESS && cat >> "$CACHE_FILE" <<EOF
VMESS_PORT=$P_VMESS
VMESS_UUID=$UUID_VMESS
VMESS_PATH=$PATH_VMESS
EOF
    $NEW_ENABLE_VMESS_WS && cat >> "$CACHE_FILE" <<EOF
VMESS_WS_PORT=$P_VMESS_WS
VMESS_WS_UUID=$UUID_VMESS_WS
VMESS_WS_PATH=$PATH_VMESS_WS
EOF
    $NEW_ENABLE_VLESS_WS_TLS && cat >> "$CACHE_FILE" <<EOF
VLESS_WS_TLS_PORT=$P_VLESS_TLS
VLESS_WS_TLS_UUID=$UUID_VLESS_TLS
VLESS_WS_TLS_PATH=$PATH_VLESS_TLS
VLESS_WS_TLS_SNI=$TLS_SNI
EOF
    $NEW_ENABLE_VLESS_WS && cat >> "$CACHE_FILE" <<EOF
VLESS_WS_PORT=$P_VLESS_WS
VLESS_WS_UUID=$UUID_VLESS_WS
VLESS_WS_PATH=$PATH_VLESS_WS
EOF
    $NEW_ENABLE_SS && cat >> "$CACHE_FILE" <<EOF
SS_PORT=$P_SS
SS_PSK=$PSK_SS
SS_METHOD=$METHOD_SS
EOF
    $NEW_ENABLE_ANYTLS && cat >> "$CACHE_FILE" <<EOF
ANYTLS_PORT=$P_ANYTLS
ANYTLS_USER=$USER_ANYTLS
ANYTLS_PSK=$PSK_ANYTLS
EOF
    $NEW_ENABLE_ANYTLS_TLS && cat >> "$CACHE_FILE" <<EOF
ANYTLS_TLS_PORT=$P_ANYTLS_TLS
ANYTLS_TLS_USER=$USER_ANYTLS_TLS
ANYTLS_TLS_PSK=$PSK_ANYTLS_TLS
ANYTLS_TLS_SNI=$SNI_ANYTLS_TLS
EOF

    sing-box check -c "$CONFIG_PATH" >/dev/null 2>&1 && info "新配置验证通过" || warn "新配置验证失败，请检查 sing-box 版本兼容性"
    service_start || warn "服务启动失败"
    sleep 1
    action_view_uri || true
}

# 动态生成菜单
show_menu() {
    read_config 2>/dev/null || true
    
    cat <<'MENU'

==========================
 Sing-box 管理面板 (快捷命令: sb)
==========================
1) 查看协议链接
2) 查看配置文件路径
3) 编辑配置文件
MENU

    # 构建协议重置选项映射
    declare -g -A MENU_MAP
    local option=4
    
    if [ "${ENABLE_REALITY:-false}" = "true" ]; then
        echo "$option) 重置 Vless Reality 端口"
        MENU_MAP[$option]="reset_reality"
        option=$((option + 1))
    fi

    if [ "${ENABLE_VMESS:-false}" = "true" ]; then
        echo "$option) 重置 VMess (TLS+WS) 端口"
        MENU_MAP[$option]="reset_vmess"
        option=$((option + 1))
    fi
    if [ "${ENABLE_VMESS_WS:-false}" = "true" ]; then
        echo "$option) 重置 VMess (WS) 端口"
        MENU_MAP[$option]="reset_vmess_ws"
        option=$((option + 1))
    fi
    if [ "${ENABLE_VLESS_WS_TLS:-false}" = "true" ]; then
        echo "$option) 重置 VLESS (TLS+WS) 端口"
        MENU_MAP[$option]="reset_vless_ws_tls"
        option=$((option + 1))
    fi
    if [ "${ENABLE_VLESS_WS:-false}" = "true" ]; then
        echo "$option) 重置 VLESS (WS) 端口"
        MENU_MAP[$option]="reset_vless_ws"
        option=$((option + 1))
    fi

    if [ "${ENABLE_SS:-false}" = "true" ]; then
        echo "$option) 重置 SS 端口"
        MENU_MAP[$option]="reset_ss"
        option=$((option + 1))
    fi
    
    if [ "${ENABLE_ANYTLS:-false}" = "true" ]; then
        echo "$option) 重置 AnyTLS Reality 端口"
        MENU_MAP[$option]="reset_anytls"
        option=$((option + 1))
    fi
    if [ "${ENABLE_ANYTLS_TLS:-false}" = "true" ]; then
        echo "$option) 重置 AnyTLS TLS 端口"
        MENU_MAP[$option]="reset_anytls_tls"
        option=$((option + 1))
