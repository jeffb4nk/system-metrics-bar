import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    id: page

    property alias cfg_command: commandField.text
    property alias cfg_interval: intervalSpinBox.value
    property alias cfg_cpu_temp_c_th: thresholdSpinBox.value

    QQC2.TextField {
        id: commandField
        Kirigami.FormData.label: i18n("Command:")
        Layout.fillWidth: true
        placeholderText: i18n("sysmetrics snapshot")
    }

    QQC2.SpinBox {
        id: intervalSpinBox
        Kirigami.FormData.label: i18n("Refresh interval (s):")
        from: 1
        to: 3600
        stepSize: 1
        value: 1
    }

    QQC2.SpinBox {
        id: thresholdSpinBox
        Kirigami.FormData.label: i18n("CPU temp alert (°C):")
        from: 0
        to: 150
        stepSize: 1
        value: 80
    }

    Kirigami.Label {
        text: i18n("The panel shows the CPU temperature from `sysmetrics snapshot`; click for the full breakdown.")
        font: Kirigami.Theme.smallFont
        opacity: 0.7
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
}
