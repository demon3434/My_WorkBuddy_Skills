# 玩客云刷机运维坑位清单

## 镜像与版本

- hzyitc/armbian-onecloud 项目按内核版本区分 release。current 分支稳定，edge 分支是开发版，S805 老芯片禁用。
- 6.1.63 = LTS，S805 网卡(GMAC/stmmac 驱动)久经验证。6.12.x 的 PHY 初始化有 regression → 网卡崩。
- "23.11.0"构建日期 ≠ 系统老旧：Debian 12 支持到 2028，`apt upgrade` 后软件全新；6.1 内核维护到 2027。
- 用户之前 5.7.x 内核能跑 = 佐证"旧内核稳、新内核崩"模式。
- 主板版本:SD 卡槽附近丝印 V1.0 / V1.3。新版镜像设备树基于 V1.0 测量，V1.3 板上某些 GPIO 未验证，异常时纳入怀疑。

## USB Burning Tool

- v2.1.6.8 唯一稳定版本。下载:androidmtk.com/download-amlogic-usb-burning-tool 或 tvboxfixer.com(36 版本全收录)。
- Win11 装 v2 可能打不开 → 同时装 v3，启动 v2 报缺哪个文件就从 v3 目录复制哪个。
- 烧录配置必须"擦除所有"(擦 Flash + 擦 bootloader 都勾)，否则旧 U-Boot 残留与新镜像打架。
- 完成后必须先点【停止】再拔线，否则反复重刷。

## 网络与失联排查

- 玩家自报"失联"先查是不是路由器换了网段/IP 变了(真实案例:192.168.5.30 → 192.168.7.51)。
- 本机代理会让 curl 对局域网设备假报 000，验证端口用 PowerShell TcpClient 或设备本机 curl。
- 诊断断连是 boot loop 还是网卡崩:持续 ping + 观察 1~2 分钟内是否规律性恢复。

## LED 系统

- 三灯路径:`/sys/class/leds/onecloud:{blue,green,red}:alive/`。
- trigger 机制:`echo <trigger> > .../trigger`。可用:default-on/mmc1/heartbeat/usbport/none。
- usbport 用法:trigger 设为 usbport 后 `ports/usbN-portM` 是**文件不是目录**，`echo 1 > ports/usb1-port1` 启用监测。
- 蓝灯是 GPIO 灯 max_brightness=1，写 255 会被钳到 1，cat 出 1 即为亮。
- 默认 armbian-led-state 服务把红灯设为 default-on(电源灯)。onecloud-led.service 需 `After=armbian-led-state.service` 保证覆盖顺序。
- "黄闪" = 红灯常亮 + 绿灯(mmc)闪烁的混色。

## swap 与 eMMC 保护

- 默认 zram0(约 495M, lzo-rle)做 swap + zram1(50M, zstd)挂 /var/log(log2ram)，都不磨损 eMMC，不需要动。
- 磁盘 swap 只在跑大内存服务频繁 OOM 时才考虑，且放 USB 盘、低优先级。

## Docker

- armv7l 架构。Portainer CE 官方支持(~11MB 内存)、Dockge 轻量可选；CasaOS 偏重。
- sproutmemo 类自建镜像报 `exec format error` 且元数据标 arm/v7 → 构建时平台选错(amd64/arm64 二进制贴了 armv7 标签)，需重新构建，不是运行环境问题。
- Portainer 初始化需要日志里的 token:`docker logs portainer 2>&1 | grep -i token`。5 分钟内不建账号会锁定，`docker restart portainer` 重来。
- 端口映射不能热改，加端口必须 stop+rm 后重建(数据卷保留，账号不丢)。

## apt 升级安全

- armbian 源里 `linux-image-current-meson` candidate 是 26.5.1(= 6.12.x 网卡崩内核)，**必须 hold 三个包**(见 SKILL.md)。
- 交互式升级弹窗:iperf3 daemon 选 No；conffile 询问(Y/I/N/O/D/Z)一律回车保现状；想全程无打扰用 `DEBIAN_FRONTEND=noninteractive apt upgrade -y`。
- 弱 CPU 全量升级十几分钟，双镜像后 apt update 也要 2 分钟+，SSH 命令超时务必放宽。

## 硬盘挂载

- ntfs3 是内核原生驱动(Armbian 6.1 已含)，无需 ntfs-3g。
- fstab 关键参数:`nofail`(没盘能开机) + `x-systemd.device-timeout=15s`。
- 换挂载点时旧挂载点 busy(用户 shell cd 在里面)→ `umount -l` 惰性卸载。
- udev 热插拔规则按 UUID 匹配,盘不变时换挂载点无需改规则，只需改 fstab + 挂载脚本。
- **格式化卡死 ≠ 脚本问题**:真实案例(192.168.7.50,S11 223.6G 盘):`wipefs`/写扇区 0 时进程进 D 状态(submit_bio_wait),dmesg 报 `timing out command, waited 360s` + `Sense Key : 0x4 [Hardware Error] ASC=0x44 [Internal Target Failure]` + 末尾扇区 READ I/O error → **盘/USB桥硬件故障**(含扩容盘嫌疑)。处置:格式化前先快速体检 `timeout 30 dd if=/dev/sda of=/dev/null bs=1M count=100`(读) 与 `dmesg | tail` 查错;遇 D 状态卡死,`echo offline > /sys/block/sda/device/state` + `echo 1 > /sys/block/sda/device/delete` 逻辑摘盘脱困,再让用户物理重插或换盘,勿反复重试格式化。
- 脚本环境变量(FORMAT_DISK/SKIP_*)已改为 `${VAR:-0}` 默认值形式,早期版本无条件赋 0 会覆盖外部传参——若旧脚本 SKIP/FORMAT 不生效,先查这一处。

## Windows 侧脚本坑

- Write 工具在 Windows 写出的 .sh 带 CRLF，上 Linux 前 `tr -d '\r'` 转换。
- Git Bash 的 `grep -c $'\r'` 会误报(全行计数)，验证真实 CR 字节数用 `od -An -tx1 file | tr ' ' '\n' | grep -c '^0d$'`。
