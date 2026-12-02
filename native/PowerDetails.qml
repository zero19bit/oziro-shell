import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: details
    required property var prefs
    property var power: null
    readonly property var ppd: power && power.ppd
    readonly property var asus: power && power.asus
    readonly property var kernel: power && power.kernel
    spacing: 5

    function summarize(values, suffix) {
        if (!values) return qsTr("Unavailable");
        const parts = Object.keys(values).map(key => key + " · " + values[key] + suffix);
        return parts.length ? parts.join(", ") : qsTr("Unavailable");
    }

    Repeater {
        model: details.power && details.kernel ? [
            [qsTr("System profile (PPD API)"), details.ppd && details.ppd.profile
                 ? details.ppd.profile + (details.ppd.platformDriver ? " · " + details.ppd.platformDriver : "") : qsTr("Unavailable")],
            [qsTr("ASUS platform profile"), details.asus && details.asus.profile || qsTr("Unavailable")],
            [qsTr("ASUS policy on AC / battery"), details.asus
                 ? (details.asus.acProfile || "—") + " / " + (details.asus.batteryProfile || "—") : qsTr("Unavailable")],
            [qsTr("Kernel platform profile"), details.kernel.platformProfile || qsTr("Unavailable")],
            [qsTr("CPU energy preference"), details.summarize(details.kernel.cpuEpp, qsTr(" policies"))],
            [qsTr("Charge limit"), details.summarize(details.kernel.chargeLimits, "%")]
        ] : []
        Text {
            required property var modelData
            Layout.fillWidth: true
            text: modelData[0] + " · " + modelData[1]
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
            color: details.prefs.foreground
            font.pixelSize: 13
        }
    }
}
