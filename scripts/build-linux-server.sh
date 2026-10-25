#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
"$ROOT/scripts/server-product-check.sh" >/dev/null
[[ "$(uname -s)" == Linux ]] || { echo 'Build this package on Linux.' >&2; exit 1; }
TARGET=""
BUILDROOT_HOST=""
while (($#)); do
  case "$1" in
    --target|--buildroot-host)
      (($# >= 2)) || { echo "Missing value for $1" >&2; exit 1; }
      if [[ "$1" == --target ]]; then TARGET="$2"; else BUILDROOT_HOST="$2"; fi
      shift 2 ;;
    *) echo "Usage: $0 [--target <Linux Rust target>] [--buildroot-host <Buildroot host directory>]" >&2; exit 1 ;;
  esac
done
if [[ -n "$BUILDROOT_HOST" ]]; then
  [[ "$TARGET" == aarch64-unknown-linux-gnu ]] || { echo 'Buildroot support requires --target aarch64-unknown-linux-gnu.' >&2; exit 1; }
  BUILDROOT_HOST="$(cd "$BUILDROOT_HOST" && pwd)"
  CROSS="$BUILDROOT_HOST/bin/aarch64-buildroot-linux-gnu"
  SYSROOT="$BUILDROOT_HOST/aarch64-buildroot-linux-gnu/sysroot"
  [[ -x "$CROSS-gcc" && -f "$SYSROOT/usr/include/openssl/ssl.h" ]] || { echo 'Buildroot compiler or OpenSSL headers missing.' >&2; exit 1; }
  export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="$CROSS-gcc"
  export CC_aarch64_unknown_linux_gnu="$CROSS-gcc"
  export AR_aarch64_unknown_linux_gnu="$CROSS-ar"
  export AARCH64_UNKNOWN_LINUX_GNU_OPENSSL_DIR="$SYSROOT/usr"
  export PKG_CONFIG_SYSROOT_DIR_aarch64_unknown_linux_gnu="$SYSROOT"
  export PKG_CONFIG_LIBDIR_aarch64_unknown_linux_gnu="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
fi
BUILD_ARGS=()
SERVER_TARGET_DIR="${CARGO_TARGET_DIR:-$ROOT/target}"
WATCHDOG_TARGET_DIR="${CARGO_TARGET_DIR:-$ROOT/watchdog/target}"
if [[ -n "$TARGET" ]]; then
  [[ "$TARGET" == *-linux-* ]] || { echo 'Expected a Linux Rust target.' >&2; exit 1; }
  BUILD_ARGS+=(--target "$TARGET")
  SERVER_TARGET_DIR="$SERVER_TARGET_DIR/$TARGET"
  WATCHDOG_TARGET_DIR="$WATCHDOG_TARGET_DIR/$TARGET"
  ARCH="${TARGET%%-*}"
else
  ARCH="$(rustc -vV | sed -n 's/^host: \([^-]*\)-.*/\1/p')"
fi
cargo build --release --locked "${BUILD_ARGS[@]}" --bin hvideo-server
cargo build --release --locked "${BUILD_ARGS[@]}" --manifest-path watchdog/Cargo.toml
VERSION="$(awk '
  { sub(/\r$/, "") }
  $0 == "[package]" { in_package = 1; next }
  in_package && /^\[/ { exit }
  in_package && /^version[[:space:]]*=/ {
    split($0, parts, "\"")
    print parts[2]
    exit
  }
' Cargo.toml)"
[[ -n "$VERSION" ]] || { echo 'Unable to read package version from Cargo.toml.' >&2; exit 1; }
NAME="hvideo-server-${VERSION}-linux-$ARCH"
STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT
PACKAGE="$STAGING/$NAME"
mkdir -p "$PACKAGE/static" "$ROOT/release"
cp "$SERVER_TARGET_DIR/release/hvideo-server" "$WATCHDOG_TARGET_DIR/release/hvideo-watchdog" "$PACKAGE/"
install -m 644 "$ROOT/resources/boot/bootanimation-108.zip" "$PACKAGE/bootanimation.zip"
cat > "$PACKAGE/PRODUCT.txt" <<'EOF'
PRODUCT=hvideo-server-standalone
ROLE=karaoke-server
BOOT_ANIMATION=bootanimation.zip (1920x512, 24fps, copied from H6_POR 192.168.2.108)
This package is independent of Distributed Matrix System.
EOF
cp config.json "$PACKAGE/"
cp -R migrations nginx "$PACKAGE/"
for dir in admin assets cashier libs vod_song; do
  cp -R "static/$dir" "$PACKAGE/static/"
done
sed -e 's/\r$//' \
    -e 's/^host = "[^"]*"$/host = "SELECT_LOCAL_IPV4"/' \
    -e 's#^media_root = "[^"]*"$#media_root = "./storage/media"#' \
    -e 's/^api_key = "[^"]*"$/api_key = ""/' \
    -e 's/^secret = "[^"]*"$/secret = ""/' config.toml > "$PACKAGE/config.toml"
cat > "$PACKAGE/README.txt" <<'EOF'
HVideo Linux server
1. Use the CPU architecture named in this archive. Install iproute2, ffmpeg (including
   ffprobe), yt-dlp, and the matching OpenSSL/glibc runtime (see runtime-dependencies.txt).
2. Extract the entire package to a writable directory.
3. Edit config.toml: set server.host to an actual local NIC IPv4 shown by ip -4 addr.
   Wildcard and loopback addresses are rejected. Set storage.media_root to your media directories.
4. cd to this directory and run ./hvideo-server. Keep hvideo-watchdog beside it.
5. Check http://YOUR_IP:9898/api/v1/health and open http://YOUR_IP:9898/static/admin/.
6. Import a license issued for this Linux machine. Existing Windows licenses are machine-bound.
7. Databases and logs are created here. This package contains no customer databases or licenses.
8. For an attended test use Ctrl+C on the supervised backend; in normal launch the launcher
   exits and watchdog supervises the backend. Stop BOTH processes when managing them externally.
EOF
{
  echo "Rust target: ${TARGET:-native}"
  echo "Architecture: $ARCH"
  for binary in hvideo-server hvideo-watchdog; do
    echo "[$binary]"
    readelf -h "$PACKAGE/$binary" | sed -n '/Class:/p; /Machine:/p'
    readelf -d "$PACKAGE/$binary" | sed -n '/NEEDED/p'
    readelf --version-info "$PACKAGE/$binary" | grep -o 'GLIBC_[0-9.]*' | sort -Vu || true
  done
} > "$PACKAGE/runtime-dependencies.txt"
tar -czf "$ROOT/release/$NAME.tar.gz" -C "$STAGING" "$NAME"
echo "$ROOT/release/$NAME.tar.gz"
