#!/bin/sh
# Área 11 de §11: estado, --check, detect, seguridad y rendimiento
# (FR-21, FR-22, FR-25, FR-27, FR-28, FR-29; SC-1, SC-8).
. "$(dirname "$0")/../lib.sh"

test_state_dir_creado_con_0700() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	STATE="$WORK/state_nuevo"
	rm -rf "$STATE"
	SYSMB_STATE_DIR="$STATE"
	export SYSMB_STATE_DIR
	cfg_none
	run_bin line
	assert_exit 0
	[ -d "$STATE" ] || { _fail "no se creó el dir de estado $STATE"; return 0; }
	_p=$(stat -c %a "$STATE" 2>/dev/null || printf '')
	if [ -n "$_p" ]; then
		assert_eq "700" "$_p" "permisos del dir de estado"
	fi
}

test_state_no_escribible_exit0_cpu_promedio() {
	need_bin || return 0
	is_root && { _fail "saltado: root ignora los permisos (entorno no válido)"; return 0; }
	fx_init
	fx_uptime 1002
	fx_stat 100 0 100 800
	fx_net_if enp4s0 1000 1000
	fx_route_default enp4s0
	chmod 500 "$STATE"
	cfg_none
	run_bin line
	chmod 700 "$STATE" 2>/dev/null || :
	assert_exit 0 "dir de estado no escribible -> exit 0"
	assert_contains "CPU 20%" "$OUT" "sin estado: CPU = promedio desde boot"
	assert_contains "0B/s" "$OUT" "sin estado: red = 0"
}

test_state_no_escribible_check_exit1() {
	need_bin || return 0
	is_root && { _fail "saltado: root ignora los permisos (entorno no válido)"; return 0; }
	fx_init
	fx_stat 100 0 100 800
	chmod 500 "$STATE"
	cfg_none
	run_bin --check
	chmod 700 "$STATE" 2>/dev/null || :
	assert_exit 1 "--check con estado no escribible -> exit 1"
}

test_check_ok() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	state_put_cpu 1000 800
	fx_hwmon 2 k10temp 34000
	fx_hwmon 4 nouveau 29000 50 255
	fx_net_if enp4s0 1000 1000
	fx_route_default enp4s0
	use_df ok
	cfg_none
	run_bin --check
	assert_exit 0 "--check exit 0"
	assert_contains "result: OK" "$OUT" "línea result: OK"
}

test_check_reporta_sensores_disco_e_iface() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 2 k10temp 34000
	fx_hwmon 4 nouveau 29000 50 255
	fx_net_if enp4s0 1000 1000
	fx_route_default enp4s0
	use_df ok
	cfg_none
	run_bin --check
	assert_exit 0
	assert_contains "k10temp" "$OUT" "hwmon CPU detectado"
	assert_contains "nouveau" "$OUT" "hwmon GPU detectado"
	assert_contains "enp4s0" "$OUT" "interfaz de red elegida"
	assert_contains "hwmon2" "$OUT" "ruta del hwmon"
	assert_match 'ms' "$OUT" "tiempo del último tick en ms"
}

test_detect_waybar() {
	need_bin || return 0
	fx_init
	fx_proc_comm 1001 bash
	fx_proc_comm 1002 waybar
	cfg_none
	run_bin detect
	assert_exit 0
	assert_contains "waybar" "$OUT" "detect sugiere waybar"
}

test_detect_xfce_y_polybar() {
	need_bin || return 0
	fx_init
	fx_proc_comm 2001 xfce4-panel
	fx_proc_comm 2002 polybar
	cfg_none
	run_bin detect
	assert_exit 0
	assert_contains "xfce" "$OUT" "xfce4-panel -> xfce"
	assert_contains "polybar" "$OUT" "polybar -> polybar"
}

test_detect_sin_barras_sale_0() {
	need_bin || return 0
	fx_init
	fx_proc_comm 3001 bash
	fx_proc_comm 3002 systemd
	cfg_none
	run_bin detect
	assert_exit 0 "sin barras -> exit 0"
	assert_stdout_nonempty "mensaje informativo"
}

test_seguridad_sin_eval_ni_sh_c() {
	need_bin || return 0
	_src=$(cat "$BIN")
	assert_nomatch '(^|[^[:alnum:]_])eval[[:space:]]' "$_src" "sin eval sobre datos"
	assert_nomatch 'sh[[:space:]]+-c' "$_src" "sin sh -c sobre datos"
}

test_seguridad_dependencias_permitidas() {
	need_bin || return 0
	_src=$(cat "$BIN")
	assert_nomatch 'python3|nvidia-smi|conky|pgrep' "$_src" "sin deps prohibidas (FR-28)"
	assert_nomatch '(^|[^[:alnum:]_])jq[[:space:]]' "$_src" "sin jq"
	assert_nomatch '(^|[^[:alnum:]_])sensors[[:space:]]' "$_src" "sin sensors"
}

test_rendimiento_line_menos_50ms() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_mem 16777216 8388608
	fx_net_if enp4s0 1000 1000
	fx_route_default enp4s0
	use_df ok
	cfg_none
	_t=$(now_ms)
	if [ -z "$_t" ]; then
		_fail "saltado: 'date +%s%N' no disponible para medir ms"
		return 0
	fi
	_i=0
	_max=0
	_sum=0
	while [ "$_i" -lt 50 ]; do
		_a=$(now_ms)
		"$BIN" line >/dev/null 2>&1
		_b=$(now_ms)
		_d=$((_b - _a))
		[ "$_d" -gt "$_max" ] && _max=$_d
		_sum=$((_sum + _d))
		_i=$((_i + 1))
	done
	_avg=$((_sum / 50))
	[ "$_max" -lt 50 ] || _fail "SC-1: máx ${_max}ms >= 50ms (media ${_avg}ms)"
	return 0
}

test_portabilidad_dash_y_bash() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_none
	for _sh in dash bash; do
		command -v "$_sh" >/dev/null 2>&1 || continue
		run_sh "$_sh" line
		assert_exit 0 "ejecución con $_sh"
		assert_contains "CPU " "$OUT" "salida con $_sh"
	done
	return 0
}

run_tests \
	test_state_dir_creado_con_0700 \
	test_state_no_escribible_exit0_cpu_promedio \
	test_state_no_escribible_check_exit1 \
	test_check_ok \
	test_check_reporta_sensores_disco_e_iface \
	test_detect_waybar \
	test_detect_xfce_y_polybar \
	test_detect_sin_barras_sale_0 \
	test_seguridad_sin_eval_ni_sh_c \
	test_seguridad_dependencias_permitidas \
	test_rendimiento_line_menos_50ms \
	test_portabilidad_dash_y_bash

case_summary
