# Dumps del Redmi 3S (`land`) para el port

> Estado 2026-12-20: recibidos `land.dts` (device tree de la Custom ROM) y
> `iomem-land` (`/proc/iomem`). Lo extraído está en `docs/land-hardware.md`.
> Falta sobre todo la dirección real del framebuffer y la confirmación en
> caliente del touch (`getevent -p`, `/proc/bus/input/devices`,
> `/sys/bus/i2c/devices/*/name`).

Necesitamos datos **reales** del equipo para sustituir los valores que la base
hereda de `santoni` (direcciones MMIO, panel, touch, PMIC, watchdog, mapa de
RAM). Todo esto es de tu propio dispositivo; guárdalo **fuera** del repo (son
artefactos del vendor, no se versionan).

Requisitos: bootloader desbloqueado y **root** (o TWRP). Nada de esto flashea
particiones; solo lee.

## 1. Identidad y tabla de particiones

```bash
adb shell getprop ro.product.device          # debe decir: land
adb shell getprop ro.board.platform          # msm8937
adb shell cat /proc/cmdline
adb shell ls -l /dev/block/bootdevice/by-name/
adb shell cat /proc/partitions
```

## 2. Volcar las particiones que nos interesan

```bash
mkdir -p ~/land-dump && cd ~/land-dump
for p in boot dtbo recovery aboot modem; do
  adb shell su -c "dd if=/dev/block/bootdevice/by-name/$p of=/sdcard/$p.img" || true
  adb pull /sdcard/$p.img .
done
```

`boot` (y en algunos lotes `dtbo`) llevan el **device tree** de `land`.
`aboot` sirve para el mapa de arranque de Qualcomm si hace falta.

## 3. Extraer el FDT (device tree) real

Opción A — desde la imagen de arranque (recomendado, funciona sin el equipo
encendido):

```bash
pip install extract-dtb
extract-dtb boot.img -o dtb/
# busca el que diga land/msm8937
for f in dtb/*.dtb; do echo "== $f"; dtc -I dtb -O dts "$f" 2>/dev/null | head -5; done
dtc -I dtb -O dts dtb/<el-de-land>.dtb -o land.dts
```

Del `land.dts` necesitamos:

- nodo `memory@*` (base y tamaño) y `reserved-memory` (carve-outs XPU).
- `interrupt-controller@b000000` (GIC).
- `soc@0` → `mdss`/`dsi` (panel), `i2c` + controlador de touch,
  `spmi`/`pmic` (reguladores), `imem` (watchdog restart reason), `sdhc` (eMMC).
- `chosen` → `bootargs`.

Opción B — en caliente, si el kernel expone el FDT:

```bash
adb shell ls /sys/firmware/devicetree/base 2>/dev/null && \
  adb pull /sys/firmware/devicetree/base ./fdt-live
```

## 4. Panel, touch e I2C

```bash
adb shell dumpsys SurfaceFlinger | grep -i -E 'display|mode|resolution'
adb shell cat /sys/class/graphics/fb0/modes
adb shell cat /sys/class/graphics/fb0/virtual_size
adb shell dmesg | grep -i -E 'panel|dsi|mdss|touch|goodix|ft5|focal|synaptics|i2c'
adb shell cat /proc/bus/input/devices
adb shell getevent -p            # ejes y resolución del touch
adb shell ls /sys/bus/i2c/devices/
adb shell 'for d in /sys/bus/i2c/devices/*; do echo "$d: $(cat $d/name 2>/dev/null)"; done'
```

Esto dice **qué controlador de touch** monta tu unidad (no asumas Goodix) y la
geometría exacta del panel.

## 5. Memoria y relojes

```bash
adb shell cat /proc/iomem
adb shell cat /proc/meminfo
adb shell 'cat /sys/devices/soc0/*' 2>/dev/null
adb shell dmesg | grep -i -E 'memory|reserved|memblock|clk|timer'
```

## 6. Empaquetar el resultado

```bash
tar czf land-dump-$(date +%F).tar.gz land.dts boot.img dtbo.img \
  iomem.txt cmdline.txt input-devices.txt i2c.txt dmesg.txt
```

Pásame (o deja en `~/land-dump/`) al menos: `land.dts`, `iomem.txt`,
`cmdline.txt`, `input-devices.txt` e `i2c.txt`. Con eso relleno
`tools/mkadt.py` y el `shim/` para `land`.

> No subas `boot.img`/`modem.img` al repo: son artefactos del vendor.
