#!/bin/sh
# Área 12 de §11: install.sh (FR-30..FR-33, SC-12).
# SIEMPRE con HOME y XDG_RUNTIME_DIR temporales: nunca el HOME real.
. "$(dirname "$0")/../lib.sh"

IH=''
IR=''

inst_setup() {
	IH="$WORK/home"
	IR="$WORK/run"
	rm -rf "$IH" "$IR"
	mkdir -p "$IH" "$IR"
	HOME="$IH"
	XDG_RUNTIME_DIR="$IR"
	export HOME XDG_RUNTIME_DIR
}

run_inst() {
	: >"$WORK/out"
	: >"$WORK/err"
	"$INSTALL" "$@" >"$WORK/out" 2>"$WORK/err"
	RC=$?
	OUT=$(cat "$WORK/out")
	ERR=$(cat "$WORK/err")
	return 0
}

BIN_DST() { printf '%s' "$IH/.local/bin/sysmetrics"; }
CFG_DST() { printf '%s' "$IH/.config/system-metrics-bar/config"; }
STATE_DST() { printf '%s' "$IR/sysmetrics-$(id -u)"; }

test_install_crea_binario_y_config() {
	need_install || return 0
	inst_setup
	run_inst
	assert_exit 0 "install.sh exit 0"
	assert_stdout_nonempty "informa lo que hizo"
	[ -x "$(BIN_DST)" ] || _fail "no se creó el binario ejecutable $(BIN_DST)"
	[ -f "$(CFG_DST)" ] || _fail "no se creó la config $(CFG_DST)"
	# el binario instalado es la copia del script del repo
	if [ -f "$BIN" ] && [ -x "$(BIN_DST)" ]; then
		cmp -s "$BIN" "$(BIN_DST)" || _fail "el binario instalado no coincide con sysmetrics"
	fi
	# la config inicial sale de config.example
	if [ -f "$EXAMPLE_CFG" ] && [ -f "$(CFG_DST)" ]; then
		cmp -s "$EXAMPLE_CFG" "$(CFG_DST)" ||
			_fail "la config inicial no coincide con config.example"
	fi
}

test_install_idempotente_conserva_config() {
	need_install || return 0
	inst_setup
	run_inst
	assert_exit 0 "primera instalación"
	printf '# marca del usuario\n' >>"$(CFG_DST)"
	run_inst
	assert_exit 0 "reinstalación (idempotente)"
	if ! grep -q 'marca del usuario' "$(CFG_DST)" 2>/dev/null; then
		_fail "la reinstalación pisó la config existente (FR-30)"
	fi
	[ -x "$(BIN_DST)" ] || _fail "tras reinstalar falta el binario"
}

test_install_help() {
	need_install || return 0
	inst_setup
	run_inst --help
	assert_exit 0 "install.sh --help -> exit 0"
	assert_stdout_nonempty
	assert_contains "uninstall" "$OUT" "--help documenta --uninstall"
}

test_uninstall_borra_binario_y_estado_conserva_config() {
	need_install || return 0
	inst_setup
	run_inst
	assert_exit 0 "instalación previa"
	mkdir -p "$(STATE_DST)"
	: >"$(STATE_DST)/cpu"
	run_inst --uninstall
	assert_exit 0 "--uninstall exit 0"
	[ -e "$(BIN_DST)" ] && _fail "el binario no se eliminó"
	[ -d "$(STATE_DST)" ] && _fail "el dir de estado no se eliminó"
	[ -f "$(CFG_DST)" ] || _fail "la config NO debe eliminarse con --uninstall (FR-31)"
}

test_uninstall_idempotente() {
	need_install || return 0
	inst_setup
	run_inst
	run_inst --uninstall
	run_inst --uninstall
	assert_exit 0 "segunda --uninstall -> exit 0 (idempotente)"
	assert_stdout_nonempty "informa que ya no estaba"
}

test_uninstall_avisa_integraciones_y_purge() {
	need_install || return 0
	inst_setup
	run_inst
	run_inst --uninstall
	assert_exit 0
	assert_contains "purge" "$OUT" "recordatorio de --purge"
}

test_uninstall_sin_config_exit0() {
	need_install || return 0
	inst_setup
	# HOME vacío: ni binario ni config
	run_inst --uninstall
	assert_exit 0 "--uninstall sin nada instalado -> exit 0"
}

test_purge_borra_config_y_dir() {
	need_install || return 0
	inst_setup
	run_inst
	assert_exit 0 "instalación previa"
	run_inst --uninstall --purge
	assert_exit 0 "--uninstall --purge exit 0"
	[ -f "$(CFG_DST)" ] && _fail "la config debía eliminarse con --purge"
	[ -d "$IH/.config/system-metrics-bar" ] &&
		_fail "el dir de config debía eliminarse si queda vacío"
	[ -e "$(BIN_DST)" ] && _fail "el binario debía eliminarse"
}

test_purge_sin_uninstall_exit2() {
	need_install || return 0
	inst_setup
	run_inst --purge
	assert_exit 2 "--purge sin --uninstall -> exit 2"
	[ -n "$ERR" ] || _fail "--purge solo debe escribir el error en stderr"
}

test_uninstall_no_toca_autostart_ni_barras() {
	need_install || return 0
	inst_setup
	run_inst
	mkdir -p "$IH/.config/autostart" "$IH/.config/waybar"
	printf '[Desktop Entry]\nName=conky\n' >"$IH/.config/autostart/conky.desktop"
	printf '{ "modules-left": [] }\n' >"$IH/.config/waybar/config"
	_before_auto=$(cat "$IH/.config/autostart/conky.desktop")
	_before_bar=$(cat "$IH/.config/waybar/config")
	run_inst --uninstall
	assert_exit 0
	[ -f "$IH/.config/autostart/conky.desktop" ] ||
		_fail "no debe tocar ~/.config/autostart/conky.desktop"
	[ -f "$IH/.config/waybar/config" ] || _fail "no debe tocar configs de barras"
	assert_eq "$_before_auto" "$(cat "$IH/.config/autostart/conky.desktop")" \
		"conky.desktop intacto"
	assert_eq "$_before_bar" "$(cat "$IH/.config/waybar/config")" "config de waybar intacta"
}

test_install_destino_no_escribible_exit1() {
	need_install || return 0
	is_root && { _fail "saltado: root ignora los permisos (entorno no válido)"; return 0; }
	inst_setup
	mkdir -p "$IH/.local"
	chmod 500 "$IH/.local"
	run_inst
	chmod 700 "$IH/.local" 2>/dev/null || :
	assert_exit 1 "destino no escribible -> exit 1"
	[ -n "$ERR" ] || _fail "debe informar el fallo por stderr"
}

test_uninstall_binario_no_borrable_exit1() {
	need_install || return 0
	is_root && { _fail "saltado: root ignora los permisos (entorno no válido)"; return 0; }
	inst_setup
	run_inst
	assert_exit 0 "instalación previa"
	chmod 500 "$IH/.local/bin"
	run_inst --uninstall
	chmod 700 "$IH/.local/bin" 2>/dev/null || :
	assert_exit 1 "binario no borrable -> exit 1"
	[ -n "$ERR" ] || _fail "debe informar el fallo por stderr"
}

test_install_es_posix_sh() {
	need_install || return 0
	_head=$(head -n 1 "$INSTALL")
	case "$_head" in
	'#!/bin/sh') ;;
	*) _fail "install.sh debe usar #!/bin/sh (encontrado: $_head)" ;;
	esac
	_src=$(cat "$INSTALL")
	assert_nomatch '(^|[^[:alnum:]_])eval[[:space:]]' "$_src" "sin eval en install.sh"
}

run_tests \
	test_install_crea_binario_y_config \
	test_install_idempotente_conserva_config \
	test_install_help \
	test_uninstall_borra_binario_y_estado_conserva_config \
	test_uninstall_idempotente \
	test_uninstall_avisa_integraciones_y_purge \
	test_uninstall_sin_config_exit0 \
	test_purge_borra_config_y_dir \
	test_purge_sin_uninstall_exit2 \
	test_uninstall_no_toca_autostart_ni_barras \
	test_install_destino_no_escribible_exit1 \
	test_uninstall_binario_no_borrable_exit1 \
	test_install_es_posix_sh

case_summary
