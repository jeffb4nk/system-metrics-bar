#!/bin/sh
# Área 4 de §11: RAM (FR-7).
. "$(dirname "$0")/../lib.sh"

test_ram_basica() {
	need_bin || return 0
	fx_init
	# total 16 GiB, available 8 GiB -> used 8 GiB -> 50 %
	fx_mem 16777216 8388608
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "8.0G/16.0G (50%)" "$OUT" "used/total (%) en GiB"
}

test_ram_unidades_mib() {
	need_bin || return 0
	fx_init
	# total 1 GiB, used 256 MiB -> <1 GiB se muestra en MiB entero
	fx_mem 1048576 786432
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "256M/1.0G (25%)" "$OUT" "unidades MiB/GiB"
}

test_ram_sin_memavailable() {
	need_bin || return 0
	fx_init
	# used = 16777216 - (8000000 + 500000 + 3000000) = 5277216 KiB -> 5.0G, 31 %
	fx_mem_no_avail 16777216 8000000 500000 3000000
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "5.0G/16.0G (31%)" "$OUT" "fórmula MemFree+Buffers+Cached"
}

test_ram_sin_meminfo_es_nd() {
	need_bin || return 0
	fx_init
	# sin $PROC_ROOT/meminfo
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "RAM n/d" "$OUT" "meminfo ausente -> n/d"
}

test_ram_snapshot_kib() {
	need_bin || return 0
	fx_init
	fx_mem 16777216 8388608
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"mem_total_kib":[ ]*16777216' "$OUT" "mem_total_kib"
	assert_match '"mem_used_kib":[ ]*8388608' "$OUT" "mem_used_kib"
	assert_match '"mem_percent":[ ]*50' "$OUT" "mem_percent"
}

run_tests \
	test_ram_basica \
	test_ram_unidades_mib \
	test_ram_sin_memavailable \
	test_ram_sin_meminfo_es_nd \
	test_ram_snapshot_kib

case_summary
