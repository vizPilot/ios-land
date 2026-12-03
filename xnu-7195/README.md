# `xnu-7195` — árbol de trabajo para el rebase a iOS 14

Esta carpeta es para el kernel **iOS 14** (`xnu-7195.141.2`). El kernel 8796
(que usa `xnu/patches` y `xnu/README.md`) queda intacto como base heredada.

- `fetch-tree.sh` — clona `apple-oss-distributions/xnu` en el tag
  `xnu-7195.141.2`. El árbol **no se versiona**.
- `patches/` — parches **ya forward-portados** a 7195 (34; orden en
  `patches/ORDER`, no numérico). Ver `patches/README.md`.
- `rebase-report.csv` — informe del set forward-portado (34/34), generado por
  `../tools/rebase-check-7195.sh`.
- `rebase-report-inherited.csv` — informe de los 243 parches heredados
  (24 OK / 219 conflicto).

## Flujo

```bash
./xnu-7195/fetch-tree.sh
../tools/rebase-check-7195.sh                       # mide la serie heredada
PATCHDIR="$PWD/xnu-7195/patches" ../tools/rebase-check-7195.sh   # mide tu set portado
```

## Compilar

Igual que `xnu/README.md`: macOS + Xcode 16 + `blacktop/darwin-xnu-build`, pero
con `MACOS_VERSION`/tag de 7195 en vez de 8796. El CI actual (`.github/workflows/xnu.yml`)
está fijado a 8796; para 7195 hace falta un workflow/commit pin aparte.

Ver `../PORTING-xnu-7195.md` para el plan completo y los bloqueos.
