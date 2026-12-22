import QtQuick
import QtQuick.Layouts

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as P5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    // Panel: only the CPU temperature text. Popup: full breakdown.
    preferredRepresentation: compactRepresentation

    // --- Data source: `sysmetrics snapshot` every `interval` seconds -------

    // Command to run. Default resolves `sysmetrics` from the PATH of
    // plasmashell; if the panel does not inherit the user's PATH, set the
    // absolute path in the widget config (e.g. /home/<user>/.local/bin/sysmetrics snapshot).
    readonly property string command: {
        var c = String(plasmoid.configuration.command || "").trim();
        return c.length > 0 ? c : "sysmetrics snapshot";
    }
    readonly property int intervalMs: Math.max(1, Math.round(Number(plasmoid.configuration.interval) || 1)) * 1000
    // CPU temp alert threshold (ºC). Widget-local setting; the JSON snapshot's
    // `class` also triggers the alert color if any sysmetrics threshold is met.
    readonly property int tempThreshold: Math.max(0, Number(plasmoid.configuration.cpu_temp_c_th) || 80)

    property var snapshot: null
    property bool hasRun: false
    property bool failed: false
    property string errorText: ""

    // CPU temperature (°C) as a number, or null if unavailable.
    readonly property var tempValue: {
        if (!root.snapshot) {
            return null;
        }
        var v = root.snapshot.cpu_temp_c;
        if (v === null || v === undefined || v === "") {
            return null;
        }
        var n = Number(v);
        return isNaN(n) ? null : n;
    }

    readonly property bool warning: {
        if (root.tempValue === null) {
            return false;
        }
        if (root.snapshot && root.snapshot["class"] === "warning") {
            return true;
        }
        return root.tempValue >= root.tempThreshold;
    }

    readonly property string tempText: root.tempValue === null ? "n/d" : (Math.round(root.tempValue) + "°C")

    toolTipMainText: "Sysmetrics"
    toolTipSubText: root.tempValue === null
        ? i18n("CPU: n/d")
        : i18n("CPU: %1°C", Math.round(root.tempValue))

    // connectedSources: [] + manual connectSource -> one-shot per tick.
    P5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            root.applyResult(data);
            disconnectSource(sourceName); // one-shot; the Timer reconnects
        }
    }

    function applyResult(data) {
        var out = (data && data.stdout !== undefined ? String(data.stdout) : "").trim();
        var code = data && data["exit code"] !== undefined ? Number(data["exit code"]) : 0;
        root.hasRun = true;
        if (code !== 0 || out.length === 0) {
            root.failed = true;
            root.errorText = (data && data.stderr !== undefined ? String(data.stderr) : "").trim();
            return;
        }
        try {
            var parsed = JSON.parse(out);
            if (!parsed || typeof parsed !== "object") {
                throw new Error("snapshot no es un objeto JSON");
            }
            root.snapshot = parsed;
            root.failed = false;
            root.errorText = "";
        } catch (e) {
            root.failed = true;
            root.errorText = String(e);
        }
    }

    function runSnapshot() {
        // Reconnecting the same source re-executes the command.
        executable.disconnectSource(root.command);
        executable.connectSource(root.command);
    }

    Timer {
        id: tick
        interval: root.intervalMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.runSnapshot()
    }

    // --- Compact representation (panel): temperature text only -------------

    compactRepresentation: Item {
        id: compactRoot

        Layout.minimumWidth: compactText.implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.preferredWidth: Layout.minimumWidth
        Layout.minimumHeight: compactText.implicitHeight
        Layout.preferredHeight: Layout.fillHeight

        PlasmaComponents3.Label {
            id: compactText
            anchors.centerIn: parent
            text: root.tempText
            color: root.warning ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
            font.bold: root.warning
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: root.expanded = !root.expanded
        }
    }

    // --- Full representation (popup): full breakdown ------------------------

    fullRepresentation: Item {
        id: fullRoot

        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.preferredWidth: Layout.minimumWidth
        Layout.minimumHeight: Math.max(column.implicitHeight, 1)
        Layout.preferredHeight: Layout.minimumHeight

        function fmtBytes(kib) {
            if (kib === null || kib === undefined || kib === "") {
                return "n/d";
            }
            var v = Number(kib);
            if (isNaN(v)) {
                return "n/d";
            }
            var gib = v / 1024 / 1024;
            if (gib >= 1) {
                return gib.toFixed(1) + "G";
            }
            return Math.round(v / 1024) + "M";
        }

        function fmtUptime(sec) {
            if (sec === null || sec === undefined || sec === "") {
                return "n/d";
            }
            var s = Math.max(0, Math.floor(Number(sec)));
            if (isNaN(s)) {
                return "n/d";
            }
            var d = Math.floor(s / 86400);
            var h = Math.floor((s % 86400) / 3600);
            var m = Math.floor((s % 3600) / 60);
            if (d >= 1) {
                return d + "d " + h + "h";
            }
            if (h >= 1) {
                return h + "h " + m + "m";
            }
            return m + "m";
        }

        function fmtRate(bps) {
            if (bps === null || bps === undefined || bps === "") {
                return "n/d";
            }
            var v = Math.max(0, Number(bps));
            if (isNaN(v)) {
                return "n/d";
            }
            if (v < 1024) {
                return Math.round(v) + "B/s";
            }
            if (v < 1048576) {
                return (v / 1024).toFixed(1) + "K/s";
            }
            return (v / 1048576).toFixed(1) + "M/s";
        }

        function fmtPct(v) {
            if (v === null || v === undefined || v === "") {
                return "n/d";
            }
            var n = Number(v);
            return isNaN(n) ? "n/d" : Math.round(n) + "%";
        }

        function fmtTemp(v) {
            if (v === null || v === undefined || v === "") {
                return "n/d";
            }
            var n = Number(v);
            return isNaN(n) ? "n/d" : Math.round(n) + "°C";
        }

        function fmtUsedTotal(used, total, pct) {
            var u = fmtBytes(used);
            var t = fmtBytes(total);
            if (u === "n/d" && t === "n/d") {
                return "n/d";
            }
            return u + "/" + t + " (" + fmtPct(pct) + ")";
        }

        function fmtMount(m) {
            return (m === null || m === undefined || m === "") ? "/" : String(m);
        }

        function row(label, value, warn) {
            return { label: label, value: value, warn: !!warn };
        }

        // Rebuilt whenever a new snapshot arrives.
        property var rows: {
            var s = root.snapshot;
            if (!s) {
                return [];
            }
            var out = [];
            out.push(row("Uptime", fmtUptime(s.uptime_seconds)));
            out.push(row("CPU", fmtPct(s.cpu_percent) + " · " + fmtTemp(s.cpu_temp_c),
                (s.cpu_temp_c !== null && s.cpu_temp_c !== undefined && Number(s.cpu_temp_c) >= root.tempThreshold)));
            out.push(row("RAM", fmtUsedTotal(s.mem_used_kib, s.mem_total_kib, s.mem_percent),
                (s.mem_percent !== null && s.mem_percent !== undefined && Number(s.mem_percent) >= 90)));
            out.push(row("Disco " + fmtMount(s.disk_mount), fmtUsedTotal(s.disk_used_kib, s.disk_total_kib, s.disk_percent),
                (s.disk_percent !== null && s.disk_percent !== undefined && Number(s.disk_percent) >= 90)));
            if (s.gpu_present) {
                var gpu = fmtTemp(s.gpu_temp_c) + " · " + fmtPct(s.gpu_use_percent) + " · fan " + fmtPct(s.gpu_fan_percent);
                out.push(row("GPU", gpu,
                    (s.gpu_temp_c !== null && s.gpu_temp_c !== undefined && Number(s.gpu_temp_c) >= 80)));
            }
            var iface = s.net_iface ? (" (" + s.net_iface + ")") : "";
            out.push(row("Red" + iface, "↓ " + fmtRate(s.net_rx_rate_bps) + " ↑ " + fmtRate(s.net_tx_rate_bps)));
            return out;
        }

        ColumnLayout {
            id: column
            anchors.fill: parent
            spacing: Kirigami.Units.smallSpacing

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.failed ? i18n("sysmetrics falló") : (root.hasRun ? "" : i18n("Esperando datos…"))
                visible: text.length > 0
                color: root.failed ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.disabledTextColor
                font.italic: true
                wrapMode: Text.WordWrap
            }

            PlasmaComponents3.Label {
                Layout.fillWidth: true
                visible: root.failed && root.errorText.length > 0
                text: root.errorText
                font: Kirigami.Theme.smallFont
                wrapMode: Text.WordWrap
                opacity: 0.8
            }

            Repeater {
                model: root.failed ? [] : fullRoot.rows
                delegate: RowLayout {
                    id: rowItem
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing * 2

                    PlasmaComponents3.Label {
                        text: rowItem.modelData.label
                        font: Kirigami.Theme.smallFont
                        opacity: 0.8
                        Layout.fillWidth: true
                    }
                    PlasmaComponents3.Label {
                        text: rowItem.modelData.value
                        color: rowItem.modelData.warn ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                        font.bold: rowItem.modelData.warn
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }
    }
}
