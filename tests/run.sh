#!/bin/sh
# tests/run.sh — arnés de pruebas de system-metrics-bar (POSIX sh)
#
# Uso:
#   sh tests/run.sh              # batería completa (shell por defecto: sh)
#   SYSMB_MATRIX=1 sh tests/run.sh   # matriz sh/dash/bash (si existen)
#   sh tests/run.sh 07 08        # solo los casos que casan con esos patrones
#
# Salida: una línea "ok - <test>" o "not ok - <test>" por caso; los detalles
# del fallo van a stderr. Exit 0 = todo verde, 1 = hay fallos.
#
# Fase RED del TDD: sin `sysmetrics` ni `install.sh` la suite debe fallar
# con mensajes claros ("falta el ejecutable ..."), nunca con un crash del
# propio arnés.

LC_ALL=C
export LC_ALL

TESTS_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_DIR=$(CDPATH= cd -- "$TESTS_DIR/.." && pwd)
SYSMB_REPO="$REPO_DIR"
export SYSMB_REPO

fail_harness() {
	printf 'ARNES: %s\n' "$*" >&2
	exit 1
}

[ -f "$TESTS_DIR/lib.sh" ] || fail_harness "no existe $TESTS_DIR/lib.sh"
[ -d "$TESTS_DIR/cases" ] || fail_harness "no existe $TESTS_DIR/cases/"

# Los stubs de df tienen que ser ejecutables (el bit puede perderse al copiar).
for _s in "$TESTS_DIR"/fixtures/df/*; do
	[ -f "$_s" ] && chmod +x "$_s" 2>/dev/null
done

# Shells a probar.
if [ "${SYSMB_MATRIX:-0}" = 1 ]; then
	_shells=''
	for _c in sh dash bash; do
		if command -v "$_c" >/dev/null 2>&1; then _shells="$_shells $_c"; fi
	done
else
	_shells='sh'
fi

# Selección de casos (argumentos = patrones de grep sobre el nombre).
_total_ok=0
_total_ko=0
_cases=0

for _case in "$TESTS_DIR"/cases/*.sh; do
	[ -f "$_case" ] || continue
	_name=${_case##*/}
	if [ "$#" -gt 0 ]; then
		_match=0
		for _pat in "$@"; do
			case "$_name" in
			*"$_pat"*) _match=1 ;;
			esac
		done
		[ "$_match" = 1 ] || continue
	fi
	_cases=$((_cases + 1))
	for _sh in $_shells; do
		command -v "$_sh" >/dev/null 2>&1 || continue
		printf '# caso %s (shell=%s)\n' "$_name" "$_sh"
		_out=$("$_sh" "$_case" 2>&1)
		_rc=$?
		printf '%s\n' "$_out"
		_ok=$(printf '%s\n' "$_out" | grep -c '^ok - ')
		_ko=$(printf '%s\n' "$_out" | grep -c '^not ok - ')
		_total_ok=$((_total_ok + _ok))
		_total_ko=$((_total_ko + _ko))
		if [ "$_rc" -ne 0 ] && [ "$_ko" -eq 0 ]; then
			printf 'not ok - %s (el caso abortó, exit=%s)\n' "$_name" "$_rc"
			_total_ko=$((_total_ko + 1))
		fi
	done
done

printf '\n'
printf '# ============================================\n'
printf '# casos: %s   ok: %s   not ok: %s\n' "$_cases" "$_total_ok" "$_total_ko"
printf '# ============================================\n'

if [ "$_total_ok" -eq 0 ] && [ "$_total_ko" -eq 0 ]; then
	printf 'ARNES: no se ejecutó ningún test\n' >&2
	exit 1
fi

if [ "$_total_ko" -gt 0 ]; then
	printf 'RESULTADO: ROJO (%s fallos) — esperado en la fase RED\n' "$_total_ko"
	exit 1
fi

printf 'RESULTADO: VERDE\n'
exit 0
