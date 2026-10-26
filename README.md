# OpenWrt cloudflared releases

Automated builds of the official OpenWrt `cloudflared` package. Every 12 hours,
the workflow resolves the latest Cloudflare release and the latest stable OpenWrt
release in the `25.12.x` series, then builds a release when either changes.

## Supported targets

| OpenWrt release | SDK target | Package architecture |
| --- | --- | --- |
| latest 25.12.x | `mediatek/filogic` | `aarch64_cortex-a53` |
| latest 25.12.x | `ipq40xx/generic` | `arm_cortex-a7_neon-vfpv4` |

The package intentionally keeps the stock package name, `cloudflared`. It
therefore replaces OpenWrt's older package while keeping its UCI configuration,
procd service, and the official `luci-app-cloudflared` package unchanged.

The installed APK package name is `cloudflared`. Release assets include the
OpenWrt version and package architecture, for example
`cloudflared_2026.7.2-r1_openwrt-25.12.6_aarch64_cortex-a53.apk`.

Release tags and titles use only the Cloudflare version, e.g. `2026.10.4`.
Release notes contain per-target download and install commands. Configure targets
in `BUILD_TARGETS` in `.github/workflows/release.yml`; newer OpenWrt builds are
uploaded to the same Cloudflare release.

## Manual installation

Download only the APK matching your OpenWrt version and architecture from a
release, then install it over SSH:

```sh
cd /tmp
apk add --upgrade --allow-untrusted ./cloudflared_*.apk
/etc/init.d/cloudflared restart
```

`--allow-untrusted` is required because release assets are not yet signed as an
APK repository. GitHub releases are used for manual installation only; adding
an APK repository can be added later for automatic upgrades.
