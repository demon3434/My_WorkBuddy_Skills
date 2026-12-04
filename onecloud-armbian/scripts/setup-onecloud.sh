#!/bin/sh
# ============================================================================
# OneCloud (玩客云) 标准化配置复刻脚本
# 适用镜像: Armbian-unofficial_23.11.0-trunk_Onecloud_bookworm_current_6.1.63.burn.img.xz
# 功能: 国内双源 / 内核锁定 / LED诊断面板 / Docker+Compose / Portainer / USB硬盘自动挂载
# 用法: 以 root 运行:  sh setup-onecloud.sh
# 幂等性: 每个阶段可重复执行, 已配置的会自动跳过
# ============================================================================
set -u

# ----------------------------- 可调变量 -------------------------------------
MOUNT_POINT="/mnt/usb"          # USB 硬盘挂载点
DOCKER_USER="lyc"               # 加入 docker 组的用户(不存在则跳过)
FORMAT_DISK="${FORMAT_DISK:-0}"      # 1 = 把插入的 USB 盘整个格成 ext4(会清空数据!)
SKIP_SOURCES="${SKIP_SOURCES:-0}"   # 跳过换源
SKIP_HOLD="${SKIP_HOLD:-0}"          # 跳过内核锁定
SKIP_LED="${SKIP_LED:-0}"           # 跳过 LED 配置
SKIP_DOCKER="${SKIP_DOCKER:-0}"     # 跳过 Docker 安装
SKIP_PORTAINER="${SKIP_PORTAINER:-0}" # 跳过 Portainer
SKIP_DISK="${SKIP_DISK:-0}"         # 跳过硬盘挂载
SKIP_TOOLS="${SKIP_TOOLS:-0}"       # 跳过常用工具安装
LOGFILE="/var/log/onecloud-setup.log"

# 常用运维工具清单(弱CPU约2-4分钟, 幂等: 已装的 apt 会秒过)
#   vim/net-tools              : 编辑器 + ifconfig/netstat
#   curl/wget                  : 下载与 API 调试
#   htop/iotop                 : CPU/内存 + 磁盘IO 实时监控(USB 盘排查常用)
#   lsof/tree/ncdu             : 端口与文件占用 / 目录树 / 交互式磁盘占用分析
#   rsync                      : 两台玩客云间备份同步
#   smartmontools              : 硬盘 SMART 健康(坏盘排查必备, 本技能多次实战用到)
#   dnsutils/mtr-tiny/iperf3   : dig/nslookup / 网络质量 / 带宽测速
#   unzip/p7zip-full/dos2unix/jq : 解压 / Windows 传来的脚本去 \r / JSON 处理
TOOLS_PKGS="vim net-tools curl wget htop iotop lsof tree ncdu rsync jq smartmontools dnsutils mtr-tiny unzip p7zip-full iperf3 dos2unix"

# ----------------------------- 工具函数 -------------------------------------
log()  { echo "[`date '+%m-%d %H:%M:%S'`] $*" | tee -a "$LOGFILE"; }
ok()   { echo "[`date '+%m-%d %H:%M:%S'`] [ OK ] $*" | tee -a "$LOGFILE"; }
warn() { echo "[`date '+%m-%d %H:%M:%S'`] [WARN] $*" | tee -a "$LOGFILE"; }
die()  { echo "[`date '+%m-%d %H:%M:%S'`] [FAIL] $*" | tee -a "$LOGFILE"; exit 1; }

[ "$(id -u)" -eq 0 ] || die "请用 root 运行: sudo sh setup-onecloud.sh"

# 检查是否为玩客云(Armbian OneCloud)
if [ ! -d /sys/class/leds/onecloud:blue:alive ]; then
    warn "未检测到玩客云 LED 设备, 请确认这是刷了 OneCloud Armbian 的机器"
    warn "LED/DISK 阶段可能失败, 继续执行..."
fi

echo "============================================" | tee -a "$LOGFILE"
echo " OneCloud 标准化配置脚本 启动于 $(date)"   | tee -a "$LOGFILE"
echo "============================================" | tee -a "$LOGFILE"

# ============================================================================
# 阶段 0: 时区设置 (Asia/Shanghai) — 幂等
# ============================================================================
CURRENT_TZ=$(timedatectl show -p Timezone --value 2>/dev/null || cat /etc/timezone 2>/dev/null)
if [ "$CURRENT_TZ" = "Asia/Shanghai" ]; then
    ok "时区已是 Asia/Shanghai"
else
    timedatectl set-timezone Asia/Shanghai >>"$LOGFILE" 2>&1 \
        && ok "时区已设置为 Asia/Shanghai (CST +0800)" \
        || warn "时区设置失败, 请手动执行: timedatectl set-timezone Asia/Shanghai"
fi

# ============================================================================
# 阶段 1: apt 国内双源 (清华 TUNA + 科大 USTC)
# ============================================================================
if [ "$SKIP_SOURCES" -eq 1 ]; then
    log "跳过换源"
else
    TS=$(date +%Y%m%d%H%M%S)
    [ -f /etc/apt/sources.list ] && cp /etc/apt/sources.list /etc/apt/sources.list.bak.$TS
    [ -f /etc/apt/sources.list.d/armbian.list ] && cp /etc/apt/sources.list.d/armbian.list /etc/apt/sources.list.d/armbian.list.bak.$TS 2>/dev/null

    cat > /etc/apt/sources.list <<'EOF'
# ---- Debian bookworm: TUNA + USTC dual mirrors ----
deb https://mirrors.tuna.tsinghua.edu.cn/debian bookworm main contrib non-free non-free-firmware
deb https://mirrors.tuna.tsinghua.edu.cn/debian bookworm-updates main contrib non-free non-free-firmware
deb https://mirrors.tuna.tsinghua.edu.cn/debian bookworm-backports main contrib non-free non-free-firmware
deb https://mirrors.tuna.tsinghua.edu.cn/debian-security bookworm-security main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian bookworm main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian bookworm-updates main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian bookworm-backports main contrib non-free non-free-firmware
deb https://mirrors.ustc.edu.cn/debian-security bookworm-security main contrib non-free non-free-firmware
EOF

    cat > /etc/apt/sources.list.d/armbian.list <<'EOF'
deb [signed-by=/usr/share/keyrings/armbian.gpg] https://mirrors.tuna.tsinghua.edu.cn/armbian bookworm main bookworm-utils bookworm-desktop
deb [signed-by=/usr/share/keyrings/armbian.gpg] https://mirrors.ustc.edu.cn/armbian bookworm main bookworm-utils bookworm-desktop
EOF

    log "源已写入 (清华+科大), 备份后缀 .bak.$TS"
    log "刷新索引(弱CPU约需1-3分钟)..."
    if apt-get update >>"$LOGFILE" 2>&1; then
        ok "apt 源配置完成"
    else
        warn "apt update 有报错, 详见 $LOGFILE (通常是签名警告, 不影响使用)"
    fi
fi

# ============================================================================
# 阶段 1.5: 常用运维工具 (幂等: 已装秒过)
# ============================================================================
if [ "$SKIP_TOOLS" -eq 1 ]; then
    log "跳过常用工具安装"
else
    log "安装常用工具(弱CPU约2-4分钟): $TOOLS_PKGS"
    if DEBIAN_FRONTEND=noninteractive apt-get install -y $TOOLS_PKGS >>"$LOGFILE" 2>&1; then
        ok "常用工具安装完成"
    else
        warn "部分工具安装失败, 详见 $LOGFILE (不阻塞后续阶段)"
    fi
fi

# ============================================================================
# 阶段 2: 锁定内核/设备树/板级配置 (防止升级到 6.12.x 网卡崩溃内核)
# ============================================================================
if [ "$SKIP_HOLD" -eq 1 ]; then
    log "跳过内核锁定"
else
    HOLD_PKGS="linux-image-current-meson linux-dtb-current-meson armbian-bsp-cli-onecloud-current"
    apt-mark hold $HOLD_PKGS >>"$LOGFILE" 2>&1
    HELD=$(apt-mark showhold | tr '\n' ' ')
    ok "已锁定内核相关包: $HELD"
    log "  -> 防止 apt upgrade 升到 6.12.x (S805 网卡驱动崩溃内核)"
    log "  -> 解锁: apt-mark unhold $HOLD_PKGS"
fi

# ============================================================================
# 阶段 3: LED 诊断面板
#   蓝=常亮(系统在线) 绿=USB设备在位 红=心跳(内核活着)
# ============================================================================
if [ "$SKIP_LED" -eq 1 ]; then
    log "跳过 LED 配置"
elif [ -d /sys/class/leds/onecloud:blue:alive ]; then
    cat > /etc/systemd/system/onecloud-led.service <<'EOF'
[Unit]
Description=OneCloud LED diagnostic panel
After=armbian-led-state.service

[Service]
Type=oneshot
ExecStart=/bin/sh -c "echo none > /sys/class/leds/onecloud:blue:alive/trigger; echo 1 > /sys/class/leds/onecloud:blue:alive/brightness; echo usbport > /sys/class/leds/onecloud:green:alive/trigger; echo 1 > /sys/class/leds/onecloud:green:alive/ports/usb1-port1; echo 1 > /sys/class/leds/onecloud:green:alive/ports/usb2-port1; echo heartbeat > /sys/class/leds/onecloud:red:alive/trigger"

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl enable onecloud-led.service >>"$LOGFILE" 2>&1
    systemctl restart onecloud-led.service
    ok "LED 诊断面板已启用 (蓝=在线 绿=USB在位 红=心跳)"
else
    warn "非玩客云或 LED 路径不存在, 跳过 LED 配置"
fi

# ============================================================================
# 阶段 4: Docker CE + Compose (科大 docker-ce 源)
# ============================================================================
if [ "$SKIP_DOCKER" -eq 1 ]; then
    log "跳过 Docker"
elif command -v docker >/dev/null 2>&1; then
    ok "Docker 已安装: $(docker --version)"
else
    log "添加科大 docker-ce 源并安装 (弱CPU约需5-10分钟)..."
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://mirrors.ustc.edu.cn/docker-ce/linux/debian/gpg -o /etc/apt/keyrings/docker.asc \
        || die "下载 Docker GPG key 失败, 检查网络"
    chmod a+r /etc/apt/keyrings/docker.asc
    echo 'deb [arch=armhf signed-by=/etc/apt/keyrings/docker.asc] https://mirrors.ustc.edu.cn/docker-ce/linux/debian bookworm stable' \
        > /etc/apt/sources.list.d/docker.list
    apt-get update >>"$LOGFILE" 2>&1

    DEBIAN_FRONTEND=noninteractive apt-get install -y \
        docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin >>"$LOGFILE" 2>&1 \
        || die "Docker 安装失败, 详见 $LOGFILE"
    ok "Docker 安装完成: $(docker --version)"
fi

# --- daemon.json: 镜像加速 + 日志限制(保护eMMC) --- (始终执行, 保证配置一致)
mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<'EOF'
{
  "registry-mirrors": ["https://docker.1ms.run", "https://docker.xuanyuan.me"],
  "log-driver": "json-file",
  "log-opts": {"max-size": "10m", "max-file": "3"}
}
EOF
if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet docker 2>/dev/null; then
    systemctl restart docker
    sleep 3
fi
ok "daemon.json 已写入 (镜像加速 + 日志10m x3)"

# 用户加入 docker 组
if [ -n "$DOCKER_USER" ] && id "$DOCKER_USER" >/dev/null 2>&1; then
    usermod -aG docker "$DOCKER_USER"
    ok "用户 $DOCKER_USER 已加入 docker 组 (重新登录生效)"
fi

# ============================================================================
# 阶段 5: Portainer CE 图形化管理面板
# ============================================================================
if [ "$SKIP_PORTAINER" -eq 1 ]; then
    log "跳过 Portainer"
elif docker ps -a --format '{{.Names}}' 2>/dev/null | grep -q '^portainer$'; then
    ok "Portainer 已存在: $(docker ps --filter name=portainer --format '{{.Status}}')"
else
    log "拉取并启动 Portainer (约300MB, 视网速数分钟)..."
    docker volume create portainer_data >/dev/null
    docker run -d --name portainer --restart=always \
        -p 9443:9443 -p 9000:9000 \
        -v /var/run/docker.sock:/var/run/docker.sock \
        -v portainer_data:/data \
        portainer/portainer-ce:latest >>"$LOGFILE" 2>&1 \
        || die "Portainer 启动失败, 详见 $LOGFILE"
    ok "Portainer 已启动"
    log "  -> HTTP : http://<本机IP>:9000"
    log "  -> HTTPS: https://<本机IP>:9443"
    log "  -> 初始管理员 token 在日志里: docker logs portainer 2>&1 | grep -i token"
fi

# ============================================================================
# 阶段 6: USB 移动硬盘永久挂载 + 热插拔自动重挂
#   - fstab nofail: 没插盘也能正常开机
#   - udev: 掉线重插后自动挂回, 日志 grep hdd-automount /var/log/syslog
# ============================================================================
if [ "$SKIP_DISK" -eq 1 ]; then
    log "跳过硬盘挂载"
else
    # 自动找第一块 USB 磁盘(排除 eMMC)
    USB_DISK=$(lsblk -dnpo NAME,TRAN 2>/dev/null | awk '$2=="usb"{print $1; exit}')
    if [ -z "$USB_DISK" ]; then
        warn "未检测到 USB 磁盘, 跳过挂载配置 (插盘后重跑本脚本即可)"
    else
        if [ "$FORMAT_DISK" -eq 1 ]; then
            log "FORMAT_DISK=1: 将清空 $USB_DISK 并格式化为 ext4 ..."
            # 快速写入体检: 60 秒内写不完 8M 并落盘 = 盘/USB 桥硬件故障(Sense Key 0x4 / Sync Cache 挂死)
            # 避免在坏盘上 wipefs/mkfs 卡 D 状态半小时以上
            if ! timeout 60 dd if=/dev/zero of="$USB_DISK" bs=1M count=8 conv=fsync >>"$LOGFILE" 2>&1; then
                die "硬盘写入体检失败(60s 内 8M 写不进去): $USB_DISK 疑似硬件故障, 请勿继续格式化, 参考 references/troubleshooting.md"
            fi
            timeout 120 wipefs -a "$USB_DISK" >>"$LOGFILE" 2>&1 \
                || die "wipefs 失败/超时: $USB_DISK 可能硬件故障, 参考 references/troubleshooting.md"
            timeout 120 parted -s "$USB_DISK" mklabel gpt mkpart usbdata ext4 1MiB 100% >>"$LOGFILE" 2>&1 \
                || die "parted 分区失败/超时"
            partprobe "$USB_DISK" 2>/dev/null; sleep 3
            PART="${USB_DISK}1"
            timeout 900 mkfs.ext4 -F -L usbdata -m 0 "$PART" >>"$LOGFILE" 2>&1 \
                || die "格式化失败/超时(900s)"
            ok "已格式化 $PART 为 ext4"
        else
            # 找该盘上的第一个 ext4 分区
            PART=$(lsblk -nrpo NAME,FSTYPE "$USB_DISK" 2>/dev/null | awk '$2=="ext4"{print $1; exit}')
            if [ -z "$PART" ]; then
                warn "$USB_DISK 上没有 ext4 分区, 跳过。"
                warn "  如需整盘格式化(清空数据), 运行: FORMAT_DISK=1 sh setup-onecloud.sh"
            fi
        fi

        if [ -n "${PART:-}" ]; then
            UUID=$(blkid -s UUID -o value "$PART")
            [ -n "$UUID" ] || die "无法读取 $PART 的 UUID"
            mkdir -p "$MOUNT_POINT"

            # fstab: 删旧条目再写新条目
            sed -i "\#$MOUNT_POINT#d" /etc/fstab
            echo "UUID=$UUID $MOUNT_POINT ext4 defaults,noatime,nofail,x-systemd.device-timeout=15s 0 2" >> /etc/fstab
            systemctl daemon-reload 2>/dev/null

            # 热插拔自动重挂脚本
            cat > /usr/local/bin/hdd-automount.sh <<EOF
#!/bin/sh
# USB HDD auto-remount, triggered by udev when the disk (re)appears
if mountpoint -q $MOUNT_POINT; then
    if ! timeout 3 ls $MOUNT_POINT/. >/dev/null 2>&1; then
        umount $MOUNT_POINT 2>/dev/null
        logger -t hdd-automount "stale mount cleaned, remounting"
    else
        logger -t hdd-automount "already mounted and healthy, skip"
        exit 0
    fi
fi
mount $MOUNT_POINT 2>/dev/null && logger -t hdd-automount "mounted $MOUNT_POINT" || logger -t hdd-automount "mount failed"
EOF
            chmod +x /usr/local/bin/hdd-automount.sh

            # udev 规则: 盘(重新)出现时触发挂载
            cat > /etc/udev/rules.d/99-usb-hdd-automount.rules <<EOF
ACTION=="add", SUBSYSTEM=="block", ENV{ID_FS_UUID}=="$UUID", RUN+="/usr/local/bin/hdd-automount.sh"
EOF
            udevadm control --reload-rules

            # 立即挂载
            mountpoint -q "$MOUNT_POINT" || mount "$MOUNT_POINT" 2>>"$LOGFILE" || warn "挂载失败, 详见日志"
            if [ -n "$DOCKER_USER" ] && id "$DOCKER_USER" >/dev/null 2>&1; then
                chown "$DOCKER_USER:$DOCKER_USER" "$MOUNT_POINT"
            fi
            ok "硬盘 $PART (UUID=$UUID) 已配置永久挂载到 $MOUNT_POINT"
            log "  -> 没插盘也能开机(nofail); 掉线重插自动挂回(udev)"
        fi
    fi
fi

# ============================================================================
# 汇总
# ============================================================================
echo "============================================"  | tee -a "$LOGFILE"
echo " 配置完成! $(date)"                              | tee -a "$LOGFILE"
echo "--------------------------------------------"  | tee -a "$LOGFILE"
echo " 面板:   http://$(hostname -I | awk '{print $1}'):9000" | tee -a "$LOGFILE"
echo " 硬盘:   $MOUNT_POINT"                          | tee -a "$LOGFILE"
echo " LED:    蓝=在线  绿=USB在位  红心=内核活着"     | tee -a "$LOGFILE"
echo " 提醒:   内核已锁定, 升级用 apt upgrade 安全"     | tee -a "$LOGFILE"
echo " 日志:   $LOGFILE"                              | tee -a "$LOGFILE"
echo "============================================"  | tee -a "$LOGFILE"
