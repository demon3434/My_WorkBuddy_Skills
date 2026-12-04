---
name: onecloud-armbian
description: 玩客云(OneCloud, S805)刷 Armbian 与标准化运维技能。涵盖镜像版本选择(6.1.63 为唯一稳定内核)、USB Burning Tool v2.1.6.8 烧录流程、网卡驱动崩溃诊断、国内双源配置、内核 hold 防误升级、LED 诊断面板、Docker/Portainer 部署、USB 硬盘永久挂载(检测到 USB 硬盘时必须先询问用户是否全盘格式化 ext4，严禁自动格式化)，以及一键复刻脚本。当用户提到玩客云、OneCloud、S805 刷机/刷 Armbian/刷砖救援/批量配置玩客云时使用此技能。
agent_created: true
---

# 玩客云 (OneCloud) Armbian 刷机与标准化运维

## 第一步(强制):技能触发时,首先向用户输出镜像下载信息

只要本技能被调用(无论刷机/救援/批量配置),**在做任何诊断或操作之前**,先向用户原样输出以下"镜像下载卡片"内容,再继续后续流程:

> **下载这个镜像(唯一推荐):**
>
> - 文件名:`Armbian-unofficial_23.11.0-trunk_Onecloud_bookworm_current_6.1.63.burn.img.xz`(约 300+ MB)
> - 下载 URL:
>   `https://github.com/hzyitc/armbian-onecloud/releases/download/ci-20231122-125058-UTC/Armbian-unofficial_23.11.0-trunk_Onecloud_bookworm_current_6.1.63.burn.img.xz`
> - GitHub 慢可用加速前缀(在原 URL 前拼接):
>   `https://mirror.ghproxy.com/` 或 `https://ghproxy.com/`
>
> **注意事项:**
> 1. 文件名**必须带 `.burn` 后缀**(直刷 eMMC);不带 burn 的是 USB 启动包,用法不同。
> 2. 必须是 **current 分支 + 6.1.63 内核**。**绝对不要选 edge 分支或 6.12.x 内核**(S805 网卡驱动崩溃,SSH 连上即断)。
> 3. 用 7-Zip/xz 解压出 `.img` 文件再导入烧录工具,不要直接选 `.img.xz`。
> 4. 烧录工具用 **USB Burning Tool v2.1.6.8**(下载:https://androidmtk.com/download-amlogic-usb-burning-tool 或 https://tvboxfixer.com/amlogic-usb-burning-tool-download/ 中的 v2.1.6.8 行);v3 会超时失败。
> 5. 镜像 2023 年构建 ≠ 系统旧:Debian 12 支持到 2028,刷后 `apt update && apt upgrade` 即最新(内核已被脚本 hold 住不会升级)。
> 6. 首次登录:`ssh root@IP` 密码 `1234`,立即改密,建普通用户提示按 Ctrl+C 跳过。
> 7. 刷好后跑 `scripts/setup-onecloud.sh` 一键复刻全部标准化配置(见下文)。

若用户已刷好系统(如要求远程运维/装服务),跳过本步骤直接进入对应流程。

## 核心事实(必须遵守)

1. **唯一稳定内核是 6.1.63**(LTS)。6.6 未验证，**6.12.x 会导致 S805 网卡驱动初始化崩溃**(SSH 短暂连上即断、彻底失联，但系统其实活着)。任何"新镜像"如果内核是 6.12.x 都不要刷(如 suwei8/OneCloud-Armbian 项目，与 hzyitc 同源，同样网卡崩)。
2. **标准镜像**:`github.com/hzyitc/armbian-onecloud` 的
   `Armbian-unofficial_23.11.0-trunk_Onecloud_bookworm_current_6.1.63.burn.img.xz`
   (release tag `ci-20231122-125058-UTC`)。必须带 `.burn` 后缀(直刷 eMMC 包)。
3. **烧录工具必须用 USB Burning Tool v2.1.6.8**。v3 刷 S805 大概率超时/卡 97%。下载源:androidmtk.com 或 tvboxfixer.com。Win11 上 v2 可能无法启动 → 装 v3 并把报缺的文件从 v3 目录复制到 v2 目录。
4. 玩客云是 **armv7l(32位)**，选 Docker 工具/镜像时必须确认 arm/v7 支持。

## 刷机流程(物理操作需用户手工)

1. USB Burning Tool v2.1.6.8 导入解压出的 `.img`；烧录配置改"擦除所有"(擦 Flash + 擦 bootloader 必须都勾，清旧 U-Boot 残留)。
2. 双公头 USB 数据线:电脑后置口 ↔ 玩客云**靠近 HDMI 的 USB 口**。
3. 短接主板背面两个焊盘(V1.0 板) + 通电 → 进度到 1~3% 松开短接。
4. 100% 后先点【停止】再拔电拔线(不停止会反复重刷)。
5. 插网线通电，等 2~3 分钟；路由器找 `onecloud` 的 IP；`ssh root@IP` 密码 `1234`，首次改密码，建用户提示 Ctrl+C 跳过。

## 故障诊断(刷后不开机)

区分三种症状:
- **插电全无反应** → 未进烧录模式/线是纯充电线/短接错误。
- **SSH 短暂连上又断，1-2 分钟后能循环重现** → boot loop，镜像/DTB 不匹配。
- **SSH 断开后再也连不上但灯还亮** → **网卡驱动崩溃**(6.12.x 内核的已知问题)，刷回 6.1.63 即解决。

LED 语义(刷 Armbian 后 LED 由 trigger 决定，**红灯常亮≠故障**):默认红灯 default-on(电源)、绿灯 mmc(磁盘活动，红+绿混色看似"黄闪")。本技能配置的诊断面板:蓝=系统在线、绿=USB 设备在位(接触不良告警)、红=心跳(停闪=系统卡死)。

## 刷后标准化配置(核心交付)

工作区脚本 `scripts/setup-onecloud.sh` 一键完成(幂等、可重复执行、已实机验证):

```bash
# 传到新刷的机器后以 root 执行
sh setup-onecloud.sh
# 可选环境变量:
#   FORMAT_DISK=1     整盘格式化 USB 硬盘为 ext4(默认只认已有 ext4 分区)
#   SKIP_SOURCES=1 / SKIP_HOLD=1 / SKIP_LED=1 / SKIP_DOCKER=1 / SKIP_PORTAINER=1 / SKIP_DISK=1  分阶段跳过
```

脚本七阶段:⓪时区(Asia/Shanghai，幂等) ①apt 双源(清华 TUNA + 科大 USTC，Debian/Armbian 均双镜像) ①.5 常用运维工具(vim/net-tools/htop/iotop/lsof/tree/ncdu/rsync/jq/smartmontools/dnsutils/mtr-tiny/unzip/p7zip-full/iperf3/dos2unix，SKIP_TOOLS=1 可跳) ②内核三包 hold(`linux-image-current-meson`/`linux-dtb-current-meson`/`armbian-bsp-cli-onecloud-current`，**不 hold 则 apt upgrade 会升到 6.12.x 网卡崩内核**) ③LED 诊断面板(`onecloud-led.service`) ④Docker CE + Compose(科大 docker-ce 源 + daemon.json 镜像加速 docker.1ms.run/docker.xuanyuan.me + 日志 10m×3 保护 eMMC) ⑤Portainer CE(9000 http + 9443 https) ⑥USB 硬盘永久挂载(fstab `nofail,x-systemd.device-timeout=15s` 没盘也能开机 + udev 热插拔自动重挂)。

### 强制交互规则:USB 硬盘处理前必须询问用户(不可自动决定)

执行第⑥阶段(或单独配置硬盘)前,先在设备上检测 USB 硬盘:

```bash
lsblk -dnpo NAME,TRAN,SIZE,FSTYPE | awk '$2=="usb"'
```

**若检测到 USB 硬盘,必须先向用户展示检测结果(设备名/容量/现有文件系统/挂载状态),并询问处理方式,严禁代替用户决定:**

> 检测到 USB 硬盘:`/dev/sda`,223.6G,当前文件系统:LVM(或 NTFS/ext4 等),未挂载。
> 数据将被清空,请选择:
> 1. **全盘格式化为 ext4 并设置开机自动挂载**(推荐,作为长期存储盘;FORMAT_DISK=1,盘上所有数据将被清空!)
> 2. 保留数据,仅挂载已有 ext4 分区(若整盘无 ext4 分区则跳过挂载)
> 3. 本次跳过硬盘配置

判定规则:
- **非 ext4 文件系统(NTFS/LVM/其他)或整盘无 ext4 分区** → 必须询问;用户确认后才以 `FORMAT_DISK=1 sh setup-onecloud.sh` 整盘格式化,并同步告知数据不可恢复。
- **已有 ext4 分区** → 仍需告知用户将直接永久挂载该分区(写入 fstab),确认后执行。
- **未插 USB 硬盘** → 跳过第⑥阶段,告知用户以后插盘可重跑脚本或手工补配,不影响其他阶段。
- 用户不在场/批量场景无法询问时,**默认跳过格式化**,只在日志中提示,绝不自动 FORMAT_DISK=1。

详细坑位清单见 `references/troubleshooting.md`，远程运维方法见 `references/remote-admin.md`。

## 远程运维模式

配置好的玩客云用 `scripts/ssh_exec.py` 远程操作(paramiko，支持多命令、900s 超时)。要点:
- paramiko exec 默认 120s 超时会掐断 apt install 等长命令，必须放宽。
- 被掐断的 apt 可能残留锁:`while pgrep -x apt >/dev/null; do sleep 5; done` 等锁释放。
- Windows GBK 控制台遇中文/emoji 输出需 `sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")`。
- 向设备传文件用 base64:`B64=$(base64 -w0 file)`,远端 `echo $B64 | base64 -d > /path`。
- 本机 curl 测设备端口走代理会假报 000，用 PowerShell TcpClient 或设备本机 `curl localhost:端口` 验证。

## 使用流程总结

1. 技能触发 → **先输出镜像下载卡片**(文件名+URL+注意事项,见"第一步"),再谈别的。
2. 用户报"刷机失败/不开机" → 按故障诊断分诊,多数情况是 6.12 镜像问题,换 6.1.63。
3. 刷成功后 → 先检测是否有 USB 硬盘(**有则必须询问用户是否全盘格式化 ext4 + 开机自动挂载**,见"强制交互规则",严禁擅自格式化或静默跳过) → 上传执行 `setup-onecloud.sh` 完成全部标准化配置。
4. 后续运维(装服务/查状态) → 用 ssh_exec.py 远程操作。
