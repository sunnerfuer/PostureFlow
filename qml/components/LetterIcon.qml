import QtQuick
import "../theme" as Style

Text {
    anchors.centerIn: parent
    color: Style.Theme.textPrimary
    font.family: Style.Theme.fontFamily
    font.weight: Font.DemiBold
    font.pixelSize: Math.round(Math.min(parent.width, parent.height) * 0.36)
}
