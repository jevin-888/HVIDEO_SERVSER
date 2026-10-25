#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/server-product.env"
[[ "${HV_PRODUCT:-}" == "hvideo-server-standalone" ]] || { echo 'Wrong product marker' >&2; exit 1; }
[[ "${HV_ROLE:-}" == "karaoke-server" ]] || { echo 'Wrong server role' >&2; exit 1; }
printf 'PRODUCT=%s ROLE=%s BOOT_ANIMATION=%s\n' "$HV_PRODUCT" "$HV_ROLE" "$HV_BOOT_ANIMATION"
