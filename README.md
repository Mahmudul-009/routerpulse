# RouterPulse

RouterPulse is a lightweight LuCI dashboard and monitoring package for OpenWrt. It combines WAN/system status, per-device traffic accounting, traffic history, device access controls, and basic ISP diagnostics in one page.

## Compatibility

| Item | Supported / known value |
| --- | --- |
| Build used for the included APK | OpenWrt 25.12.6 SDK, `ramips/mt7621` |
| Reference router | Cudy X6 v2 (`ramips/mt7621`) |
| Package architecture | `all` (architecture-independent Lua, shell, and web assets) |
| Package version in this repository | `1.0.0-r17` |
| Package format | OpenWrt 25.12 `.apk` |

The included APK was built with the official OpenWrt 25.12.6 `ramips/mt7621` SDK. The package is marked `all` because it contains no target-specific executable; it is intended to work on OpenWrt 25.12.6 devices of any CPU architecture that provide the declared dependencies and standard `lan`/`wan` network interfaces. LAN bridge names are detected from the router configuration. Individual models and vendor firmware builds have not all been tested, and hardware-specific readings depend on what each router exposes. It is not a universal package for every OpenWrt version or third-party firmware.

## Features

- Live WAN receive/transmit chart, WAN protocol, interface, address, state, and uptime.
- System uptime/load, CPU and memory history, per-core usage, and temperature sensors when the device exposes them.
- Ping latency, jitter, packet loss, download-loaded latency estimate, ISP name/ASN lookup, and hourly score history.
- Device list and traffic accounting through `nlbwmon`, plus five-minute traffic samples, device usage ranking, and traffic timeline with a rolling 31-day history.
- Family controls to block or restore a device's WAN access using its MAC address and the detected WAN interface.
- Connection alerts and online/offline history, WAN outage and recovery records, interface counters/link speed when exposed, and a downloadable support bundle.
- Optional vnStat totals and compressed backups every 12 hours. CLI helpers: `vnstat_backup` and `vnstat_restore`.
- LuCI landing-page integration after login.

Some measurements depend on router hardware or optional services. Missing sensors, vnStat/adblock data, or unsupported link-speed information are shown as unavailable rather than invented. `nlbwmon` history from before RouterPulse sampling started is not backfilled into RouterPulse's own ranking/timeline.

## Dependencies

The package declares these OpenWrt dependencies in `Makefile`:

- `luci-base`
- `rpcd`
- `jsonfilter`
- `gzip`
- `tar`
- `firewall4`
- `nlbwmon`

The package manager installs declared dependencies when compatible repositories are configured. Available storage and package-feed compatibility can vary by firmware image.

## Install the included APK

Copy `dist/releases/luci-app-routerpulse-1.0.0-r17.apk` to a router running the compatible target above. From the directory containing the APK, install it with:

```sh
apk add --allow-untrusted ./luci-app-routerpulse-1.0.0-r17.apk
```

Then open LuCI and select **Status → RouterPulse** (or use the RouterPulse landing page if your firmware redirects there). Refresh the browser if cached page assets appear stale. Installation starts/enables the RouterPulse service; no router credentials are stored in this repository.

## Install from a phone or PC

Download the APK from the [r17 release](https://github.com/Mahmudul-009/routerpulse/releases/tag/1.0.0-r17) to your device first. These commands require OpenWrt 25.12 or a compatible build with the `apk` package manager.

### Android with Termux

In Termux, install SSH tools and allow access to phone storage:

```sh
pkg update
pkg install openssh
termux-setup-storage
```

Then copy the downloaded APK from Android's Download folder to the router and install it:

```sh
scp /sdcard/Download/luci-app-routerpulse-1.0.0-r17.apk root@192.168.1.1:/tmp/
ssh root@192.168.1.1 'apk add --allow-untrusted /tmp/luci-app-routerpulse-1.0.0-r17.apk'
```

Replace `192.168.1.1` with the router's address. The router must be reachable from the phone and SSH/Dropbear must be enabled. Enter the router's root password when prompted.

### Android with Termius

Download the APK to the phone. In Termius, connect to the router over SSH/SFTP (host: router IP, username: `root`). Upload the APK to `/tmp/`, open the host's SSH terminal, then run:

```sh
apk add --allow-untrusted /tmp/luci-app-routerpulse-1.0.0-r17.apk
```

### Windows PC terminal

Download the APK to the PC. In PowerShell or Windows Terminal, run:

```powershell
scp .\luci-app-routerpulse-1.0.0-r17.apk root@192.168.1.1:/tmp/
ssh root@192.168.1.1 "apk add --allow-untrusted /tmp/luci-app-routerpulse-1.0.0-r17.apk"
```

Change the IP if needed. Windows OpenSSH Client and router SSH access are required. You can also use another SCP/SFTP client to upload the APK to `/tmp/`, then run the install command in the router's SSH terminal.

## Build from source

Build on Linux with the official OpenWrt 25.12.6 SDK for `ramips/mt7621`. The expected SDK archive name is:

```text
openwrt-sdk-25.12.6-ramips-mt7621_gcc-14.3.0_musl.Linux-x86_64.tar.zst
```

After extracting the SDK:

```sh
cp -a routerpulse "$SDK_DIR/package/luci-app-routerpulse"
cd "$SDK_DIR"
make package/luci-app-routerpulse/compile V=s
```

The generated package should be in `bin/packages/mipsel_24kc/base/`. OpenWrt SDK configuration and package feeds must match the target release. The repository's `dist/` folder contains all available historical builds and a current r17 source archive; source remains directly browsable in this repository.

## Operation and limitations

- Device accounting and hourly/daily history begin after monitoring is enabled; previous traffic is not reconstructed.
- Quota enforcement may take up to one minute to apply. Speed limits use IPv4 nftables byte-rate policing, which drops traffic above the configured rate and is not smooth SQM shaping.
- Family controls identify clients by MAC address. A client deliberately changing/spoofing its MAC can evade a MAC-based block; per-device Wi-Fi credentials or 802.1X provide stronger identity.
- ISP scoring and loaded-latency results are estimates from active probes. Probe destination and internet conditions can affect the results.
- Support bundles include network diagnostics, the public IP, and local device identifiers. Review the downloaded report before sharing it.
- RouterPulse has been built for the listed SDK target. The maintainer has not remotely accessed or installed it on a user's router as part of preparing this repository.

## Release files

- [OpenWrt APK](dist/releases/luci-app-routerpulse-1.0.0-r17.apk)
- [Source archive](dist/releases/routerpulse-openwrt-source-1.0.0-r17.tar.gz)

## Project structure

- `Makefile` — OpenWrt package metadata, dependencies, and install hooks.
- `luasrc/` — LuCI controller and dashboard template.
- `htdocs/` — browser-side dashboard assets.
- `root/` — service, monitor, sampler, firewall enforcement, config, and CLI scripts.
- `dist/releases/` — prebuilt r17 package, source archive, and historical package revisions.

## License

No license file is currently included. Unless the maintainer adds a license, the source is available for inspection on GitHub but redistribution or modification rights are not granted by this repository.

## Support and bug reports

When reporting a problem, include your OpenWrt version, router model, package revision, and the exact error message. A support bundle can help diagnose issues; remove public IP addresses and device identifiers first if you do not want to share them.

