#!/usr/bin/env bash
# 准备 ImmortalWrt 构建源码树：拉源码、装 feeds、拉第三方插件、应用定制。
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SOURCE_REF="${SOURCE_REF:-v25.12.0}"
SOURCE_URL="${SOURCE_URL:-https://github.com/immortalwrt/immortalwrt.git}"
WORK_DIR="${WORK_DIR:-$REPO_ROOT/immortalwrt}"

log()  { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------- 1. 源码
log "1/7 获取 ImmortalWrt 源码 (${SOURCE_REF})"
if [ ! -d "$WORK_DIR/.git" ]; then
	rm -rf "$WORK_DIR"
	git clone --depth 1 --branch "$SOURCE_REF" "$SOURCE_URL" "$WORK_DIR" \
		|| die "源码拉取失败：${SOURCE_URL} @ ${SOURCE_REF}"
else
	log "复用已存在的源码目录 ${WORK_DIR}"
fi
cd "$WORK_DIR"

# ---------------------------------------------------------------- 2. feeds
log "2/7 配置 feeds（追加 kenzok8/small-package）"
if ! grep -qE '^src-git[[:space:]]+smpackage[[:space:]]' feeds.conf.default; then
	echo 'src-git smpackage https://github.com/kenzok8/small-package' >> feeds.conf.default
fi
cat feeds.conf.default

# ---------------------------------------------------------------- 3. 插件仓库
log "3/7 拉取第三方插件仓库"
clone_pkg() {
	local url="$1" dir="$2"
	if [ -d "package/${dir}/.git" ]; then
		log "  已存在 package/${dir}"
		return 0
	fi
	git clone --depth 1 "$url" "package/${dir}" || die "插件仓库拉取失败：${url}"
}

# adguardhome 指定使用 sirpdboy 源（仓库内为 luci-app-adguardhome/ 子目录）
clone_pkg https://github.com/sirpdboy/luci-app-adguardhome.git luci-app-adguardhome
# honk / luci-app-honk / dae / daed / luci-app-daede 全部由 small-package 提供，
# 不再额外克隆第三方 dae 仓库，避免与 smpackage 的同名包冲突。
clone_pkg https://github.com/nikkinikki-org/OpenWrt-nikki.git nikki
clone_pkg https://github.com/wkccd/quickfile.git quickfile

# ---------------------------------------------------------------- 4. feeds 安装
# 本地覆盖包（例如 lucky 3.8.1 官方预编译包），先放入 package/ 以覆盖 feed 同名包
if [ -d "$REPO_ROOT/packages" ]; then
	mkdir -p package
	cp -a "$REPO_ROOT/packages/." package/
	log "注入本地包：$(ls "$REPO_ROOT/packages" | tr '\n' ' ')"
fi

log "4/7 更新并安装 feeds（首次约 5~10 分钟）"
if ! ./scripts/feeds update -a; then
	log "feeds update 首次返回非 0（small-package 中个别 Makefile 索引告警），重试一次"
	./scripts/feeds update -a
fi
if ! ./scripts/feeds install -a; then
	log "feeds install 首次返回非 0，重试一次"
	./scripts/feeds install -a
fi

# feeds 重跑时会跳过已索引的包，这里确保 small-package 的 honk/dae 家族确实已链接
for pkg in honk dae daed luci-app-daede luci-app-honk; do
	if [ ! -e "package/feeds/smpackage/${pkg}" ]; then
		log "补装 small-package 包：${pkg}"
		./scripts/feeds install -f "${pkg}" || die "无法安装 ${pkg}"
	fi
done

# small-package 当前的 honk 包漏提交了 files/update.sh（install 段会引用），从上游补齐
if [ -d feeds/smpackage/honk/files ] && [ ! -f feeds/smpackage/honk/files/update.sh ]; then
	log "补全 honk/files/update.sh（small-package 漏文件）"
	curl -fsSL --retry 3 \
		https://raw.githubusercontent.com/kenzok8/openwrt-honk/main/honk/files/update.sh \
		-o feeds/smpackage/honk/files/update.sh || die "无法下载 honk update.sh"
	chmod 0755 feeds/smpackage/honk/files/update.sh
fi

# ---------------------------------------------------------------- 5. 冲突处理
log "5/7 处理本地插件与 feeds 的重复包"
rm -rf feeds/luci/applications/luci-app-adguardhome

# 本地 package/ 中已存在的包优先，删除 feeds 中同名符号链接，避免 Kconfig 重复定义
python3 - "$WORK_DIR" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
local_names = set()
for makefile in (root / "package").rglob("Makefile"):
    rel = makefile.relative_to(root).as_posix()
    if rel.startswith("package/feeds/"):
        continue
    for match in re.finditer(r"^PKG_NAME\s*:?=\s*(\S+)", makefile.read_text(errors="ignore"), re.M):
        local_names.add(match.group(1))

removed = 0
for link in (root / "package" / "feeds").glob("*/*"):
    if link.name in local_names and link.is_symlink():
        link.unlink()
        removed += 1
        print(f"  remove duplicate feed link: {link.relative_to(root)}")
print(f"  本地包 {len(local_names)} 个，移除重复 feed 链接 {removed} 个")
PY

# 优先使用 small-package 的预编译 tuic-client / shadowsocks-rust：
# 避免 rust 源码编译，也规避 crates.io 解析/网络抖动导致的构建失败
for pkg in tuic-client shadowsocks-rust; do
	if [ -d "feeds/smpackage/$pkg" ]; then
		rm -rf "package/feeds/packages/$pkg"
		mkdir -p package/feeds/smpackage
		ln -sfn "../../../feeds/smpackage/$pkg" "package/feeds/smpackage/$pkg"
		log "使用 small-package 预编译包：${pkg}"
	fi
done

# ---------------------------------------------------------------- 6. 覆盖文件 + 文本定制
log "6/7 从 assets 重新嵌入 passwall logo（替换 assets 后自动生效）"
PASSWALL_ORDER="tcp,udp,dns,haproxy,alicloud,google,github,youtube"
PASSWALL2_ORDER="node,baidu,google,github"
python3 "$REPO_ROOT/scripts/embed-logos.py" \
	"$REPO_ROOT/overrides/luci/applications/luci-app-passwall/luasrc/view/passwall/global/status.htm" \
	"$REPO_ROOT/assets/passwall" "$PASSWALL_ORDER"
if [ -f "$REPO_ROOT/overrides/smpackage/luci-app-passwall/luasrc/view/passwall/global/status.htm" ]; then
	python3 "$REPO_ROOT/scripts/embed-logos.py" \
		"$REPO_ROOT/overrides/smpackage/luci-app-passwall/luasrc/view/passwall/global/status.htm" \
		"$REPO_ROOT/assets/passwall" "$PASSWALL_ORDER"
fi
python3 "$REPO_ROOT/scripts/embed-logos.py" \
	"$REPO_ROOT/overrides/smpackage/luci-app-passwall2/luasrc/view/passwall2/global/status.htm" \
	"$REPO_ROOT/assets/passwall2" "$PASSWALL2_ORDER"

log "6/7 覆盖 passwall / passwall2 状态页（自制 256x256 logo）"
copy_override() {
	local src="$1" dst="$2"
	[ -f "$src" ] || die "缺少覆盖文件：${src}"
	[ -d "$(dirname "$dst")" ] || die "目标目录不存在：$(dirname "$dst")"
	install -m 0644 "$src" "$dst"
	echo "  已覆盖 ${dst#${WORK_DIR}/}"
}
copy_override \
	"$REPO_ROOT/overrides/luci/applications/luci-app-passwall/luasrc/view/passwall/global/status.htm" \
	"feeds/luci/applications/luci-app-passwall/luasrc/view/passwall/global/status.htm"
if [ -d feeds/smpackage/luci-app-passwall/luasrc/view/passwall/global ]; then
	copy_override \
		"$REPO_ROOT/overrides/smpackage/luci-app-passwall/luasrc/view/passwall/global/status.htm" \
		"feeds/smpackage/luci-app-passwall/luasrc/view/passwall/global/status.htm"
fi
copy_override \
	"$REPO_ROOT/overrides/smpackage/luci-app-passwall2/luasrc/view/passwall2/global/status.htm" \
	"feeds/smpackage/luci-app-passwall2/luasrc/view/passwall2/global/status.htm"

# luci-app-ssr-plus 状态栏图片（passwall 静态资源在 feed 中缺失）：img/flags + 改过的 status_bottom.htm
SSR_OVERRIDE="$REPO_ROOT/overrides/smpackage/luci-app-ssr-plus"
SSR_FEED="feeds/smpackage/luci-app-ssr-plus"
if [ -d "$SSR_OVERRIDE" ] && [ -d "$SSR_FEED" ]; then
	mkdir -p "$SSR_FEED/htdocs/luci-static/passwall/img" \
	         "$SSR_FEED/htdocs/luci-static/passwall/flags"
	[ -d "$SSR_OVERRIDE/img" ] && cp -f "$SSR_OVERRIDE"/img/*.png "$SSR_FEED/htdocs/luci-static/passwall/img/"
	[ -d "$SSR_OVERRIDE/flags" ] && cp -f "$SSR_OVERRIDE"/flags/* "$SSR_FEED/htdocs/luci-static/passwall/flags/"
	cp -a "$SSR_OVERRIDE/luasrc/." "$SSR_FEED/luasrc/"
	echo "  已合并 luci-app-ssr-plus 覆盖资源（img/flags/luasrc）"
fi

# Argon 默认背景：使用 overrides 里的 bg1.webp，并让 luci 主题模板引用 webp
ARGON_BG="$REPO_ROOT/overrides/smpackage/luci-theme-argon/htdocs/luci-static/argon/img/bg1.webp"
if [ -f "$ARGON_BG" ]; then
	for theme in feeds/luci/themes/luci-theme-argon feeds/smpackage/luci-theme-argon; do
		img_dir="$theme/htdocs/luci-static/argon/img"
		if [ -d "$img_dir" ]; then
			install -m 0644 "$ARGON_BG" "$img_dir/bg1.webp"
			echo "  已替换 Argon 背景：${theme}"
		fi
	done
	tpl="feeds/luci/themes/luci-theme-argon/ucode/template/themes/argon/sysauth.ut"
	if [ -f "$tpl" ]; then
		sed -i 's|img/bg1\.jpg|img/bg1.webp|' "$tpl"
		echo "  已把 Argon 登录背景模板改为 bg1.webp"
	fi
fi

python3 "$REPO_ROOT/scripts/patch-source.py" "$WORK_DIR"

# ---------------------------------------------------------------- 7. files 覆盖层
log "7/7 注入 files/ 覆盖层"
mkdir -p files
cp -a "$REPO_ROOT/files/." files/

# ---------------------------------------------------------------- 校验
log "校验定制结果"
python3 - "$WORK_DIR" <<'PY'
import base64, re, struct, sys, pathlib
root = pathlib.Path(sys.argv[1])
checks = [
    ("feeds/luci/applications/luci-app-passwall/luasrc/view/passwall/global/status.htm", 8),
    ("feeds/smpackage/luci-app-passwall2/luasrc/view/passwall2/global/status.htm", 4),
]
for rel, expect in checks:
    data = (root / rel).read_bytes()
    imgs = re.findall(rb'<img[^>]*?src=["\']data:image/png;base64,([A-Za-z0-9+/=]+)["\']', data)
    if len(imgs) != expect:
        raise SystemExit(f"ERROR: {rel} 中 logo 数量 {len(imgs)} != {expect}")
    for index, b64 in enumerate(imgs, 1):
        raw = base64.b64decode(b64)
        w, h = struct.unpack(">II", raw[16:24])
        if (w, h) != (256, 256):
            raise SystemExit(f"ERROR: {rel} 第 {index} 个 logo 尺寸 {w}x{h} != 256x256")
    print(f"  OK  {rel}: {len(imgs)} x 256x256 PNG")

cfg = (root / "package/base-files/files/bin/config_generate").read_text(errors="ignore")
assert 'lan) ipad=${ipaddr:-"192.168.1.2"} ;;' in cfg, "LAN IP 未修改"
print("  OK  默认 LAN IP = 192.168.1.2")

for collection in ("luci-light", "luci-nginx"):
    mk = (root / f"feeds/luci/collections/{collection}/Makefile").read_text(errors="ignore")
    assert "+luci-theme-argon" in mk, f"{collection} 默认主题未改为 argon"
print("  OK  luci-light / luci-nginx 默认主题 = argon")
PY

log "源码准备完成：${WORK_DIR}"
