#!/usr/bin/env bash
# 安装 ImmortalWrt 编译依赖（Ubuntu 22.04 / 24.04）。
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

git --version
gcc --version | head -1
