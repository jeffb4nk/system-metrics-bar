#!/bin/sh
# Área 9 de §11: config INI y defaults (FR-23, FR-24).
. "$(dirname "$0")/../lib.sh"

test_config_ausente_usa_defaults() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_none
	run_bin line
	assert_exit 0
	# el template por defecto incluye todas las secciones
	assert_contains "CPU " "$OUT" "template default"
	assert_contains "RAM " "$OUT" "template default"
	assert_contains "DISK " "$OUT" "template default"
	assert_contains "NET " "$OUT" "template default"
	assert_contains "UP " "$OUT" "template default"
}

test_config_malformada_ignora_linea_y_aplica_validas() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	state_put_cpu 1000 800
	cfg_file malformed.ini
	run_bin line
	assert_exit 0
	# malformed.ini define template=CPU {cpu}; la línea basura se ignora
	assert_eq "CPU 40%" "$OUT" "línea malformada ignorada, template válido aplicado"
}

test_config_malformada_check_warning() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_file malformed.ini
	run_bin --check
	assert_exit 0 "--check sale 0 aunque haya warnings"
	assert_match '[Ww]arning' "$OUT$ERR" "--check lista la línea malformada como warning"
}

test_config_clave_desconocida_ignorada() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_file malformed.ini
	run_bin snapshot
	assert_exit 0
	assert_json_valid "$OUT" "clave desconocida no rompe el snapshot"
}

test_config_seccion_desconocida_ignorada() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_write <<'EOF'
[general]
template=OK
[seccion_rara]
template=NO
EOF
	run_bin line
	assert_exit 0
	assert_eq "OK" "$OUT" "template de sección desconocida ignorado"
}

test_config_disk_mount_respetado() {
	need_bin || return 0
	fx_init
	use_df ok
	cfg_write <<'EOF'
[metrics]
disk_mount=/data
EOF
	run_bin snapshot
	assert_exit 0
	assert_match '"disk_mount":"/data"' "$OUT" "metrics.disk_mount desde config"
}

test_config_short_template_respetado() {
	need_bin || return 0
	fx_init
	fx_stat 200 0 400 1400
	state_put_cpu 1000 800
	cfg_file short.ini
	run_bin i3blocks
	assert_exit 0
	assert_eq 'CPU 40% | RAM n/d' "$(out_line 2)" "short_template sin memoria -> n/d"
}

run_tests \
	test_config_ausente_usa_defaults \
	test_config_malformada_ignora_linea_y_aplica_validas \
	test_config_malformada_check_warning \
	test_config_clave_desconocida_ignorada \
	test_config_seccion_desconocida_ignorada \
	test_config_disk_mount_respetado \
	test_config_short_template_respetado

case_summary
