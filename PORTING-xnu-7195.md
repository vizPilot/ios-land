# Rebase a `xnu-7195` (iOS 14) — estado real

Este documento describe el trabajo de bajar la cadena de parches de
`ios-santoni` (que apunta a **`xnu-8796`**, generación iOS 16.6/16.7) a la
generación **iOS 14**, cuyo kernel es **`xnu-7195.141.2`** (iOS 14.8 / 14.8.1).

> Resumen honesto: el rebase **está iniciado y medido**, no terminado. Bajar
> 243 parches de una generación de XNU a otra es trabajo de semanas/meses, y el
> resultado **no se puede probar en este entorno Linux** (XNU se compila con
> macOS + Xcode 16, ver `xnu/README.md`). Además, la parte de Apple (userland
> iOS 14 del iPhone 7) no se puede descargar ni empaquetar desde aquí.

---

## 1. Base congelada

- Base heredada: `ios-santoni` @ `3e15955` (rama `santoni`), traída como remoto
  `santoni` y rama `port/xnu-7195`.
- Destino del kernel: `apple-oss-distributions/xnu` @ tag `xnu-7195.141.2`.
- El árbol del kernel **no se versiona** aquí (86 MiB + su propio historial).
  Se baja con `xnu-7195/fetch-tree.sh` y se pasa la ruta al verificador.

## 2. Medición real (no estimación)

Ejecutando los 243 parches en orden contra `xnu-7195.141.2`, aplicando cada uno
solo si pasa `git apply --check` (para que un fallo no arrastre al siguiente):

| Métrica | Valor |
|---|---|
| Parches totales | **243** |
| Aplican en secuencia sobre 7195 | **24** |
| Fallan (conflicto/contexto) | **219** |
| Parches que tocan archivos existentes ("core") | **67** |
| Parches que crean archivos nuevos ("adds-files") | **176** |
| Archivos destino distintos | **202** |
| Archivos destino que **no existen** en 7195 | **104** |
| Archivos específicos de `santoni/ugg/sweet` | **72** |

Desglose por prefijo de parche: `santoni` 100, `sweet` 75, `topaz` 58,
`ugg` 7, `new` 2, `non` 1.

El informe completo de la serie heredada está en
`xnu-7195/rebase-report-inherited.csv` y se regenera con
`tools/rebase-check-7195.sh`.

### 2.1 Serie forward-portada (estado actual)

El set propio vive en `xnu-7195/patches/` y se aplica en el orden de
`xnu-7195/patches/ORDER` (no numérico). Ahora mismo son **41 parches**:
la Fase 1 portada + la semilla que ya aplicaba + Fases 2-3 parciales + las
correcciones de compilación. Resultado medido: **41/41 aplican en secuencia**
sobre `xnu-7195.141.2`.

Eso significa que el árbol de parches es coherente y reproducible, **no** que
compile ni arranque: eso requiere macOS + Xcode 16 y hardware. Los detalles de
cada adaptación están en `xnu-7195/patches/README.md`.

### Por qué 219 fallan, y por qué no son 219 reescrituras

1. **Cascada de archivos nuevos.** 104 archivos destino los *crea* la propia
   serie (`bsd/dev/santoni_gpu_*.c`, `iokit/Kernel/arm/SantoniGraphics.cpp`,
   `bsd/dev/sweet_ufs.c`, `bsd/sweet_hfs/*`, ...). Si el parche que los crea
   falla, todos los posteriores que los editan también fallan. No son 104
   problemas independientes: son unos pocos "anclajes".
2. **Anclajes compartidos.** Casi todos los parches que añaden drivers tocan
   además un puñado de archivos de configuración cuya línea cambió entre
   generaciones:
   `bsd/conf/files`, `osfmk/conf/files`, `iokit/conf/files.arm64`,
   `libkern/conf/files`, `config/MASTER.arm64.sweet`, `makedefs/MakeInc.def`,
   `config/Private.arm64.exports`. Arreglar el anclaje desbloquea el parche
   entero (incluido su archivo nuevo, que suele aplicar tal cual).
3. **Drift real de código core.** De los 67 parches "core", 24 ya aplican y 43
   necesitan portado manual del contexto (funciones que cambiaron de firma,
   código movido de archivo, etc.). Este es el trabajo de verdad.

## 3. Frente de conflicto (primeros fallos, en orden)

| Parche | Causa real | Acción |
|---|---|---|
| `0002` clang UIO_STACKBUF | En 7195 `decmpfs.c` usa `char uio_buf[]`; el `uio_stackbuf_t` sobre-alineado apareció después | **Descartable** para 7195 |
| `0003` framebuffer serial | Contexto de `pexpert/arm/pe_serial.c` cambió | **Portado** (ABI de `pe_serial_functions` de 7195) |
| `0004` machine config | `makedefs/MakeInc.def:29` distinto | **Portado** (`SWEET`, arch-string) |
| `0005` non-pac build | `osfmk/arm/pmap/pmap.h` no existe con esa ruta en 7195 | Reubicar |
| `0008` lib gaps / KPC | `osfmk/arm/pmap/pmap.c` cambió | Portar |
| `0009` drop Apple exports | `config/Private.arm64.exports:75` | **Portado** (solo símbolos presentes) |
| `0010`-`0012` early fb / pmap | `osfmk/arm/arm_init.c`, `osfmk/arm64/arm_vm_init.c` | **Portado** (marcadores y `XNU_MONITOR`) |
| `0013`-`0014` RNG/PRNG | `osfmk/vm/vm_kern.c`, `osfmk/prng/entropy.c` | Evaluar: 7195 puede ya no necesitarlo |
| `0017` GICv2 rtclock | `pexpert/arm/pe_fiq.c:3` | **Portado** (depende de `0085`) |

La lista de los 24 que **ya aplican** está en `xnu-7195/patches/README.md`.

## 4. Orden de portado recomendado

**Fase 0 — toolchain.** Confirmar con qué clang/Xcode se compilará. Varios
parches "new-clang" (`0001`, `0002`) existen solo por el toolchain de 8796 y
pueden desaparecer en 7195. No portar a ciegas.

**Fase 1 — boot y consola** (desbloquea ver algo): `0003`, `0004`, `0009`,
`0010`, `0011`, `0012`, `0016`, `0017`, `0018`. **Estado: portados y en
`xnu-7195/patches/` (34/34 aplican).** Falta compilarlos en macOS y probarlos.

**Fase 2 — memoria/VM/pmap**: `0005`, `0006`, `0008`, y lo que quede de
`0010`-`0012`. Es la parte más sensible: 7195 y 8796 reorganizaron `pmap`.

**Fase 3 — cripto y libkern**: `0013`, `0014`, `0020`, `0023`, `0027`, `0032`,
`0033`. Evaluar cuáles ya cubre 7195 (BearSSL/AES/SHA son candidatos a
descartar si el build de 7195 ya los trae).

**Fase 4 — sistema de archivos**: `0021`, `0022`, `0024`, `0026`, `0028`,
`0029`, `0030`, `0031`, `0034`, `0037`, `0052`. Aquí entra `mockfs`, `bindfs`,
`hfs`, `ufs/sdhci`.

**Fase 5 — AMFI/keystore**: `0025`, `0035`, `0036`, `0038`. Ojo: esto es lo que
hace que el kernel acepte binarios sin firma de Apple. Es funcional para tu
equipo, pero es la parte con más riesgo legal (ver §6).

**Fase 6 — drivers nuevos** (`adds-files`): re-añadir el archivo y arreglar su
anclaje. Empieza por los que no dependen de GPU: `sweet_ufs`, `santoni_sdhci`,
touch, USB, WCNSS. La GPU (`santoni_gpu_*`, `SantoniGraphics.cpp`) es el bloque
más grande y el menos probado incluso en santoni.

**Fase 7 — GPU/UI**: solo después de que arranque consola y rootfs. En santoni
sigue sin prueba de shaders en hardware; no es el lugar para empezar.

## 5. `land` (Redmi 3S) frente a `santoni` (Redmi 4X)

`land` es **MSM8937 + Adreno 505**, prácticamente el mismo silicio que la base
ya trata como `MSM8937/8940`. Comparten panel **720×1280**. Valores reales ya
extraídos del dts y del `iomem` de land: ver `docs/land-hardware.md`. Resumen:

- **Almacenamiento**: usa la ruta **eMMC/SDHCI** (`sdhci@7824900`, hc
  `0x7824900`), no UFS. El parche `0236` (`emmc-50mhz-hs`) y
  `bsd/dev/santoni_sdhci.c` son la vía; los de UFS (`0028`,`0030`,`0034`) hay
  que condicionarlos a `land`.
- **Panel**: 720×1280 HX8394F BOE, 4 lanes; misma resolución, distinta
  secuencia de init/timing → nuevo nodo en `mkadt.py` y driver de panel.
- **Touch**: FocalTech **FT5336** en I2C3 `0x78b7000` (slave `0x3e`, IRQ GPIO
  65); no es el Goodix de santoni.
- **PMIC/reguladores y watchdog**: PMI8950 en SPMI `0x200f000`; watchdog
  `0xb017000` e IMEM `0x8600000` (mismos bloques que santoni).
- **RAM**: 2 GiB; `iomem` muestra un hueco reservado en
  `0x9ff00000-0xa0200000`, así que `mkadt.py --land` usa
  `0xA0200000` + 510 MiB.
- **Identidad Apple**: el userland de iPhone 7 es `iPhone9,1` (D10AP), no
  `iPhone10,3` (D22AP). El ADT y `MobileGestalt` deben falsear `iPhone9,1`.
  Si el IPSW sale de un iPhone SE 2016, la identidad es `iPhone8,1` (`N69AP`,
  con botón Home); ambos son arm64 y comparten la generación de kernel
  `xnu-7195` de iOS 14.

Guía de dumps: `tools/land-dump.md`.

## 6. Bloqueos duros (no son de esfuerzo)

1. **Binarios de Apple.** El userland, el `DeviceTree` del iPhone 7 y los
   firmwares no están en el repo. No los puedo descargar, extraer ni
   redistribuir. Los aportas tú desde un dispositivo que poseas.
2. **Licencia.** Ejecutar iOS en hardware no-Apple va contra la licencia de
   Apple, y el bypass de firma/AMFI puede caer en anti-elusión (DMCA §1201 en
   EE. UU.). Decisión tuya; yo solo trabajo la parte open source (XNU + shim +
   tools) y no te consigo binarios de Apple.
3. **Emparejamiento kernel/userland.** El userland de iOS 14.8 espera
   `xnu-7195.141.2`. Si mezclas userland iOS 14 con el kernel 8796, dyld/shared
   cache/ABI se rompen. Por eso el rebase es obligatorio, no opcional.
4. **16 GB.** El rootfs HFS+ va **sin comprimir** dentro de `userdata`
   (`mkiosroot.sh`). En un equipo de 16 GB no cabe un rootfs de iOS 16; uno de
   iOS 14 es más chico y ayuda, pero hay que medir y probablemente recortar.

## 7. Reproducir la medición

```bash
# 1) traer el árbol de kernel (una vez)
./xnu-7195/fetch-tree.sh            # deja ./xnu-7195-src

# 2) medir la serie heredada contra 7195
PATCHDIR=$PWD/xnu/patches tools/rebase-check-7195.sh \
    xnu-7195-src xnu-7195/rebase-report-inherited.csv

# 3) mide el set forward-portado (usa ORDER, no orden numérico)
PATCHDIR=$PWD/xnu-7195/patches tools/rebase-check-7195.sh
#    resultado esperado: applied=34 failed=0
```

El verificador hace `checkout --detach` del tag `xnu-7195.141.2` y restaura la
rama al terminar, así que no mueve tu trabajo. Si el árbol está en otra ruta:

```bash
XNU7195=/ruta/al/xnu-7195 PATCHDIR=$PWD/xnu-7195/patches tools/rebase-check-7195.sh
```

## 8. Estado

- [x] Base `santoni` congelada y en rama propia (`port/xnu-7195`).
- [x] Árbol `xnu-7195.141.2` identificado y descargable por script.
- [x] Medición real de los 243 parches (24 OK / 219 conflicto).
- [x] Clasificación core vs adds-files y lista de 104 archivos faltantes.
- [x] Guía de dumps de `land`.
- [x] Fase 1 (boot/consola) forward-portada a `xnu-7195/patches/` (34/34 aplican).
- [x] Fase 2 parcial: `0008` reducido a los huecos que siguen existiendo en 7195;
      `0005` descartado por obsoleto (ver `xnu-7195/patches/README.md`).
- [x] Fase 3 parcial: `0032` y `0033` portados; `0013` descartado; `0014`
      identificado como reescritura (cckprng de 7195 no tiene `drbg_state`).
- [ ] Fase 1 compilada en macOS + Xcode 16.
- [ ] Fases 2-5.
- [ ] Drivers de `land` (panel, touch, PMIC, eMMC).
- [ ] Rootfs iOS 14 + ADT `iPhone8,1` (iPhone SE 2016; el documento heredado
      asumía `iPhone9,1`/iPhone 7, misma generación de kernel xnu-7195).
- [ ] Prueba en hardware.

## 9. Compilación por CI

Sí: `.github/workflows/xnu-7195.yml` (rama `port/xnu-7195`) compila en runners
macOS de GitHub con Xcode 16.0 y el KDK de macOS 13.5, pero
`tools/ci-patch-dxb-7195.sh` fuerza el clon del tag `xnu-7195.141.2` y aplica
`xnu-7195/patches/` en el orden de `ORDER`. Es una build de bring-up: el KDK y
el toolchain no son los originales de iOS 14, así que el éxito de compilación
no está garantizado. No se puede disparar desde aquí; se lanza con
`gh workflow run xnu-7195.yml` en tu fork.
