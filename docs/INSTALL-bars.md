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
- [KDE Plasma (Kubuntu 26.04 / Plasma 6): Command Output + retiro de conky](#kde-plasma-kubuntu-2604--plasma-6-command-output--retiro-de-conky)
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

## KDE Plasma (Kubuntu 26.04 / Plasma 6): Command Output + retiro de conky

> Pasos pensados para actuar desde las preferencias del escritorio y el panel
> (sin editar archivos de UI). Tómate tu tiempo: el agente no toca la UI del
> escritorio.

### 1. Añadir el widget Command Output al panel inferior

1. Clic derecho sobre el panel inferior → **Entrar en modo edición**
   (o activa el modo edición desde el menú de escritorio).
2. Pulsa **Añadir widgets** (botón `+` del panel o del escritorio).
3. Busca **Command Output** (en algunas traducciones aparece como
   *Salida de comando*; id del widget: `org.kde.plasma.commandoutput`).
   - Si no aparece en la lista, en Kubuntu suele venir con el escritorio
     Plasma (`plasma-workspace`); en otras distros puede requerir instalar el
     widget *Command Output* desde Discover/Ajustes de software.
   - Alternativa si no quieres el widget: el widget **System Monitor** de KDE
     muestra gráficas/valores propios, pero no usa el formato de `sysmetrics`.
4. Arrástralo al panel (zona derecha, al lado del reloj/bandeja).
5. Pulsa **Cerrar edición** (o **Añadir** / Esc).

### 2. Configurar el widget

1. Clic derecho sobre el widget → **Configurar Command Output...**
   (también se abre con el botón de configuración que aparece al pasar el
   ratón en modo edición).
2. Rellena:
   - **Command / Comando**:
     ```text
     /home/<usuario>/.local/bin/sysmetrics line
     ```
     (o `~/.local/bin/sysmetrics line` si tu Plasma expande `~` en ese campo;
     con ruta absoluta te aseguras de no depender del `PATH` del widget).
   - **Interval / Intervalo**: `1` (segundo).
   - Opcional: desactiva **Show title / Mostrar título** si quieres ahorrar
     espacio en el panel.
3. Aplica (**Aplicar** / **OK**).

La barra empezará a mostrar la línea de `sysmetrics line` y se refrescará
cada segundo. Debe verse algo como:

```text
CPU 4% 32°C | RAM 10.7G/31.2G (34%) | DISK 92.2G/457.4G (20%) | GPU 28°C n/d 50% | NET ↓0B/s ↑0B/s | UP 18h 42m
```

Notas del widget:

- *Command Output* es solo texto: **no** colorea por umbral (`class=warning`
  no se usa en KDE). Para color por umbral usa waybar, polybar o i3blocks.
- El widget ejecuta el comando completo cada *Interval*; no uses `--watch`
  aquí (el propio widget ya hace el refresco periódico).
- Si el widget aparece vacío o con error:
  1. copia exactamente el comando configurado en una terminal y comprueba que
     imprime la línea;
  2. si en la terminal funciona pero en el widget no, cambia a la **ruta
     absoluta** `/home/<usuario>/.local/bin/sysmetrics line`;
  3. compara los valores con `sysmetrics --check` (sensores/interfaz).

### 3. Retirar conky (migración desde conky)

> `sysmetrics` y `install.sh` **no** tocan conky ni el autostart. Estos pasos
> son manuales. Hazlo cuando confirme que el widget ya muestra las métricas.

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
   comprobar que el widget funciona):
   ```sh
   mv ~/.config/conky ~/.config/conky.bak
   ```
   Archivos que usaba conky en este equipo: `~/.config/conky/conky.conf`,
   `~/.config/conky/reading.sh` y `~/.config/autostart/conky.desktop`.
4. **Verifica**: cierra sesión y vuelve a entrar (o reinicia). No debe
   aparecer la ventana flotante de conky y sí la línea de `sysmetrics` en el
   panel. Si vuelve a aparecer conky, revisa que no quede otro lanzador en
   autostart (`~/.config/autostart/`, `~/.config/plasma-workspace/env/`).

### 4. Checklist de validación (manual)

- [ ] El widget muestra la línea con CPU, temp CPU, RAM, disco, GPU y red.
- [ ] Los valores cambian cada segundo (CPU, red, RAM).
- [ ] `sysmetrics --check` imprime `result: OK` y los mismos sensores/interfaz
      que se ven en el panel.
- [ ] Tras cerrar sesión, no reaparece conky y el widget sigue funcionando.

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
   - **KDE Plasma**: clic derecho en el widget → *Quitar* (o modo edición →
     quitar el widget del panel). El widget mostrará vacío/error si el binario
     ya no existe; por eso conviene quitarlo justo después.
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
