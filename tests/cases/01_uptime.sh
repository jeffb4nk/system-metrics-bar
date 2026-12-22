#!/bin/sh
# Área 1 de §11: uptime (FR-4).
. "$(dirname "$0")/../lib.sh"

test_uptime_45s_es_0m() {
	need_bin || return 0
	fx_init
	fx_uptime 45
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "UP 0m" "$OUT" "45 s -> 0m"
}

test_uptime_3720s_es_1h_2m() {
	need_bin || return 0
	fx_init
	fx_uptime 3720
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "UP 1h 2m" "$OUT" "3720 s -> 1h 2m"
}

test_uptime_90000s_es_1d_1h() {
	need_bin || return 0
	fx_init
	fx_uptime 90000
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "UP 1d 1h" "$OUT" "90000 s -> 1d 1h"
}

test_uptime_ausente_es_nd() {
	need_bin || return 0
	fx_init
	# sin $PROC_ROOT/uptime
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "UP n/d" "$OUT" "uptime ausente -> n/d"
}

test_uptime_snapshot_segundos() {
	need_bin || return 0
	fx_init
	fx_uptime 3720
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"uptime_seconds":[ ]*3720' "$OUT" "snapshot uptime_seconds"
}

run_tests \
	test_uptime_45s_es_0m \
	test_uptime_3720s_es_1h_2m \
	test_uptime_90000s_es_1d_1h \
	test_uptime_ausente_es_nd \
	test_uptime_snapshot_segundos

case_summary
