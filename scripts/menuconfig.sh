#!/usr/bin/env bash
# 本地（WSL / Linux）打开 menuconfig 自选插件，退出后自动写回 configs/base.config。
# 需要本机已具备 ImmortalWrt 编译依赖，并预留约 3~5 GB 磁盘。
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
export WORK_DIR="${WORK_DIR:-$REPO_ROOT/work}"
export SOURCE_REF="${SOURCE_REF:-v25.12.0}"

echo "==> 准备构建树（首次会拉取约 1.5 GB，请耐心等待）"
bash "$REPO_ROOT/scripts/prepare.sh"

cd "$WORK_DIR"
cp -f "$REPO_ROOT/configs/base.config" .config

echo "==> 应用 packages.txt 并生成初始配置"
bash "$REPO_ROOT/scripts/apply-config.sh" || true

echo "==> 打开 menuconfig（方向键选择，空格勾选，Esc 退出并保存）"
make menuconfig

cp -f .config "$REPO_ROOT/configs/base.config"
echo ""
echo "已写回 configs/base.config，提交并推送即可触发云编译："
echo "  git -C \"$REPO_ROOT\" diff --stat"
echo "  git -C \"$REPO_ROOT\" add configs/base.config && git -C \"$REPO_ROOT\" commit -m 'config: update' && git -C \"$REPO_ROOT\" push"
