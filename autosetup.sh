#!/usr/bin/env bash
set -euo pipefail

# ====================== 可配置区域 ======================
# 建议通过环境变量覆盖，或运行时输入
GITHUB_USER="${GITHUB_USER:-lightmon233}"
GIT_NAME="${GIT_NAME:-lightmon}"
GIT_EMAIL="${GIT_EMAIL:-}"                 # 留空，强制用户填写
NVIM_BRANCH="${NVIM_BRANCH:-crostini}"
# =======================================================

echo "=== Crostini 环境初始化脚本 ==="
echo

# 如果没有设置邮箱，则提示输入
if [[ -z "$GIT_EMAIL" ]]; then
    read -rp "请输入你的 Git 邮箱: " GIT_EMAIL
    if [[ -z "$GIT_EMAIL" ]]; then
        echo "错误：必须提供邮箱才能继续"
        exit 1
    fi
fi

read -rp "Git 用户名 [$GIT_NAME]: " input_name
GIT_NAME="${input_name:-$GIT_NAME}"

read -rp "GitHub 用户名 [$GITHUB_USER]: " input_user
GITHUB_USER="${input_user:-$GITHUB_USER}"

read -rp "要创建的分支名 [$NVIM_BRANCH]: " input_branch
NVIM_BRANCH="${input_branch:-$NVIM_BRANCH}"

echo
echo "将使用以下配置："
echo "  GitHub 用户 : $GITHUB_USER"
echo "  Git 用户名  : $GIT_NAME"
echo "  Git 邮箱    : $GIT_EMAIL"
echo "  分支名      : $NVIM_BRANCH"
echo
read -rp "确认开始安装？(Y/n) " confirm
if [[ "${confirm,,}" == "n" ]]; then
    echo "已取消"
    exit 0
fi

echo
echo "=== 1. 更新系统并安装基础工具 ==="
sudo apt update
sudo apt install -y ca-certificates curl gnupg git fastfetch tree-sitter-cli

echo
echo "=== 2. 安装 Neovim (AppImage - arm64) ==="
curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-arm64.appimage
chmod u+x nvim-linux-arm64.appimage

sudo mkdir -p /opt/nvim
sudo mv nvim-linux-arm64.appimage /opt/nvim/nvim

# 写入 PATH
if ! grep -q '/opt/nvim' ~/.bashrc 2>/dev/null; then
    echo 'export PATH="$PATH:/opt/nvim"' >> ~/.bashrc
fi
export PATH="$PATH:/opt/nvim"

echo
echo "=== 3. 安装 Node.js 22 (NodeSource) ==="
curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
sudo apt install -y nodejs

echo
echo "=== 4. 生成 SSH 密钥（如果不存在） ==="
if [[ ! -f ~/.ssh/id_ed25519 ]]; then
    ssh-keygen -t ed25519 -C "$GIT_EMAIL" -f ~/.ssh/id_ed25519 -N ""
    echo
    echo ">>> 请把下面的公钥添加到 GitHub → Settings → SSH and GPG keys："
    echo "--------------------------------------------------------------"
    cat ~/.ssh/id_ed25519.pub
    echo "--------------------------------------------------------------"
    echo
    read -rp "添加完成后按回车继续..."
fi

# 自动添加 github.com 到 known_hosts
mkdir -p ~/.ssh
ssh-keyscan -t ed25519 github.com >> ~/.ssh/known_hosts 2>/dev/null || true

echo
echo "=== 5. 配置 Git 全局信息 ==="
git config --global user.name "$GIT_NAME"
git config --global user.email "$GIT_EMAIL"

echo
echo "=== 6. 克隆仓库 ==="
if [[ ! -d ~/dotfiles ]]; then
    git clone "https://github.com/${GITHUB_USER}/dotfiles.git" ~/dotfiles
else
    echo "~/dotfiles 已存在，跳过克隆"
fi

mkdir -p ~/.config
if [[ ! -d ~/.config/nvim ]]; then
    git clone "https://github.com/${GITHUB_USER}/nvim.git" ~/.config/nvim
else
    echo "~/.config/nvim 已存在，跳过克隆"
fi

echo
echo "=== 7. 配置 nvim 仓库（改为 SSH + 创建分支） ==="
cd ~/.config/nvim

# 改为 SSH
git remote set-url origin "git@github.com:${GITHUB_USER}/nvim.git"

# 创建或切换到指定分支
if git show-ref --verify --quiet "refs/heads/${NVIM_BRANCH}"; then
    git switch "$NVIM_BRANCH"
else
    git switch -c "$NVIM_BRANCH"
fi

# 推送并设置上游（如果远程还没有这个分支会自动创建）
if git ls-remote --exit-code --heads origin "$NVIM_BRANCH" &>/dev/null; then
    echo "远程分支 $NVIM_BRANCH 已存在，执行推送..."
    git push -u origin "$NVIM_BRANCH"
else
    echo "正在创建并推送远程分支 $NVIM_BRANCH ..."
    git push -u origin "$NVIM_BRANCH"
fi

echo
echo "=============================================="
echo " 安装完成！"
echo
echo "请执行以下命令使 PATH 生效："
echo "  source ~/.bashrc"
echo
echo "之后可以测试："
echo "  nvim --version"
echo "  node -v"
echo "  fastfetch"
echo "=============================================="
