# Git 同步速查

本仓库的所有命令（PowerShell 友好）。首次推送完成后，日常只需要"四步"循环。

## 0. 前置条件（一次性检查）

```powershell
# git 是否安装
git --version

# 用户身份（如果没设过，会用不到）
git config --global user.name  "demon3434"
git config --global user.email "你的邮箱@example.com"

# 默认分支名（推荐 main）
git config --global init.defaultBranch main
```

> 如果你已经在其他项目里用 GitHub，这一步通常已经配好，跳过即可。

## 1. 首次推送（仅第一次执行）

```bash
cd E:\code\My_WorkBuddy_Skills

# 初始化仓库
git init

# 添加文件（.gitignore 会自动排除 __pycache__ 等）
git add .

# 查看将要提交的文件清单
git status

# 首次提交
git commit -m "onecloud-armbian v1.0: 玩客云刷机 + 一键复刻脚本"

# 添加 GitHub 远程仓库（HTTPS 方式）
git remote add origin https://github.com/demon3434/My_WorkBuddy_Skills.git

# 推送到 main 分支并建立追踪
git push -u origin main
```

> 如果 `git push` 提示需要认证，HTTPS 用 **Personal Access Token (PAT)** 当密码，SSH 用 SSH key。
> 推荐用 PAT：GitHub → Settings → Developer settings → Personal access tokens → 勾选 `repo` 权限生成。

## 2. 日常推送循环（修改后同步）

```bash
cd E:\code\My_WorkBuddy_Skills

# 1. 拉取远端最新（避免冲突）
git pull

# 2. 看改了哪些文件
git status

# 3. 添加并提交
git add .
git commit -m "一句话描述本次改动"

# 4. 推送
git push
```

## 3. 新增第二个技能时

```bash
cd E:\code\My_WorkBuddy_Skills

# 复制技能文件夹进来
mkdir <新技能名>
# (把 SKILL.md / references/ / scripts/ 放进去)

# 添加并提交
git add <新技能名>
git commit -m "add <新技能名> skill"
git push
```

## 4. 打版本标签（推荐，每个技能稳定版）

```bash
# 给当前 commit 打 tag
git tag -a onecloud-armbian-v1.0 -m "onecloud-armbian 稳定版"

# 推送 tag 到远端
git push origin --tags

# 之后查看所有 tag
git tag -l
```

## 5. 在新机器上恢复

```bash
# 克隆整个仓库
git clone https://github.com/demon3434/My_WorkBuddy_Skills.git

# 整目录复制到 WorkBuddy 技能目录
# PowerShell:
Copy-Item -Recurse My_WorkBuddy_Skills\* $env:USERPROFILE\.workbuddy\skills\

# 或只恢复一个技能
Copy-Item -Recurse My_WorkBuddy_Skills\onecloud-armbian $env:USERPROFILE\.workbuddy\skills\
```

## 6. 切换协议（HTTPS ↔ SSH）

如果你之前配了 SSH key 想用 SSH：

```bash
# 查看当前远程地址
git remote -v

# 改成 SSH
git remote set-url origin git@github.com:demon3434/My_WorkBuddy_Skills.git
```

## 7. 出错了怎么办

| 情况 | 解决 |
|------|------|
| `git push` 报 403 | 重新生成 GitHub PAT，用 PAT 当密码 |
| `git push` 报 `non-fast-forward` | 先 `git pull --rebase` 再 `git push` |
| 误提交敏感信息 | 联系 GitHub Support 清历史（已推上去就改不了了） |
| 误删了本地文件 | `git checkout -- <文件>` 恢复 |
| 想撤回最后一次 commit（未推） | `git reset --soft HEAD~1` |

## 8. 不需要本地代理

如果用了 Clash 等代理工具推送 GitHub：

```bash
# 临时给本仓库设置代理（仅本次会话）
git config http.proxy http://127.0.0.1:7890
git config https.proxy http://127.0.0.1:7890

# 用完清除
git config --unset http.proxy
git config --unset https.proxy
```

> 通常 GitHub 直连是通的，**只在被卡时才设代理**。设错了 git 反而走不通。