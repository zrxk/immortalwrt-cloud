# SPDX-License-Identifier: MIT
#
# Lucky 3.8.1 官方预编译包（lucky666.cn），仅 x86_64。
# 使用官方 ipk（tar.gz 包装的 deb 结构）里的二进制、init 与默认配置，
# 避免 feed 中 3.5.0 旧核心与新版 init 脚本不匹配导致的
# "Cannot safely read base configuration" 问题。

include $(TOPDIR)/rules.mk

PKG_NAME:=lucky
PKG_VERSION:=3.8.1
PKG_RELEASE:=1

PKG_SOURCE:=lucky_$(PKG_VERSION)-1_x86_64.ipk
PKG_SOURCE_URL:=https://github.com/zrxk/immortalwrt-cloud/releases/download/lucky-3.8.1/
PKG_HASH:=b4c608807b36cf80e50ba0a55491337fbd2c2330a71a5bce1c6ca8b3daf2f7a8
PKG_BUILD_DIR:=$(BUILD_DIR)/$(PKG_NAME)-$(PKG_VERSION)
PKGARCH:=x86_64

PKG_LICENSE:=MIT
PKG_LICENSE_FILES:=LICENSE
PKG_MAINTAINER:=GDY666 <gdy666@foxmail.com>

include $(INCLUDE_DIR)/package.mk

define Package/$(PKG_NAME)
	SECTION:=net
	CATEGORY:=Network
	TITLE:=Lucky (dynamic DNS / reverse proxy / socat)
	DEPENDS:=@x86_64
	URL:=https://lucky666.cn
endef

define Package/$(PKG_NAME)/description
  Lucky 3.8.1 official prebuilt package (x86_64).
  DDNS, reverse proxy, port forwarding, wake-on-lan and more.
endef

define Package/$(PKG_NAME)/conffiles
/etc/config/lucky
endef

define Build/Prepare
	mkdir -p $(PKG_BUILD_DIR)/root
	$(TAR) -xzf $(DL_DIR)/$(PKG_SOURCE) -C $(PKG_BUILD_DIR)
	$(TAR) -xzf $(PKG_BUILD_DIR)/data.tar.gz -C $(PKG_BUILD_DIR)/root
endef

define Build/Compile
endef

define Package/$(PKG_NAME)/install
	$(CP) $(PKG_BUILD_DIR)/root/. $(1)/
endef

$(eval $(call BuildPackage,$(PKG_NAME)))
