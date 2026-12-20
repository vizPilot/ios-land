# `xnu-7195/patches/` — serie forward-portada

Aquí viven **solo** los parches adaptados a `xnu-7195.141.2`. El orden de
aplicación **no** es numérico: está en `ORDER` (el problema es que `0085`
introduce el target `SANTONI`, del que dependen `0094`, `0095` y `0017`, y a su
vez `0085` necesita `0004`).

El verificador los mide con:

```bash
PATCHDIR="$PWD/xnu-7195/patches" tools/rebase-check-7195.sh
```

Resultado actual: **41/41 aplican en secuencia** sobre el tag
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

## Forward-portados (Fases 2-3: memoria, cripto)

| Parche | Qué se adaptó a 7195 |
|---|---|
| `0008-sweet-fill-closed-lib-gaps.patch` | Versión reducida: en 7195 `osfmk/arm64/kpc.c` ya trae el backend stub `#else !APPLE_ARM64_ARCH_FAMILY`, y `pmap_phys_write_disable`, `pmap_cs_lockdown_pages` y `CleanPoC_DcacheRegion_Force_nopreempt` no existen o ya están completos. Se conservan: `ml_enable_monitor()` vacío bajo `SWEET` (arm_vm_init lo llama siempre y la definición de Apple solo está en la lib cerrada), `LEXT(clean_mmu_dcache)` (7195 exporta el símbolo sin etiqueta) y `.global SleepToken` dentro de `#if WITH_CLASSIC_S2R`. Se descartan los hunks de `MASTER.arm64.sweet`: el target real es SANTONI y su MASTER ya lista `kperf kpc`. |
| `0032-sweet-bearssl-sha1.patch` | Aplica casi entero; solo se recoloca el `#endif` del bloque BearSSL en `corecrypto_sha1.c` (7195 intercala `SHA1UpdateUsePhysicalAddress`). Contexto de `libkern/conf/files` desplazado. |
| `0033-sweet-bearssl-sha384-sha512.patch` | Aplica entero con offset; sin cambios de contenido. |

## Forward-portados (correcciones de compilación)

| Parche | Qué se adaptó a 7195 |
|---|---|
| `9001-sweet-7195-build-fixes.patch` | Cuatro huecos que solo aparecen al compilar: `proc_reg.h` no tenía rama para CPUs no-Apple (faltaban `MMU_CLINE`/`MMU_I_CLINE` y el test FSR) → se añade `SWEET`; `files.arm64` pide `osfmk/arm64/amcc_rorgn.c`, que no está en el árbol abierto → stub vacío; `pmap.c` usa `pmap_compilation_service_cdhash(_lock)` y `pmap_cs_log_hacks`, definidos solo en el pmap de x86_64 → se definen en arm; y `MASTER.arm64.santoni` no incluía `config_workqueue`, así que `syscalls.master` no generaba los structs `bsdthread_*`/`workq_*`/`kqueue_workloop_ctl` que usa `bsd/pthread`. |
| `9002-sweet-commpage-llsc-pthread-compat.patch` | `commpage_asm.s` usaba `casa` (LSE, ARMv8.1) y Cortex-A53 no lo tiene → CAS con `ldaxr`/`stxr` bajo `SWEET`. Además adapta el provider libpthread-514: `KALLOC_TYPE_DEFINE` (inexistente en 7195) se mapea a zonas creadas en `EARLY_BOOT`, y `VARIANT_DYLD=1` compila fuera la ruta `proc_get_pthread_jit_allowlist2` (callback que 7195 no tiene). |
| `9003-sweet-asm-guards-startup-include.patch` | Los guardas `#if defined(SWEET)` dentro de `.s` nunca se activaban: `SWEET` se define en `SANTONI.h`, que el ensamblador no incluye (el log no tiene ni un `-DSWEET`). Se cambian por `ARM64_BOARD_CONFIG_SWEET` en `start.s` (0004/0010) y `commpage_asm.s` (9002). También re-incluye `kern/startup.h` con `XNU_KERNEL_PRIVATE` para que `__startup_func`/`STARTUP` existan al definir las zonas del provider. |
| `9004-sweet-link-fixes.patch` | Errores de enlace del CI: `pmap_cs_allow_invalid` solo existe en el pmap de x86_64 → se define en arm (`KERN_SUCCESS`, como x86); los símbolos `santoni_gpu_user_launch_*` que referencia `sleh.c` (0216-0218) viven en el launcher GPU no portado → stub que devuelve `false`; y se desactiva NFS (`NFS = [ ]`) y `config_netboot`, porque en 7195 `nfs_socket.c` referencia GSS sin guarda y `netboot.c` referencia `nfs_mountroot`, y no hacen falta para arrancar desde eMMC. |

Además se corrigieron dos detalles de la serie heredada que rompían la
compilación: `0019`/`0020` definían sus `_INCFLAGS` sin espacio final (el
Makefile concatena el último `-I` con el nombre del fuente → `clang: error:
no input files`), y `0028` usaba `KMA_DATA`, que no existe en 7195
(sustituido por `KMA_NONE`).

`0019-stage-libpthread.sh` y `0020-stage-bearssl.sh` viven también en este
directorio: descargan libpthread y BearSSL en commits fijos porque sus fuentes
no están en git. `tools/ci-patch-dxb-7195.sh` los copia a `dxb/patches/7195/`,
donde darwin-xnu-build los ejecuta antes de aplicar los parches.

## Semilla (aplican sin tocar; `0019`, `0020` y `0028` llevan correcciones menores de compilación)

`0001`, `0006`, `0007`, `0019`, `0020`, `0023`, `0024`, `0027`, `0028`, `0030`,
`0034`, `0039`, `0042`, `0048`, `0052`, `0070`, `0101`, `0171`, `0210`, `0216`,
`0217`, `0218`.

## Notas

- `0002` (UIO_STACKBUF) es **descartable** para 7195: el código todavía usa
  `char uio_buf[]`, sin el `uio_stackbuf_t` sobre-alineado que motivó el parche.
- `0005` (non-PAC build fixes) es **descartable** para 7195: su único cambio era
  renombrar un `reserved10` duplicado en `struct pmap`, y en `osfmk/arm/pmap.h`
  de 7195 solo existe uno.
- `0013` (kmem RNG sin corecrypto) es **descartable**: 7195 no tiene el generador
  por sizeclass de `vm_kern.c` que el parche modifica.
- `0021` (mockfs ramdisk root) es **descartable**: el `kalloc_type` de mockfs y
  el `ioblockstoragedriverClass` de `IOService.cpp` no existen en 7195, y el
  MASTER de SANTONI ya incluye `mockfs`.
- `0022` (ramdisk sin IOMedia) es **descartable**: el código de `iomediaClass`
  en `IOService.cpp` no existe en 7195.
- `0029` (root sin sellar) **no aplica**: en 7195 el chequeo de sellado está
  bajo `XNU_TARGET_OS_OSX && __arm64__`, que no se compila en un build iOS.
- `0014` (PRNG HMAC) **necesita reescritura**, no un simple rebase: el bloque
  SWEET del parche heredado usa `ctx->drbg_info`/`ctx->drbg_state`, que no
  existen en `struct cckprng_ctx` de 7195 (la API de corecrypto es anterior).
  La parte de `entropy.c` sí es portable tal cual.
- `0026`/`0031` (HFS builtin / root rw) están **bloqueados**: dependen de las
  fuentes `bsd/sweet_hfs/`, que no están en este repo ni las añade ningún
  parche de la serie heredada (se aportan desde el proyecto sweet).
- `0025`, `0035`, `0036`, `0038` (AMFI/keystore) **bloqueados**: 7195 no tiene
  `libkern/amfi/amfi.h` ni `amfi_interface_register` en el árbol open source
  (llegaron después o viven en el KDK). Haría falta backportar la interfaz AMFI
  antes de portar estos parches; `0037` (bindfs) depende de esa cadena.
- `0003` y `0010` referencian `iso_font`, que 7195 solo define en
  `osfmk/console/iso_font.c` (incluido por `video_console.c`). Para enlazar hay
  que habilitar el componente `video_console` en la config de `SANTONI`.
- `0010`/`0012` asumen el framebuffer físico en `0x9c000000` hasta el relocate;
  en `land` el framebuffer real es otro (ver `tools/land-dump.md`) y **hay que
  ajustar** `EARLY_FB`/`SWEET_EARLY_FB_VA` antes de probar en hardware.
- Antes de copiar un parche nuevo, confirma con `../PORTING-xnu-7195.md` que su
  dependencia (archivo creado por otro parche) ya esté incluida.
