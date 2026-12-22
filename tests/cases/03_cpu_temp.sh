#!/bin/sh
# Área 3 de §11: temperatura de CPU (FR-6).
. "$(dirname "$0")/../lib.sh"

test_cpu_temp_k10temp_34c() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 2 k10temp 34000
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "34°C" "$OUT" "k10temp 34000 -> 34°C"
}

test_cpu_temp_coretemp() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 3 coretemp 41500
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "42°C" "$OUT" "coretemp 41500 -> redondeo a 42°C"
}

test_cpu_temp_sin_candidato_es_nd() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 0 otro_sensor 50000
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "n/d" "$OUT" "sin hwmon candidato -> n/d"
}

test_cpu_temp_no_numerica_es_nd() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 2 k10temp abc
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "n/d" "$OUT" "temp1_input no numérico -> n/d"
}

test_cpu_temp_dos_hwmon_mismo_nombre_gana_el_primero() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 2 k10temp 34000
	fx_hwmon 10 k10temp 99000
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "34°C" "$OUT" "orden numérico de hwmonN (hwmon2 antes que hwmon10)"
}

test_cpu_temp_lista_configurable() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	fx_hwmon 5 customchip 55000
	cfg_file custom_sensors.ini
	run_bin line
	assert_exit 0
	assert_contains "55°C" "$OUT" "cpu_hwmon=customchip desde config"
}

run_tests \
	test_cpu_temp_k10temp_34c \
	test_cpu_temp_coretemp \
	test_cpu_temp_sin_candidato_es_nd \
	test_cpu_temp_no_numerica_es_nd \
	test_cpu_temp_dos_hwmon_mismo_nombre_gana_el_primero \
	test_cpu_temp_lista_configurable

case_summary
