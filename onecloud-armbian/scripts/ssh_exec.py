import sys
import io
import os
import paramiko

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8", errors="replace")

# 多设备支持: 优先级 命令行 -H 参数 > 环境变量 OC_HOST/OC_USER/OC_PASS > 默认值
# 用法示例:
#   python ssh_exec.py "cmd1" "cmd2"                      # 连默认设备(192.168.7.51)
#   python ssh_exec.py -H 192.168.7.50 "cmd"              # 指定设备
#   OC_HOST=192.168.7.50 OC_PASS=xxx python ssh_exec.py "cmd"   # 环境变量方式
DEFAULT_HOST = "192.168.7.51"
DEFAULT_USER = "root"
DEFAULT_PASS = "demon3434"

args = sys.argv[1:]
HOST = None
if args and args[0] == "-H":
    if len(args) < 2:
        print("用法: ssh_exec.py [-H 主机IP] '命令1' '命令2' ...", file=sys.stderr)
        sys.exit(2)
    HOST = args[1]
    args = args[2:]

HOST = HOST or os.environ.get("OC_HOST", DEFAULT_HOST)
USER = os.environ.get("OC_USER", DEFAULT_USER)
PASSWORD = os.environ.get("OC_PASS", DEFAULT_PASS)

def run(cmd, timeout=900):
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    try:
        client.connect(HOST, username=USER, password=PASSWORD, timeout=15, banner_timeout=30)
        stdin, stdout, stderr = client.exec_command(cmd, timeout=timeout)
        out = stdout.read().decode("utf-8", errors="replace").strip()
        err = stderr.read().decode("utf-8", errors="replace").strip()
        code = stdout.channel.recv_exit_status()
        return code, out, err
    finally:
        client.close()

if __name__ == "__main__":
    cmds = args
    if not cmds:
        print(f"用法: ssh_exec.py [-H 主机IP] '命令1' '命令2' ... (默认主机 {DEFAULT_HOST})", file=sys.stderr)
        sys.exit(2)
    print(f"[目标设备 {HOST}]")
    for cmd in cmds:
        code, out, err = run(cmd)
        print(f"$ {cmd}")
        print(f"[exit {code}]")
        if out:
            print(out)
        if err:
            print(f"[stderr] {err}")
        print("-" * 60)
