#!/bin/bash
set -e
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
TARGET_DIR="$HOME/.openclaw/skills/agile-squad"

echo "🔗 正在安全挂载敏捷团队核心模块..."
mkdir -p "$TARGET_DIR"

# 精准全量同步，剔除污染风险
rsync -av --exclude='.git' "$SCRIPT_DIR/" "$TARGET_DIR/"

echo "✅ 挂载成功！系统已部署至：$TARGET_DIR"
