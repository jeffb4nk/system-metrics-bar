#!/bin/sh
# Área 6 de §11: GPU temp / uso / fan (FR-9..FR-12).
. "$(dirname "$0")/../lib.sh"

test_gpu_nouveau_temp_fan_y_uso_nd() {
	need_bin || return 0
	fx_init
	fx_hwmon 4 nouveau 29000 50 255
	cfg_none
	run_bin line
	assert_exit 0
	# 29000 -> 29°C ; pwm 50/255 -> 20 % ; sin gpu_busy_percent -> n/d
	assert_contains "29°C" "$OUT" "gpu_temp nouveau"
	assert_contains "20%" "$OUT" "gpu_fan pwm1/pwm1_max"
	assert_contains "GPU 29°C n/d 20%" "$OUT" "gpu_use n/d en nouveau"
}

test_gpu_pwm1_max_ausente_asume_255() {
	need_bin || return 0
	fx_init
	fx_hwmon 4 nouveau 29000 51
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "20%" "$OUT" "pwm1=51 sin pwm1_max -> 51*100/255 = 20%"
}

test_gpu_fan1_fallback() {
	need_bin || return 0
	fx_init
	fx_hwmon_fan 4 nouveau 1200 2400
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "50%" "$OUT" "fallback fan1_input/fan1_max"
}

test_gpu_amdgpu_busy_percent() {
	need_bin || return 0
	fx_init
	fx_hwmon 3 amdgpu 45000
	fx_gpu_busy 0 15
	cfg_none
	run_bin line
	assert_exit 0
	assert_contains "45°C" "$OUT" "gpu_temp amdgpu"
	assert_contains "15%" "$OUT" "gpu_busy_percent=15"
}

test_gpu_ausente_tokens_vacios() {
	need_bin || return 0
	fx_init
	fx_uptime 3720
	fx_stat 100 0 100 800
	fx_mem 16777216 8388608
	fx_hwmon 2 k10temp 34000
	fx_net_if enp4s0 1000 2000
	fx_route_default enp4s0
	use_df ok
	cfg_none
	run_bin line
	assert_exit 0
	# sin GPU los tokens gpu_* son cadena vacía (no n/d) y no hay separadores dobles
	assert_not_contains "n/d" "$OUT" "sin GPU no debe aparecer n/d"
	assert_nomatch '\|[ ]*\|' "$OUT" "sin separadores dobles"
	assert_nomatch '^\|' "$OUT" "sin separador inicial"
	assert_nomatch '\|$' "$OUT" "sin separador final"
}

test_gpu_ausente_snapshot_false() {
	need_bin || return 0
	fx_init
	fx_stat 100 0 100 800
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"gpu_present":false' "$OUT" "gpu_present false"
	assert_match '"gpu_temp_c":null' "$OUT" "gpu_temp_c null"
	assert_match '"gpu_use_percent":null' "$OUT" "gpu_use_percent null"
	assert_match '"gpu_fan_percent":null' "$OUT" "gpu_fan_percent null"
}

test_gpu_presente_solo_por_busy() {
	need_bin || return 0
	fx_init
	fx_gpu_busy 0 15
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"gpu_present":true' "$OUT" "gpu_present true con solo gpu_busy_percent"
	assert_match '"gpu_temp_c":null' "$OUT" "sin hwmon GPU -> gpu_temp_c null"
	assert_match '"gpu_use_percent":[ ]*15' "$OUT" "gpu_use_percent 15"
}

test_gpu_presente_sin_busy_aparece_en_missing() {
	need_bin || return 0
	fx_init
	fx_hwmon 4 nouveau 29000 50 255
	cfg_none
	run_bin snapshot
	assert_exit 0
	assert_match '"gpu_use_percent":null' "$OUT" "gpu_use_percent null (nouveau)"
	assert_match '"missing":\[[^]]*gpu_use_percent' "$OUT" "gpu_use_percent en missing"
}

run_tests \
	test_gpu_nouveau_temp_fan_y_uso_nd \
	test_gpu_pwm1_max_ausente_asume_255 \
	test_gpu_fan1_fallback \
	test_gpu_amdgpu_busy_percent \
	test_gpu_ausente_tokens_vacios \
	test_gpu_ausente_snapshot_false \
	test_gpu_presente_solo_por_busy \
	test_gpu_presente_sin_busy_aparece_en_missing

case_summary
