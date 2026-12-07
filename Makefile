# Copyright (C) 2018-2024 OpenWrt luci-app-adguardhome contributors
#
# This is free software, licensed under the Apache License, Version 2.0 .
#

include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-adguardhome
PKG_MAINTAINER:=kenzok8
PKG_VERSION:=1.0
PKG_RELEASE:=11

LUCI_TITLE:=LuCI app for AdGuardHome
LUCI_PKGARCH:=all
# UI-only package: the AdGuardHome core binary is NOT built into the firmware.
# It is downloaded at runtime by /usr/share/AdGuardHome/update_core.sh, so we
# must not depend on the feeds 'adguardhome' binary package (which the CI diy
# script removes). A conditional dependency here made the package scanner warn
# "dependency on 'adguardhome', which does not exist" and could fail the build
# if the removed INCLUDE_binary option were enabled.
LUCI_DEPENDS:=+ca-certs +curl +wget-ssl
# luci-compat only exists in ucode-based LuCI (24.10+)
ifneq ($(wildcard $(TOPDIR)/feeds/luci/luci-compat/Makefile),)
  LUCI_DEPENDS+= +luci-compat
endif
LUCI_DESCRIPTION:=LuCI support for AdGuardHome

define Package/luci-app-adguardhome/conffiles
/usr/share/AdGuardHome/links.txt
/etc/config/AdGuardHome
/etc/AdGuardHome.yaml
endef

define Package/luci-app-adguardhome/postinst
#!/bin/sh
	# Stop and disable the lowercase /etc/init.d/adguardhome that ships
	# with the adguardhome binary package, so it can not race the LuCI
	# app's /etc/init.d/AdGuardHome (issue #254).
	if [ -x /etc/init.d/adguardhome ] && [ -x /etc/init.d/AdGuardHome ]; then
		/etc/init.d/adguardhome stop    >/dev/null 2>&1
		/etc/init.d/adguardhome disable >/dev/null 2>&1
	fi
	/etc/init.d/AdGuardHome enable >/dev/null 2>&1
	enable="$(uci get AdGuardHome.AdGuardHome.enabled 2>/dev/null)"
	[ "$enable" = "1" ] && /etc/init.d/AdGuardHome reload >/dev/null 2>&1
	rm -f /tmp/luci-indexcache
	rm -f /tmp/luci-modulecache/* 2>/dev/null
exit 0
endef

define Package/luci-app-adguardhome/prerm
#!/bin/sh
if [ -z "$${IPKG_INSTROOT}" ]; then
	/etc/init.d/AdGuardHome disable >/dev/null 2>&1
	/etc/init.d/AdGuardHome stop >/dev/null 2>&1
	ucitrack_del() {
		local name="$1"
		local track="$(uci show ucitrack 2>/dev/null | grep -F "$name\." | head -1)"
		[ -n "$track" ] && uci -q del "$track" 2>/dev/null
	}
	ucitrack_del "AdGuardHome"
	[ -n "$(uci show ucitrack 2>/dev/null | grep -c 'AdGuardHome')" ] || true
	uci commit ucitrack 2>/dev/null
fi
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
$(eval $(call BuildPackage,luci-app-adguardhome))
