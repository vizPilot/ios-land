# Hardware real de `land` (Redmi 3S) para el port

Fuentes aportadas por el dueño del equipo (no se versionan):

- `land.dts` — device tree del kernel de la Custom ROM, volcado con `dtc`.
  Modelo declarado: `MSM8937-PMI8950 QRD SKU1`, `qcom,msm8937`.
- `iomem-land` — `/proc/iomem` del Android en marcha.

## Valores verificados

| Bloque | Valor | Origen |
|---|---|---|
| SoC | MSM8937, 8x Cortex-A53, PSCI 1.0 por SMC | dts |
| GIC | distribuidor `0x0b000000` (4 KiB), CPU iface `0x0b002000` (4 KiB), GICv2 | dts `interrupt-controller@b000000` |
| Timer | `0x124f800` = 19.2 MHz | dts `timer` |
| RAM | 2 GiB: `0x80000000`+1 GiB y `0xC0000000`+1 GiB | dts `memory` |
| RAM libre en Android | `0x8d000000-0x9fefffff` y `0xa0200000-0xffffffff` | iomem |
| Carveouts fijos | `0x84a00000`+30 MiB (other_ext), `0x86800000`+80 MiB (modem), `0x8b800000`+17 MiB (adsp fw), `0x8c900000`+7 MiB (wcnss fw) → acaban en `0x8d000000` | dts `reserved-memory` |
| Splash / framebuffer | región `0x90000000` + `0x1400000` (20 MiB); ABL deja la pantalla encendida en DSI0 (`bootloader display is on, intf_sel=0x00000100`) | dts `splash_region@83000000` + dmesg |
| Panel | HX8394F (Himax) BOE, 720x1280, 24 bpp, 4 lanes, video mode 60 Hz | dts `qcom,mdss_dsi_hx8394f_boe_720p_video` + bootargs |
| DSI | ctrl0 `0x1a94000`, PHY `0x1a94400`, PHY reg `0x1a94b80`, misc `0x193e000`; MDP `0x1a00000` | dts |
| Backlight | WLED del PMI8950 (`bl_ctrl_wled`) | dts |
| Touch | FocalTech **FT5336/FT5x06** (`ft5x06_720p`), I2C3 `0x78b7000`, slave `0x3e`, IRQ GPIO 65, flanco de bajada | dts `ftech@3E` + `/proc/bus/input/devices` |
| Touch (2º) | `ist30xx-ts` en I2C3 `0x50` (driver presente; confirmar si es real) | `/sys/bus/i2c/devices` |
| LED | AW2013 en I2C2 `0x45` | `/sys/bus/i2c/devices` |
| Botones | Power/VolUp en `qpnp_pon` + `wg_pwrkey`, VolDown en `soc:gpio_keys`; huella `gf3208` | `/proc/bus/input/devices` |
| eMMC | SDCC1: hc `0x7824900` (0x500), core `0x7824000` (0x800), cmdq `0x7824e00` (0x200), 8-bit, HS400/HS200 | dts `sdhci@7824900` |
| SD | SDCC2 `0x7864900` | dts `sdhci@7864900` |
| PMIC | PMI8950/PM8950, SPMI arbiter `0x200f000` | dts |
| Watchdog | `0xb017000` (msm-wdt) | dts + iomem |
| IMEM | `0x8600000` (restart reason, dload type) | dts |
| UART | BLSP1 UART `0x78b0000` (`earlycon=msm_hsl_uart,0x78B0000`) | bootargs |

## Consecuencias para el port

- **Se reutiliza de santoni**: GIC y timer (mismo silicio), SDCC1
  (`bsd/dev/santoni_sdhci.c`), watchdog e IMEM.
- **Presupuesto de RAM**: el de santoni (`0x98000000` + 640 MiB) cruzaría el
  hueco `0x9ff00000-0xa0200000` que iomem muestra reservado. `mkadt.py --land`
  usa `0xA0200000` + 510 MiB (`0x1FE00000`), que queda entero dentro de
  `0xa0200000-0xffffffff` y del primer GiB mapeable por el pmap de arranque
  (`< 0xC0000000`).
- **Panel**: mismo tamaño 720x1280, pero es HX8394F con secuencia de init y
  timings propios; no es el panel de santoni.
- **Touch**: FT5x06 (FT5336), no Goodix → el driver de santoni de 8796 ya tiene
  una ruta FocalTech FT5435 (`santoni_ft5435_*`) y `0231` añade Goodix al lado;
  para land hay que portar la ruta FT5435 y distinguir FT5336 por ID
  (`0x5336`), con I2C3 e IRQ GPIO 65. Ejes confirmados: X 0-720, Y 0-1280,
  9 slots, presión 16 bits.
- **Almacenamiento**: eMMC por SDHCI, no UFS (los parches UFS heredados deben
  condicionarse a `land`).
- **Identidad Apple**: si el userland es del iPhone SE 2016, es
  `iPhone8,1`/`N69AP`, con botón Home y chip A9; el ADT actual asume
  `iPhone10,3`/`D22AP` (sin Home, A11). Cambiar la identidad exige `/product`
  del device tree real del N69AP, que no está en el repo.

## Pendiente de volcar del equipo

- Confirmar en hardware la dirección del framebuffer: `mkadt.py --land`
  anuncia `0x90000000` (inicio de la región splash); santoni usa
  `0x90001000`. Si la imagen sale desplazada, es ese el offset.
- Reguladores reales del panel/touch desde `dmesg` (el dts da los supplies
  pero no los voltajes efectivos).
- Confirmar si el `ist30xx-ts` de `0x50` es un segundo controlador real o un
  driver huérfano.
