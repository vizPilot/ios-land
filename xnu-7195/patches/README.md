# `xnu-7195/patches/` — parches forward-portados

Aquí van **solo** los parches ya adaptados a `xnu-7195.141.2`. Se aplican en
orden numérico igual que la serie original (`xnu/patches`).

El verificador los mide con:

```bash
PATCHDIR="$PWD/xnu-7195/patches" ../tools/rebase-check-7195.sh
```

## Semilla: parches que YA aplican sobre 7195 sin tocar nada

Estos 24 aplican limpios en secuencia contra `xnu-7195.141.2`
(medido con `tools/rebase-check-7195.sh`). Se pueden copiar tal cual como
punto de partida:

```
0001-new-clang-drop-removed-auto-var-init-flag.patch
0006-sweet-master-config-open-source-asm-pmap.patch
0007-sweet-stub-apple-internal-headers.patch
0016-sweet-device-tree-platform-expert.patch
0018-sweet-boot-cpu-driver.patch
0019-sweet-builtin-pthread.patch
0020-sweet-portable-aes-cbc.patch
0023-sweet-builtin-sha256-for-libkern.patch
0024-sweet-mockfs-virtual-ramdisk-io.patch
0027-sweet-bearssl-md5.patch
0028-sweet-ufs-root-device.patch
0030-sweet-ufs-writes.patch
0034-sweet-ufs-dma-above-4g.patch
0039-sweet-coredump-default-off.patch
0042-sweet-short-exec-log.patch
0048-sweet-devnull-tee.patch
0052-sweet-hfs-rename-swap.patch
0070-sweet-pid-hibernate.patch
0101-topaz-real-dcache-flush.patch
0171-santoni-coherent-wfi.patch
0210-santoni-gpu-mockfs-lp64-registration.patch
0216-santoni-gpu-user-fault-observation.patch
0217-santoni-gpu-user-fault-osfmk-declarations.patch
0218-santoni-gpu-user-fault-code-boundary.patch
```

## Notas

- `0002` (UIO_STACKBUF) es **descartable** para 7195: ese código todavía usa
  `char uio_buf[]`, sin el `uio_stackbuf_t` sobre-alineado que motivó el parche.
- Antes de copiar un parche, confirma con la tabla de `../PORTING-xnu-7195.md`
  que su dependencia (archivo creado por otro parche) ya está incluida.
