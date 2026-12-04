# 远程运维方法(Windows 主机 → 玩客云)

## ssh_exec.py 用法

技能自带 `scripts/ssh_exec.py`(paramiko 封装)。使用前:

1. 安装 paramiko(隔离环境，勿污染全局):
   ```bash
   "C:/Users/lyc/.workbuddy/binaries/python/envs/default/Scripts/pip.exe" install paramiko -q
   ```
2. 执行(支持一次传多条命令，逐条回显):
   ```bash
   "C:/Users/lyc/.workbuddy/binaries/python/envs/default/Scripts/python.exe" ssh_exec.py "cmd1" "cmd2"
   ```
3. **多设备切换**:默认连 192.168.7.51；其他设备用 `-H` 指定，或用环境变量 OC_HOST/OC_USER/OC_PASS 覆盖:
   ```bash
   python ssh_exec.py -H 192.168.7.50 "cmd"        # 第二台玩客云
   OC_HOST=192.168.7.50 python ssh_exec.py "cmd"   # 等效环境变量方式
   ```
4. 默认单命令超时 900s(弱 CPU 上 apt install 需 5-10 分钟)。Bash 工具的外层 timeout 要给够(如 600000ms)。

## 传文件(base64 通道)

```bash
B64=$(base64 -w0 本地文件)
python ssh_exec.py "echo $B64 | base64 -d > /远端/路径"
```

## 常用侦察/验证命令

```bash
# 系统状态
"uname -a && free -h | head -2 && df -h / | tail -1"
# 源配置
"grep -v '^#' /etc/apt/sources.list | grep -v '^$'; cat /etc/apt/sources.list.d/armbian.list"
# 内核锁定是否还在(三行)
"apt-mark showhold"
# LED 状态
"grep -H . /sys/class/leds/onecloud:*/trigger /sys/class/leds/onecloud:*/brightness"
# 硬盘与挂载
"lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS; mount | grep sda"
# 容器状态
"docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'"
```

## 系统更新/升级标准流程

```bash
# 1. 升级前必查:内核锁定必须 3 行(丢了先补,否则升级直接把网卡升崩)
"apt-mark showhold"
# 2. 非交互升级(弱 CPU 全量升级 10-15 分钟,SSH 单命令超时 900s 内)
"DEBIAN_FRONTEND=noninteractive apt update && DEBIAN_FRONTEND=noninteractive apt upgrade -y"
# 3. 升级后验证:内核必须仍是 6.1.63
"uname -r && apt-mark showhold && uptime"
```

- hold 丢失时补锁: `apt-mark hold linux-image-current-meson linux-dtb-current-meson armbian-bsp-cli-onecloud-current`
- 内核已被 hold,upgrade 只更新用户态软件,**无需重启**;仅当出现 "reboot required" 提示或个别服务异常时再 `reboot`。
- 交互弹窗处理(手动跑时):iperf3 daemon 选 No,conffile 询问(Y/I/N/O/D/Z)一律回车保现状,详见 troubleshooting.md「apt 升级安全」。
- 新刷的机器无需额外操作即可升级:标准化脚本已配好双源,首次 `apt update && apt upgrade` 即为最新。
- 玩客云不装 unattended-upgrades(无人值守自动升级),保持手动可控,防止意外动到内核。

## 注意事项

- 被超时掐断的 apt 会残留锁，重跑前等锁释放:
  `while pgrep -x apt >/dev/null || pgrep -x apt-get >/dev/null; do sleep 5; done`
- Windows GBK 控制台打印中文/emoji 会 UnicodeEncodeError，脚本已内置 UTF-8 stdout wrapper。
- 设备"失联"先 ping 网关对比，再查是否路由器换网段(IP 漂移是最常见假故障)。
- **Clash TUN 全局代理假连通**:TCP 22 端口"能连上"但 SSH banner 为空立即断开 → 是本地代理在替你"连接"，设备实际不在线。验证以 ping + ARP 表为准(`arp -a | findstr 192.168.7.`，无 ARP 条目 = 设备真不在线)。paramiko 报 `Error reading SSH protocol banner` 多半是这种情况而非设备故障。
