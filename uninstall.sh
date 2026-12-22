#!/usr/bin/env bash
set -euo pipefail

PKG_NAME="aic8800-fdrv-dkms"
PKG_VER="6.4.3.1"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: ejecuta este script con sudo:"
    echo "  sudo ./uninstall.sh"
    exit 1
fi

echo "==> Descargando módulos..."
modprobe -r aic8800_fdrv aic_load_fw 2>/dev/null || true

echo "==> Eliminando módulos de DKMS..."
dkms remove -m "${PKG_NAME}" -v "${PKG_VER}" --all 2>/dev/null || true
rm -rf "/usr/src/${PKG_NAME}-${PKG_VER}"

echo "==> Eliminando firmware y regla udev..."
rm -rf /lib/firmware/aic8800D80
rm -f /etc/udev/rules.d/99-aic8800.rules /etc/udev/rules.d/aic.rules
udevadm control --reload-rules || true

echo "==> Desinstalación completada."
