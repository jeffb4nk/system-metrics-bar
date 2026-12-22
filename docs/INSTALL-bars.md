# Integración de system-metrics-bar en las barras

Guía para conectar `sysmetrics` a tu barra o panel. Aplica a la **v1.0.0**.

> **Regla de esta integración**: nada de lo que sigue lo automatiza
> `install.sh`. El script solo instala/desinstala el binario y la config; el
> panel, el widget, el autostart (`conky.desktop`) y las configs de barras los
> toca **el usuario** (a mano o con la interfaz de tu escritorio).
> La validación visual también es manual: ejecuta los comandos en una terminal
> antes de añadirlos a la barra.

Contenido:

- [Antes de empezar](#antes-de-empezar)
- [KDE Plasma 6 (Kubuntu 26.04): plasmoid Sysmetrics + retiro de conky](#kde-plasma-6-kubuntu-2604-plasmoid-sysmetrics--retiro-de-conky)
  - [Alternativa: widget Command Output](#alternativa-widget-command-output)
- [waybar](#waybar)
- [polybar](#polybar)
- [i3blocks](#i3blocks)
- [xfce4-panel (Generic Monitor / genmon)](#xfce4-panel-generic-monitor--genmon)
- [Desinstalación](#desinstalación)
- [Diagnóstico rápido](#diagnóstico-rápido)

## Antes de empezar

1. Instala `sysmetrics` desde la raíz del repo (ver [README](../README.md)):
   ```sh
   ./install.sh
   ```
2. Comprueba que funciona y que `~/.local/bin` está en tu `PATH`:
   ```sh
   sysmetrics --version        # sysmetrics 1.0.0
   sysmetrics line             # línea de métricas
   sysmetrics --check          # sensores, interfaz, estado, result: OK
   ```
3. Si tu barra no hereda tu `PATH` (típico en widgets que lanzan comandos con
   un entorno mínimo), usa la **ruta absoluta** del binario en las
   configuraciones de abajo: `/home/<usuario>/.local/bin/sysmetrics`.

Salida de referencia de la línea por defecto:

```text
CPU 4% 32°C | RAM 10.7G/31.2G (34%) | DISK 92.2G/457.4G (20%) | GPU 28°C n/d 50% | NET ↓0B/s ↑0B/s | UP 18h 42m
```

> En GPUs `nouveau` el uso de GPU (`{gpu_use}`) se muestra como `n/d` porque no
> existe `gpu_busy_percent`. Es esperado: la salida sigue siendo válida.

---

## KDE Plasma 6 (Kubuntu 26.04): plasmoid Sysmetrics + retiro de conky

> Pasos pensados para actuar desde las preferencias del escritorio y el panel
> (sin editar archivos de UI). Tómate tu tiempo: el agente no toca la UI del
> escritorio.

El repo incluye un **plasmoid propio** para KDE Plasma 6: **Sysmetrics**
(`plasmoid/`, id `com.sysmetrics.plasmoid`, licencia MIT). Es el método
recomendado para KDE:

- **En el panel inferior** muestra **solo la temperatura del CPU** como texto
  (p. ej. `40°C`; `n/d` si no hay sensor). Se refresca cada segundo y se pone
  **rojo y en negrita** si la temperatura alcanza el umbral `cpu_temp_c_th`
  (default `80`) o si el snapshot trae `"class":"warning"`.
- **Al hacer clic** abre un popup nativo de Plasma con el desglose completo
  leído de `sysmetrics snapshot`: **Uptime**, **CPU** (% · temp), **RAM**
  (usada/total/%), **Disco `/`** (usada/total/%), **GPU** (temp · uso · fan;
  se omite si no hay GPU) y **Red** (↓/↑ con la interfaz). Los valores que
  superan su umbral se resaltan. El popup se cierra al hacer clic fuera.

Requisitos: `sysmetrics` instalado (paso *Antes de empezar*) y
`kpackagetool6` (viene con `plasma-workspace` en Plasma 6).

### 1. Instalar el plasmoid

Desde la raíz del repo:

```sh
kpackagetool6 --type Plasma/Applet --install plasmoid/
```

- Si ya lo tenías instalado y cambió el código, actualiza con `--upgrade`:

  ```sh
  kpackagetool6 --type Plasma/Applet --upgrade plasmoid/
  ```

- Se instala en `~/.local/share/plasma/plasmoids/com.sysmetrics.plasmoid/`.
  Compruébalo con:

  ```sh
  kpackagetool6 --type Plasma/Applet --list | grep sysmetrics
  ```

- No hace falta root: es una instalación por usuario.

### 2. Añadir el widget Sysmetrics al panel

1. Clic derecho sobre el panel inferior → **Entrar en modo edición**
   (o activa el modo edición desde el menú de escritorio).
2. Pulsa **Añadir widgets** (botón `+` del panel o del escritorio).
3. Busca **Sysmetrics** (id `com.sysmetrics.plasmoid`, categoría *Información
   del sistema*).
4. Arrástralo al panel (zona derecha, al lado del reloj/bandeja).
5. Pulsa **Cerrar edición** (o **Añadir** / Esc).

Si antes usabas el widget **Command Output** con `sysmetrics line`, puedes
quitarlo: el plasmoid lo sustituye (ver [Alternativa](#alternativa-widget-command-output)).

### 3. Configurar el plasmoid (opcional)

1. Clic derecho sobre el widget **Sysmetrics** → **Configurar Sysmetrics…**
   (también se abre con el botón de configuración que aparece al pasar el
   ratón en modo edición).
2. Pestaña **General**:

   | Ajuste en la UI | Clave (`contents/config/main.xml`) | Default | Descripción |
   |---|---|---|---|
   | Command | `command` | `sysmetrics snapshot` | Comando que imprime el JSON de `sysmetrics snapshot`. Si el panel (`plasmashell`) no hereda tu `PATH`, usa la **ruta absoluta**: `/home/<usuario>/.local/bin/sysmetrics snapshot`. |
   | Refresh interval (s) | `interval` | `1` | Segundos entre refrescos (`1`–`3600`). |
   | CPU temp alert (°C) | `cpu_temp_c_th` | `80` | Umbral local del plasmoid para pintar la temperatura en rojo/negrita (`0`–`150`). |

3. Aplica (**Aplicar** / **OK**).

Notas:

- La configuración del plasmoid es **propia e independiente** del INI
  `~/.config/system-metrics-bar/config`. El INI sigue afectando a lo que el
  plasmoid muestra (sensores, `disk_mount`, `net_interface` y umbrales de
  `class`), porque el plasmoid ejecuta `sysmetrics snapshot`.
- El plasmoid ejecuta el comando (one-shot) cada *interval*; **no** uses
  `--watch` en el campo `command`.
- El popup usa un `ColumnLayout` directo (sin `ScrollView`), para evitar el
  aviso QML de *ScrollView* en Plasma 6.

### 4. Qué deberías ver (validación manual)

- **Panel**: `40°C` (o el valor de tu CPU; `n/d` si no hay sensor hwmon de
  CPU). Debe cambiar con la carga y refrescarse cada segundo.
- **Clic en el widget**: popup con Uptime, CPU (`% · °C`), RAM
  (`usada/total (%)`), Disco `/` (`usada/total (%)`), GPU (`°C · uso · fan`) y
  Red (`↓ ↓/s ↑ ↑/s`), con la interfaz de red entre paréntesis. Se cierra al
  hacer clic fuera.
- Si `sysmetrics` falla o no responde, el popup muestra `sysmetrics falló` y
  el detalle; el panel queda en `n/d`.

Checklist (manual):

- [ ] El panel muestra la temperatura del CPU (`NN°C`).
- [ ] Al hacer clic, el popup muestra el desglose completo (uptime, CPU, RAM,
      disco, GPU, red).
- [ ] Los valores cambian cada segundo (CPU temp/%, red, RAM).
- [ ] Con `cpu_temp_c_th` bajo (p. ej. `30`), la temperatura se pinta en rojo
      y negrita y vuelve a normal al bajarlo de nuevo.
- [ ] `sysmetrics --check` imprime `result: OK` y los mismos sensores/interfaz
      que se ven en el popup.
- [ ] Tras cerrar sesión y volver a entrar, el plasmoid sigue en el panel y no
      reaparece conky.

### Alternativa: widget Command Output

Si prefieres ver la **línea completa como texto** en el panel (en lugar de la
temperatura + popup), puedes usar el widget *Command Output* de Plasma
(id `org.kde.plasma.commandoutput`; en algunas traducciones *Salida de
comando*). Pasos:

1. Clic derecho en el panel → **Entrar en modo edición** → **Añadir widgets** →
   busca **Command Output** → arrástralo al panel → **Cerrar edición**.
2. Clic derecho sobre el widget → **Configurar Command Output...**:
   - **Command / Comando**:
     ```text
     /home/<usuario>/.local/bin/sysmetrics line
     ```
     (usa la ruta absoluta para no depender del `PATH` del widget).
   - **Interval / Intervalo**: `1` (segundo).
   - Opcional: desactiva **Show title / Mostrar título**.
3. Aplica (**Aplicar** / **OK**). Se verá:

   ```text
   CPU 4% 32°C | RAM 10.7G/31.2G (34%) | DISK 92.2G/457.4G (20%) | GPU 28°C n/d 50% | NET ↓0B/s ↑0B/s | UP 18h 42m
   ```

Notas:

- *Command Output* es solo texto: **no** colorea por umbral (`class=warning`
  no se usa ahí). Para color por umbral en KDE usa el plasmoid **Sysmetrics**;
  en otras barras, waybar, polybar o i3blocks.
- El widget ejecuta el comando completo cada *Interval*; no uses `--watch`
  aquí.
- Si el widget aparece vacío o con error:
  1. copia exactamente el comando configurado en una terminal y comprueba que
     imprime la línea;
  2. si en la terminal funciona pero en el widget no, cambia a la **ruta
     absoluta** `/home/<usuario>/.local/bin/sysmetrics line`;
  3. compara los valores con `sysmetrics --check` (sensores/interfaz).

### Retirar conky (migración desde conky)

> `sysmetrics` y `install.sh` **no** tocan conky ni el autostart. Estos pasos
> son manuales. Hazlo cuando confirmes que el plasmoid (o el widget) ya muestra
> las métricas.

1. **Cerrar conky si está corriendo**:
   ```sh
   killall conky 2>/dev/null || true
   ```
   (o `pkill conky`; si no está abierto, no pasa nada).
2. **Quitar conky del autostart** (para que no vuelva al iniciar sesión).
   Una de las dos:
   - Desde la interfaz: **Preferencias del sistema → Inicio y apagado**
     (Autostart) → **Conky** → quitar/desactivar.
   - Desde terminal, renombrándolo para conservarlo como respaldo:
     ```sh
     mv ~/.config/autostart/conky.desktop \
        ~/.config/autostart/conky.desktop.disabled
     ```
     o bórralo directamente si no quieres conservarlo:
     ```sh
     rm ~/.config/autostart/conky.desktop
     ```
3. **Respaldo/limpieza de los archivos viejos de conky** (opcional, tras
   comprobar que el plasmoid funciona):
   ```sh
   mv ~/.config/conky ~/.config/conky.bak
   ```
   Archivos que usaba conky en este equipo: `~/.config/conky/conky.conf`,
   `~/.config/conky/reading.sh` y `~/.config/autostart/conky.desktop`.
4. **Verifica**: cierra sesión y vuelve a entrar (o reinicia). No debe
   aparecer la ventana flotante de conky y sí el widget de `sysmetrics` en el
   panel. Si vuelve a aparecer conky, revisa que no quede otro lanzador en
   autostart (`~/.config/autostart/`, `~/.config/plasma-workspace/env/`).

---

## waybar

Añade el módulo a tu `~/.config/waybar/config.jsonc` (o `config`):

```jsonc
"modules-right": ["cpu", "memory", "custom/sysmetrics", "clock", "tray"],

"custom/sysmetrics": {
    "exec": "/home/<usuario>/.local/bin/sysmetrics waybar",
    "return-type": "json",
    "interval": 1,
    "format": "{}",
    "tooltip": true
}
```

- `waybar` emite una línea JSON:
  `{"text":"...","tooltip":"...","class":"ok|warning"}`.
- `"interval": 1` hace que waybar ejecute el comando cada segundo (one-shot,
  recomendar esta forma).
- Modalidad continua (proceso persistente): quita `"interval"` y usa
  `"exec": "/home/<usuario>/.local/bin/sysmetrics waybar --watch 1"`.
- Para colorear el aviso (`class=warning`), añade a tu `~/.config/waybar/style.css`:
  ```css
  #custom-sysmetrics { padding: 0 8px; }
  #custom-sysmetrics.warning { color: #f38ba8; }
  ```
- Recarga: `killall -SIGUSR2 waybar` o reinicia waybar.
- Si la barra se lanza con un `PATH` mínimo, mantén la ruta absoluta del
  ejecutable.

---

## polybar

En `~/.config/polybar/config.ini`:

```ini
[module/sysmetrics]
type = custom/script
exec = /home/<usuario>/.local/bin/sysmetrics polybar
interval = 1
```

Añade `sysmetrics` a la lista de módulos de la barra:

```ini
[bar/mybar]
modules-right = ... sysmetrics ...
```

- `polybar` emite la línea con `%` escapado a `%%`. Si hay `class=warning`
  (algún umbral superado), la envuelve en `%{F#f38ba8}...%{F-}`.
- Modalidad continua: `exec = .../sysmetrics polybar --watch 1` y `tail = true`
  (sin `interval`).
- Recarga: `polybar-msg cmd restart` o reinicia polybar.

---

## i3blocks

En `~/.config/i3blocks/config` (o el archivo que pases con `-c`):

```ini
[sysmetrics]
command=/home/<usuario>/.local/bin/sysmetrics i3blocks
interval=1
```

- La salida son **3 líneas**:
  1. `full_text` (línea completa),
  2. `short_text` (`general.short_template`, por defecto
     `CPU {cpu} | RAM {ram} | NET {net}`),
  3. `color` (`#f38ba8` si hay warning, línea vacía si `ok`).
- Recarga: reinicia i3 (`Mod+Shift+R` → *Restart*), que vuelve a lanzar
  i3blocks.

---

## xfce4-panel (Generic Monitor / genmon)

Requiere el plugin **Generic Monitor** (`xfce4-genmon-plugin`, normalmente ya
instalado en Xfce; si no, instálalo desde el gestor de paquetes de tu distro).

1. Clic derecho en el panel → **Panel → Añadir nuevos elementos...** →
   **Generic Monitor** → **Añadir**.
2. Clic derecho sobre el nuevo elemento → **Propiedades**.
3. Configura:
   - **Command / Comando**:
     ```text
     /home/<usuario>/.local/bin/sysmetrics xfce
     ```
   - **Period / Periodo (s)**: `1`
   - **Label / Etiqueta**: vacío.
4. Aceptar.

- `xfce` emite XML de una línea: `<txt>...</txt><tool>...</tool>` (el tooltip
  lleva los saltos como `&#10;`, y `&`, `<`, `>` escapados).
- El plugin lee `<txt>` como texto visible y `<tool>` como tooltip.

---

## Desinstalación

1. **Retira `sysmetrics`** desde la raíz del repo:
   ```sh
   ./install.sh --uninstall
   ```
   - Quita `~/.local/bin/sysmetrics` y el directorio de estado
     `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$UID`.
   - **Conserva** `~/.config/system-metrics-bar/config`.
   - Si además quieres borrar la configuración:
     ```sh
     ./install.sh --uninstall --purge
     ```
     (elimina `~/.config/system-metrics-bar/config` y el directorio
     `~/.config/system-metrics-bar` si queda vacío).
   - `--purge` sin `--uninstall` no es válido (sale con `2`).
   - Consulta `./install.sh --help` para el resumen.

2. **Retira manualmente la integración de la barra** (el script no lo hace):
   - **KDE Plasma 6 (plasmoid Sysmetrics)**: clic derecho en el widget
     **Sysmetrics** → *Quitar* (o modo edición → quitar el widget del panel), y
     desinstala el plasmoid:
     ```sh
     kpackagetool6 --type Plasma/Applet --uninstall com.sysmetrics.plasmoid
     ```
     El widget mostrará `sysmetrics falló` / `n/d` si el binario ya no existe;
     por eso conviene quitarlo justo después.
   - **KDE Plasma (widget Command Output, alternativa)**: clic derecho en el
     widget → *Quitar* (o modo edición → quitar el widget del panel).
   - **waybar**: elimina el bloque `"custom/sysmetrics"` de
     `~/.config/waybar/config.jsonc` y quita `"custom/sysmetrics"` de
     `modules-left`/`modules-center`/`modules-right`; si añadiste estilos en
     `style.css`, bórralos también. Reinicia waybar
     (`killall -SIGUSR2 waybar`).
   - **polybar**: elimina la sección `[module/sysmetrics]` y quita
     `sysmetrics` de la lista `modules-*` de tu `[bar/...]`. Reinicia con
     `polybar-msg cmd restart`.
   - **i3blocks**: elimina el bloque `[sysmetrics]` de
     `~/.config/i3blocks/config` y reinicia i3.
   - **xfce4-panel**: clic derecho sobre el plugin → *Quitar*.
   - **conky**: si quieres volver a conky, restaura
     `~/.config/autostart/conky.desktop` (o `.disabled`) y los archivos que
     hubieras movido a `~/.config/conky.bak`.

3. **Verificación**:
   ```sh
   command -v sysmetrics || echo "binario retirado"
   ls ~/.config/system-metrics-bar 2>/dev/null || echo "config retirada"
   ls "${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$(id -u)" 2>/dev/null || echo "estado retirado"
   ```

Lo que la desinstalación **no** hace (por diseño): no toca el panel ni los
widgets, no toca `~/.config/autostart/` (incluido `conky.desktop`), no toca
`~/.config/waybar`, `~/.config/polybar`, `~/.config/i3blocks` ni la config del
panel de Xfce, y no mata procesos en ejecución.

---

## Diagnóstico rápido

```sh
# Qué sensores, interfaz y disco detecta, y cuánto tarda un tick
sysmetrics --check

# Qué barras hay corriendo y qué subcomando les toca
sysmetrics detect

# Línea con la config actual
sysmetrics line

# Snapshot completo en JSON (métricas ausentes en "missing")
sysmetrics snapshot
```

Problemas frecuentes:

| Síntoma | Causa probable | Solución |
|---|---|---|
| La barra muestra vacío | `sysmetrics` no está en el `PATH` que hereda la barra | Usa la ruta absoluta `/home/<usuario>/.local/bin/sysmetrics ...` |
| `{gpu_use}` = `n/d` | La GPU no expone `gpu_busy_percent` (p. ej. `nouveau`) | Esperado; no es un error |
| Todo `n/d` en un entorno sin `/proc`/`/sys` reales | `PROC_ROOT`/`SYS_ROOT` mal definidos o contenedor sin esos montajes | Revisa el entorno; sin `/proc` y `/sys` no hay métricas |
| `--check` termina con `1` y `estado ... NO escribible` | El dir de estado no se puede escribir | Revisa `${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$(id -u)`; usa `SYSMB_STATE_DIR` a un dir escribible |
| `warning:` en la salida de `--check` | Línea malformada o clave desconocida en la config | Corrige el INI; las claves válidas están en [README § Configuración](../README.md#configuración) |
| El widget de KDE no se refresca | *Interval* del widget a 0 o muy alto, o comando con error | Revisa la configuración del widget y prueba el comando en una terminal |
| El plasmoid Sysmetrics muestra `n/d` y el popup `sysmetrics falló` | `plasmashell` no hereda `~/.local/bin` en su `PATH` o el binario no está instalado | Pon la ruta absoluta en *Configurar Sysmetrics… → Command*: `/home/<usuario>/.local/bin/sysmetrics snapshot`; verifica con `sysmetrics --check` |
| El plasmoid no aparece en *Añadir widgets* | No se instaló o `plasmashell` no recargó los paquetes | `kpackagetool6 --type Plasma/Applet --list | grep sysmetrics`; si falta, reinstala con `--install plasmoid/`; si ya estaba, quita y vuelve a añadir el widget (o reinicia `plasmashell`) |
| `kpackagetool6 --install` falla con «already exists» | El plasmoid ya estaba instalado | Usa `kpackagetool6 --type Plasma/Applet --upgrade plasmoid/` |
| El popup del plasmoid sale vacío o muy pequeño | Aún no ha llegado el primer `snapshot` o el comando devolvió error | Espera un tick (1 s); si persiste, revisa el campo *Command* y ejecuta ese comando en una terminal |
| Tras desinstalar el plasmoid queda el widget huérfano en el panel | Se desinstaló el paquete sin quitar el widget | Clic derecho → *Quitar* (o modo edición y elimínalo) |
