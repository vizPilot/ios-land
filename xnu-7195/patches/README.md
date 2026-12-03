# `xnu-7195/patches/` — serie forward-portada

Aquí viven **solo** los parches adaptados a `xnu-7195.141.2`. El orden de
aplicación **no** es numérico: está en `ORDER` (el problema es que `0085`
introduce el target `SANTONI`, del que dependen `0094`, `0095` y `0017`, y a su
vez `0085` necesita `0004`).

El verificador los mide con:

```bash
PATCHDIR="$PWD/xnu-7195/patches" tools/rebase-check-7195.sh
```

Resultado actual: **34/34 aplican en secuencia** sobre el tag
`xnu-7195.141.2` (ver `xnu-7195/rebase-report.csv`). Esto mide *aplicabilidad*,
no compilación ni arranque (ver §Bloqueos en `../PORTING-xnu-7195.md`).

## Forward-portados (Fase 1: boot/consola)

| Parche | Qué se adaptó a 7195 |
|---|---|
| `0004-sweet-machine-config.patch` | `MakeInc.def`: lista/flags de `SWEET`, guardia del arch-string contra `arm64e`. Se descarta el hunk de `proc_reg.h` (7195 no tiene `MMU_CLINE` por SoC). `start.s`: el bucle de readback de `SCTLR_EL1` se guarda con `!defined(SWEET)` porque 7195 no tiene el `#if VMAPPLE`. |
| `0085-santoni-board-target.patch` | Añade `SANTONI.h`, `MASTER.arm64.santoni`, flags y entradas en ambas listas de cabeceras (`PRIVATE_KERNELFILES` y `DATAFILES`). |
| `0094-santoni-cortex-a53-codegen.patch` | `-mcpu=cortex-a53 -march=armv8-a+crypto`; define también `SWEET`. |
| `0095-santoni-disable-pan.patch` | Nota de que Cortex-A53 (ARMv8.0) no tiene PAN. |
| `0017-santoni-gicv2-rtclock.patch` | Incluye `libkern/section_keywords.h`; declara `gicc_base`/`gicd_base`/`sweet_vtimer_intid` en `pexpert/arm/protos.h` (7195 tiene más declaraciones tras `pe_init_fiq`). |
| `0003-sweet-framebuffer-serial-console.patch` | Usa la ABI antigua de `pe_serial_functions` de 7195 (`uart_init/tr0/td0/rr0/rd0`, args `int`, sin miembro `device`). Se descarta el enum `serial_device_t`. `fbcon_probe()` se llama desde `serial_init()`. |
| `0009-sweet-drop-apple-soc-only-exports.patch` | 7195 ya no exporta varios de los símbolos Apple-SoC; se borran solo los presentes. `Private.exports` no cambia. |
| `0010-sweet-early-framebuffer-debug.patch` | Marcadores 1–5 recolocados contra el `arm_init()` real de 7195 (no hay `arm_setup_pre_sign()`); `files.arm64` marca `arm_init`/`arm_vm_init` como `standard`; include de `debug.c` va tras `serial_protos.h`. |
| `0011-sweet-physmap-alignment-padding.patch` | 7195 envuelve el physmap en `#if XNU_MONITOR`; el padding se aplica en la rama no-monitor. |
| `0012-sweet-keep-debug-console-after-ttbr0.patch` | Hunk del physmap adaptado a `XNU_MONITOR`; `arm64/Makefile` usa `EXPORT_MD_LIST`; en 7195 `serial_init()` se llama dentro de `cpu_init()` y no existe `serial_exists`, así que los stages 16/19 envuelven esa llamada y la consola temprana se apaga tras `kprintf initialized`. |
| `0016-sweet-device-tree-platform-expert.patch` | Aplica limpio. |
| `0018-sweet-boot-cpu-driver.patch` | Aplica limpio. |

## Semilla (aplican sin tocar, copiados tal cual)

`0001`, `0006`, `0007`, `0019`, `0020`, `0023`, `0024`, `0027`, `0028`, `0030`,
`0034`, `0039`, `0042`, `0048`, `0052`, `0070`, `0101`, `0171`, `0210`, `0216`,
`0217`, `0218`.

## Notas

- `0002` (UIO_STACKBUF) es **descartable** para 7195: el código todavía usa
  `char uio_buf[]`, sin el `uio_stackbuf_t` sobre-alineado que motivó el parche.
- `0003` y `0010` referencian `iso_font`, que 7195 solo define en
  `osfmk/console/iso_font.c` (incluido por `video_console.c`). Para enlazar hay
  que habilitar el componente `video_console` en la config de `SANTONI`.
- `0010`/`0012` asumen el framebuffer físico en `0x9c000000` hasta el relocate;
  en `land` el framebuffer real es otro (ver `tools/land-dump.md`) y **hay que
  ajustar** `EARLY_FB`/`SWEET_EARLY_FB_VA` antes de probar en hardware.
- Antes de copiar un parche nuevo, confirma con `../PORTING-xnu-7195.md` que su
  dependencia (archivo creado por otro parche) ya esté incluida.
