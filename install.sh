#!/usr/bin/env bash
set -euo pipefail

PKG_NAME="aic8800-fdrv-dkms"
PKG_VER="6.4.3.1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DEST="/usr/src/${PKG_NAME}-${PKG_VER}"
FW_DEST="/lib/firmware/aic8800D80"
UDEV_DEST="/etc/udev/rules.d/99-aic8800.rules"

if [[ "${EUID}" -ne 0 ]]; then
    echo "Error: ejecuta este script con sudo:"
    echo "  sudo ./install.sh"
    exit 1
fi

KVER="$(uname -r)"
KMAJOR="$(echo "${KVER}" | cut -d. -f1)"
echo "==> Instalando driver Steren / AIC8800D80 (v${PKG_VER}) para kernel ${KVER}"

if [[ "${KMAJOR}" -lt 6 ]]; then
    echo "ADVERTENCIA: Tu kernel (${KVER}) es anterior a 6.0."
    echo "Este driver está probado en kernels 6.0–7.3 (Debian 12/13, Q4OS 5/6, Arch/CachyOS)."
    echo "Si falla la compilación en Debian 11/Q4OS 4, considera instalar linux-image desde backports."
fi

# 1. Limpiar instalaciones DKMS previas o conflictivas de AIC8800 ANTES de instalar
#    headers (evita que el hook DKMS de apt/pacman falle por drivers viejos incompatibles)
if command -v dkms >/dev/null 2>&1; then
    while IFS= read -r entry; do
        [[ -n "${entry}" ]] || continue
        mod_name="${entry%%/*}"
        mod_ver="${entry#*/}"
        echo "==> Eliminando registro DKMS previo/conflictivo: ${mod_name}/${mod_ver}..."
        dkms remove -m "${mod_name}" -v "${mod_ver}" --all 2>/dev/null || true
        rm -rf "/usr/src/${mod_name}-${mod_ver}"
    done < <(
        dkms status 2>/dev/null \
        | sed -E 's/^([^,:\/ ]+)[, ]+([^,: ]+).*/\1\/\2/; s/^([^,: ]+)[,:].*/\1/' \
        | grep -E '^(aic8800|aic_load_fw)[^/ ]*/[^/ ]+$' \
        | sort -u || true
    )
fi
rm -rf "${SRC_DEST}"

# 2. Instalar dependencias según la distribución
if command -v apt-get >/dev/null 2>&1; then
    echo "==> Detectado sistema basado en Debian/Ubuntu/Q4OS (apt)"
    dpkg --configure -a || true
    apt-get update
    apt-get install -y dkms build-essential eject "linux-headers-${KVER}" || {
        echo "Error instalando linux-headers-${KVER}. Verifica que tus repositorios coincidan con tu kernel actual."
        exit 1
    }
elif command -v pacman >/dev/null 2>&1; then
    echo "==> Detectado sistema basado en Arch/CachyOS (pacman)"
    pacman -S --needed --noconfirm dkms util-linux
    if [[ ! -d "/usr/lib/modules/${KVER}/build" ]]; then
        echo "Error: faltan los headers para el kernel ${KVER}."
        echo "Instálalos primero (ej: sudo pacman -S linux-cachyos-headers o linux-headers) y vuelve a ejecutar ./install.sh"
        exit 1
    fi
else
    echo "==> Distribución no reconocida automáticamente; asegúrate de tener instalados: dkms, make, gcc/clang, eject y kernel headers."
fi

# 3. Instalar firmware
echo "==> Instalando firmware en ${FW_DEST}..."
mkdir -p "${FW_DEST}"
cp -rf "${SCRIPT_DIR}/fw/aic8800D80/"* "${FW_DEST}/"

# 4. Instalar regla udev para cambio automático de modo USB (a69c:5723 -> a69c:8d80)
echo "==> Instalando regla udev en ${UDEV_DEST}..."
install -Dm 644 "${SCRIPT_DIR}/udev/99-aic8800.rules" "${UDEV_DEST}"
rm -f /etc/udev/rules.d/aic.rules
udevadm control --reload-rules || true
udevadm trigger --subsystem-match=block || true

# 5. Copiar código fuente para DKMS y compilar/instalar
echo "==> Copiando fuentes DKMS en ${SRC_DEST}..."
install -dm 755 "${SRC_DEST}"
cp -r "${SCRIPT_DIR}/drivers/aic8800/aic_load_fw"  "${SRC_DEST}/"
cp -r "${SCRIPT_DIR}/drivers/aic8800/aic8800_fdrv" "${SRC_DEST}/"
install -Dm 644 "${SCRIPT_DIR}/drivers/aic8800/Makefile" "${SRC_DEST}/Makefile"
install -Dm 644 "${SCRIPT_DIR}/drivers/aic8800/Kconfig"  "${SRC_DEST}/Kconfig"
install -Dm 644 "${SCRIPT_DIR}/dkms.conf"                "${SRC_DEST}/dkms.conf"

echo "==> Compilando e instalando módulos con DKMS..."
dkms add -m "${PKG_NAME}" -v "${PKG_VER}"
dkms build -m "${PKG_NAME}" -v "${PKG_VER}" -k "${KVER}"
dkms install -m "${PKG_NAME}" -v "${PKG_VER}" -k "${KVER}"

# 6. Si el adaptador sigue en modo disco virtual (a69c:5723), expulsarlo ahora
for dev in /sys/block/sd*; do
    [[ -e "${dev}" ]] || continue
    if udevadm info -q property -p "${dev}" 2>/dev/null | grep -q "ID_VENDOR_ID=a69c" \
        || udevadm info -a -p "${dev}" 2>/dev/null | grep -q 'ATTRS{idVendor}=="a69c"'; then
        bdev="/dev/$(basename "${dev}")"
        echo "==> Cambiando adaptador Steren de modo disco a modo Wi-Fi (${bdev})..."
        eject "${bdev}" 2>/dev/null || true
        sleep 2
    fi
done

# 7. Cargar módulos
echo "==> Cargando módulos en el kernel..."
modprobe -r aic8800_fdrv aic_load_fw 2>/dev/null || true
modprobe cfg80211 || true
modprobe aic_load_fw
modprobe aic8800_fdrv

# Esperar brevemente a que el firmware inicialice la interfaz Wi-Fi si hay un adaptador conectado
if grep -qiE '^(a69c|368b)$' /sys/bus/usb/devices/*/idVendor 2>/dev/null; then
    for _ in 1 2 3 4 5 6; do
        if compgen -G "/sys/class/net/*/wireless" >/dev/null 2>&1; then
            break
        fi
        sleep 1
    done
fi

echo ""
echo "======================================================"
echo " ¡Instalación completada!"
echo "======================================================"
dkms status "${PKG_NAME}/${PKG_VER}" || true
echo ""
echo "Interfaces Wi-Fi detectadas:"
iw dev 2>/dev/null || ip -br link show
echo ""
echo "Si aún no aparece el adaptador, desconéctalo y vuélvelo a conectar por USB."
