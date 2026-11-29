import QtQuick
import "../theme" as Style

Item {
    id: root
    property bool checked: true
    opacity: enabled ? 1 : 0.55
    signal toggled(bool checked)
    implicitWidth: 48
    implicitHeight: 28

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? Style.Theme.lime : "#DDDCE1"
        border.width: pointer.containsMouse || pointer.pressed ? 1 : 0
        border.color: pointer.pressed ? Style.Theme.textSecondary : Style.Theme.textMuted
        Behavior on color { ColorAnimation { duration: 140 } }
    }
    Rectangle {
        width: 22; height: 22; radius: 11
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        color: "white"
        border.color: "#10000000"
        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            root.checked = !root.checked
            root.toggled(root.checked)
        }
    }
}
