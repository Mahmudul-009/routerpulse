# Changelog

## 1.0.0-r17

- Detect the configured LAN bridge/interface before generating per-device block and speed-limit rules. This fixes devices whose LAN bridge is not named `br-lan`.
- Keep the package architecture-independent and document the OpenWrt 25.12.6 dependency/interface requirements.

## 1.0.0-r16

- Fixed Family controls feedback so a failed firewall update is reported in LuCI.
- Apply manual device blocking through the generated nftables forwarding filter on the detected WAN interface.
- Validate MAC and interface values before generating firewall rules.
- Propagate enforcement/reload errors instead of reporting a successful block when the firewall did not apply it.
- Keep device block limited to WAN access; no traffic shaping is added by this change.
- r16 used the common `br-lan` name in its nftables rules; r17 detects the configured LAN interface.

## Earlier feature milestones

- `r8`: five-minute device/interface traffic sampling, CSV history, device usage ranking, and traffic timeline.
- `r9`: connection alerts, device connection history, WAN outage/recovery records, interface health, and support bundle.
- `r10`: make RouterPulse the preferred LuCI landing page.
- `r11`: persistent traffic sampling state, restore recent samples after reboot, and 31-day rolling retention.
- `r12`–`r15`: subsequent fixes and refinements to the dashboard and monitoring package.

See the corresponding source/package revisions for exact changes in earlier releases.

