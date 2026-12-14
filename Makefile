include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-routerpulse
PKG_VERSION:=1.0.0
PKG_RELEASE:=17

include $(INCLUDE_DIR)/package.mk
include $(INCLUDE_DIR)/nls.mk

# LuCI is an interpreted package. Files are installed from the source tree.

define Package/luci-app-routerpulse
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=RouterPulse Network Dashboard
  DEPENDS:=+luci-base +rpcd +jsonfilter +gzip +tar +firewall4 +nlbwmon
  PKGARCH:=all
endef

define Package/luci-app-routerpulse/conffiles
/etc/config/routerpulse
endef

define Package/luci-app-routerpulse/description
OpenWrt LuCI dashboard for WAN traffic, device accounting and ISP diagnostics.
endef

define Build/Compile
endef

define Package/luci-app-routerpulse/install
	$(INSTALL_DIR) $(1)/usr/lib/lua/luci/controller $(1)/usr/lib/lua/luci/view/routerpulse $(1)/www/luci-static/resources
	$(INSTALL_DATA) ./luasrc/controller/routerpulse.lua $(1)/usr/lib/lua/luci/controller/routerpulse.lua
	$(INSTALL_DATA) ./luasrc/view/routerpulse/dashboard.htm $(1)/usr/lib/lua/luci/view/routerpulse/dashboard.htm
	$(INSTALL_DATA) ./htdocs/luci-static/resources/routerpulse.js $(1)/www/luci-static/resources/routerpulse.js
	$(INSTALL_DIR) $(1)/usr/sbin $(1)/etc/init.d $(1)/etc/cron.d $(1)/etc/config $(1)/usr/share/rpcd/acl.d
	$(INSTALL_BIN) ./root/usr/sbin/vnstat_backup $(1)/usr/sbin/vnstat_backup
	$(INSTALL_BIN) ./root/usr/sbin/vnstat_restore $(1)/usr/sbin/vnstat_restore
	$(INSTALL_BIN) ./root/usr/sbin/routerpulse_probe $(1)/usr/sbin/routerpulse_probe
	$(INSTALL_BIN) ./root/usr/sbin/routerpulse_traffic_sample $(1)/usr/sbin/routerpulse_traffic_sample
	$(INSTALL_BIN) ./root/usr/sbin/routerpulse_enforce $(1)/usr/sbin/routerpulse_enforce
	$(INSTALL_BIN) ./root/usr/sbin/routerpulse_monitor $(1)/usr/sbin/routerpulse_monitor
	$(INSTALL_BIN) ./root/etc/init.d/routerpulse $(1)/etc/init.d/routerpulse
	$(INSTALL_DATA) ./root/etc/cron.d/routerpulse $(1)/etc/cron.d/routerpulse
	$(INSTALL_CONF) ./root/etc/config/routerpulse $(1)/etc/config/routerpulse
	$(INSTALL_DATA) ./root/usr/share/rpcd/acl.d/luci-app-routerpulse.json $(1)/usr/share/rpcd/acl.d/luci-app-routerpulse.json
endef

define Package/luci-app-routerpulse/postinst
#!/bin/sh
[ -n "$$IPKG_INSTROOT" ] || { /etc/init.d/routerpulse enable; /etc/init.d/routerpulse start; /etc/init.d/cron restart 2>/dev/null || true; }
exit 0
endef

define Package/luci-app-routerpulse/prerm
#!/bin/sh
[ -n "$$IPKG_INSTROOT" ] || { /etc/init.d/routerpulse stop 2>/dev/null || true; /etc/init.d/routerpulse disable 2>/dev/null || true; }
exit 0
endef

$(eval $(call BuildPackage,luci-app-routerpulse))


