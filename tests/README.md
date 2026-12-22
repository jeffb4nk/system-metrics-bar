# tests/ — arnés de pruebas (fase RED)

POSIX sh, sin dependencias (nada de bats/python/jq). `LC_ALL=C` siempre.

## Ejecutar

```sh
sh tests/run.sh                 # batería completa (100 tests)
SYSMB_MATRIX=1 sh tests/run.sh  # matriz sh/dash/bash si están disponibles
sh tests/run.sh 07 12           # solo los casos que casan con esos patrones
sh tests/cases/06_gpu.sh        # un caso suelto
```

Salida: `ok - <test>` / `not ok - <test>`; el detalle del fallo va a stderr.
Exit 0 = verde, 1 = hay fallos.

## Contrato de fixtures (lo que `sysmetrics` debe respetar)

| Variable | Significado |
|---|---|
| `PROC_ROOT` | directorio que sustituye a `/proc` (default `/proc`). Archivos: `$PROC_ROOT/stat`, `$PROC_ROOT/meminfo`, `$PROC_ROOT/uptime`, `$PROC_ROOT/net/route`, `$PROC_ROOT/<pid>/comm` |
| `SYS_ROOT` | **raíz falsa del sistema de archivos** (default `/`). Las rutas de sys son `$SYS_ROOT/sys/class/{hwmon,net,drm}/...`; con `SYS_ROOT=/` → `/sys/class/hwmon/...` |
| `SYSMB_DF` | ejecutable usado en lugar de `df` (los stubs `fixtures/df/*` ignoran los argumentos) |
| `SYSMB_NOW` | epoch fijo para `timestamp` de `snapshot` |
| `SYSMB_STATE_DIR` | directorio de estado del caso (aislado por test) |
| `SYSMB_CONFIG` | archivo INI del caso (si no existe → defaults) |

`PROC_ROOT` es el dir de proc; `SYS_ROOT` es la raíz que contiene `sys/`.
Es asimétrico a propósito: es lo que fija §11 del spec (`PROC_ROOT` default
`/proc`, `SYS_ROOT` default `/`).

## Estructura

- `lib.sh` — aserciones (`assert_eq`, `assert_contains`, `assert_match`, `assert_nomatch`, `assert_nlines`, `assert_json_valid`), `run_bin`, `need_bin`/`need_install` y constructores de fixtures (`fx_*`, `state_put_*`, `use_df`, `cfg_*`).
- `run.sh` — descubre `cases/*.sh`, agrega resultados.
- `cases/01..12_*.sh` — un archivo por área de §11 del spec.
- `fixtures/df/` — stubs de `df` (`ok`, `spaces`, `fail`).
- `fixtures/config/` — configs INI de los casos.

## Fixture canónico (`fx_full` en `08_render.sh`)

```
cpu 40%          delta 1000->2000 total, 800->1400 idle ; estado previo "1000 800"
cpu_temp 34°C    hwmon2 k10temp temp1_input=34000
ram 8.0G/16.0G (50%)   MemTotal=16777216, MemAvailable=8388608 KiB
disk 10.5G/47.7G (22%) stub df/ok: total=50000000 used=11000000 KiB
gpu 29°C / n/d / 20%   hwmon4 nouveau 29000, pwm1=50, pwm1_max=255
net ↓488.3K/s ↑97.7K/s enp4s0, estado previo 1000000/500000 @uptime 3718
uptime 1h 2m          3720 s
```

Línea dorada (`line` por defecto):

```
CPU 40% 34°C | RAM 8.0G/16.0G (50%) | DISK 10.5G/47.7G (22%) | GPU 29°C n/d 20% | NET ↓488.3K/s ↑97.7K/s | UP 1h 2m
```

## Notas para @Build

- `assert_nomatch` falla si el regex **casa**; se usa para "no debe aparecer".
- Los tests con permisos (`chmod 500`) fallan si se ejecutan como root (root ignora permisos).
- `install.sh` se prueba siempre con `HOME` y `XDG_RUNTIME_DIR` temporales.
- `test_rendimiento_line_menos_50ms` se salta si `date +%s%N` no da nanosegundos.
