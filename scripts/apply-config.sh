#!/usr/bin/env bash
# 生成 .config：base.config + configs/packages.txt + 手动触发的 extra_packages。
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK_DIR="${WORK_DIR:-$REPO_ROOT/immortalwrt}"
BASE_CONFIG="$REPO_ROOT/configs/base.config"
PACKAGES_FILE="$REPO_ROOT/configs/packages.txt"

log() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }

[ -d "$WORK_DIR" ] || { echo "ERROR: 构建目录不存在：$WORK_DIR" >&2; exit 1; }
cd "$WORK_DIR"

log "写入基础配置 configs/base.config"
cp -f "$BASE_CONFIG" .config

apply_pkg_line() {
	local raw="$1"
	# 去掉注释与空白
	raw="${raw%%#*}"
	raw="$(printf '%s' "$raw" | tr -d '[:space:]')"
	[ -n "$raw" ] || return 0
	case "$raw" in
		-*) printf '# CONFIG_PACKAGE_%s is not set\n' "${raw#-}" >> .config ;;
		*)  printf 'CONFIG_PACKAGE_%s=y\n' "$raw" >> .config ;;
	esac
}

if [ -f "$PACKAGES_FILE" ]; then
	log "应用 configs/packages.txt"
	while IFS= read -r line || [ -n "$line" ]; do
		apply_pkg_line "$line"
	done < "$PACKAGES_FILE"
fi

if [ -n "${EXTRA_PACKAGES:-}" ]; then
	log "应用本次手动输入：${EXTRA_PACKAGES}"
	while IFS= read -r pkg; do
		apply_pkg_line "$pkg"
	done < <(printf '%s' "$EXTRA_PACKAGES" | tr ',;' '\n' | tr -s '[:space:]' '\n' | sed '/^$/d')
fi

log "执行 make defconfig"
make defconfig

log "校验关键选项"
missing=0
while IFS= read -r pkg; do
	case "$pkg" in ''|'#'*) continue ;; esac
	if ! grep -qxF "CONFIG_PACKAGE_${pkg}=y" .config; then
		echo "  MISSING  CONFIG_PACKAGE_${pkg}=y" >&2
		missing=$((missing + 1))
	fi
done < "$REPO_ROOT/scripts/required-packages.txt"

if ! grep -q '^CONFIG_TARGET_DEVICE_x86_64_DEVICE_generic=y$' .config; then
	echo "  MISSING  CONFIG_TARGET_DEVICE_x86_64_DEVICE_generic=y（目标不是 x86/64 generic）" >&2
	missing=$((missing + 1))
fi

if [ "$missing" -ne 0 ]; then
	echo "" >&2
	echo "ERROR: 有 ${missing} 个关键选项未生效。" >&2
	echo "       通常是对应插件仓库/feeds 拉取失败，或该包在当前源码 ref 中不存在。" >&2
	echo "       可查看上方 make defconfig 的警告，或在 menuconfig 中重新选择。" >&2
	exit 1
fi

echo ""
echo "  目标      : $(grep -E '^CONFIG_TARGET_BOARD=' .config | cut -d'"' -f2) / $(grep -E '^CONFIG_TARGET_SUBTARGET=' .config | cut -d'"' -f2)"
echo "  passwall  : $(grep -E '^CONFIG_PACKAGE_luci-app-passwall=' .config | cut -d= -f2)"
echo "  passwall2 : $(grep -E '^CONFIG_PACKAGE_luci-app-passwall2=' .config | cut -d= -f2)"
echo "  argon     : $(grep -E '^CONFIG_PACKAGE_luci-theme-argon=' .config | cut -d= -f2)"
echo "  adguardhome: $(grep -E '^CONFIG_PACKAGE_luci-app-adguardhome=' .config | cut -d= -f2)"
echo "  vlmcsd    : $(grep -E '^CONFIG_PACKAGE_luci-app-vlmcsd=' .config | cut -d= -f2)"
echo "  启用包数量: $(grep -cE '^CONFIG_PACKAGE_[A-Za-z0-9_.+-]+=y$' .config)"
echo ""
