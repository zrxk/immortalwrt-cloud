#!/usr/bin/env bash
# GitHub Actions 运行器磁盘清理：官方 ubuntu-latest 默认只剩 ~14G，清理后约 30G+。
set -euxo pipefail

sudo apt-get clean
sudo rm -rf \
	/usr/share/dotnet \
	/usr/local/lib/android \
	/opt/ghc \
	/opt/hostedtoolcache/CodeQL \
	/usr/local/share/boost \
	/usr/local/share/powershell \
	/usr/share/swift \
	/opt/az \
	/usr/local/lib/node_modules

# 可选：清理 docker 镜像（构建镜像不需要 docker）
if command -v docker >/dev/null 2>&1; then
	sudo docker image prune -af || true
fi

df -h /
