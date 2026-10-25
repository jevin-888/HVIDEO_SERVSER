#!/usr/bin/env bash
set -euo pipefail
# Buildroot rejects inherited Windows PATH entries containing spaces.
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$ROOT/scripts/server-product-check.sh" >/dev/null

SDK="${HVIDEO_RK3566_SDK:-/home/jevin/dms-sdk/rk356x-v1.4.0c-min}"
PKG="$ROOT/release/hvideo-server-0.1.0-linux-aarch64.tar.gz"
OUT="$ROOT/release/hvideo-server-rom-1.0.0-rk3566.img"
BR_OUT="$SDK/buildroot/output/rockchip_dms_rk3566"
TARGET="$BR_OUT/target"
IMAGES="$BR_OUT/images"
FIRMWARE="$SDK/output/firmware"
[[ -x "$SDK/build.sh" || -f "$SDK/build.sh" ]] || { echo "RK3566 SDK not found: $SDK" >&2; exit 1; }
[[ -f "$PKG" ]] || { echo "Build the ARM64 server package first: $PKG" >&2; exit 1; }

WORK="$(mktemp -d)"
CONFIG_BACKUP="$WORK/config"
OVERLAY="$WORK/overlay"
cleanup() {
  if [[ -f "$CONFIG_BACKUP" ]]; then cp -f "$CONFIG_BACKUP" "$BR_OUT/.config"; fi
  rm -rf "$WORK"
}
trap cleanup EXIT

cp -f "$BR_OUT/.config" "$CONFIG_BACKUP"
mkdir -p "$OVERLAY/opt/hvideo-server" "$OVERLAY/etc/init.d" "$OVERLAY/usr/share/hvideo"
tar -xzf "$PKG" -C "$WORK"
PACKAGE_DIR="$WORK/hvideo-server-0.1.0-linux-aarch64"
cp -a "$PACKAGE_DIR/." "$OVERLAY/opt/hvideo-server/"
install -m 755 "$ROOT/scripts/S99hvideo-server" "$OVERLAY/etc/init.d/S99hvideo-server"
install -m 644 "$ROOT/resources/boot/bootanimation-108.zip" "$OVERLAY/usr/share/hvideo/bootanimation.zip"
cat > "$OVERLAY/etc/hvideo-product" <<'EOF'
PRODUCT=hvideo-server-standalone
ROLE=karaoke-server
BOOT_ANIMATION=/usr/share/hvideo/bootanimation.zip
EOF

# Reuse only the board/kernel configuration from the SDK. The product package
# and startup identity are replaced here; distributed-matrix is explicitly off.
sed -i \
  -e 's#^BR2_ROOTFS_OVERLAY=.*#BR2_ROOTFS_OVERLAY="'"$OVERLAY"'"#' \
  -e 's#^BR2_TARGET_GENERIC_HOSTNAME=.*#BR2_TARGET_GENERIC_HOSTNAME="hvideo-server"#' \
  -e 's#^BR2_TARGET_GENERIC_ISSUE=.*#BR2_TARGET_GENERIC_ISSUE="HVideo Standalone Karaoke Server"#' \
  -e 's#^BR2_PACKAGE_DISTRIBUTED_MATRIX=.*#BR2_PACKAGE_DISTRIBUTED_MATRIX=n#' \
  "$BR_OUT/.config"
grep -q '^BR2_PACKAGE_DISTRIBUTED_MATRIX=n$' "$BR_OUT/.config"
rm -rf "$TARGET/usr/share/distributed_matrix" "$TARGET/etc/distributed_matrix"
rm -f "$TARGET/usr/bin/distributed-matrix" "$TARGET/etc/init.d/S99distributed-matrix" \
  "$TARGET/etc/init.d/S05oled-guard" "$TARGET/etc/default/distributed-matrix"
make -C "$SDK/buildroot" O="$BR_OUT" olddefconfig
rm -f "$TARGET/usr/bin/distributed-matrix" "$TARGET/etc/init.d/S99distributed-matrix" \
  "$TARGET/etc/init.d/S05oled-guard" "$TARGET/etc/default/distributed-matrix"
make -C "$SDK/buildroot" O="$BR_OUT" \
  BR2_PACKAGE_DISTRIBUTED_MATRIX=n BR2_ROOTFS_OVERLAY="$OVERLAY" \
  BR2_TARGET_GENERIC_HOSTNAME=hvideo-server \
  BR2_TARGET_GENERIC_ISSUE="HVideo Standalone Karaoke Server" \
  -j"$(nproc)"

# Vendor build hooks reload their DMS config while packing. Stamp the final
# target after Buildroot completes so the shipped filesystem has server identity.
rsync -a "$OVERLAY/" "$TARGET/"
printf 'hvideo-server\n' > "$TARGET/etc/hostname"
printf 'HVideo Standalone Karaoke Server\n' > "$TARGET/etc/issue"
rm -rf "$TARGET/usr/share/distributed_matrix" "$TARGET/etc/distributed_matrix"
rm -f "$TARGET/usr/bin/distributed-matrix" "$TARGET/etc/init.d/S99distributed-matrix" \
  "$TARGET/etc/init.d/S05oled-guard" "$TARGET/etc/default/distributed-matrix"
if find "$TARGET" -iname '*distributed*' -print -quit | grep -q .; then
  echo 'Distributed Matrix files remain in server rootfs' >&2
  exit 1
fi
rm -f "$IMAGES/rootfs.ext2" "$IMAGES/rootfs.ext4" "$IMAGES/rootfs.tar"
make -C "$SDK/buildroot" O="$BR_OUT" rootfs-ext2
if [[ -e "$FIRMWARE/rootfs.img" && ! "$FIRMWARE/rootfs.img" -ef "$IMAGES/rootfs.ext2" ]]; then
  ln -sfn "$IMAGES/rootfs.ext2" "$FIRMWARE/rootfs.img"
fi
(
  cd "$SDK"
  ./build.sh updateimg
)
mkdir -p "$(dirname "$OUT")"
cp -f "$FIRMWARE/update.img" "$OUT"
sha256sum "$OUT" > "$OUT.sha256"
{
  echo "PRODUCT=hvideo-server-standalone"
  echo "ROLE=karaoke-server"
  echo "ARCH=aarch64"
  echo "ROM=$OUT"
  echo "BOOT_ANIMATION_SHA256=$(sha256sum "$ROOT/resources/boot/bootanimation-108.zip" | awk '{print $1}')"
  echo "ROM_SHA256=$(sha256sum "$OUT" | awk '{print $1}')"
  echo "DISTRIBUTED_MATRIX=absent"
} > "$OUT.manifest"
printf '%s\n' "$OUT"
