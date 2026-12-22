#!/bin/sh
# tests/lib.sh — utilidades compartidas por tests/cases/*.sh
#
# Contrato de fixtures (definido en la fase RED; @Build debe respetarlo):
#   PROC_ROOT  -> directorio que sustituye a /proc   (default /proc)
#                 archivos: $PROC_ROOT/stat, meminfo, uptime, net/route, <pid>/comm
#   SYS_ROOT   -> raíz falsa del sistema de archivos (default /)
#                 rutas sys: $SYS_ROOT/sys/class/{hwmon,net,drm}/...
#                 con SYS_ROOT=/  ->  /sys/class/hwmon/...
#   SYSMB_DF   -> ejecutable usado en lugar de `df`
#   SYSMB_NOW  -> epoch fijo para timestamp/tasas
#   SYSMB_STATE_DIR, SYSMB_CONFIG -> overrides de estado y config
#
# Sin dependencias fuera de POSIX sh + coreutils. LC_ALL=C siempre.

LC_ALL=C
export LC_ALL

: "${SYSMB_REPO:=$(cd "$(dirname "$0")/../.." && pwd)}"
export SYSMB_REPO

BIN="$SYSMB_REPO/sysmetrics"
INSTALL="$SYSMB_REPO/install.sh"
FIX="$SYSMB_REPO/tests/fixtures"
EXAMPLE_CFG="$SYSMB_REPO/config.example"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/sysmb-test.XXXXXX") || exit 1
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

RC=0
OUT=''
ERR=''

T_FAILS=0
PASSES=0
FAILS=0

# ---------------------------------------------------------------- aserciones

_fail() {
	T_FAILS=$((T_FAILS + 1))
	printf '      - %s\n' "$*" >&2
}

assert_eq() { # <esperado> <obtenido> [etiqueta]
	[ "$1" = "$2" ] && return 0
	_fail "${3:-igualdad}: esperado [$1], obtenido [$2]"
}

assert_ne() { # <no-esperado> <obtenido> [etiqueta]
	[ "$1" != "$2" ] && return 0
	_fail "${3:-desigualdad}: no se esperaba [$1]"
}

assert_contains() { # <aguja> <pajar> [etiqueta]
	case "$2" in
	*"$1"*) return 0 ;;
	esac
	_fail "${3:-contiene}: no se encontró [$1] en [$2]"
}

assert_not_contains() { # <aguja> <pajar> [etiqueta]
	case "$2" in
	*"$1"*)
		_fail "${3:-no-contiene}: se encontró [$1] en [$2]"
		return 0
		;;
	esac
	return 0
}

assert_match() { # <regex ERE> <texto> [etiqueta]
	if printf '%s\n' "$2" | grep -Eq -- "$1"; then return 0; fi
	_fail "${3:-regex}: [$2] no casa con /$1/"
}

assert_nomatch() { # <regex ERE> <texto> [etiqueta]
	if printf '%s\n' "$2" | grep -Eq -- "$1"; then
		_fail "${3:-regex}: [$2] no debía casar con /$1/"
	fi
	return 0
}

assert_exit() { # <codigo esperado> [etiqueta]
	assert_eq "$1" "$RC" "${2:-exit code}"
}

assert_stdout_empty() {
	[ -s "$WORK/out" ] && _fail "stdout debía estar vacío: [$(cat "$WORK/out")]"
	return 0
}

assert_stdout_nonempty() {
	[ -s "$WORK/out" ] || _fail "stdout no debía estar vacío"
	return 0
}

assert_nlines() { # <n esperado> [etiqueta]
	_n=$(wc -l <"$WORK/out" | tr -d ' ')
	assert_eq "$1" "$_n" "${2:-número de líneas de stdout}"
}

out_line() { # <n>   (1-based)
	sed -n "${1}p" "$WORK/out"
}

assert_json_valid() { # <json> [etiqueta]
	if printf '%s\n' "$1" | awk '
		BEGIN { depth = 0; instr = 0; esc = 0; ok = 1 }
		{
			n = length($0)
			for (i = 1; i <= n; i++) {
				c = substr($0, i, 1)
				if (instr) {
					if (esc) { esc = 0 }
					else if (c == "\\") { esc = 1 }
					else if (c == "\"") { instr = 0 }
					continue
				}
				if (c == "\"") { instr = 1; continue }
				if (c == "{") { depth++ }
				else if (c == "}") { depth--; if (depth < 0) ok = 0 }
			}
		}
		END { if (instr || depth != 0) ok = 0; exit(ok ? 0 : 1) }
	'; then
		return 0
	fi
	_fail "${2:-json}: JSON inválido: [$1]"
}

is_root() { [ "$(id -u)" = 0 ]; }

# ---------------------------------------------------------------- ejecución

run_bin() { # <args...>
	: >"$WORK/out"
	: >"$WORK/err"
	"$BIN" "$@" >"$WORK/out" 2>"$WORK/err"
	RC=$?
	OUT=$(cat "$WORK/out")
	ERR=$(cat "$WORK/err")
	return 0
}

run_sh() { # <interprete> <args...>  — para la matriz dash/bash
	_i=$1
	shift
	: >"$WORK/out"
	: >"$WORK/err"
	"$_i" "$BIN" "$@" >"$WORK/out" 2>"$WORK/err"
	RC=$?
	OUT=$(cat "$WORK/out")
	ERR=$(cat "$WORK/err")
	return 0
}

need_bin() {
	if [ ! -f "$BIN" ]; then
		_fail "falta el ejecutable $BIN (no implementado todavía: fase RED)"
		return 1
	fi
	if [ ! -x "$BIN" ]; then
		_fail "el ejecutable $BIN existe pero no es ejecutable (chmod +x)"
		return 1
	fi
	return 0
}

need_install() {
	if [ ! -f "$INSTALL" ]; then
		_fail "falta $INSTALL (no implementado todavía: fase RED)"
		return 1
	fi
	if [ ! -x "$INSTALL" ]; then
		_fail "$INSTALL existe pero no es ejecutable (chmod +x)"
		return 1
	fi
	return 0
}

# ---------------------------------------------------------------- fixtures

_env_reset() {
	unset SYS_ROOT PROC_ROOT SYSMB_DF SYSMB_NOW SYSMB_STATE_DIR SYSMB_CONFIG 2>/dev/null || :
	TZ=UTC
	export TZ
	RC=0
	OUT=''
	ERR=''
	: >"$WORK/out"
	: >"$WORK/err"
}

# fx_init: crea un árbol falso limpio y exporta PROC_ROOT/SYS_ROOT/STATE/NOW
fx_init() {
	FX="$WORK/root"
	rm -rf "$FX"
	mkdir -p "$FX/sys/class/hwmon" "$FX/sys/class/net" "$FX/sys/class/drm" "$FX/proc/net"
	PROC_ROOT="$FX/proc"
	SYS_ROOT="$FX"
	export PROC_ROOT SYS_ROOT

	STATE="$WORK/state"
	rm -rf "$STATE"
	mkdir -p "$STATE"
	chmod 700 "$STATE"
	SYSMB_STATE_DIR="$STATE"
	export SYSMB_STATE_DIR

	SYSMB_NOW=1766400000
	export SYSMB_NOW
}

fx_uptime() { # <segundos>
	mkdir -p "$PROC_ROOT"
	printf '%s 123.45\n' "$1" >"$PROC_ROOT/uptime"
}

fx_stat() { # <user> <nice> <system> <idle> [iowait] [irq] [softirq] [steal]
	printf 'cpu  %s %s %s %s %s %s %s %s\n' \
		"$1" "$2" "$3" "$4" "${5:-0}" "${6:-0}" "${7:-0}" "${8:-0}" >"$PROC_ROOT/stat"
}

fx_stat_no_cpu() {
	printf 'intr 1 2 3\nctxt 4 5\nbtime 1000\n' >"$PROC_ROOT/stat"
}

fx_mem() { # <MemTotal> <MemAvailable>
	mkdir -p "$PROC_ROOT"
	{
		printf 'MemTotal:       %s kB\n' "$1"
		printf 'MemFree:         8000000 kB\n'
		printf 'MemAvailable:   %s kB\n' "$2"
		printf 'Buffers:          500000 kB\n'
		printf 'Cached:          3000000 kB\n'
	} >"$PROC_ROOT/meminfo"
}

fx_mem_no_avail() { # <MemTotal> <MemFree> <Buffers> <Cached>
	mkdir -p "$PROC_ROOT"
	{
		printf 'MemTotal:       %s kB\n' "$1"
		printf 'MemFree:        %s kB\n' "$2"
		printf 'Buffers:        %s kB\n' "$3"
		printf 'Cached:         %s kB\n' "$4"
	} >"$PROC_ROOT/meminfo"
}

fx_hwmon() { # <n> <name> [temp1_input] [pwm1] [pwm1_max]
	_d="$FX/sys/class/hwmon/hwmon$1"
	mkdir -p "$_d"
	printf '%s\n' "$2" >"$_d/name"
	if [ $# -ge 3 ] && [ -n "$3" ]; then printf '%s\n' "$3" >"$_d/temp1_input"; fi
	if [ $# -ge 4 ] && [ -n "$4" ]; then printf '%s\n' "$4" >"$_d/pwm1"; fi
	if [ $# -ge 5 ] && [ -n "$5" ]; then printf '%s\n' "$5" >"$_d/pwm1_max"; fi
}

fx_hwmon_fan() { # <n> <name> <fan1_input> <fan1_max>
	_d="$FX/sys/class/hwmon/hwmon$1"
	mkdir -p "$_d"
	printf '%s\n' "$2" >"$_d/name"
	printf '%s\n' "$3" >"$_d/fan1_input"
	printf '%s\n' "$4" >"$_d/fan1_max"
}

fx_net_if() { # <iface> <rx_bytes> <tx_bytes> [operstate]
	_d="$FX/sys/class/net/$1"
	mkdir -p "$_d/statistics"
	printf '%s\n' "${4:-up}" >"$_d/operstate"
	printf '%s\n' "$2" >"$_d/statistics/rx_bytes"
	printf '%s\n' "$3" >"$_d/statistics/tx_bytes"
}

fx_route_default() { # <iface>
	mkdir -p "$PROC_ROOT/net"
	{
		printf 'Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT\n'
		printf '%s\t00000000\t0102A8C0\t0003\t0\t0\t100\t00000000\t0\t0\t0\n' "$1"
		printf '%s\t0002A8C0\t00000000\t0001\t0\t0\t100\t00FFFFFF\t0\t0\t0\n' "$1"
	} >"$PROC_ROOT/net/route"
}

fx_route_no_default() { # <iface>  (solo ruta no-default)
	mkdir -p "$PROC_ROOT/net"
	{
		printf 'Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT\n'
		printf '%s\t0002A8C0\t00000000\t0001\t0\t0\t100\t00FFFFFF\t0\t0\t0\n' "$1"
	} >"$PROC_ROOT/net/route"
}

fx_route_empty() {
	mkdir -p "$PROC_ROOT/net"
	printf 'Iface\tDestination\tGateway \tFlags\tRefCnt\tUse\tMetric\tMask\t\tMTU\tWindow\tIRTT\n' \
		>"$PROC_ROOT/net/route"
}

fx_gpu_busy() { # <card> <percent>
	_d="$FX/sys/class/drm/card$1/device"
	mkdir -p "$_d"
	printf '%s\n' "$2" >"$_d/gpu_busy_percent"
}

fx_proc_comm() { # <pid> <comm>
	mkdir -p "$PROC_ROOT/$1"
	printf '%s\n' "$2" >"$PROC_ROOT/$1/comm"
}

# use_df: selecciona el stub de df (ok|spaces|fail|missing)
use_df() {
	case "$1" in
	missing)
		SYSMB_DF="$WORK/no-existe-df"
		;;
	*)
		SYSMB_DF="$FIX/df/$1"
		chmod +x "$SYSMB_DF" 2>/dev/null || :
		;;
	esac
	export SYSMB_DF
}

# cfg_write: escribe la config del caso desde stdin y exporta SYSMB_CONFIG
cfg_write() {
	_cfg="$WORK/config"
	cat >"$_cfg"
	SYSMB_CONFIG="$_cfg"
	export SYSMB_CONFIG
}

cfg_file() { # <nombre en tests/fixtures/config>
	SYSMB_CONFIG="$FIX/config/$1"
	export SYSMB_CONFIG
}

cfg_none() {
	SYSMB_CONFIG="$WORK/no-existe-config"
	export SYSMB_CONFIG
}

# state_put_cpu <total> <idle>
state_put_cpu() {
	mkdir -p "$STATE"
	printf '%s %s\n' "$1" "$2" >"$STATE/cpu"
}

# state_put_net <iface> <rx> <tx> <uptime>
state_put_net() {
	mkdir -p "$STATE"
	printf '%s %s %s %s\n' "$1" "$2" "$3" "$4" >"$STATE/net"
}

# ---------------------------------------------------------------- runner

run_tests() {
	for _fn in "$@"; do
		T_FAILS=0
		_env_reset
		"$_fn"
		if [ "$T_FAILS" -eq 0 ]; then
			printf 'ok - %s\n' "$_fn"
			PASSES=$((PASSES + 1))
		else
			printf 'not ok - %s\n' "$_fn"
			FAILS=$((FAILS + 1))
		fi
	done
}

case_summary() {
	printf '# caso: %s ok=%s not-ok=%s\n' "${0##*/}" "$PASSES" "$FAILS"
	exit 0
}

now_ms() {
	_ns=$(date +%s%N 2>/dev/null) || { printf ''; return; }
	case "$_ns" in
	'' | *[!0-9]*) printf '' ;;
	*) printf '%s' "$((${_ns} / 1000000))" ;;
	esac
}
