import QtQuick

Palette {
    required property var prefs
    window: prefs.popupColor
    windowText: prefs.foreground
    base: prefs.cardColor
    alternateBase: prefs.popupColor
    text: prefs.foreground
    placeholderText: prefs.muted
    button: prefs.cardColor
    buttonText: prefs.foreground
    highlight: prefs.accent
    highlightedText: prefs.selectedText
    accent: prefs.accent
    link: prefs.accent
    mid: prefs.outline
    disabled.base: prefs.cardColor
    disabled.button: prefs.cardColor
    disabled.text: prefs.muted
    disabled.buttonText: prefs.muted
}
