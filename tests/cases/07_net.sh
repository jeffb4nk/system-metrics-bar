#!/bin/sh
# Área 7 de §11: red (FR-13).
. "$(dirname "$0")/../lib.sh"

# Tasa = delta_bytes / delta_uptime. Estado previo: 1000 s de uptime.
test_net_default_route_y_tasas() {
	need_bin || return 0
	fx_init
	fx_uptime 1002
	fx_net_if enp4s0 2000000 700000
	fx_route_default enp4s0
	state_put_net enp4s0 1000000 500000 1000
	cfg_none
	run_bin line
	assert_exit 0
	# drx=1000000/2s -> 500000 B/s -> 488.3K/s ; dtx=200000/2s -> 97.7K/s
	assert_contains "↓488.3K/s ↑97.7K/s" "$OUT" "tasas y formato K/s"
}

test_net_primer_tick_es_cero() {
	need_bin || return 0
	fx_init
	fx_uptime 1002
	fx_net_if enp4s0 2000000 700000
	fx_route_default enp4s0
	# sin estado previo de red
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "↓0B/s ↑0B/s" "$OUT" "primer tick -> 0 B/s"
}

test_net_contador_reiniciado_es_cero() {
	need_bin || return 0
	fx_init
	fx_uptime 1002
	fx_net_if enp4s0 1000 1000
	fx_route_default enp4s0
	state_put_net enp4s0 2000000 700000 1000
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "↓0B/s ↑0B/s" "$OUT" "delta negativo -> 0"
}

test_net_unidades_megas() {
	need_bin || return 0
	fx_init
	fx_uptime 1001
	fx_net_if enp4s0 4000000 1000
	fx_route_default enp4s0
	state_put_net enp4s0 1000000 1000 1000
	cfg_none
	run_bin line
	assert_exit 0
	# 3000000 B/s = 2.86 MiB/s -> 2.9M/s
	assert_contains "2.9M/s" "$OUT" "formato M/s"
}

test_net_sin_default_route_usa_primera_up() {
	need_bin || return 0
	fx_init
	fx_uptime 1001
	fx_net_if eth0 0 0 down
	fx_net_if eth1 5000 5000 up
	fx_route_no_default eth0
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"net_iface":"eth1"' "$OUT" "sin default route -> primera interfaz up"
}

test_net_solo_lo_es_nd() {
	need_bin || return 0
	fx_init
	fx_uptime 1001
	fx_net_if lo 5000 5000
	fx_route_empty
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "NET n/d" "$OUT" "solo lo -> n/d"
}

test_net_interfaz_forzada_por_config() {
	need_bin || return 0
	fx_init
	fx_uptime 1001
	fx_net_if enp4s0 100 100
	fx_net_if wlan0 9000 9000
	fx_route_default enp4s0
	cfg_file net_forced.ini
	run_bin snapshot
	assert_exit 0
	assert_match '"net_iface":"wlan0"' "$OUT" "net_interface=wlan0 forzada"
}

test_net_bytes_en_snapshot() {
	need_bin || return 0
	fx_init
	fx_uptime 1002
	fx_net_if enp4s0 2000000 700000
	fx_route_default enp4s0
	state_put_net enp4s0 1000000 500000 1000
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"net_rx_bytes":[ ]*2000000' "$OUT" "net_rx_bytes"
	assert_match '"net_tx_bytes":[ ]*700000' "$OUT" "net_tx_bytes"
	assert_match '"net_rx_rate_bps":[ ]*500000' "$OUT" "net_rx_rate_bps"
	assert_match '"net_tx_rate_bps":[ ]*100000' "$OUT" "net_tx_rate_bps"
}

run_tests \
	test_net_default_route_y_tasas \
	test_net_primer_tick_es_cero \
	test_net_contador_reiniciado_es_cero \
	test_net_unidades_megas \
	test_net_sin_default_route_usa_primera_up \
	test_net_solo_lo_es_nd \
	test_net_interfaz_forzada_por_config \
	test_net_bytes_en_snapshot

case_summary
