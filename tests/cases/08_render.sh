#!/bin/sh
# Área 8 de §11: render y adaptadores (FR-14..FR-20).
. "$(dirname "$0")/../lib.sh"

# Fixture completo y determinista:
#   cpu 40% (delta 1000->2000 total, 800->1400 idle)
#   cpu_temp 34°C (k10temp)
#   ram 8.0G/16.0G (50%)
#   disk 10.5G/47.7G (22%)
#   gpu nouveau 29°C / n/d / 20%
#   net enp4s0 ↓488.3K/s ↑97.7K/s (Δuptime = 2 s)
#   uptime 3720 -> 1h 2m
fx_full() {
	fx_init
	fx_uptime 3720
	fx_stat 200 0 400 1400
	state_put_cpu 1000 800
	fx_mem 16777216 8388608
	fx_hwmon 2 k10temp 34000
	fx_hwmon 4 nouveau 29000 50 255
	fx_net_if enp4s0 2000000 700000
	fx_route_default enp4s0
	state_put_net enp4s0 1000000 500000 3718
	use_df ok
}

GOLDEN='CPU 40% 34°C | RAM 8.0G/16.0G (50%) | DISK 10.5G/47.7G (22%) | GPU 29°C n/d 20% | NET ↓488.3K/s ↑97.7K/s | UP 1h 2m'

test_line_golden_completa() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin line
	assert_exit 0
	assert_nlines 1 "line debe ser una sola línea"
	assert_eq "$GOLDEN" "$OUT" "línea por defecto (FR-15)"
}

test_line_sin_argumentos_equivale_a_line() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin
	assert_exit 0
	assert_eq "$GOLDEN" "$OUT" "sin subcomando = line (FR-2)"
}

test_line_token_desconocido_literal() {
	need_bin || return 0
	fx_full
	cfg_file unknown_token.ini
	run_bin line
	assert_exit 0
	assert_eq "X {XYZ} 40% Y" "$OUT" "token desconocido queda literal (FR-14)"
}

test_line_template_vacio_usa_default() {
	need_bin || return 0
	fx_full
	cfg_file empty_template.ini
	run_bin line
	assert_exit 0
	assert_eq "$GOLDEN" "$OUT" "template= vacío -> default"
}

test_snapshot_json_valido_y_esquema() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_nlines 1 "snapshot debe ser una sola línea"
	assert_json_valid "$OUT" "snapshot"
	for k in timestamp uptime_seconds cpu_percent cpu_temp_c mem_total_kib \
		mem_used_kib mem_percent disk_mount disk_total_kib disk_used_kib \
		disk_percent gpu_present gpu_temp_c gpu_use_percent gpu_fan_percent \
		net_iface net_rx_bytes net_tx_bytes net_rx_rate_bps net_tx_rate_bps \
		missing class; do
		assert_contains "\"$k\":" "$OUT" "clave snapshot $k"
	done
	assert_match '"timestamp":[ ]*1766400000' "$OUT" "SYSMB_NOW en timestamp"
	assert_match '"class":"ok"' "$OUT" "class ok"
	assert_match '"missing":\["gpu_use_percent"\]' "$OUT" \
		"missing solo gpu_use_percent (nouveau sin gpu_busy_percent, FR-16)"
}

test_waybar_estructura() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin waybar
	assert_exit 0
	assert_nlines 1
	assert_json_valid "$OUT" "waybar"
	assert_match '^\{"text":' "$OUT" "clave text"
	assert_contains '"tooltip":"' "$OUT" "clave tooltip"
	assert_contains '"class":"ok"' "$OUT" "class ok"
	assert_contains '"text":"CPU 40% 34°C' "$OUT" "text == line"
}

test_waybar_escape_comillas() {
	need_bin || return 0
	fx_full
	cfg_file escape_json.ini
	run_bin waybar
	assert_exit 0
	assert_json_valid "$OUT" "waybar con comillas en el texto"
	assert_contains 'Q\"B' "$OUT" "comilla escapada en JSON"
	# ningún escape inválido en la salida JSON
	if printf '%s\n' "$OUT" | awk '
		{ s = $0; n = length(s); ok = "\"\\/bfnrtu"
		  for (i = 1; i <= n; i++) { c = substr(s, i, 1)
		    if (c == "\\") { d = substr(s, i + 1, 1)
		      if (index(ok, d) == 0) bad = 1
		      i++ } } }
		END { exit (bad ? 1 : 0) }
	'; then
		:
	else
		_fail "escape JSON inválido en: [$OUT]"
	fi
}

test_waybar_class_warning() {
	need_bin || return 0
	fx_full
	cfg_file thresholds.ini
	run_bin waybar
	assert_exit 0
	assert_contains '"class":"warning"' "$OUT" "umbral superado -> class warning"
}

test_i3blocks_tres_lineas() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin i3blocks
	assert_exit 0
	assert_nlines 3 "i3blocks: full_text, short_text, color"
	assert_eq "$GOLDEN" "$(out_line 1)" "full_text = line"
	assert_eq 'CPU 40% | RAM 8.0G/16.0G (50%) | NET ↓488.3K/s ↑97.7K/s' \
		"$(out_line 2)" "short_text por defecto"
	assert_eq '' "$(out_line 3)" "color vacío sin warning"
}

test_i3blocks_warning_color() {
	need_bin || return 0
	fx_full
	cfg_file thresholds.ini
	run_bin i3blocks
	assert_exit 0
	assert_eq '#f38ba8' "$(out_line 3)" "color en warning"
}

test_i3blocks_short_template_custom() {
	need_bin || return 0
	fx_full
	cfg_file short.ini
	run_bin i3blocks
	assert_exit 0
	assert_eq 'CPU 40% | RAM 8.0G/16.0G (50%)' "$(out_line 2)" \
		"general.short_template desde config"
}

test_polybar_escapa_porcentaje() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin polybar
	assert_exit 0
	assert_nlines 1
	assert_contains '40%%' "$OUT" "% -> %%"
	assert_contains '50%%' "$OUT" "% -> %% (ram)"
	assert_contains '22%%' "$OUT" "% -> %% (disk)"
	assert_contains '20%%' "$OUT" "% -> %% (gpu fan)"
	assert_nomatch '40%[^%]' "$OUT" "no debe quedar un % solitario"
}

test_polybar_warning_wrap() {
	need_bin || return 0
	fx_full
	cfg_file thresholds.ini
	run_bin polybar
	assert_exit 0
	assert_contains '%{F#f38ba8}' "$OUT" "apertura de color"
	assert_contains '%{F-}' "$OUT" "cierre de color"
	case "$OUT" in
	'%{F#f38ba8}'*'%{F-}') ;;
	*) _fail "warning debe envolver toda la línea: [$OUT]" ;;
	esac
}

test_polybar_sin_warning_sin_markup() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin polybar
	assert_exit 0
	assert_not_contains '%{F' "$OUT" "sin markup de color en ok"
}

test_xfce_xml_escape() {
	need_bin || return 0
	fx_full
	cfg_file escape_xml.ini
	run_bin xfce
	assert_exit 0
	assert_nlines 1
	assert_contains '<txt>A &amp; B &lt;C&gt; 40%</txt>' "$OUT" "escape XML en txt"
	assert_contains '<tool>' "$OUT" "bloque tool"
	assert_contains '</tool>' "$OUT" "cierre tool"
	assert_contains '&#10;' "$OUT" "saltos de línea del tooltip como &#10;"
	assert_not_contains 'A & B' "$OUT" "el & crudo no debe aparecer"
}

test_xfce_tooltip_sin_saltos_crudos() {
	need_bin || return 0
	fx_full
	cfg_none
	run_bin xfce
	assert_exit 0
	assert_nlines 1 "xfce debe ser una sola línea"
	assert_match '^<txt>.*</txt><tool>.*</tool>$' "$OUT" "estructura XML"
}

test_snapshot_class_warning() {
	need_bin || return 0
	fx_full
	cfg_file thresholds.ini
	run_bin snapshot
	assert_exit 0
	assert_match '"class":"warning"' "$OUT" "class warning en snapshot"
}

run_tests \
	test_line_golden_completa \
	test_line_sin_argumentos_equivale_a_line \
	test_line_token_desconocido_literal \
	test_line_template_vacio_usa_default \
	test_snapshot_json_valido_y_esquema \
	test_waybar_estructura \
	test_waybar_escape_comillas \
	test_waybar_class_warning \
	test_i3blocks_tres_lineas \
	test_i3blocks_warning_color \
	test_i3blocks_short_template_custom \
	test_polybar_escapa_porcentaje \
	test_polybar_warning_wrap \
	test_polybar_sin_warning_sin_markup \
	test_xfce_xml_escape \
	test_xfce_tooltip_sin_saltos_crudos \
	test_snapshot_class_warning

case_summary
