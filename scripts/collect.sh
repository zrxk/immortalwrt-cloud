#!/usr/bin/env bash
# 收集镜像与清单到仓库根目录 artifacts/（上传 artifact 用）。
set -uo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK_DIR="${WORK_DIR:-$REPO_ROOT/immortalwrt}"
OUT="$REPO_ROOT/artifacts"
TARGET_DIR="$WORK_DIR/bin/targets/x86/64"

mkdir -p "$OUT"
shopt -s nullglob

if [ -d "$TARGET_DIR" ]; then
	for f in "$TARGET_DIR"/*.img.gz "$TARGET_DIR"/*.vmdk "$TARGET_DIR"/*.qcow2 "$TARGET_DIR"/*.vdi "$TARGET_DIR"/*.manifest "$TARGET_DIR"/*.buildinfo "$TARGET_DIR"/sha256sums; do
		[ -f "$f" ] && cp -f "$f" "$OUT/"
	done
fi

if [ "${UPLOAD_PACKAGES:-false}" = "true" ] && [ -d "$WORK_DIR/bin/packages" ]; then
	tar -C "$WORK_DIR/bin/packages" -czf "$OUT/packages-x86_64.tar.gz" .
fi

if [ -d "$WORK_DIR/bin/targets/x86/64/packages" ] && [ "${UPLOAD_PACKAGES:-false}" = "true" ]; then
	tar -C "$WORK_DIR/bin/targets/x86/64/packages" -czf "$OUT/target-packages-x86_64.tar.gz" . 2>/dev/null || true
fi

if ls "$OUT"/*.img.gz >/dev/null 2>&1 || ls "$OUT"/*.vmdk >/dev/null 2>&1; then
	( cd "$OUT" && { ls ./*.img.gz ./*.vmdk ./*.qcow2 ./*.vdi 2>/dev/null || true; } | xargs -r sha256sum > SHA256SUMS )
fi

echo "---- artifacts ----"
ls -lh "$OUT"
