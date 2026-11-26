
import QtQuick
import "../theme" as Style

Column {
    id: root

    property string selected: "camera"

    signal choose(string key)

    spacing: 4

    Repeater {
        model: [
            {
                key: "camera",
                icon: "camera_settings",
                label: "Камера"
            },
            {
                key: "notifications",
                icon: "notifications",
                label: "Уведомления"
            },
            {
                key: "detection",
                icon: "detection",
                label: "Распознавание"
            },
            {
                key: "appearance",
                icon: "appearance",
                label: "Оформление"
            },
            {
                key: "profile",
                icon: "profile",
                label: "Профиль"
            }
        ]

        delegate: Rectangle {
            id: navItem

            width: root.width
            height: 54
            radius: 13

            property bool isSelected:
                root.selected === modelData.key

            property bool isHovered:
                mouseArea.containsMouse

            color: isSelected
                   ? "#EEE8FC"
                   : "transparent"

            Rectangle {
                anchors.fill: parent
                radius: parent.radius

                color: "#F7F3FC"

                opacity: navItem.isHovered
                         && !navItem.isSelected
                         ? 1
                         : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.InOutQuad
                    }
                }
            }

            Row {
                anchors.fill: parent
                anchors.leftMargin: 16
                spacing: 14

                Image {
                    id: navIcon

                    width: 30
                    height: 30

                    anchors.verticalCenter: parent.verticalCenter

                    source: "../../assets/icons/"
                            + modelData.icon
                            + "_dark.png"

                    sourceSize: Qt.size(96, 96)

                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    asynchronous: false

                    opacity: 1.0
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter

                    text: modelData.label

                    color: "#282321"

                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 14

                    font.weight: navItem.isSelected
                                 ? Font.DemiBold
                                 : Font.Normal
                }
            }

            MouseArea {
                id: mouseArea

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                onClicked: {
                    root.choose(modelData.key)
                }
            }
        }
    }
}
