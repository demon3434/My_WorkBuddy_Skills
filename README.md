# My WorkBuddy Skills

个人 WorkBuddy / CodeBuddy 自建技能仓库。所有内容都是 markdown + 脚本，**与 AI 工具无关**，可以原样迁到任何支持 SKILL.md 风格的 AI（Cursor / Windsurf / Claude Code 等），也可以当纯知识库参考。

## 当前收录

- [`onecloud-armbian/`](onecloud-armbian/) — 玩客云（OneCloud, S805）刷 Armbian 与标准化运维
  - 一键复刻脚本：双源、内核 hold 防 6.12.x 网卡崩、LED 诊断面板、Docker/Portainer、USB 硬盘永久挂载
  - 多设备 SSH 封装（`-H` 参数 / `OC_HOST` 环境变量）
  - 含升级、远程运维、坑位清单三个文档

## 目录约定

```
My_WorkBuddy_Skills/
├── README.md                       本文件
├── GIT_QUICKSTART.md               git 同步命令速查
├── .gitignore                      忽略编译缓存与临时文件
└── <skill-name>/
    ├── SKILL.md                    技能描述 + frontmatter(WorkBuddy 用)
    ├── references/                 教程/坑位/远程运维文档(纯 Markdown,通用)
    └── scripts/                    Bash / Python 脚本(任意 Linux 通用)
```

## 安装到本地

新机器上恢复后，整目录拷到 WorkBuddy 用户技能目录即可生效：

```powershell
# 假设克隆到当前位置
git clone https://github.com/demon3434/My_WorkBuddy_Skills.git
# 整目录复制到 WorkBuddy 技能目录
Copy-Item -Recurse My_WorkBuddy_Skills\* $env:USERPROFILE\.workbuddy\skills\
```

或单个技能：

```powershell
Copy-Item -Recurse My_WorkBuddy_Skills\onecloud-armbian $env:USERPROFILE\.workbuddy\skills\
```