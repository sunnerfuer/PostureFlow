import QtQuick
import "../theme" as Style

AppCard {
    id: root
    property color accent: {
        switch (appState.postureKey) {
        case "acceptable": return Style.Theme.good
        case "forward": return Style.Theme.forward
        case "left_lean": return Style.Theme.left
        case "right_lean": return Style.Theme.pink
        default: return Style.Theme.textMuted
        }
    }
    cardColor: Style.Theme.lilacSoft
    strokeColor: Style.Theme.border

    Column {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 9
        Text {
            text: "ТЕКУЩАЯ ПОЗА"
            color: "#64647A"
            font.family: Style.Theme.fontFamily; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.0
        }
        Row {
            spacing: 10
            Rectangle { width: 18; height: 18; radius: 9; color: root.accent; anchors.verticalCenter: parent.verticalCenter }
            Text {
                text: appState.postureLabel
                width: parent.parent.width - 28
                wrapMode: Text.WordWrap
                color: Style.Theme.textPrimary
                font.family: Style.Theme.fontFamily; font.pixelSize: 22; font.weight: Font.Bold
            }
        }
        Text {
            text: appState.postureMessage
            width: parent.width
            color: Style.Theme.textSecondary
            font.family: Style.Theme.fontFamily; font.pixelSize: 12
            wrapMode: Text.WordWrap
        }
    }
}
