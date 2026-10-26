#!/usr/bin/env bash
set -euo pipefail

required_variables=(
  CLOUDFLARED_TAG
  CLOUDFLARED_VERSION
  CLOUDFLARED_SOURCE_HASH
  OPENWRT_VERSION
  SDK_TARGET
  PACKAGE_ARCH
)

for variable in "${required_variables[@]}"; do
  if [[ -z "${!variable:-}" ]]; then
    printf 'Missing required environment variable: %s\n' "$variable" >&2
    exit 2
  fi
done

# Capture setup-go's compiler before OpenWrt replaces PATH with its host tools.
# A command-line make variable overrides the SDK's GO_BIN_PATH assignment and
# is propagated into recursive make calls. Target/cgo settings stay SDK-owned.
# Defer PATH expansion to make so its SDK toolchain directories are retained.
host_go_bin="$(go env GOROOT)/bin"
"${host_go_bin}/go" version

sdk_base="https://downloads.openwrt.org/releases/${OPENWRT_VERSION}/targets/${SDK_TARGET}"
sdk_file="$(curl --fail --location --silent --show-error "${sdk_base}/" | grep -oE 'openwrt-sdk-[^"/]+Linux-x86_64\.tar\.zst' | sort -u | head -n 1 || true)"

if [[ -z "$sdk_file" ]]; then
  printf 'Could not find an SDK archive at %s/\n' "$sdk_base" >&2
  exit 1
fi

curl --fail --location --retry 3 "${sdk_base}/${sdk_file}" --output sdk.tar.zst
tar --zstd -xf sdk.tar.zst

sdk_dir="$(tar --zstd -tf sdk.tar.zst | cut -d / -f 1 | sort -u | head -n 1)"
cd "$sdk_dir"

./scripts/feeds update packages
./scripts/feeds install -p packages cloudflared

package_dir="package/feeds/packages/cloudflared"
makefile="${package_dir}/Makefile"

if [[ ! -f "$makefile" ]]; then
  printf 'Official cloudflared package was not installed at %s\n' "$makefile" >&2
  exit 1
fi

# Keep OpenWrt's package implementation and change only its pinned upstream source.
sed -i \
  -e "s/^PKG_VERSION:=.*/PKG_VERSION:=${CLOUDFLARED_VERSION}/" \
  -e "s/^PKG_HASH:=.*/PKG_HASH:=${CLOUDFLARED_SOURCE_HASH}/" \
  "$makefile"

make defconfig
make "package/feeds/packages/cloudflared/compile" V=s \
  "GO_BIN_PATH=PATH=${host_go_bin}:\$(PATH)"

package_file="$(find bin/packages -type f -name 'cloudflared-*.apk' -print -quit)"
if [[ -z "$package_file" ]]; then
  printf 'cloudflared APK was not produced\n' >&2
  exit 1
fi

mkdir -p ../dist
release_package="cloudflared_${CLOUDFLARED_VERSION}-r1_openwrt-${OPENWRT_VERSION}_${PACKAGE_ARCH}.apk"
cp "$package_file" "../dist/${release_package}"
printf '{"openwrt_version":"%s","sdk_target":"%s","package_arch":"%s","package_file":"%s"}\n' \
  "$OPENWRT_VERSION" "$SDK_TARGET" "$PACKAGE_ARCH" "$release_package" \
  > "../dist/metadata-${PACKAGE_ARCH}.json"
