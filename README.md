# Steren USB Wi-Fi (AIC8800D80) — Driver para Linux

Driver DKMS, firmware y regla `udev` para habilitar adaptadores USB Wi-Fi **Steren** (y otros dongles basados en **AICsemi AIC8800D80**) en **Debian / Q4OS / Ubuntu** y **Arch Linux / CachyOS**.

Soporta doble banda **2.4 GHz y 5 GHz**, **Wi-Fi 5 (802.11ac)** y **Wi-Fi 6 (802.11ax)**, kernels **Linux 6.0 hasta 7.3**, y compila automáticamente tanto con **GCC** (Debian/Q4OS/Ubuntu) como con **Clang/LLVM** (CachyOS).

---

## Hardware soportado

Al conectarse por primera vez, el adaptador Steren se presenta como una memoria USB virtual (`USB DRIVER` con `Setup.exe` de Windows). La regla `udev` incluida lo expulsa automáticamente para pasarlo a modo Wi-Fi y el driver carga el firmware:

| Etapa | USB ID (`lsusb`) | Descripción |
| :--- | :--- | :--- |
| Modo inicial (disco virtual) | `a69c:5723` | `aicsemi Aic MSC` (`usb-storage`) |
| Tras expulsión automática (`udev`) | `a69c:8d80` | `aicsemi AIC Wlan` (boot ROM) |
| Modo operativo Wi-Fi | `368b:8d83` / `a69c:8d81` | `AICSemi AIC 8800D80` (`aic8800_fdrv`) |

---

## Instalación rápida (Debian / Q4OS / Ubuntu)

> **Nota para Q4OS / Debian:** Verifica que tengas kernel 6.0 o superior (`uname -r`). Q4OS 5 (Debian 12 Bookworm, kernel 6.1) y Q4OS 6 (Debian 13 Trixie, kernel 6.12) son compatibles de serie. Si usas Secure Boot, puede requerir desactivarlo o firmar el módulo con MOK.

```bash
git clone https://github.com/nikita-crt/steren-aic8800-linux.git
cd steren-aic8800-linux
chmod +x install.sh
sudo ./install.sh
```

El instalador se encarga automáticamente de:
1. Instalar `dkms`, `build-essential`, `eject` y `linux-headers-$(uname -r)`.
2. Copiar el firmware en `/lib/firmware/aic8800D80/`.
3. Instalar la regla `udev` en `/etc/udev/rules.d/99-aic8800.rules`.
4. Compilar e instalar los módulos `aic_load_fw` y `aic8800_fdrv` con **DKMS** (se recompilan solos en cada actualización de kernel).
5. Cambiar el adaptador a modo Wi-Fi y cargar los módulos al instante.

---

## Instalación en Arch Linux / CachyOS

### Opción A: Instalador universal DKMS
```bash
git clone https://github.com/nikita-crt/steren-aic8800-linux.git
cd steren-aic8800-linux
sudo ./install.sh
```

### Opción B: Como paquete nativo de `pacman` (recomendado en Arch/CachyOS)
```bash
git clone https://github.com/nikita-crt/steren-aic8800-linux.git
cd steren-aic8800-linux/arch
makepkg -si
```

---

## Verificación

```bash
dkms status
lsusb | grep -i aic
iw dev
nmcli dev wifi list
```

## Desinstalación

Si instalaste con `./install.sh`:
```bash
sudo ./uninstall.sh
```

Si instalaste el paquete de `pacman`:
```bash
sudo pacman -R aic8800-fdrv-dkms
```

---

## Licencia y créditos

Distribuido bajo licencia **GPL-2.0-only** (ver [LICENSE](LICENSE)).

Basado en el excelente trabajo de la comunidad y fabricantes:
- Driver Linux actualizado para kernels 6.0–7.3 y Clang/LLVM: [ronnyf/AIC8800-Linux-Driver](https://github.com/ronnyf/AIC8800-Linux-Driver)
- Código base del chipset: AICSemi & RivieraWaves (`GPL-2.0`)
