#!/usr/bin/env bash
# 安装 ImmortalWrt 编译依赖（Ubuntu 22.04 / 24.04）+ LLVM 21（rust host 使用）。
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

sudo apt-get update -qq
sudo apt-get install -y -qq \
	build-essential \
	ccache \
	clang \
	flex \
	bison \
	g++ \
	gawk \
	gcc-multilib \
	g++-multilib \
	gettext \
	git \
	gnupg \
	libelf-dev \
	libncurses-dev \
	libssl-dev \
	python3-setuptools \
	python3-pip \
	qemu-utils \
	rsync \
	swig \
	time \
	unzip \
	wget \
	zlib1g-dev \
	file

# rust 1.94 的 rust-lang CI LLVM 产物已过期（404），改用系统 LLVM 21（rust 1.94 内置 21.1.8）
CODENAME=$(. /etc/os-release && echo "${VERSION_CODENAME:-noble}")
curl -fsSL --retry 3 https://apt.llvm.org/llvm-snapshot.gpg.key \
	| sudo gpg --dearmor --yes -o /usr/share/keyrings/llvm-apt.gpg
echo "deb [signed-by=/usr/share/keyrings/llvm-apt.gpg] http://apt.llvm.org/${CODENAME}/ llvm-toolchain-${CODENAME}-21 main" \
	| sudo tee /etc/apt/sources.list.d/llvm21.list >/dev/null
sudo apt-get update -qq
sudo apt-get install -y -qq llvm-21-dev clang-21 lld-21

git --version
gcc --version | head -1
/usr/bin/llvm-config-21 --version
