#!/bin/sh
# Área 10 de §11: CLI (FR-1, FR-2, FR-3, FR-33).
. "$(dirname "$0")/../lib.sh"

test_cli_subcomando_desconocido_exit2() {
	need_bin || return 0
	fx_init
	cfg_none
	run_bin subcomando_inventado
	assert_exit 2 "subcomando desconocido -> exit 2"
	assert_stdout_empty
	[ -n "$ERR" ] || _fail "debe escribir el error en stderr"
}

test_cli_version() {
	need_bin || return 0
	fx_init
	cfg_none
	run_bin --version
	assert_exit 0
	assert_stdout_nonempty
	assert_match '[0-9]+\.[0-9]+' "$OUT" "--version incluye número de versión"
}

test_cli_help() {
	need_bin || return 0
	fx_init
	cfg_none
	run_bin --help
	assert_exit 0
	assert_stdout_nonempty
	assert_contains "line" "$OUT" "--help documenta los subcomandos"
}

test_cli_watch_no_numerico_exit2() {
	need_bin || return 0
	fx_init
	cfg_none
	run_bin --watch abc line
	assert_exit 2 "--watch abc -> exit 2"
	assert_stdout_empty
}

test_cli_watch_cero_exit2() {
	need_bin || return 0
	fx_init
	cfg_none
	run_bin --watch 0 line
	assert_exit 2 "--watch 0 -> exit 2"
	assert_stdout_empty
}

test_cli_watch_repite_salida() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_none
	if ! command -v timeout >/dev/null 2>&1; then
		_fail "sin 'timeout' no se puede acotar --watch (entorno de test incompleto)"
		return 0
	fi
	: >"$WORK/out"
	: >"$WORK/err"
	timeout 3 "$BIN" --watch 1 line >"$WORK/out" 2>"$WORK/err"
	_n=$(grep -c 'CPU' "$WORK/out")
	if [ "$_n" -lt 2 ]; then
		_fail "--watch 1 debía repetir la línea (líneas con CPU: $_n en 3 s)"
	fi
}

test_cli_uninstall_no_existe_en_sysmetrics() {
	need_bin || return 0
	fx_init
	cfg_none
	run_bin --uninstall
	assert_exit 2 "sysmetrics --uninstall no existe (FR-33) -> exit 2"
	assert_stdout_empty
}

test_cli_oneshot_termina() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_none
	if ! command -v timeout >/dev/null 2>&1; then
		return 0
	fi
	timeout 5 "$BIN" line >"$WORK/out" 2>"$WORK/err"
	_rc=$?
	[ "$_rc" = 124 ] && _fail "line sin --watch no debe quedarse en bucle"
	return 0
}

run_tests \
	test_cli_subcomando_desconocido_exit2 \
	test_cli_version \
	test_cli_help \
	test_cli_watch_no_numerico_exit2 \
	test_cli_watch_cero_exit2 \
	test_cli_watch_repite_salida \
	test_cli_uninstall_no_existe_en_sysmetrics \
	test_cli_oneshot_termina

case_summary
