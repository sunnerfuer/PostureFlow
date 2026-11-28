import QtQuick
import "../theme" as Style

Item {
    id: root
    property string title: "Главная"
    property string subtitle: ""
    implicitHeight: 70

    Column {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        Text { text: root.title; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:Style.Theme.pageTitle; font.weight:Font.Bold }
        Text { text:root.subtitle; visible:subtitle.length>0; color:"#657095"; font.family:Style.Theme.fontFamily; font.pixelSize:14 }
    }
    HeaderActions {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
    }
}
