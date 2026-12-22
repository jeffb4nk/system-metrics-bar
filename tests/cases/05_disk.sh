#!/bin/sh
# Área 5 de §11: disco (FR-8).
. "$(dirname "$0")/../lib.sh"

test_disk_ok() {
	need_bin || return 0
	fx_init
	use_df ok
	cfg_none
	run_bin line
	assert_exit 0
	# stub: total 50000000 KiB (47.7G), used 11000000 KiB (10.5G), 22 %
	assert_contains "10.5G/47.7G (22%)" "$OUT" "usado/total/% desde df -P -k"
}

test_disk_df_falla_es_nd() {
	need_bin || return 0
	fx_init
	use_df fail
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "DISK n/d" "$OUT" "df con exit != 0 -> n/d"
}

test_disk_df_inexistente_es_nd() {
	need_bin || return 0
	fx_init
	use_df missing
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "DISK n/d" "$OUT" "SYSMB_DF inexistente -> n/d"
}

test_disk_mount_con_espacios() {
	need_bin || return 0
	fx_init
	use_df spaces
	cfg_write <<'EOF'
[metrics]
disk_mount=/mnt/my disk
EOF
	run_bin line
	assert_exit 0
	# stub: total 2.0G, used 1.0G, 50 %
	assert_contains "1.0G/2.0G (50%)" "$OUT" "mount con espacios en df -P"
}

test_disk_snapshot_mount() {
	need_bin || return 0
	fx_init
	use_df ok
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"disk_mount":"/"' "$OUT" "disk_mount por defecto"
	assert_match '"disk_total_kib":[ ]*50000000' "$OUT" "disk_total_kib"
	assert_match '"disk_used_kib":[ ]*11000000' "$OUT" "disk_used_kib"
	assert_match '"disk_percent":[ ]*22' "$OUT" "disk_percent"
}

run_tests \
	test_disk_ok \
	test_disk_df_falla_es_nd \
	test_disk_df_inexistente_es_nd \
	test_disk_mount_con_espacios \
	test_disk_snapshot_mount

case_summary
