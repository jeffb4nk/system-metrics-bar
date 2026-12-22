#!/bin/sh
# install.sh — instala o desinstala system-metrics-bar (POSIX sh)
#
# Uso:
#   ./install.sh                     instala binario y config inicial
#   ./install.sh --uninstall         retira binario y estado (conserva config)
#   ./install.sh --uninstall --purge retira además la config
#   ./install.sh --help              muestra esta ayuda

LC_ALL=C
export LC_ALL

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SRC_BIN="$SCRIPT_DIR/sysmetrics"
SRC_CFG="$SCRIPT_DIR/config.example"

HOME_DIR=${HOME:-}
BIN_DST="$HOME_DIR/.local/bin/sysmetrics"
CFG_DIR="$HOME_DIR/.config/system-metrics-bar"
CFG_DST="$CFG_DIR/config"
STATE_DST="${XDG_RUNTIME_DIR:-/tmp}/sysmetrics-$(id -u)"

usage() {
	cat <<'EOF'
Uso: install.sh [--uninstall [--purge]] [--help]

  (sin opciones)         Instala sysmetrics en ~/.local/bin/sysmetrics y crea
                         ~/.config/system-metrics-bar/config si no existe.
  --uninstall            Retira el binario de ~/.local/bin y el directorio de
                         estado. Conserva la configuración. No toca el panel,
                         widgets, autostart ni configuraciones de barras.
  --uninstall --purge    Igual que --uninstall y además elimina la config.
  --purge                (solo) no es válido: requiere --uninstall (exit 2).
  --help                 Muestra esta ayuda.
EOF
}

die() { # <mensaje> [codigo]
	printf 'install.sh: %s\n' "$1" >&2
	exit "${2:-1}"
}

do_install() {
	if [ ! -f "$SRC_BIN" ]; then
		die "no se encontró $SRC_BIN" 1
	fi
	if ! mkdir -p "$HOME_DIR/.local/bin" 2>/dev/null; then
		die "no se pudo crear $HOME_DIR/.local/bin" 1
	fi
	if ! cp "$SRC_BIN" "$BIN_DST" 2>/dev/null; then
		die "no se pudo copiar el binario a $BIN_DST" 1
	fi
	if ! chmod +x "$BIN_DST" 2>/dev/null; then
		die "no se pudo marcar como ejecutable $BIN_DST" 1
	fi
	printf 'instalado: %s\n' "$BIN_DST"
	if [ -f "$CFG_DST" ]; then
		printf 'config conservada: %s\n' "$CFG_DST"
	else
		if ! mkdir -p "$CFG_DIR" 2>/dev/null; then
			die "no se pudo crear $CFG_DIR" 1
		fi
		if [ -f "$SRC_CFG" ]; then
			if ! cp "$SRC_CFG" "$CFG_DST" 2>/dev/null; then
				die "no se pudo crear la config $CFG_DST" 1
			fi
		else
			if ! : >"$CFG_DST" 2>/dev/null; then
				die "no se pudo crear la config $CFG_DST" 1
			fi
		fi
		printf 'config creada: %s\n' "$CFG_DST"
	fi
	printf 'Añade ~/.local/bin al PATH si aún no está y configura tu barra.\n'
	return 0
}

do_uninstall() { # <purge: 0|1>
	if [ -e "$BIN_DST" ]; then
		if ! rm -f "$BIN_DST" 2>/dev/null; then
			die "no se pudo eliminar $BIN_DST" 1
		fi
		printf 'retirado: %s\n' "$BIN_DST"
	else
		printf 'el binario %s no estaba instalado\n' "$BIN_DST"
	fi
	if [ -d "$STATE_DST" ]; then
		if rm -rf "$STATE_DST" 2>/dev/null; then
			printf 'retirado estado: %s\n' "$STATE_DST"
		else
			printf 'aviso: no se pudo eliminar el estado %s\n' "$STATE_DST" >&2
		fi
	elif [ -e "$STATE_DST" ]; then
		rm -f "$STATE_DST" 2>/dev/null || :
	fi
	if [ "$1" = "1" ]; then
		if [ -f "$CFG_DST" ]; then
			if ! rm -f "$CFG_DST" 2>/dev/null; then
				die "no se pudo eliminar $CFG_DST" 1
			fi
			printf 'config eliminada: %s\n' "$CFG_DST"
		else
			printf 'la config %s no existía\n' "$CFG_DST"
		fi
		rmdir "$CFG_DIR" 2>/dev/null || :
	fi
	printf 'Recordatorio: quita manualmente el widget o módulo de tu barra '
	printf '(Command Output, waybar, polybar, i3blocks, xfce4-genmon).\n'
	printf 'No se toca el panel, autostart ni configs de barras. '
	printf 'Para eliminar también la configuración usa: install.sh --uninstall --purge\n'
	return 0
}

main() {
	UNINSTALL=0
	PURGE=0
	for _arg in "$@"; do
		case "$_arg" in
		--help | -h)
			usage
			exit 0
			;;
		--uninstall)
			UNINSTALL=1
			;;
		--purge)
			PURGE=1
			;;
		*)
			printf 'install.sh: opción desconocida: %s\n' "$_arg" >&2
			exit 2
			;;
		esac
	done
	if [ -z "$HOME_DIR" ]; then
		printf 'install.sh: HOME no está definido\n' >&2
		exit 1
	fi
	if [ "$PURGE" = "1" ] && [ "$UNINSTALL" = "0" ]; then
		printf 'install.sh: --purge requiere --uninstall\n' >&2
		exit 2
	fi
	if [ "$UNINSTALL" = "1" ]; then
		do_uninstall "$PURGE"
		exit $?
	fi
	do_install
	exit $?
}

main "$@"
