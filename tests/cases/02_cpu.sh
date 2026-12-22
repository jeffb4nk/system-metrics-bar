#!/bin/sh
# Área 2 de §11: CPU % (FR-5).
. "$(dirname "$0")/../lib.sh"

# stat A: user=100 nice=0 system=100 idle=800 iowait=0 -> total=1000 idle=800
# stat B: user=200 nice=0 system=400 idle=1400 iowait=0 -> total=2000 idle=1400
# Delta: dtotal=1000 didle=600 -> 100*(1-600/1000) = 40 %

test_cpu_delta_40pct() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	state_put_cpu 1000 800
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "CPU 40%" "$OUT" "delta -> 40%"
}

test_cpu_primer_arranque_promedio_boot() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	# sin estado previo: 100*(1-800/1000) = 20 %
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "CPU 20%" "$OUT" "primer arranque -> promedio desde boot"
}

test_cpu_delta_total_cero() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	state_put_cpu 2000 1400
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "CPU 0%" "$OUT" "delta total 0 -> 0%"
}

test_cpu_sin_linea_cpu_es_nd() {
	need_bin || return 0
	fx_init
	fx_stat_no_cpu
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "CPU n/d" "$OUT" "sin línea cpu -> n/d"
}

test_cpu_escribe_estado() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	cfg_none
	run_bin line
	assert_exit 0
	if [ ! -f "$STATE/cpu" ]; then
		_fail "no se escribió $STATE/cpu"
		return 0
	fi
	assert_eq "2000 1400" "$(cat "$STATE/cpu" | tr -s ' \n' ' ' | sed 's/ *$//')" \
		"contenido de state/cpu (<total> <idle>)"
}

test_cpu_snapshot_percent() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	state_put_cpu 1000 800
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"cpu_percent":[ ]*40' "$OUT" "snapshot cpu_percent"
}

run_tests \
	test_cpu_delta_40pct \
	test_cpu_primer_arranque_promedio_boot \
	test_cpu_delta_total_cero \
	test_cpu_sin_linea_cpu_es_nd \
	test_cpu_escribe_estado \
	test_cpu_snapshot_percent

case_summary
