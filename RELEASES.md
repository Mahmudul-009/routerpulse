# RouterPulse release archive

All artifacts available in the local build output are preserved in [`dist/releases/`](dist/releases/). Each APK has its matching source archive. Revision r1's source archive was originally unnumbered and is stored under the r1 filename here.

## Historical builds

| Revision | APK | Source archive |
| --- | --- | --- |
| r1 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r1.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r1.tar.gz) |
| r2 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r2.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r2.tar.gz) |
| r3 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r3.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r3.tar.gz) |
| r4 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r4.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r4.tar.gz) |
| r5 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r5.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r5.tar.gz) |
| r6 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r6.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r6.tar.gz) |
| r7 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r7.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r7.tar.gz) |
| r8 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r8.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r8.tar.gz) |
| r9 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r9.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r9.tar.gz) |
| r10 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r10.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r10.tar.gz) |
| r11 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r11.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r11.tar.gz) |
| r12 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r12.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r12.tar.gz) |
| r13 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r13.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r13.tar.gz) |
| r14 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r14.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r14.tar.gz) |
| r15 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r15.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r15.tar.gz) |
| r16 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r16.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r16.tar.gz) |
| r17 | [APK](dist/releases/luci-app-routerpulse-1.0.0-r17.apk) | [Source](dist/releases/routerpulse-openwrt-source-1.0.0-r17.tar.gz) |

## Feature milestones

- r8 introduced five-minute traffic sampling, device usage ranking, and traffic timeline.
- r9 introduced connection history/alerts, WAN outage records, interface health, and support bundles.
- r10 added RouterPulse as the preferred LuCI landing page.
- r11 added persistent sampling history and 31-day retention.
- r16 fixed reporting and application of manual WAN-block rules.
- r17 detects the configured LAN interface instead of assuming `br-lan`; its APK was built with the OpenWrt 25.12.6 ramips/mt7621 SDK.

Earlier revisions are retained as supplied build artifacts. Detailed per-revision notes were not present for every historical revision; see the corresponding source archive for its exact files.

