import QtQuick
import QtQuick.Controls

TextField {
    id: field
    required property var prefs
    font.family: prefs.interfaceFont
    font.pixelSize: 12
    leftPadding: 8
    rightPadding: 8
    color: enabled ? prefs.foreground : prefs.muted
    placeholderTextColor: prefs.muted
    selectionColor: prefs.accent
    selectedTextColor: prefs.selectedText
    selectByMouse: true
    background: Rectangle {
        implicitWidth: 105; implicitHeight: 28
        radius: field.prefs.componentStyle === "compact" ? 4 : 7
        color: field.enabled ? field.prefs.cardColor : field.prefs.popupColor
        border.color: field.activeFocus ? field.prefs.accent : field.prefs.outline
    }
}
