# system-metrics-bar

Backend portable para mostrar métricas del sistema en la barra de tu escritorio.
Es un único script POSIX `sh` (`sysmetrics`) que lee `/proc` y `/sys` (más `df`
para discos) y entrega la salida en el formato que espera cada barra:
KDE Plasma (plasmoid propio **Sysmetrics**), waybar, polybar, i3blocks,
xfce4-genmon y texto plano.

En KDE Plasma 6 el repo incluye además el plasmoid **Sysmetrics** (`plasmoid/`,
id `com.sysmetrics.plasmoid`): en el panel inferior muestra solo la
**temperatura del CPU** (`40°C`, o `n/d` si no hay sensor; en rojo y negrita si
supera el umbral) y, al hacer clic, un popup nativo con el **desglose completo**
(Uptime, CPU %/temp, RAM, Disco `/`, GPU temp/uso/fan, Red ↓/↑) leído de
`sysmetrics snapshot`. Se instala con `kpackagetool6` (ver
[Instalación del plasmoid](#instalación-del-plasmoid-kde-plasma-6)).

Sustituye a conky en un escritorio Linux sin daemons, sin root, sin compilación y
sin dependencias que no vengan en cualquier distro.

```
CPU 4% 32°C | RAM 10.7G/31.2G (34%) | DISK 92.2G/457.4G (20%) | GPU 28°C n/d 50% | NET ↓0B/s ↑0B/s | UP 18h 42m
```

- Versión: **1.0.0**
- Plataforma: **Linux únicamente** (`/proc` y `/sys`)
- Documentación: [guía de integración por barra](docs/INSTALL-bars.md) ·
  [spec y plan](docs/system-metrics-bar.spec.md)

## Contenido

- [Qué muestra](#qué-muestra)
- [Qué no incluye](#qué-no-incluye)
- [Requerimientos](#requerimientos)
- [Instalación](#instalación)
- [Instalación del plasmoid (KDE Plasma 6)](#instalación-del-plasmoid-kde-plasma-6)
- [Desinstalación](#desinstalación)
- [Uso (CLI)](#uso-cli)
- [Configuración](#configuración)
- [Estado](#estado)
- [Variables de entorno](#variables-de-entorno)
- [Integración con barras](#integración-con-barras)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Tests](#tests)
- [Limitaciones conocidas](#limitaciones-conocidas)
- [Estado del proyecto y changelog](#estado-del-proyecto-y-changelog)
- [Licencia](#licencia)

## Qué muestra

| Métrica | Token | Fuente | Formato en `line` | Si falta |
|---|---|---|---|---|
| Uptime | `{uptime}` | `/proc/uptime` | `Nd Nh` (≥1 día), `Nh Nm` (≥1 hora), `Nm` | `n/d` |
| CPU % | `{cpu}` | `/proc/stat` (delta entre invocaciones) | `NN%` | `n/d` |
| CPU Temp | `{cpu_temp}` | `hwmon` CPU (`temp1_input`) | `NN°C` | `n/d` |
| RAM | `{ram}` | `/proc/meminfo` (`MemTotal`/`MemAvailable`) | `USED/TOTAL (PCT%)` → `10.7G/31.2G (34%)` | `n/d` |
| Disco raíz | `{disk}` | `df -P -k <punto de montaje>` | `USED/TOTAL (PCT%)` | `n/d` |
| GPU Temp | `{gpu_temp}` | `hwmon` GPU (`temp1_input`) | `NN°C` | `n/d` |
| GPU uso % | `{gpu_use}` | `/sys/class/drm/card*/device/gpu_busy_percent` | `NN%` | `n/d` |
| GPU Fan % | `{gpu_fan}` | `hwmon` GPU (`pwm1`/`pwm1_max` o `fan1_input`/`fan1_max`) | `NN%` | `n/d` |
| Red ↓/↑ | `{net}` | `/sys/class/net/<if>/statistics/{rx,tx}_bytes` (delta) | `↓RX ↑TX` en `B/s`, `N.NK/s`, `N.NM/s` | `n/d` |

Notas:

- La **CPU %** se calcula con el delta de `/proc/stat` entre ticks; en el primer
  arranque (sin estado previo) se usa el promedio desde el boot.
- La **red** se calcula con el delta de bytes dividido por el delta de uptime
  monotónico (`/proc/uptime`); en el primer tick la tasa es `0B/s`.
- **GPU ausente** (sin `hwmon` GPU coincidente y sin `gpu_busy_percent`):
  `gpu_present=false`, los tokens `{gpu_temp}`, `{gpu_use}` y `{gpu_fan}` se
  renderizan **vacíos** (no `n/d`) y los separadores repetidos se colapsan; el
  tooltip omite la línea de GPU.
- **GPU presente** sin sensor de uso (p. ej. `nouveau`): `{gpu_use}` = `n/d`.
- El **disco** usa por defecto el punto de montaje `/` (`metrics.disk_mount`).
- Los sensores hwmon se buscan por **nombre** (`/sys/class/hwmon/*/name`), no
  por número de hwmon.
- Un sensor ausente nunca rompe la salida: se muestra `n/d` (o vacío en GPU
  ausente) y el exit code sigue siendo `0`.

## Qué no incluye

- **Excluido por decisión explícita**: **OS** y **VCore** (conky los mostraba; no
  se reemplazan).
- **Sistemas operativos**: solo Linux. macOS, BSD, Windows y WSL no están
  soportados.
- **Barras fuera de v1**: tint2, lxpanel y GNOME (Argos/Executor). `detect` las
  reporta como `line (no soportado en v1)`.
- Gráficos/históricos, alertas, notificaciones y telemetría remota.
- Instalar o configurar tu barra/panel: el plasmoid se instala con
  `kpackagetool6` y se añade al panel a mano; el resto de barras (waybar,
  polybar, i3blocks, xfce4-genmon) las configuras tú siguiendo
  [docs/INSTALL-bars.md](docs/INSTALL-bars.md). `install.sh` no toca el panel
  ni los widgets.
- La desinstalación **no toca** el panel, los widgets, el autostart
  (`conky.desktop`) ni las configuraciones de barras.

> El plasmoid **Sysmetrics** (`plasmoid/`) es la integración de KDE Plasma 6:
> panel = temperatura del CPU; clic = popup con el desglose completo desde
> `sysmetrics snapshot`. El widget *Command Output* queda como alternativa
> (muestra la línea `sysmetrics line` completa en el panel).

## Requerimientos

- Linux con `/proc` y `/sys` montados.
- `sh` POSIX (`dash`, `ash` de BusyBox o `bash`).
- `awk` (`mawk` o `gawk`).
- `df` (coreutils).
- Utilidades básicas de coreutils: `cat`, `mkdir`, `chmod`, `mv`, `rm`, `date`,
  `id`, `sleep`.
- Sin root, sin daemons, sin red y sin compilación.
- **No** se requiere `python3`, `jq`, `sensors`, `nvidia-smi`, `conky` ni
  `pgrep`.
- El script fuerza `LC_ALL=C` en toda su ejecución (no depende del locale).

## Instalación

```sh
cd system-metrics-bar
./install.sh
```

`install.sh`:

1. Copia `sysmetrics` a `~/.local/bin/sysmetrics` y le da permiso de ejecución.
2. Crea `~/.config/system-metrics-bar/config` a partir de `config.example`
   **solo si no existe**; si ya tienes una config, no la modifica.
3. Es idempotente: puedes re-ejecutarlo sin problemas.
4. No toca el `PATH`, el panel, los widgets, el autostart ni las configs de
   barras.

Añade `~/.local/bin` a tu `PATH` si aún no está (por ejemplo en `~/.profile` o
`~/.bashrc`):

```sh
export PATH="$HOME/.local/bin:$PATH"
```

Comprueba la instalación:

```sh
sysmetrics --version
sysmetrics --check
```

Códigos de salida de `install.sh`: `0` éxito, `1` error de escritura o `HOME`
sin definir, `2` opción desconocida o `--purge` sin `--uninstall`.

## Instalación del plasmoid (KDE Plasma 6)

El plasmoid **Sysmetrics** vive en `plasmoid/` (id `com.sysmetrics.plasmoid`,
API Plasma 6.0+, licencia MIT). Requiere `sysmetrics` instalado en
`~/.local/bin/sysmetrics` (paso anterior) y `kpackagetool6` (viene con
`plasma-workspace`/`kpackagetool6` en Plasma 6).

1. **Instalar el plasmoid** desde la raíz del repo:

   ```sh
   kpackagetool6 --type Plasma/Applet --install plasmoid/
   # si ya estaba instalado y quieres actualizarlo:
   kpackagetool6 --type Plasma/Applet --upgrade plasmoid/
   ```

   Queda en `~/.local/share/plasma/plasmoids/com.sysmetrics.plasmoid/` y se
   puede listar con `kpackagetool6 --type Plasma/Applet --list | grep sysmetrics`.

2. **Añadirlo al panel**: clic derecho en el panel inferior → **Añadir
   widgets** → busca **Sysmetrics** → añádelo (o clic derecho → **Entrar en
   modo edición** → **Añadir widgets**). Si antes tenías el widget *Command
   Output* con `sysmetrics line`, puedes quitarlo.

3. **Configurarlo (opcional)**: clic derecho sobre el widget → **Configurar
   Sysmetrics…**. Pestaña **General**:

   | Ajuste | Clave (`main.xml`) | Default | Descripción |
   |---|---|---|---|
   | Command | `command` | `sysmetrics snapshot` | Comando que imprime el JSON de `snapshot`. Si el panel (plasmashell) no hereda tu `PATH`, usa la ruta absoluta `~/.local/bin/sysmetrics snapshot` (expandida: `/home/<usuario>/.local/bin/sysmetrics snapshot`). |
   | Refresh interval (s) | `interval` | `1` | Segundos entre ejecuciones (1–3600). |
   | CPU temp alert (°C) | `cpu_temp_c_th` | `80` | Umbral local del plasmoid: si `cpu_temp_c` ≥ umbral se muestra en rojo y negrita. |

   La configuración del plasmoid es propia y **independiente** del INI
   `~/.config/system-metrics-bar/config` (que sí afecta a `snapshot`:
   sensores, `disk_mount`, `net_interface`, umbrales de `class`).

4. **Qué se ve**:
   - **En el panel**: solo la temperatura del CPU como texto (p. ej. `40°C`;
     `n/d` si no hay sensor). Se refresca cada `interval` segundos. Si
     `cpu_temp_c >= cpu_temp_c_th` (o el snapshot trae `"class":"warning"`),
     el texto se pinta en color negativo y **negrita**.
   - **Al hacer clic**: popup nativo de Plasma con el desglose completo desde
     `sysmetrics snapshot` — **Uptime**, **CPU** (% · temp), **RAM**
     (usada/total/%), **Disco `/`** (usada/total/%), **GPU** (temp · uso ·
     fan; se omite si `gpu_present` es `false`) y **Red** (↓/↑ con la interfaz).
     Los valores que superan su umbral se resaltan. Se cierra al hacer clic
     fuera o con Esc.
   - Si `sysmetrics` falla o no responde, el popup lo indica (`sysmetrics
     falló` + detalle) sin romper el panel.

Archivos del plasmoid:

```text
plasmoid/
├── metadata.json                 # KPlugin: Id com.sysmetrics.plasmoid, Name Sysmetrics, Plasma 6
└── contents/
    ├── config/
    │   ├── main.xml              # kcfg: command, interval, cpu_temp_c_th
    │   └── config.qml            # ConfigModel → pestaña General
    └── ui/
        ├── main.qml              # PlasmoidItem: compactRepresentation (temp) + fullRepresentation (popup)
        └── configGeneral.qml     # página de configuración (Kirigami.FormLayout)
```

Notas:

- El popup usa un `ColumnLayout` directo (sin `ScrollView`); así no aparece el
  aviso QML de *ScrollView* en Plasma 6.
- El plasmoid ejecuta el comando del ajuste `command` (one-shot) en cada tick
  con `P5Support.DataSource` y un `Timer`; no uses `--watch` en el campo
  `command`.
- Tras `--upgrade`, si el panel no recarga el widget, quítalo y vuelve a
  añadirlo (o reinicia `plasmashell` desde una TTY: `kquitapp6 plasmashell &&
  kstart plasmashell`).
- Para quitarlo: clic derecho sobre el widget → **Quitar**, y
  `kpackagetool6 --type Plasma/Applet --uninstall com.sysmetrics.plasmoid`.

## Desinstalación

```sh
./install.sh --uninstall           # retira el binario y el estado, conserva la config
./install.sh --uninstall --purge   # además elimina la config
./install.sh --help
```

- `--uninstall` elimina `~/.local/bin/sysmetrics` y el directorio de estado
  `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID` (si existe). **Conserva**
  `~/.config/system-metrics-bar/config`. Es idempotente: si el binario ya no
  está, informa y sale con `0`.
- `--uninstall --purge` hace lo mismo y además elimina
  `~/.config/system-metrics-bar/config` (y el directorio
  `~/.config/system-metrics-bar` si queda vacío).
- `--purge` sin `--uninstall` → error por stderr y exit `2`.
- No toca el panel, los widgets, `~/.config/autostart/` (incluido
  `conky.desktop`) ni las configuraciones de barras; tampoco hace `kill` de
  procesos.
- Tras desinstalar, retira **manualmente** el widget o módulo de tu barra. Para
  el plasmoid KDE: clic derecho sobre **Sysmetrics** → **Quitar** y
  `kpackagetool6 --type Plasma/Applet --uninstall com.sysmetrics.plasmoid`. Los
  pasos por barra están en
  [docs/INSTALL-bars.md § Desinstalación](docs/INSTALL-bars.md#desinstalación).

## Uso (CLI)

```text
sysmetrics [subcomando] [--watch [N]]
sysmetrics --check
sysmetrics --help | --version
```

Sin subcomando equivale a `line`. Sin `--watch`, la salida es una sola y el
proceso termina.

### Subcomandos

| Subcomando | Salida |
|---|---|
| `line` | Línea de texto con las métricas (por defecto). |
| `snapshot` | JSON de una línea con todas las métricas y la lista `missing`. |
| `waybar` | JSON de una línea: `{"text":"...","tooltip":"...","class":"ok\|warning"}`. |
| `i3blocks` | Tres líneas: `full_text`, `short_text`, `color` (`#f38ba8` en warning, vacía en ok). |
| `polybar` | Línea de texto con `%` escapado a `%%`; en warning se envuelve en `%{F#f38ba8}...%{F-}`. |
| `xfce` | XML `<txt>...</txt><tool>...</tool>` para xfce4-genmon (saltos del tooltip como `&#10;`). |
| `detect` | Busca barras conocidas en `/proc/*/comm` y sugiere subcomando. |

### Opciones

| Opción | Efecto |
|---|---|
| `--watch [N]` | Repite la salida cada `N` segundos (entero ≥ 1; por defecto `general.interval` de la config). También acepta `--watch=N`. |
| `--check` | Autodiagnóstico: config cargada, sensores detectados, `gpu_busy_percent`, interfaz de red, disco, estado y tiempo del último tick. Exit `0` si el directorio de estado es escribible; `1` si no. |
| `--help`, `-h` | Muestra la ayuda y sale con `0`. |
| `--version`, `-V` | Muestra `sysmetrics 1.0.0` y sale con `0`. |

### Códigos de salida

| Código | Cuándo |
|---|---|
| `0` | Ejecución normal (aunque falten sensores: `n/d`), `--check` con estado escribible, `--help`, `--version`, `detect`. |
| `1` | Solo `--check` cuando el directorio de estado no es escribible. |
| `2` | Subcomando desconocido, opción desconocida, argumento inesperado, `--watch` con valor no numérico o `< 1`. |

### Ejemplos reales

Línea por defecto:

```console
$ sysmetrics line
CPU 4% 32°C | RAM 10.7G/31.2G (34%) | DISK 92.2G/457.4G (20%) | GPU 28°C n/d 50% | NET ↓0B/s ↑0B/s | UP 18h 42m
```

Para waybar:

```console
$ sysmetrics waybar
{"text":"CPU 18% 32°C | RAM 10.7G/31.2G (34%) | DISK 92.2G/457.4G (20%) | GPU 29°C n/d 50% | NET ↓0B/s ↑0B/s | UP 18h 42m","tooltip":"CPU: 18% (32°C)\nRAM: 10.7G/31.2G (34%)\nDISK (/): 92.2G/457.4G (20%)\nGPU: 29°C uso n/d fan 50%\nNET (enp4s0): ↓0B/s ↑0B/s\nUPTIME: 18h 42m","class":"ok"}
```

`snapshot` (formateado aquí para leerlo; la salida real es una sola línea):

```json
{
  "timestamp": 1797953055,
  "uptime_seconds": 67376,
  "cpu_percent": 0,
  "cpu_temp_c": 32,
  "mem_total_kib": 32724320,
  "mem_used_kib": 11198768,
  "mem_percent": 34,
  "disk_mount": "/",
  "disk_total_kib": 479596224,
  "disk_used_kib": 96646680,
  "disk_percent": 20,
  "gpu_present": true,
  "gpu_temp_c": 28,
  "gpu_use_percent": null,
  "gpu_fan_percent": 50,
  "net_iface": "enp4s0",
  "net_rx_bytes": 1411367653,
  "net_tx_bytes": 179257141,
  "net_rx_rate_bps": 0,
  "net_tx_rate_bps": 0,
  "missing": ["gpu_use_percent"],
  "class": "ok"
}
```

Métricas ausentes: el valor es `null` y su clave aparece en `missing`. Un
umbral superado (`cpu_percent`, `ram_percent`, `disk_percent`, `gpu_temp_c`)
produce `"class":"warning"`.

Autodiagnóstico:

```console
$ sysmetrics --check
sysmetrics 1.0.0
config: /home/usuario/.config/system-metrics-bar/config (no existe; se usan defaults internos)
template: CPU {cpu} {cpu_temp} | RAM {ram} | DISK {disk} | GPU {gpu_temp} {gpu_use} {gpu_fan} | NET {net} | UP {uptime}
sensor CPU: k10temp en /sys/class/hwmon/hwmon2 (temp1_input=31500)
sensor GPU: nouveau en /sys/class/hwmon/hwmon4 (temp1_input=28000)
gpu_busy_percent: no disponible
red: interfaz enp4s0
disco: / -> 92.2G/457.4G (20%)
estado: /run/user/1000/sysmetrics-1000 (escribible)
último tick: 7 ms
result: OK
```

Detección de barras:

```console
$ sysmetrics detect
plasmashell (pid 2704) -> sysmetrics line (widget Command Output; en KDE el plasmoid Sysmetrics usa `sysmetrics snapshot`)
```

> `detect` no conoce el plasmoid: sugiere `line (widget Command Output)` para
> `plasmashell`. En KDE la integración recomendada es el plasmoid **Sysmetrics**
> (ver [Instalación del plasmoid](#instalación-del-plasmoid-kde-plasma-6)),
> que consume `sysmetrics snapshot`.

Modo continuo (para barras que leen stdout en streaming):

```sh
sysmetrics waybar --watch 1
```

## Configuración

Archivo INI en `~/.config/system-metrics-bar/config` (ruta alternativa:
variable `SYSMB_CONFIG`). Si no existe, se usan los defaults internos. El
archivo de ejemplo es [`config.example`](config.example):

```ini
# system-metrics-bar — configuración (opcional; todo tiene default)
# Copia este archivo a ~/.config/system-metrics-bar/config y ajusta.

[general]
interval=1
template=CPU {cpu} {cpu_temp} | RAM {ram} | DISK {disk} | GPU {gpu_temp} {gpu_use} {gpu_fan} | NET {net} | UP {uptime}
short_template=CPU {cpu} | RAM {ram} | NET {net}
separator=|

[metrics]
disk_mount=/
net_interface=auto

[sensors]
# Listas separadas por coma; se busca /sys/class/hwmon/*/name
cpu_hwmon=k10temp,coretemp,zenpower,cpu_thermal,soc_thermal
gpu_hwmon=nouveau,amdgpu,nvidia,radeon

[thresholds]
cpu_percent=80
ram_percent=90
disk_percent=90
gpu_temp_c=80
```

| Sección.Clave | Default | Descripción |
|---|---|---|
| `general.interval` | `1` | Segundos usados por `--watch` sin `N`. Entero ≥ 1 (otro valor → default). |
| `general.template` | plantilla completa | Plantilla de `line`. Vacía → default. |
| `general.short_template` | `CPU {cpu} \| RAM {ram} \| NET {net}` | Texto corto (`short_text` de i3blocks). |
| `general.separator` | `\|` | Separador que `clean_line` usa para colapsar repeticiones y recortar extremos. |
| `metrics.disk_mount` | `/` | Punto de montaje para `df -P -k`. |
| `metrics.net_interface` | `auto` | Interfaz de red; `auto` la detecta (default route → primera no-loopback `up` → primera no-loopback). |
| `sensors.cpu_hwmon` | `k10temp,coretemp,zenpower,cpu_thermal,soc_thermal` | Nombres hwmon candidatos para CPU, en orden de prioridad. |
| `sensors.gpu_hwmon` | `nouveau,amdgpu,nvidia,radeon` | Nombres hwmon candidatos para GPU, en orden de prioridad. |
| `thresholds.cpu_percent` | `80` | Umbral de `class=warning` (se activa si el valor ≥ umbral). |
| `thresholds.ram_percent` | `90` | Ídem. |
| `thresholds.disk_percent` | `90` | Ídem. |
| `thresholds.gpu_temp_c` | `80` | Ídem (solo si hay GPU). |

Reglas de parseo:

- Comentarios: líneas que empiezan con `#` o `;`. `[sección]` agrupa y
  `clave=valor` (con trim de espacios). No hay comentarios al final de línea.
- Línea malformada, sección vacía o clave desconocida → se ignora. `--check`
  las lista como `warning:`.
- Valor numérico inválido en `interval` o umbrales → se usa el default.
- Tokens disponibles: `{cpu}`, `{cpu_temp}`, `{ram}`, `{disk}`, `{gpu_temp}`,
  `{gpu_use}`, `{gpu_fan}`, `{net}`, `{uptime}`. Un token desconocido queda
  literal.
- La config se lee en cada invocación; en `--watch` se lee **una vez** al
  inicio del proceso.

## Estado

Directorio: `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID` (override:
`SYSMB_STATE_DIR`). Permisos `700` al crearse. Escritura atómica
(`.tmp.$$` + `mv`).

| Archivo | Formato | Uso |
|---|---|---|
| `cpu` | `<total> <idle>` | Delta de `/proc/stat` entre invocaciones. |
| `net` | `<iface> <rx_bytes> <tx_bytes> <uptime_s>` | Tasa de red entre invocaciones. |

Si el directorio no es escribible, `sysmetrics` opera sin estado: CPU = promedio
desde el boot, red = `0B/s`, salida válida y exit `0`; `--check` lo reporta y
devuelve `1`.

## Variables de entorno

| Variable | Default | Uso |
|---|---|---|
| `SYS_ROOT` | `/` | Raíz falsa que contiene `sys/` (tests/fixtures). |
| `PROC_ROOT` | `/proc` | Directorio que sustituye a `/proc` (tests/fixtures). |
| `SYSMB_CONFIG` | — | Ruta alternativa del archivo INI. |
| `SYSMB_STATE_DIR` | — | Directorio de estado alternativo. |
| `SYSMB_DF` | `df` | Ejecutable usado en lugar de `df`. |
| `SYSMB_NOW` | — | Epoch fijo para el `timestamp` de `snapshot`. |

## Integración con barras

Guía detallada (pasos, configuración por barra y desinstalación):
**[docs/INSTALL-bars.md](docs/INSTALL-bars.md)**.

Resumen:

| Barra | Comando | Extra |
|---|---|---|
| KDE Plasma 6 (plasmoid **Sysmetrics**) | `sysmetrics snapshot` (ajuste `command` del plasmoid; ver [Instalación del plasmoid](#instalación-del-plasmoid-kde-plasma-6)) | Panel: `40°C` (rojo/negrita si ≥ `cpu_temp_c_th`); clic: popup con el desglose. `kpackagetool6 --type Plasma/Applet --install plasmoid/`. |
| KDE Plasma (widget *Command Output*, alternativa) | `~/.local/bin/sysmetrics line` | Intervalo `1` s; muestra la línea completa como texto; sin color por umbral. |
| waybar | `~/.local/bin/sysmetrics waybar` | Módulo `custom/sysmetrics`, `"return-type": "json"`, `"interval": 1`. |
| polybar | `~/.local/bin/sysmetrics polybar` | `[module/sysmetrics]` `type = custom/script`, `interval = 1`. |
| i3blocks | `~/.local/bin/sysmetrics i3blocks` | Bloque `interval=1` (3 líneas: full_text/short_text/color). |
| xfce4-genmon | `~/.local/bin/sysmetrics xfce` | Plugin *Generic Monitor*, periodo `1` s. |

Flujo de una invocación:

```mermaid
flowchart LR
    BAR["Barra: KDE · waybar · polybar · i3blocks · xfce"] -->|"sysmetrics SUBCMD"| CLI["sysmetrics (POSIX sh)"]
    PLAS["Plasmoid Sysmetrics (KDE Plasma 6): panel temp CPU + popup"] -->|"sysmetrics snapshot"| CLI
    CLI --> CFG["config INI: ~/.config/system-metrics-bar/config"]
    CLI --> PROC["/proc: stat · meminfo · uptime · net/route · */comm"]
    CLI --> SYS["/sys: class/hwmon · class/net · class/drm"]
    CLI --> DF["df -P -k (disk_mount)"]
    CLI --> ST["estado: STATE_DIR/cpu y net"]
    CLI -->|"line · snapshot · waybar · i3blocks · polybar · xfce"| BAR
```

El diagrama de componentes completo y el modelo de datos están en
[docs/system-metrics-bar.spec.md § 7–8](docs/system-metrics-bar.spec.md#7-architecture-overview).

## Estructura del repositorio

```text
system-metrics-bar/
├── sysmetrics                 # ejecutable POSIX sh (backend + adaptadores)
├── install.sh                 # instala / desinstala: [--uninstall [--purge]] [--help]
├── config.example             # INI de ejemplo comentado
├── LICENSE                    # licencia MIT
├── README.md                  # este archivo
├── docs/
│   ├── system-metrics-bar.spec.md   # spec y plan (decisiones, contratos, cierre)
│   └── INSTALL-bars.md              # integración por barra + desinstalación
├── plasmoid/                  # applet KDE Plasma 6 "Sysmetrics" (id com.sysmetrics.plasmoid)
│   ├── metadata.json          # KPlugin: Id, Name, Version 1.0.0, API Plasma 6.0
│   └── contents/
│       ├── config/
│       │   ├── main.xml       # kcfg: command, interval, cpu_temp_c_th
│       │   └── config.qml     # ConfigModel → pestaña General
│       └── ui/
│           ├── main.qml       # panel: temp CPU · clic: popup con desglose (sysmetrics snapshot)
│           └── configGeneral.qml  # página de configuración del widget
└── tests/
    ├── README.md              # contrato de fixtures y cómo ejecutar la suite
    ├── run.sh                 # arnés de pruebas (POSIX sh)
    ├── lib.sh                 # aserciones y constructores de fixtures
    ├── cases/                 # 01..12_*.sh — 100 tests
    └── fixtures/              # configs INI y stubs de df
```

## Tests

Sin `bats`, `python3` ni `jq`: el arnés es POSIX `sh` y usa fixtures propios
(`PROC_ROOT`, `SYS_ROOT`, `SYSMB_DF`, `SYSMB_CONFIG`, `SYSMB_STATE_DIR`,
`SYSMB_NOW`).

```sh
sh tests/run.sh                   # batería completa (100 tests)
SYSMB_MATRIX=1 sh tests/run.sh    # matriz sh/dash/bash si están disponibles
sh tests/run.sh 07 12             # solo casos que casan con esos patrones
sh tests/cases/06_gpu.sh          # un caso suelto
```

Resultado de la última ejecución (v1.0.0, 2026-12-22): **100/100 `ok`** en la
suite base y **300/300 `ok`** en la matriz `sh`/`dash`/`bash`.

Detalles del arnés en [tests/README.md](tests/README.md).

## Limitaciones conocidas

Observaciones no bloqueantes registradas por @QA en la validación final:

1. **`metrics.net_interface` sin validación de caracteres.** El valor del
   config se usa tal cual como componente de ruta bajo
   `$SYS_ROOT/sys/class/net/` (solo lectura). La config es del propio usuario y
   no hay `eval` ni ejecución; un valor inexistente o con caracteres raros
   simplemente produce `n/d` para la red.
2. **Aritmética del shell en 32 bits.** Las tasas de red calculan `Δbytes × 100`
   en aritmética entera del shell (`metric_net`), y `human_kib` multiplica por
   20. En shells con enteros de 32 bits, un tráfico muy alto entre ticks
   (más de ~20 MiB por tick) podría desbordar y dar una tasa incorrecta. En
   `x86_64` (`dash`/`bash` con enteros de 64 bits) no ocurre.
3. **Permisos del directorio de estado.** `state_init` aplica `chmod 700` solo
   cuando crea el directorio; si `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID` ya
   existía con otros permisos, no los corrige. Mitigación manual:
   `chmod 700 "$XDG_RUNTIME_DIR/sysmetrics-$(id -u)"` o borrar el directorio.
4. **`HOME` vacío con `--purge`.** `install.sh` valida `HOME` antes que la
   combinación `--purge` sin `--uninstall`, así que
   `HOME= ./install.sh --uninstall --purge` (o `HOME= ./install.sh --purge`)
   sale con `1` en lugar de `2`. Con `HOME` definido el comportamiento es el
   documentado (`--purge` solo → exit `2`).

Otras consideraciones de diseño:

- En `--watch` la config se lee una vez al inicio; si la editas, reinicia el
  proceso para aplicar los cambios.
- Invocaciones concurrentes de `sysmetrics` pueden pisar el estado entre sí
  (la escritura es atómica, pero es un único archivo por métrica). Las barras
  invocan secuencialmente, así que es aceptable.
- El plasmoid **Sysmetrics** solo muestra la temperatura del CPU en el panel y
  el desglose en su popup; no muestra la línea completa en el panel (para eso
  está el widget *Command Output*, que no admite color por umbral). El color
  por umbral en KDE lo aplica el plasmoid sobre la temperatura (rojo/negrita si
  ≥ `cpu_temp_c_th` o `class=warning`) y sobre las filas del popup; en waybar,
  polybar e i3blocks se aprovecha `class=warning`.
- El plasmoid resuelve `command` con el `PATH` de `plasmashell`; si el panel
  no hereda `~/.local/bin`, configura la ruta absoluta en su ajuste `command`.

## Estado del proyecto y changelog

**Post-pipeline — plasmoid KDE Sysmetrics (2026-12-22)**

- **Plasmoid KDE Plasma 6** (`plasmoid/`, id `com.sysmetrics.plasmoid`, nombre
  visible **Sysmetrics**, versión 1.0.0): añadido al repo e instalado en el
  panel del usuario (`kpackagetool6 --type Plasma/Applet --install plasmoid/`),
  sustituyendo al widget *Command Output*.
  - Panel inferior: **solo temperatura del CPU** (`40°C` / `n/d`), refresco
    cada 1 s; rojo y negrita si `cpu_temp_c >= cpu_temp_c_th` (default 80) o
    `class=warning`.
  - Clic: popup nativo de Plasma con **Uptime, CPU %/temp, RAM
    usada/total/%, Disco `/`, GPU temp/uso/fan, Red ↓/↑** desde
    `sysmetrics snapshot`; se cierra al hacer clic fuera.
  - Configuración propia (`contents/config/main.xml`, `configGeneral.qml`):
    `command` (default `sysmetrics snapshot`), `interval` (1), `cpu_temp_c_th`
    (80).
  - `ColumnLayout` directo en el popup (sin `ScrollView`) para eliminar el
    aviso QML.
  - Documentado en [Instalación del plasmoid](#instalación-del-plasmoid-kde-plasma-6)
    y [docs/INSTALL-bars.md](docs/INSTALL-bars.md) (KDE Plasma: plasmoid como
    método principal, *Command Output* como alternativa).

**v1.0.0 — 2026-12-22 — cerrado (F6 @Docs)**

- **F1–F3**: núcleo (CLI, config INI, estado atómico, colectores de métricas),
  sensores (hwmon, disco, red), adaptadores (`line`, `snapshot`, `waybar`,
  `i3blocks`, `polybar`, `xfce`), `--check`, `detect`, `--watch`.
- **F4**: `install.sh` (instalar / `--uninstall` / `--uninstall --purge`),
  `config.example` y guía de barras.
- **F5 (@QA) — PASSED**:
  - Suite `sh tests/run.sh`: **100/100 `ok`**.
  - Matriz `SYSMB_MATRIX=1 sh tests/run.sh` (`sh`/`dash`/`bash`): **300/300 `ok`**.
  - Rendimiento: **11.4 ms/tick promedio** en `sysmetrics line` (< 50 ms, SC-1).
  - Consumo: **0.7 % CPU** en `sysmetrics line --watch 1` (< 1 %).
  - `sysmetrics --check` real: `result: OK`, exit `0` (`k10temp` hwmon2,
    `nouveau` hwmon4, `enp4s0`, `/`; `gpu_busy_percent: no disponible`, esperado
    en `nouveau`).
- **F6 (@Docs)**: `README.md`, `docs/INSTALL-bars.md`, sincronización del spec
  (§7 sin `state_get`, contratos reales, `separator` en el INI, tooltip de
  waybar, TZ eliminado de variables de entorno) y limitaciones conocidas.
- **Post-pipeline (docs)**: licencia **MIT** añadida (`LICENSE`, año 2026,
  titular `system-metrics-bar contributors`); sección de licencia del README y
  referencia del spec actualizadas.
- **SC-10 (KDE)**: cubierto por el plasmoid **Sysmetrics** (validado
  visualmente por el usuario: `40°C` en el panel y popup con el desglose).

## Licencia

Este proyecto se distribuye bajo la licencia **MIT**. Consulta el archivo
[LICENSE](LICENSE) para el texto completo.

Copyright (c) 2026 system-metrics-bar contributors.
