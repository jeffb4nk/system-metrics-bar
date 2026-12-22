# system-metrics-bar — Specification & Plan

> **Estado**: Implementado y verificado — **v1.0.0** (F5 @QA PASSED; cierre F6 @Docs). Ver **Anexo C**.
> **Post-v1.0.0 (2026-12-22)**: se añadió el plasmoid KDE Plasma 6 **Sysmetrics** (`plasmoid/`, id `com.sysmetrics.plasmoid`), que sustituye al widget *Command Output* como integración recomendada en KDE. Ver **Anexo D**.
> **Fecha**: 2026-12-22
> **Repo**: `/home/red/Desktop/system-metrics-bar/` (decisión explícita del usuario: código y docs juntos en el repo; se subirá luego a GitHub)
> **Sustituye a**: conky (`~/.config/conky/conky.conf`, `~/.config/conky/reading.sh`, `~/.config/autostart/conky.desktop`)

---

## Part 1: Specification

### 1. Feature Overview

**Why**: El usuario quiere eliminar conky por completo y ver las mismas métricas de sistema en su barra inferior, pero con algo que no dependa de un solo escritorio/barra ni de binarios que no existan en todas las distros.

**What**: Un backend portable (`sysmetrics`, script POSIX sh) que lee métricas de `/proc` y `/sys` (más `df` para discos) y las renderiza en el formato que espera cada barra (KDE Plasma 6 vía plasmoid propio **Sysmetrics** o, como alternativa, el widget Command Output; waybar, polybar, i3blocks, xfce4 genmon, texto plano), con degradación elegante a `n/d` cuando falta un sensor.

**Scope (IN)**:
- Linux únicamente. Lectura de `/proc` y `/sys`; sin daemons, sin compilación, sin root.
- Métricas aprobadas: **Uptime, CPU %, CPU Temp, RAM (usada/total/%), Disco (`/` por defecto, configurable) (usado/total/%), GPU Temp, GPU uso %, GPU Fan %, Red (interfaz auto, bajada/subida actuales)**.
- Un CLI `sysmetrics` con subcomandos adaptadores: `line`, `snapshot`, `waybar`, `i3blocks`, `polybar`, `xfce`, `detect`, `--check`, `--watch N`.
- Config INI portable en `~/.config/system-metrics-bar/config`.
- v1 barras: **KDE Plasma 6 (plasmoid propio "Sysmetrics" — panel: temperatura CPU; clic: popup con el desglose desde `sysmetrics snapshot`; alternativa: widget Command Output con `sysmetrics line`), waybar, polybar, i3blocks, xfce4 genmon**.
- Plasmoid KDE (`plasmoid/`): añadido post-v1.0.0 (Anexo D). Configuración propia (`command`, `interval`, `cpu_temp_c_th`), instalación con `kpackagetool6`. `install.sh` no lo instala ni toca el panel.
- Migración: la guía indica quitar `conky.desktop` del autostart (lo hace el usuario manualmente).
- **Instalación y desinstalación**: `install.sh` (copia el script a `~/.local/bin` y crea config inicial si no existe) y `install.sh --uninstall` (retira el binario y el estado; **conserva la config**) / `install.sh --uninstall --purge` (retira también la config). Ver FR-30..FR-32.

**Scope (OUT)**:
- **OS y VCore**: excluidos por pedido explícito (conky los mostraba; no se reemplazan).
- macOS / BSD / Windows. WSL no soportado oficialmente.
- tint2, lxpanel y GNOME (Argos/Executor) quedan para v2.
- Applet QML propio para Plasma: inicialmente descartado (D11, se usaba el widget Command Output); **post-v1.0.0 se implementó** el plasmoid `com.sysmetrics.plasmoid` (Anexo D) y pasó a ser la integración recomendada en KDE, con *Command Output* como alternativa.
- Charts/históricos, alertas, notificaciones, telemetría remota.
- Instalar o configurar las barras por el usuario; no se toca la UI ni el panel.
- La desinstalación **no** toca panel, widgets, configs de barras ni el autostart (ni `conky.desktop`): eso es manual del usuario.

### 2. User Stories

- **US-1** `Como usuario de KDE Plasma, quiero ver las métricas en mi panel inferior con el widget Command Output, para no volver a tener conky flotando en el escritorio.` (cubierta en KDE por el plasmoid **Sysmetrics**, Anexo D: temperatura CPU en el panel y desglose en popup; *Command Output* queda como alternativa).
- **US-2** `Como usuario de waybar/polybar/i3blocks/xfce4-panel en otra distro, quiero que sysmetrics emita el formato que mi barra consume, para reutilizar el mismo backend sin reescribirlo.`
- **US-3** `Como usuario con otra GPU (nouveau, amdgpu, nvidia) o sin GPU, quiero que las métricas ausentes muestren n/d en vez de romper la barra, para que la salida siga siendo válida en cualquier máquina.`
- **US-4** `Como usuario, quiero configurar intervalo, plantilla, sensores y umbrales en un archivo INI, para ajustar la barra sin editar el script.`
- **US-5** `Como usuario, quiero un comando de autodiagnóstico (--check) que muestre qué sensores/interfaces detectó y cuánto tarda, para depurar una instalación nueva.`
- **US-6** `Como usuario que migra desde conky, quiero una guía clara para desactivar conky y activar el widget, para hacerlo yo mismo en minutos.`
- **US-7** `Como usuario que instaló sysmetrics y quiere quitarlo, quiero un comando de desinstalación que retire el binario (y opcionalmente la config) sin tocar mi panel ni mis barras, para volver atrás limpiamente.`

Criterios de aceptación → secciones 3 y 5 (cada US queda cubierta por requisitos FR-* y criterios SC-*).

### 3. Functional Requirements

Todas verificables por tests con fixtures (`SYS_ROOT`, `PROC_ROOT`, `SYSMB_DF`, `SYSMB_NOW`, `SYSMB_STATE_DIR`).

**CLI**
- [x] **FR-1** `sysmetrics` acepta subcomandos: `line`, `snapshot`, `waybar`, `i3blocks`, `polybar`, `xfce`, `detect`, `--check`, `--help`, `--version`. Subcomando desconocido → mensaje a stderr y exit 2.
- [x] **FR-2** Sin argumentos equivale a `line`.
- [x] **FR-3** `--watch N` (N entero ≥ 1, default = `interval` de config) repite la salida del subcomando cada N segundos (proceso persistente para barras que lo necesiten). Sin `--watch` la salida es one-shot y el proceso termina.

**Métricas**
- [x] **FR-4 Uptime**: leer `/proc/uptime` (primer campo, segundos). Formato: `≥1d` → `Nd Nh`; `≥1h` → `Nh Nm`; si no → `Nm`. Token `{uptime}` p. ej. `3h 12m`.
- [x] **FR-5 CPU %**: delta de la línea `cpu` de `/proc/stat`: `idle_all = idle + iowait`, `total = user+nice+system+idle+iowait+irq+softirq+steal`; `pct = round(100*(1 - Δidle/Δtotal))`. Estado previo (`total idle`) en `$STATE/cpu`. Primer arranque (sin estado): porcentaje desde el boot (misma fórmula con totales absolutos). `Δtotal ≤ 0` → `0`. Token `{cpu}` = `NN%`.
- [x] **FR-6 CPU Temp**: descubrir hwmon cuyo `name` coincide con la lista de candidatos (config `sensors.cpu_hwmon`, default `k10temp,coretemp,zenpower,cpu_thermal,soc_thermal`); leer `temp1_input`; `°C = round(valor/1000)`. Token `{cpu_temp}` = `NN°C`. Si no hay → `n/d`.
- [x] **FR-7 RAM**: `/proc/meminfo`: `used = MemTotal - MemAvailable` (si `MemAvailable` no existe → `MemFree + Buffers + Cached`); `pct = round(used*100/MemTotal)`. Token `{ram}` = `USED/TOTAL (PCT%)` con unidades humanas: GiB con 1 decimal si ≥1 GiB, si no MiB entero (p. ej. `3.1G/30.5G (33%)`).
- [x] **FR-8 Disco**: `df -P -k <mount>` (config `metrics.disk_mount`, default `/`); `used` y `total` en KiB; `pct = round(used*100/total)`. Token `{disk}` = `USED/TOTAL (PCT%)` (mismas unidades que RAM). Si `df` falla o no existe → `n/d`.
- [x] **FR-9 GPU Temp**: hwmon cuyo `name` esté en `sensors.gpu_hwmon` (default `nouveau,amdgpu,nvidia,radeon`); `temp1_input`/1000 redondeado. Token `{gpu_temp}` = `NN°C`.
- [x] **FR-10 GPU uso %**: leer `/sys/class/drm/card*/device/gpu_busy_percent` (primer archivo existente); si no existe (caso nouveau) o no se puede leer → `n/d`. Token `{gpu_use}` = `NN%` o `n/d`.
- [x] **FR-11 GPU Fan %**: en el hwmon GPU, leer `pwm1` y `pwm1_max` (default 255 si no existe) → `round(pwm*100/max)`; si no hay `pwm1`, probar `fan1_input`/`fan1_max`; si tampoco → `n/d`. Token `{gpu_fan}` = `NN%` o `n/d`.
- [x] **FR-12 Detección de GPU**: si no se encuentra ningún hwmon GPU y no existe `gpu_busy_percent`, entonces `gpu_present=false` y los tokens `{gpu_temp}`, `{gpu_use}`, `{gpu_fan}` se renderizan como cadena vacía (no `n/d`).
- [x] **FR-13 Red**: interfaz = config `metrics.net_interface`; `auto` (default): interfaz del default route en `/proc/net/route` (dest `00000000`), si no, primera interfaz `≠ lo` con `/sys/class/net/<if>/operstate == up`, si no, primera `≠ lo`. Bytes desde `/sys/class/net/<if>/statistics/rx_bytes` y `tx_bytes` (o `/sys/class/net/<if>/rx_bytes`, `tx_bytes`). Tasa: delta de bytes / delta de tiempo monotónico (`/proc/uptime`), estado previo en `$STATE/net` (`iface rx tx uptime`). Primer arranque → tasa `0`. `Δ ≤ 0` o contadores reiniciados → tasa `0`. Token `{net}` = `↓RX ↑TX` con tasa humana: `<1024` → `NB/s`; `<1048576` → `N.NK/s`; si no → `N.NM/s`. Sin interfaz → `n/d`. El valor de `metrics.net_interface` se usa tal cual como componente de ruta bajo `$SYS_ROOT/sys/class/net/` (sin validación de caracteres; solo lectura, config del usuario: ver Limitaciones del README).
- [x] **FR-14** Los tokens `{cpu}`, `{cpu_temp}`, `{ram}`, `{disk}`, `{gpu_temp}`, `{gpu_use}`, `{gpu_fan}`, `{net}`, `{uptime}` se sustituyen en `template` (config `general.template`). Tokens desconocidos quedan literales.

**Render / adaptadores**
- [x] **FR-15 `line`**: sustituye tokens en `general.template`, une los valores vacíos colapsando espacios (sin `| |` ni separador doble) y recorta `|` inicial/final. Default: `CPU {cpu} {cpu_temp} | RAM {ram} | DISK {disk} | GPU {gpu_temp} {gpu_use} {gpu_fan} | NET {net} | UP {uptime}` (un solo espacio antes de `|`).
- [x] **FR-16 `snapshot`**: imprime JSON plano (esquema en §8) con claves del ejemplo: `timestamp`, `uptime_seconds`, `cpu_percent`, `cpu_temp_c`, `mem_total_kib`, `mem_used_kib`, `mem_percent`, `disk_mount`, `disk_total_kib`, `disk_used_kib`, `disk_percent`, `gpu_present`, `gpu_temp_c`, `gpu_use_percent`, `gpu_fan_percent`, `net_iface`, `net_rx_bytes`, `net_tx_bytes`, `net_rx_rate_bps`, `net_tx_rate_bps`, `missing: [...]`, `class`. Métrica ausente → `null` (y nombre en `missing`).
- [x] **FR-17 `waybar`**: una línea JSON `{"text":"...","tooltip":"...","class":"ok|warning"}`. `text` = `line`; `tooltip` = detalle multilínea con una línea por métrica: `CPU: <pct> (<temp>)`, `RAM: <ram>`, `DISK (<mount>): <disk>`, `GPU: <temp> uso <use> fan <fan>` (solo si `gpu_present`), `NET (<iface>): <net>` (o `NET: <net>` si no hay interfaz detectada) y `UPTIME: <uptime>`; valores ausentes como `n/d`; `class` = `warning` si alguna métrica supera su umbral (§config), si no `ok`. JSON con escape correcto de `"`, `\`, control y saltos (`\n`).
- [x] **FR-18 `i3blocks`**: 3 líneas: `full_text` (line), `short_text` (sustitución de `general.short_template`, default `CPU {cpu} | RAM {ram} | NET {net}`), `color` (`#f38ba8` si `class=warning`, si no línea vacía). Sin bloque de color extra.
- [x] **FR-19 `polybar`**: una línea, texto de `line` con `%` escapado a `%%`; si `class=warning` se envuelve en `%{F#f38ba8}...%{F-}`; si no, sin markup de color.
- [x] **FR-20 `xfce`**: una línea XML `<txt>line</txt><tool>tooltip con saltos como &#10;</tool>` con `&`, `<`, `>` escapados en ambos.
- [x] **FR-21 `detect`**: escanea `/proc/*/comm` buscando `waybar`, `polybar`, `i3blocks`, `xfce4-panel`, `plasmashell`, `tint2`, `lxpanel`, `gnome-shell` y sugiere subcomando (`waybar→waybar`, `polybar→polybar`, `i3blocks→i3blocks`, `xfce4-panel→xfce`, `plasmashell→line (widget Command Output)`, resto → `line (no soportado en v1)`). Sin detección → exit 0 con mensaje informativo.
- [x] **FR-22 `--check`**: imprime config cargada (ruta + defaults/archivo), sensores detectados (nombre hwmon + ruta + valor crudo), disponibilidad de `gpu_busy_percent`, interfaz de red elegida, disco, escribibilidad del dir de estado, tiempo del último tick en ms y `result: OK`. Exit 0 siempre que el núcleo funcione (sh/awk/estado escribible); exit 1 si el dir de estado no es escribible.

**Config y estado**
- [x] **FR-23** Config INI en `~/.config/system-metrics-bar/config` (override `SYSMB_CONFIG`). Si no existe → defaults internos. Líneas `#`/`;` ignoradas, `[sección]` agrupa, `clave=valor` con trim. Clave inválida o línea malformada → se ignora; `--check` la lista como warning.
- [x] **FR-24** Secciones y claves: `[general] interval=1 | template=... | short_template=... | separator=|`; `[metrics] disk_mount=/ | net_interface=auto`; `[sensors] cpu_hwmon=... | gpu_hwmon=...`; `[thresholds] cpu_percent=80 | ram_percent=90 | disk_percent=90 | gpu_temp_c=80`.
- [x] **FR-25** Estado en `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID/` (override `SYSMB_STATE_DIR`), permisos 0700 (se aplican al crear el directorio; si ya existe no se cambian), escritura atómica (tmp + `mv`). Si no es escribible: se opera sin estado (CPU = promedio desde boot, red = 0) y la salida sigue siendo válida y exit 0.
- [x] **FR-26** Variables de entorno para pruebas/overrides: `SYS_ROOT` (default `/`, raíz que contiene `sys/`), `PROC_ROOT` (default `/proc`), `SYSMB_CONFIG`, `SYSMB_STATE_DIR`, `SYSMB_DF` (default `df`), `SYSMB_NOW` (epoch forzado para `timestamp` de `snapshot`).

**Portabilidad / robustez**
- [x] **FR-27** Compatible con `/bin/sh` = dash y bash, y `awk` = mawk (y gawk): sin arrays bash, sin `[[ ]]`, sin `local -a`, sin `gensub`/`strftime` de gawk. `LC_ALL=C` en toda la ejecución.
- [x] **FR-28** Dependencias externas: `sh`, `awk`, `df`, `cat`/`rm`/`mv`/`mktemp` (coreutils). Prohibido exigir `python3`, `jq`, `sensors`, `nvidia-smi`, `conky`, `pgrep`. Si falta `df` o cualquier sensor → `n/d` sin fallar.
- [x] **FR-29** Ningún fallo de lectura de `/proc`, `/sys` o sensores produce exit ≠ 0 ni salida corrupta: valor ausente → `n/d` / `null` / token vacío según FR-6..FR-14.

**Instalación / desinstalación** (`install.sh`, POSIX sh, en la raíz del repo)
- [x] **FR-30 Instalar**: `install.sh` copia `sysmetrics` a `~/.local/bin/sysmetrics` (`mkdir -p ~/.local/bin`, `chmod +x`), y crea `~/.config/system-metrics-bar/config` a partir de `config.example` **solo si no existe** (nunca pisa una config existente). Idempotente (re-ejecutarlo no falla y "reinstala" el binario). Informa en stdout qué hizo y sale con exit 0; si no puede escribir el destino → mensaje a stderr y exit 1. `install.sh --help` muestra uso y sale 0. `--uninstall` y `--purge` se documentan abajo.
- [x] **FR-31 Desinstalar**: `install.sh --uninstall` elimina `~/.local/bin/sysmetrics` (si existe) y el directorio de estado `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID` (si existe). **Conserva** `~/.config/system-metrics-bar/config` intacta (comportamiento por defecto: no destructivo). Es idempotente: si el binario ya no está, informa y sale con exit 0. Si el binario existe y no se puede borrar → stderr y exit 1. **No toca** el panel, widgets, `~/.config/autostart/` (incluido `conky.desktop`), ni configuraciones de barras; tampoco hace `kill` de procesos. Imprime recordatorio de que las integraciones de barra (widget Command Output, módulos waybar/polybar/i3blocks/xfce) quedan a cargo del usuario y que `--purge` quita la config.
- [x] **FR-32 Purga**: `install.sh --uninstall --purge` hace lo mismo que FR-31 y además elimina `~/.config/system-metrics-bar/config` y el directorio `~/.config/system-metrics-bar` si queda vacío. `--purge` sin `--uninstall` → mensaje a stderr y exit 2. Si la config no existe → se ignora y exit 0.
- [x] **FR-33** `install.sh` y `sysmetrics` son archivos separados: `sysmetrics` no incluye lógica de instalación/desinstalación (`sysmetrics --uninstall` no existe; el subcomando desconocido devuelve exit 2 según FR-1).

### 4. Technical Constraints

- **Stack**: POSIX sh (`#!/bin/sh`, validado con dash 0.5.x y bash 5.x), `awk` (mawk 1.3.4 y gawk), `df -P -k` (coreutils), lecturas de `/proc` y `/sys`. Sin otros binarios. Script único `sysmetrics` (instalable copiándolo).
- **Arquitectura**: backend único con funciones colectoras + renderizadores por adaptador (un solo archivo, secciones por función, ver §7).
- **Performance**: un tick one-shot `< 50 ms` en la máquina del usuario; `--watch 1` con consumo CPU `< 1 %` (medido en `/proc/<pid>/stat`).
- **Portabilidad**: Linux con `/proc` y `/sys` montados; funciona en distros con solo `sh`+`awk` (Alpine/BusyBox ash, Debian/dash, Arch/bash). Resolución de sensores por `hwmon name` (no por número de hwmon, que cambia de equipo a equipo).
- **Integración**:
  - KDE Plasma 6 (Kubuntu 26.04): plasmoid **Sysmetrics** (`plasmoid/`, id `com.sysmetrics.plasmoid`) — panel con la temperatura del CPU, popup con el desglose ejecutando `sysmetrics snapshot` cada `interval` (default 1 s); el usuario lo instala con `kpackagetool6 --type Plasma/Applet --install plasmoid/` y lo añade al panel. Alternativa: widget **Command Output** ejecutando `sysmetrics line` cada N s.
  - waybar: módulo `custom/sysmetrics` con `"exec": "sysmetrics waybar"`
  - polybar: `[module/sysmetrics]` `type = custom/script` `exec = sysmetrics polybar`
  - i3blocks: bloque `command=sysmetrics i3blocks` `interval=1`
  - xfce4-panel: plugin Generic Monitor con `sysmetrics xfce`
- **Excluido**: OS y VCore; cualquier dependencia de daemon/root/red.
- **Hallazgos reales del equipo** (base de defaults): `/bin/sh→dash`, `awk=mawk`, hwmon: `k10temp` (hwmon2, `temp1_input`), `nouveau` (hwmon4, `temp1_input`, `pwm1`, `pwm1_max`), sin `gpu_busy_percent` (→ `n/d`), interfaz `enp4s0` (default route, up), `/` en `/dev/nvme0n1p1` 22 %.

### 5. Success Criteria (Definition of Done)

- [x] **SC-1** `sysmetrics line` imprime la línea con todas las métricas aprobadas, sin OS ni VCore, en `< 50 ms`.
- [x] **SC-2** `sysmetrics snapshot` es JSON válido (validable con `python3 -m json.tool` en dev o `awk` en tests) y cumple el esquema de §8; `missing` refleja lo no disponible.
- [x] **SC-3** Los 5 adaptadores (`line`, `waybar`, `i3blocks`, `polybar`, `xfce`) producen el formato exacto de FR-15..FR-20 en fixtures.
- [x] **SC-4** Con fixtures sin GPU / sin hwmon / sin `df` / sin interfaz: exit 0, salida válida, `n/d`/`null`/vacío donde corresponde.
- [x] **SC-5** El script corre en `dash` y `bash` con `mawk` y `gawk` sin errores (`tests/run.sh` verde en ambos, si están disponibles).
- [x] **SC-6** Sin dependencias fuera de `sh`, `awk`, `df`, coreutils.
- [x] **SC-7** `tests/run.sh` ejecuta y pasa toda la batería de fixtures definida en §11 (≥25 casos).
- [x] **SC-8** `sysmetrics --check` en la máquina del usuario: detecta `k10temp`, `nouveau`, `enp4s0`, `/`; `result: OK`; exit 0.
- [x] **SC-9** Guía `docs/INSTALL-bars.md` con: pasos KDE (plasmoid Sysmetrics — instalación con `kpackagetool6`, añadir al panel, configuración — + alternativa Command Output + quitar `conky.desktop` del autostart) y snippets waybar/polybar/i3blocks/xfce.
- [x] **SC-10** Las métricas se ven en el panel de KDE del usuario: plasmoid **Sysmetrics** instalado y añadido al panel (validación visual manual del usuario; el agente no toca navegador/UI).
- [x] **SC-11** `docs/system-metrics-bar.spec.md` (este documento) aprobado por el usuario.
- [x] **SC-12** `install.sh` instala en un `HOME` temporal (binario + config solo si no existía, idempotente); `install.sh --uninstall` retira binario y estado, conserva la config, es idempotente y no toca panel/autostart/configs de barras; `install.sh --uninstall --purge` retira además la config; `--purge` solo → exit 2. Todo cubierto en `tests/run.sh`.

### 6. Edge Cases & Error Handling

| Escenario | Comportamiento esperado |
|---|---|
| hwmon CPU no encontrado (nombre no está en candidatos) | `{cpu_temp}` = `n/d`; `--check` indica qué hwmon vio; `cpu_hwmon` configurable |
| Varios hwmon con el mismo nombre | Se usa el primero en orden numérico de `hwmonN` |
| `temp1_input` ausente o no numérico | `n/d` (no crash) |
| Sin GPU (sin hwmon gpu ni `gpu_busy_percent`) | `gpu_present=false`; tokens `gpu_*` vacíos; separadores colapsados; tooltip omite GPU |
| GPU presente sin `gpu_busy_percent` (nouveau) | `{gpu_use}` = `n/d`; `gpu_use_percent: null` en snapshot; aparece en `missing` |
| GPU sin `pwm1` ni `fan1_*` | `{gpu_fan}` = `n/d` |
| `pwm1_max` ausente | Se asume 255 |
| `pwm1` = 0 | `0%` |
| `/proc/stat` ilegible o sin línea `cpu` | `{cpu}` = `n/d`; CPU = `null` |
| Primer tick sin estado previo de CPU | `% = 100*(1 - idle/total)` desde boot; luego guarda estado |
| `Δtotal ≤ 0` (stat congelado) | `cpu_percent = 0` |
| Dir de estado no escribible | CPU = promedio desde boot; red = `0`; exit 0; `--check` lo reporta y retorna 1 |
| Invocaciones concurrentes | Escritura tmp+`mv`; un estado puede pisar a otro (aceptable: la barra llama secuencialmente) |
| Primer tick de red | `0 B/s`; guarda rx/tx/uptime |
| Contador de red reiniciado (Δ negativo) o `Δt ≤ 0` (suspensión/reloj) | Tasa `0`; se guarda el nuevo estado |
| Sin default route y ninguna interfaz `up` | Se toma primera interfaz `≠ lo`; si no hay ninguna → `n/d` |
| Solo existe `lo` | `{net}` = `n/d` |
| Nombre de interfaz cambia entre arranques | `net_interface=auto` lo redetecta; override manual si se requiere fijar |
| `df` no existe o falla / mount inexistente | `{disk}` = `n/d` |
| Línea de `df` con espacios en el mount | `df -P -k` garantiza formato de 6 columnas POSIX; se toma la última fila extraída por ubicación de columnas |
| Locale no C (coma decimal, números localizados) | `LC_ALL=C` forzado al inicio; nunca depende del locale |
| `MemAvailable` ausente (kernel viejo) | `used = MemTotal - (MemFree + Buffers + Cached)` |
| Valores enormes (contadores a 64 bits) | Se usa `awk` con aritmética flotante (sin overflow de 32 bits) |
| Config inexistente | Se usan defaults; exit 0 |
| Config con línea malformada o clave desconocida | Se ignora; `--check` la muestra como warning |
| Token `{XYZ}` desconocido en template | Queda literal `{XYZ}` |
| Plantilla vacía (`template=`) | Se usa default |
| Todos los tokens vacíos (raro) | `line` produce cadena vacía; adaptadores siguen siendo válidos |
| Valor con `%` en polybar | Se duplica a `%%` |
| Valor con `"`/`\` en JSON | Se escapa en `waybar`/`snapshot` |
| Valor con `<`/`>`/`&` en XML | Se escapa en `xfce` |
| Subcomando desconocido (incluido `sysmetrics --uninstall`) | stderr + exit 2; stdout vacío |
| `install.sh --uninstall` sin binario instalado | Mensaje informativo, exit 0 (idempotente); la config no se toca |
| `install.sh --uninstall` con binario en otro path (p.ej. `/usr/local/bin` de un gestor de paquetes) | Solo actúa sobre `~/.local/bin/sysmetrics`; informa que el otro path no se gestiona |
| `install.sh --uninstall` sin config existente | Exit 0; no falla |
| `install.sh --uninstall --purge` sin config existente | Exit 0; no falla |
| `install.sh --purge` (sin `--uninstall`) | stderr + exit 2 |
| Binario destino no borrable / sin permisos | stderr + exit 1; no continúa a medias (primero valida y luego borra) |
| Config existente al reinstalar (`install.sh`) | Se conserva intacta; nunca se sobreescribe |
| `install.sh --uninstall` con el widget todavía en el panel | La barra mostrará vacío/error del widget; el script **no** toca el panel ni mata procesos; el aviso en stdout lo indica |
| `--watch N` con N no numérico o 0 | stderr + exit 2; N por defecto = `interval` |
| Dir de estado ya existente con permisos distintos de 700 | `state_init` no los cambia (`chmod 700` solo al crear); `--check` comprueba escribibilidad, no permisos |
| `metrics.net_interface` con valor inexistente o caracteres raros | Se usa tal cual como componente de ruta bajo `$SYS_ROOT/sys/class/net/` (solo lectura); sin interfaz válida → `n/d` |
| `install.sh` con `HOME` vacío | stderr + exit 1 (se valida `HOME` antes que `--purge`; con `HOME` definido, `--purge` solo → exit 2) |

---

## Part 2: Technical Plan

### 7. Architecture Overview

- **Stack Definition**: POSIX sh (`dash`/`bash`/`ash` compatible), `awk` (mawk/gawk), `df` (coreutils), lectura directa de `/proc` y `/sys`. Sin Node/Python/Go/compilación.
- **Pattern**: CLI de un solo archivo con 3 capas: **config → colectores (`metric_*`) → renderizadores (`render_*`)**. Un snapshot interno (variables globales `V_<métrica>`, tokens `T_*`, `LINE`, `TOOLTIP`, `CLASS`) alimenta a todos los adaptadores: un solo muestreo por invocación.
- **Archivo**: `sysmetrics` en la raíz del repo; el repo:
  ```
  system-metrics-bar/
  ├── sysmetrics                 # ejecutable POSIX sh (backend + adaptadores)
  ├── config.example             # INI de ejemplo comentado
  ├── install.sh                 # instala o desinstala: [--uninstall [--purge]] [--help]
  ├── LICENSE                    # licencia MIT
  ├── README.md                  # qué es, uso, config, limitaciones, estado, licencia
  ├── docs/
  │   ├── system-metrics-bar.spec.md   # este documento
  │   └── INSTALL-bars.md              # integración KDE (plasmoid)/waybar/polybar/i3blocks/xfce + retiro de conky + desinstalación
  ├── plasmoid/                  # applet KDE Plasma 6 "Sysmetrics" (id com.sysmetrics.plasmoid)
  │   ├── metadata.json          # KPlugin: Id, Name, Version 1.0.0, API Plasma 6.0
  │   └── contents/
  │       ├── config/main.xml    # kcfg: command, interval, cpu_temp_c_th
  │       ├── config/config.qml  # ConfigModel → pestaña General
  │       └── ui/
  │           ├── main.qml       # panel: temp CPU · clic: popup con desglose (sysmetrics snapshot)
  │           └── configGeneral.qml  # página de configuración del widget
  └── tests/
      ├── README.md              # contrato de fixtures y cómo ejecutar la suite
      ├── run.sh                 # arnés de pruebas (POSIX sh)
      ├── lib.sh                 # aserciones y constructores de fixtures
      ├── cases/                 # 01..12_*.sh (100 tests)
      └── fixtures/              # árboles falsos proc/sys, stubs de df, configs
  ```

- **Component Diagram**:

```mermaid
flowchart LR
    subgraph BARRAS["Barras / consumidores"]
        KDE["KDE Plasma 6: plasmoid Sysmetrics (snapshot)"]
        WB["waybar"]
        PB["polybar"]
        I3["i3blocks"]
        XF["xfce4 genmon"]
        WATCH["--watch / tests"]
    end

    subgraph CLI["sysmetrics (POSIX sh, un archivo)"]
        ARG["main / parseo de argumentos"]
        CFG["config.sh: INI + defaults"]
        COL["colectores metric_*"]
        REN["renderizadores render_*"]
        ST["estado: $STATE_DIR/cpu, net"]
    end

    subgraph FUENTES["Fuentes del sistema"]
        PROC["/proc/stat, /proc/meminfo, /proc/uptime, /proc/net/route, /proc/*/comm"]
        SYS["/sys/class/hwmon, /sys/class/net, /sys/class/drm"]
        DF["df -P -k"]
    end

    KDE -->|"sysmetrics snapshot"| ARG
    WB -->|"sysmetrics waybar"| ARG
    PB -->|"sysmetrics polybar"| ARG
    I3 -->|"sysmetrics i3blocks"| ARG
    XF -->|"sysmetrics xfce"| ARG
    WATCH --> ARG

    ARG --> CFG
    ARG --> COL
    COL --> PROC
    COL --> SYS
    COL --> DF
    COL --> ST
    COL -->|"snapshot interno"| REN
    CFG --> REN
    REN -->|"salida por adaptador"| BARRAS
```

- **Data Flow** (un tick):
  1. `main` lee argumentos (`--watch`, subcomando, `--check`).
  2. `cfg_load`: carga INI + defaults + overrides de entorno.
  3. `collect_all`: ejecuta cada colector una vez (uptime, cpu, cpu_temp, ram, disk, gpu, net), guarda valores en variables `V_<métrica>` y anota ausentes en `MISSING`; persiste estado CPU/red.
  4. `render_<subcomando>`: `line`/`waybar`/`i3blocks`/`polybar`/`xfce`/`snapshot` usan el mismo snapshot; `waybar`/`i3blocks`/`polybar`/`xfce` derivan de `render_line` + tooltip + class.
  5. `--watch N`: sleep N y repite desde 3 (releyendo config una vez al inicio).
- **Funciones internas (contrato real, v1.0.0)**:
  - Utilidades: `is_uint`, `strip0`, `round_pct`, `round_div`, `read_int_file`, `read_line_val`, `to_cs`, `replace_all`
  - Config: `cfg_load` (apoya en `cfg_defaults` y `cfg_warn`; no existe `cfg_get`)
  - Estado: `state_init`, `state_put` (escritura atómica `.tmp.$$` + `mv`); la lectura de estado se hace directamente en `metric_cpu` y `metric_net`.
  - Tiempo: `now_epoch` (no existe `now_mono`; la tasa de red usa `/proc/uptime` en centésimas)
  - Sensores: `discover_hwmon <lista-nombres>` → dir hwmon (o vacío), `metric_temp_from <dir-hwmon>`
  - Colectores: `metric_uptime`, `metric_cpu`, `metric_cpu_temp`, `metric_ram`, `metric_disk`, `metric_gpu` (temp, uso y fan unificados), `net_auto_iface`, `metric_net`
  - Formato: `fmt_rate`, `human_kib`, `compute_tokens`, `apply_template`, `clean_line`
  - Render: `line_render`, `line_short`, `tooltip_render`, `class_compute`, `render_snapshot`, `render_waybar`, `render_i3blocks`, `render_polybar`, `render_xfce`
  - Escapes: `json_escape`, `xml_escape`, `polybar_escape`
  - Colecta / orquestación: `miss_add`, `build_missing`, `collect_all`, `run_tick`
  - CLI: `cmd_check`, `cmd_detect`, `usage`, `version`, `main`

### 8. Data Model (ERD)

No hay base de datos. El "modelo" son: el **config INI**, los **archivos de estado** y el **snapshot JSON**.

```mermaid
erDiagram
    CONFIG ||--o{ SNAPSHOT : "defaults"
    STATE_CPU ||--|| SNAPSHOT : "delta cpu"
    STATE_NET ||--|| SNAPSHOT : "delta red"
    SNAPSHOT ||--o{ ADAPTER_OUTPUT : "render_*"

    CONFIG {
      int interval
      string template
      string short_template
      string separator
      string disk_mount
      string net_interface
      string cpu_hwmon
      string gpu_hwmon
      int cpu_percent_th
      int ram_percent_th
      int disk_percent_th
      int gpu_temp_c_th
    }
    STATE_CPU {
      bigint total
      bigint idle
    }
    STATE_NET {
      string iface
      bigint rx_bytes
      bigint tx_bytes
      decimal uptime_s
    }
    SNAPSHOT {
      int timestamp
      int uptime_seconds
      int cpu_percent
      int cpu_temp_c
      int mem_total_kib
      int mem_used_kib
      int mem_percent
      string disk_mount
      int disk_total_kib
      int disk_used_kib
      int disk_percent
      bool gpu_present
      int gpu_temp_c
      int gpu_use_percent
      int gpu_fan_percent
      string net_iface
      int net_rx_bytes
      int net_tx_bytes
      int net_rx_rate_bps
      int net_tx_rate_bps
      list missing
      string class
    }
    ADAPTER_OUTPUT {
      string adapter
      string payload
    }
```

**Config INI (formato elegido: INI simple `clave=valor`, el más fácil de parsear en sh)** — `~/.config/system-metrics-bar/config`:

```ini
# system-metrics-bar — configuración (opcional; todo tiene default)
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

**Archivos de estado** (`${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID/`, 0700):

| Archivo | Formato | Uso |
|---|---|---|
| `cpu` | `<total> <idle>` (enteros) | delta de `/proc/stat` entre invocaciones |
| `net` | `<iface> <rx_bytes> <tx_bytes> <uptime_s>` | tasa de red entre invocaciones |

**Esquema `snapshot` (JSON, una línea)**: ver tabla `SNAPSHOT` arriba. Valores ausentes = `null` y su nombre en `missing`; `class` = `warning` si algún umbral se supera (solo si el valor existe).

**Tokens aceptados**: `{cpu}`, `{cpu_temp}`, `{ram}`, `{disk}`, `{gpu_temp}`, `{gpu_use}`, `{gpu_fan}`, `{net}`, `{uptime}`.

**Formatos de salida por adaptador**:

| Adaptador | Salida |
|---|---|
| `line` | texto plano de una línea (FR-15) |
| `snapshot` | JSON de una línea (FR-16) |
| `waybar` | `{"text":"...","tooltip":"...","class":"ok"}` (FR-17) |
| `i3blocks` | `full_text\nshort_text\ncolor` (FR-18) |
| `polybar` | línea con `%%` y `%{F#f38ba8}...%{F-}` en warning (FR-19) |
| `xfce` | `<txt>...</txt><tool>...</tool>` (FR-20) |

### 9. Security Architecture

**No aplica** (herramienta local de lectura). Justificación y controles mínimos:

- **Authentication / Authorization**: N/A. No hay usuarios, red ni API; solo el usuario local invoca el script.
- **Input Validation**: la CONFIG es input: el parser INI no ejecuta nada, no hace `eval`, no interpola valores en comandos; los paths de sensores se construyen con prefijos fijos (`/sys/class/hwmon/`, `/sys/class/net/`, `/proc/`). Las variables de entorno de prueba (`SYS_ROOT`, `PROC_ROOT`, `SYSMB_DF`) son explícitas del usuario. `metrics.net_interface` se usa sin validación de caracteres como componente bajo `$SYS_ROOT/sys/class/net/`; al ser config del propio usuario y solo lectura (sin `eval` ni ejecución), el efecto se limita a `n/d` si la interfaz no existe (ver Limitaciones conocidas en `README.md`).
- **Rate Limiting**: N/A (relevante solo el intervalo `--watch`; default 1 s, configurable).
- **Data Protection**: sin PII. El dir de estado es 0700 en `$XDG_RUNTIME_DIR` (por usuario, tmpfs). Sin escrituras fuera de `$STATE_DIR` y del config del usuario.
- **Privilegios**: nunca root; solo lecturas de `/proc` y `/sys` legibles por el usuario (los sensores hwmon usados son legibles sin root).
- **Compliance**: N/A.
- **Superficie de riesgo**: inyección en la barra consumidora (los valores van a waybar/polybar/xfce): se neutraliza con escape por adaptador en FR-17..FR-20. Sin descargas ni ejecución de código externo.

### 10. Implementation Roadmap

| Fase | Tareas | Dependencias | Complejidad | Riesgo / Mitigación |
|---|---|---|---|---|
| **F0 (esta)** | Spec + plan aprobados | — | Baja | Aprobación del usuario gate para F1 |
| **F1 — Núcleo y config** (`@Tester`→`@Build`) | Tests unitarios de fixtures (proc/sys/stubs `df`) y luego `sysmetrics`: skeleton CLI, parser INI + defaults (`general`, `metrics`, `sensors`, `thresholds`), estado atómico, colectores `uptime`, `cpu`, `ram`, `fmt_*`, `line` + `snapshot`, `--help`/`--version`, exit codes | F0 | Media | dash/mawk: prohibido bashismo y awk de gawk → pruebas en ambos si existen; `printf` sin `%` literal en datos |
| **F2 — Sensores y periféricos** | `discover_hwmon` por nombre; `cpu_temp`, `gpu_temp`, `gpu_fan`, `gpu_use`; `disk` (df, `SYSMB_DF`, mount con espacios); `net` (auto iface, tasas con estado, contadores reiniciados); reglas de `gpu_present`/vacío | F1 | Media | Variabilidad de drivers (nouveau/amdgpu/nvidia) y nombres hwmon → resolver por `name` con override y `--check`; `n/d` nunca falla |
| **F3 — Adaptadores y diagnóstico** | `waybar`, `i3blocks`, `polybar`, `xfce`, `tooltip_render`, `class_compute` (umbrales), `line_short`, escapes JSON/XML/polybar, `--watch N`, `detect`, `--check` | F1, F2 | Media | Escapes y formato exacto → casos dorados en fixtures; `%` de polybar; tooltip con `\n` JSON y `&#10;` XML |
| **F4 — Integración, instalación, desinstalación y docs** | `install.sh` (instala: copia a `~/.local/bin`, crea config desde `config.example` solo si no existe; idempotente), `install.sh --uninstall` (retira binario `~/.local/bin/sysmetrics` y estado `$STATE_DIR`; conserva config; no toca panel/autostart/barras; idempotente), `install.sh --uninstall --purge` (retira además la config; `--purge` solo → exit 2), `--help`; `config.example`, `README.md`, `docs/INSTALL-bars.md` (KDE Command Output en F4; post-v1.0.0 plasmoid Sysmetrics + alternativa Command Output + retiro `conky.desktop`, waybar, polybar, i3blocks, xfce genmon + cómo desinstalar) | F3 | Baja | Widget Command Output no instalado → pasos documentados; alternativa widget System Monitor en la guía; el usuario instala y valida la UI (el agente no toca UI); borrado accidental de config → `--uninstall` conserva config y solo `--purge` la quita; validar destino antes de borrar (exit 1 sin borrado parcial) |
| **F5 — QA y cierre** (`@QA`) | `tests/run.sh` completo (≥25 casos), matriz dash/bash × mawk/gawk, casos sin sensores/GPU/df/iface, `--check` en la máquina real, pruebas de `install.sh` / `--uninstall` / `--uninstall --purge` en `HOME` temporal, medición de tiempo `< 50 ms` y `--watch` `< 1 %` CPU, revisión de deps (SC-6), docs de cierre | F4 | Baja | Falsos positivos por entorno → `--check` comparado manualmente contra conky/htop; verificación final del usuario |

> **Estado de ejecución (2026-12-22)**: F0–F5 completadas; evidencias de QA y decisiones de implementación en el **Anexo C** (abajo).

- **Ruta crítica**: F0 → F1 → F2 → F3 → F4 → F5.
- **Trabajo paralelo**: fixtures + `tests/run.sh` desde el inicio (TDD en F1); `docs/INSTALL-bars.md` y `config.example` redactables mientras corre F3; tests de adaptadores en paralelo con los adaptadores.
- **Milestones**:
  - M1 (fin F1): `sysmetrics line` y `snapshot` con uptime/CPU/RAM desde fixtures.
  - M2 (fin F2): snapshot completo con sensores, disco y red; todo con `n/d` correcto.
  - M3 (fin F3): 5 adaptadores + `--check` + `detect` + `--watch` verdes en tests.
  - M4 (fin F4): instalado en `~/.local/bin`, guía escrita, línea visible en el panel KDE (validación usuario).
  - M5 (fin F5): QA verde y cierre documentado.

### 11. Testing Strategy

Sin `bats` (puede no existir): arnés propio `tests/run.sh` en POSIX sh, determinista vía variables de entorno:

| Variable | Uso |
|---|---|
| `SYS_ROOT` | raíz falsa para `/sys` (fixtures) |
| `PROC_ROOT` | raíz falsa para `/proc` (fixtures) |
| `SYSMB_DF` | stub ejecutable de `df` (o ausencia simulada) |
| `SYSMB_NOW` | epoch fijo (timestamp / tasas) |
| `SYSMB_STATE_DIR` | dir temporal por caso (aislamiento) |
| `SYSMB_CONFIG` | config del caso |

**Unit tests (fixtures) — mínimo por área**:
1. `uptime`: 45 s → `0m`; 3720 s → `1h 2m`; 90000 s → `1d 1h`.
2. `cpu`: fixture `/proc/stat` de 2 muestras → delta exacto (p. ej. 40 %); primer arranque = promedio desde boot; `Δtotal=0` → `0`; línea `cpu` ausente → `n/d`.
3. `cpu_temp`: hwmon `k10temp` → `34°C`; `coretemp` → valor; sin ningún candidato → `n/d`; valor no numérico → `n/d`; dos hwmon mismo nombre → se elige el primero.
4. `ram`: `MemTotal/MemAvailable` → used/pct/unidades (`3.1G/30.5G (33%)`); sin `MemAvailable` → fórmula alternativa; sin `meminfo` → `n/d`.
5. `disk`: stub `df -P -k /` → usado/total/% y unidades; `df` falla → `n/d`; `SYSMB_DF=/nonexistent` → `n/d`.
6. `gpu_temp`/`gpu_fan`/`gpu_use`: `nouveau` con `temp1_input=29000`, `pwm1=50`, `pwm1_max=255` → `29°C`, `20%`, `n/d`; sin `gpu_busy_percent` → `null`/`n/d`; amdgpu con `gpu_busy_percent=15` → `15%`; sin GPU → tokens vacíos y `gpu_present:false`; `pwm1_max` ausente → /255; `fan1_input/fan1_max` fallback.
7. `net`: interfaz `enp4s0` por default route; tasa con estado previo (Δbytes/Δuptime) y formato B/K/M; primer tick = 0; contador reiniciado → 0; sin default route → primera no-loopback up; solo `lo` → `n/d`; interfaz forzada por config.
8. `render`: `line` colapsa separadores con GPU vacía; token desconocido literal; `short_template`; `class=warning` al superar cada umbral; `snapshot` JSON válido y con `missing` correcto; `waybar` escapa `"`/`\`/saltos; `i3blocks` 3 líneas y color `#f38ba8` en warning; `polybar` `%`→`%%` y wrap de color solo en warning; `xfce` XML válido con `&`, `<`, `>` escapados y `&#10;` en tooltip.
9. `config`: config ausente → defaults; `--check` reporta warning en línea malformada; claves desconocidas ignoradas; `template=` vacío → default.
10. `CLI`: subcomando desconocido → exit 2 sin stdout; `--version`/`--help` → exit 0; `--watch` con N inválido → exit 2.
11. `estado`: dir no escribible → exit 0 (salvo `--check` = 1), CPU promedio desde boot, red 0.
12. `install.sh` con `HOME` temporal (nunca el real): instala binario ejecutable y config desde `config.example`; reinstalar no pisa config modificada; `--uninstall` borra binario y estado y conserva config; segunda ejecución de `--uninstall` → exit 0; `--uninstall --purge` borra config y el dir si queda vacío; `--purge` solo → exit 2; destino no escribible → exit 1; no se crea ni modifica `~/.config/autostart/conky.desktop` ni archivos de barras; `install.sh --help` → exit 0.

**Integration tests**:
- `sysmetrics --check` en la máquina real → exit 0 y `result: OK`; detecta `k10temp`, `nouveau`, `enp4s0`, `/`.
- Ejecutar cada subcomando y validar estructura con `awk`/`grep` (JSON: si hay `python3` en dev, validar con `python3 -m json.tool`; si no, validación estructural con `awk`).
- Matriz de shells: `dash`/`sh` y `bash`, y `awk` disponible (`mawk` default); si hay `gawk`, probar también.
- Verificación de dependencias: `grep` de comandos externos usados en `sysmetrics` contra la lista permitida (sh, awk, df, cat, rm, mv, mktemp, sleep, date si hiciera falta).

**Security tests** (alcance reducido, §9): ausencia de `eval`/`sh -c` sobre datos; no escribir fuera de `$STATE_DIR`/config; permisos 0700 del dir de estado; escapes de los adaptadores (casos con `"`, `<`, `%`, `\`).

**Performance tests**: 50 ejecuciones de `sysmetrics line` → promedio y máx `< 50 ms` (`date +%s%N` o `time`); `--watch 1` durante 10 s midiendo `/proc/<pid>/stat` → CPU `< 1 %`.

**E2E / UI**: manual por el usuario (regla global: el agente no usa navegador ni toca la UI): plasmoid **Sysmetrics** en el panel KDE (temperatura del CPU + popup con el desglose); alternativa histórica: widget Command Output mostrando `sysmetrics line`; snippets de las otras barras validados por formato en tests (esas barras no están instaladas en este equipo).

---

## Anexo A — Decisiones cerradas con el usuario (2026-12-22)

| # | Decisión |
|---|---|
| D1 | Solo Linux; lectura `/proc` + `/sys` |
| D2 | Métricas: uptime, CPU %, CPU temp, RAM, disco, GPU temp/uso/fan, red; sin OS ni VCore |
| D3 | GPU uso % en GPUs sin sensor → `n/d` (degradar) |
| D4 | Uso personal, config portable en `~/.config/` |
| D5 | Stack: POSIX sh + awk + df + `/proc` + `/sys` |
| D6 | Refresh 1 s configurable |
| D7 | Deps mínimas; nada de python/jq/sensors/nvidia-smi/conky obligatorios |
| D8 | CLI `sysmetrics` con subcomandos adaptadores + `--check` + `--watch` + `detect` |
| D9 | Config INI en `~/.config/system-metrics-bar/config` |
| D10 | Seguridad: no aplica (controles mínimos en §9) |
| D11 | KDE vía widget Command Output (no applet QML) — **revisada post-v1.0.0** por D16 (Anexo D): se implementó el plasmoid propio `com.sysmetrics.plasmoid`; *Command Output* queda como alternativa |
| D12 | v1 barras: KDE + waybar + polybar + i3blocks + xfce4 genmon |
| D13 | Tests con `SYS_ROOT`/`PROC_ROOT` + fixtures y arnés sh propio |
| D14 | Código y docs en `/home/red/Desktop/system-metrics-bar/` (override explícito del usuario; fuera de totalnet-docs) |
| D15 | Desinstalación en `install.sh --uninstall` (no en `sysmetrics`): retira `~/.local/bin/sysmetrics` y `$STATE_DIR`, conserva config; `--uninstall --purge` retira también la config; no toca panel/UI/autostart/barras |
| D16 | KDE Plasma 6 vía plasmoid propio **Sysmetrics** (`plasmoid/`, id `com.sysmetrics.plasmoid`, Plasma 6): panel = temperatura CPU; clic = popup con desglose desde `sysmetrics snapshot`; config propia (`command`, `interval`, `cpu_temp_c_th`); se instala con `kpackagetool6 --type Plasma/Applet --install plasmoid/`; el usuario lo añade/configura desde el panel |

## Anexo B — Guía rápida de integración por barra (resumen; detalle en `docs/INSTALL-bars.md`)

- **KDE Plasma 6**: `kpackagetool6 --type Plasma/Applet --install plasmoid/` (o `--upgrade` si existe) → clic derecho en el panel → *Añadir widgets* → **Sysmetrics** → añadir. Panel: temperatura CPU (`40°C` / `n/d`, rojo+negrita si ≥ `cpu_temp_c_th` o `class=warning`); clic: popup con el desglose desde `sysmetrics snapshot`. Config: clic derecho → *Configurar Sysmetrics…* (`command`, default `sysmetrics snapshot`; `interval`, 1; `cpu_temp_c_th`, 80). Alternativa: widget *Command Output* con `~/.local/bin/sysmetrics line` cada 1 s. Desactivar conky: quitar `conky.desktop` de `~/.config/autostart/` y cerrar el proceso (`killall conky`, manual).
- **waybar**: `"custom/sysmetrics": { "exec": "sysmetrics waybar", "return-type": "json", "interval": 1 }`.
- **polybar**: `[module/sysmetrics]` `type = custom/script`, `exec = sysmetrics polybar`, `interval = 1` (o `tail = true` con `sysmetrics polybar --watch 1`).
- **i3blocks**: `[sysmetrics]` `command=sysmetrics i3blocks`, `interval=1`.
- **xfce4 genmon**: plugin *Generic Monitor* → `sysmetrics xfce`, periodo 1 s.
- **Desinstalar**: `install.sh --uninstall` (quita `~/.local/bin/sysmetrics` y el estado; deja la config) o `install.sh --uninstall --purge` (quita también `~/.config/system-metrics-bar/config`). Luego, manualmente, quitar el widget/módulo de la barra y, si aplica, cerrar la sesión: el script no toca panel ni autostart.

---

## Anexo C — Cierre v1.0.0 (2026-12-22)

**Estado**: F0–F5 completadas; **@QA PASSED**; **F6 @Docs** cerró `README.md`, `docs/INSTALL-bars.md` y la sincronización de este spec.

### Evidencias de validación (@QA)

| Evidencia | Resultado |
|---|---|
| Suite `sh tests/run.sh` | **100/100 `ok`** (12 archivos de casos, `01..12_*.sh`) |
| Matriz `SYSMB_MATRIX=1 sh tests/run.sh` (`sh`/`dash`/`bash`) | **300/300 `ok`** |
| Rendimiento `sysmetrics line` | **11.4 ms/tick promedio** (< 50 ms, SC-1) |
| Consumo `sysmetrics line --watch 1` | **0.7 % CPU** (< 1 %, §4) |
| `sysmetrics --check` en el equipo real | `result: OK`, exit `0`: `k10temp` (hwmon2), `nouveau` (hwmon4), `enp4s0`, `/`; `gpu_busy_percent: no disponible` (esperado en `nouveau` → `{gpu_use}` = `n/d`) |
| Dependencias externas | `sh`, `awk`, `df` y coreutils básicos (FR-28, SC-6) |
| SC-10 (métricas visibles en el panel KDE) | **Cubierto post-v1.0.0** (Anexo D): plasmoid **Sysmetrics** instalado y añadido al panel del usuario (temperatura CPU en el panel, desglose en popup); validación visual manual del usuario |

### Decisiones de implementación respecto al plan inicial

- **Lectura/escritura de estado**: `state_get` se retiró en @CodeReview por ser código muerto; el contrato final queda en `state_init` + `state_put` (escritura atómica), y la lectura de `$STATE_DIR/cpu` y `$STATE_DIR/net` la hacen directamente `metric_cpu` y `metric_net`. §7 ya no lista `state_get`.
- **Colectores GPU unificados**: `metric_gpu` cubre temperatura, uso y fan (en el plan figuraban `metric_gpu_temp`, `metric_gpu_use` y `metric_gpu_fan` por separado).
- **Colectores de red**: `net_auto_iface` resuelve la interfaz `auto` y `metric_net` calcula tasas; la tasa usa `/proc/uptime` en centésimas (no hay `now_mono`).
- **Formato y tokens**: `human_kib` (unidades G/M) y `fmt_rate` (B/K/M) sustituyen a los nombres provisionales del plan (`fmt_kib`, `human_pct`); `compute_tokens` deriva los tokens `T_*`, `apply_template` los sustituye y `clean_line` colapsa separadores.
- **Config**: el INI final incluye `separator=|` en `[general]` (usado por `clean_line`), presente en `config.example` y en §8.
- **Tooltip de waybar**: formato final con una línea por métrica (ver FR-17); la línea `GPU` solo aparece si `gpu_present` y `NET` incluye la interfaz cuando se detecta.
- **Variables de entorno**: `TZ` no se usa (el timestamp es `date +%s` / `SYSMB_NOW`); se eliminó de FR-26.

### Limitaciones conocidas (no bloqueantes, observadas por @QA)

1. `metrics.net_interface` del config se usa **sin validar caracteres** (solo lectura bajo `$SYS_ROOT/sys/class/net/`; config del propio usuario; un valor inválido da `n/d`).
2. **Aritmética del shell en 32 bits**: `Δbytes × 100` en `metric_net` (y escalados ×20 en `human_kib`) podrían desbordar con tráfico/valores muy altos entre ticks; en shells de 64 bits (`dash`/`bash` en `x86_64`) no ocurre.
3. `state_init` aplica `chmod 700` **solo al crear** el directorio de estado; si ya existía con otros permisos, no los corrige.
4. `HOME` vacío con `--purge`: `install.sh` sale con **`1`** en vez de `2` (valida `HOME` antes que `--purge` sin `--uninstall`).

Detalle ampliado (impacto y mitigación) en `README.md` § *Limitaciones conocidas*.

### Trazabilidad

- [README.md](../README.md) — qué es, métricas, exclusión de OS/VCore, instalación, uso, config, limitaciones, estado y licencia (MIT, ver `LICENSE`).
- [docs/INSTALL-bars.md](INSTALL-bars.md) — KDE Plasma 6 (plasmoid Sysmetrics + alternativa Command Output + retiro de conky), waybar, polybar, i3blocks, xfce4-genmon y desinstalación.

---

## Anexo D — Post-v1.0.0: plasmoid KDE Plasma 6 «Sysmetrics» (2026-12-22)

**Motivo**: en KDE el widget *Command Output* mostraba la línea completa como
texto y no coloreaba por umbral. Se implementó un plasmoid propio en el repo
(`plasmoid/`) que lee `sysmetrics snapshot` y aprovecha KDE/Plasma:

- **Panel inferior** (`compactRepresentation`): solo la **temperatura del
  CPU** como texto (`40°C`; `n/d` si `cpu_temp_c` es `null`). Refresco cada
  `interval` s (default `1`). En **rojo y negrita** si
  `cpu_temp_c >= cpu_temp_c_th` (default `80`) o si el snapshot trae
  `"class":"warning"`.
- **Clic** → popup nativo (`fullRepresentation`) con el desglose completo
  desde `sysmetrics snapshot`: Uptime, CPU (% · temp), RAM (usada/total/%),
  Disco `/` (usada/total/%), GPU (temp · uso · fan; solo si `gpu_present`) y
  Red (↓/↑ con interfaz). Se cierra al hacer clic fuera. Si `sysmetrics` falla,
  el popup muestra `sysmetrics falló` + detalle.
- **Implementación**: `PlasmoidItem` en `contents/ui/main.qml`; datos con
  `P5Support.DataSource` (`engine: "executable"`, one-shot por tick) + `Timer`;
  `preferredRepresentation: compactRepresentation`. El popup usa un
  `ColumnLayout` directo (sin `ScrollView`) para evitar el aviso QML de
  *ScrollView* en Plasma 6.
- **Configuración propia** (`contents/config/main.xml`, `config.qml`,
  `ui/configGeneral.qml`): `command` (default `sysmetrics snapshot`; usar la
  ruta absoluta `~/.local/bin/sysmetrics snapshot` si `plasmashell` no hereda
  el `PATH`), `interval` (1–3600, default 1), `cpu_temp_c_th` (0–150, default
  80). Es independiente del INI `~/.config/system-metrics-bar/config`.
- **Instalación**: `kpackagetool6 --type Plasma/Applet --install plasmoid/` (o
  `--upgrade`); añadir desde clic derecho en el panel → *Añadir widgets* →
  **Sysmetrics**; retirar con *Quitar* y
  `kpackagetool6 --type Plasma/Applet --uninstall com.sysmetrics.plasmoid`.
  `install.sh` no lo instala ni toca el panel.
- **Metadatos**: `metadata.json` (`KPackageStructure: Plasma/Applet`, `Id:
  com.sysmetrics.plasmoid`, `Name: Sysmetrics`, `Version: 1.0.0`, licencia MIT,
  `X-Plasma-API-Minimum-Version: 6.0`).
- **Relación con D11**: revisa la decisión de no applet QML; el widget
  *Command Output* se mantiene documentado como alternativa (muestra
  `sysmetrics line` completa en el panel, sin color por umbral). `detect` sigue
  sugiriendo `line (widget Command Output)` para `plasmashell` (no conoce el
  plasmoid; sin cambios en `sysmetrics`).
