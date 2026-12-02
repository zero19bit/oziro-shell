import QtQuick
import QtQuick.Controls

ComboBox {
    id: control
    required property var prefs
    font.family: prefs.interfaceFont
    font.pixelSize: 12
    leftPadding: mirrored ? 27 : 8
    rightPadding: mirrored ? 8 : 27
    palette.button: prefs.cardColor
    palette.buttonText: prefs.foreground
    palette.text: prefs.foreground
    palette.base: prefs.popupColor
    palette.highlight: prefs.accent
    palette.highlightedText: prefs.selectedText
    contentItem: Text {
        text: control.displayText
        textFormat: Text.PlainText
        color: control.enabled ? control.prefs.foreground : control.prefs.muted
        font: control.font
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    indicator: Text {
        width: 14
        x: control.mirrored ? 7 : control.width - width - 7
        y: (control.height - height) / 2
        text: "▾"
        color: control.enabled ? control.prefs.foreground : control.prefs.muted
        horizontalAlignment: Text.AlignHCenter
    }
    background: Rectangle {
        implicitWidth: 105; implicitHeight: 28
        radius: control.prefs.componentStyle === "compact" ? 4 : 7
        color: control.down ? control.prefs.hoverColor : control.enabled ? control.prefs.cardColor : control.prefs.popupColor
        border.color: control.activeFocus ? control.prefs.accent : control.prefs.outline
    }
}
