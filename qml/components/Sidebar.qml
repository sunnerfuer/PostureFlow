import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../theme" as Style

Rectangle {
    id: root
    signal navigate(string page)
    width: Style.Theme.sidebarWidth
    color: Style.Theme.sidebar

    function pageActive(key) {
        if (key === "history" && appState.currentPage === "historyDetail") return true
        return appState.currentPage === key
    }

    Column {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        Row {
            width: parent.width
            height: 62
            spacing: 10
            Image {
                source: "../../assets/main_icon_cat.svg"
                width: 48; height: 48
                sourceSize: Qt.size(144, 144)
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "PostureFlow"
                color: "white"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 20
                font.weight: Font.Bold
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        Repeater {
            model: [
                {key:"dashboard", icon:"home", label:"Главная"},
                {key:"live", icon:"camera", label:"Мониторинг"},
                {key:"statistics", icon:"statistics", label:"Статистика"},
                {key:"history", icon:"history", label:"История"},
                {key:"settings", icon:"settings", label:"Настройки"}
            ]
            delegate: Rectangle {
                width: parent.width
                height: 48
                radius: 15
                color: root.pageActive(modelData.key) ? Style.Theme.lime : (mouse.containsMouse ? "#24242E" : "transparent")
                Behavior on color { ColorAnimation { duration: 100 } }
                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    spacing: 14
                    Item {
                        width: 36
                        height: 36
                        anchors.verticalCenter: parent.verticalCenter

                        Image {
                            width: modelData.icon === "history" ? 32 : 36
                            height: modelData.icon === "history" ? 32 : 36

                            anchors.centerIn: parent

                            source: root.pageActive(modelData.key)
                                    ? "../../assets/icons/" + modelData.icon + "_dark.png"
                                    : "../../assets/icons/" + modelData.icon + "_white.png"

                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                        }
                    }
                    Text {
                        text: modelData.label
                        color: root.pageActive(modelData.key) ? Style.Theme.textPrimary : "#D9D8DF"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 14
                        font.weight: root.pageActive(modelData.key) ? Font.DemiBold : Font.Normal
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.navigate(modelData.key)
                }
            }
        }

        Item { width: 1; height: Math.max(0, root.height - 36 - 62 - 5*48 - 82 - 1 - 54 - 9*10) }

        Button {
            id: cameraStatus
            width: parent.width
            height: 82
            padding: 12
            readonly property string stateKey: appState.monitoringState
            readonly property color statusColor: stateKey === "active" ? Style.Theme.lime
                : stateKey === "paused" ? Style.Theme.peach : Style.Theme.lilac
            Accessible.name: "Открыть мониторинг"
            background: Rectangle {
                radius: 16
                color: cameraStatus.hovered ? "#32323E" : Style.Theme.sidebarSoft
                border.color: cameraStatus.activeFocus ? Style.Theme.lilac : "#18FFFFFF"
            }
            contentItem: RowLayout {
                spacing: 9
                Rectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    Layout.alignment: Qt.AlignVCenter
                    radius: 12
                    color: "#393945"
                    Image {
                        anchors.centerIn: parent
                        width: 36; height: 36
                        source: "../../assets/icons/camera_white.png"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Text {
                        Layout.fillWidth: true
                        text: "Мониторинг"
                        color: "white"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        Rectangle {
                            Layout.preferredWidth: 7
                            Layout.preferredHeight: 7
                            radius: 4
                            color: cameraStatus.statusColor
                        }
                        Text {
                            Layout.fillWidth: true
                            text: cameraStatus.stateKey === "active" ? "Сеанс активен"
                                : cameraStatus.stateKey === "paused" ? "На паузе" : "Сеанс не начат"
                            color: "#C5C4CD"
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                        }
                    }
                }
                Text {
                    text: "›"
                    color: "#B9B8C1"
                    font.pixelSize: 20
                    Layout.alignment: Qt.AlignVCenter
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            onClicked: root.navigate("live")
        }

        Rectangle { width: parent.width; height: 1; color: "#18FFFFFF" }

        Button {
            id: profileButton
            width: parent.width
            height: 54
            padding: 5
            Accessible.name: "Открыть профиль"
            background: Rectangle {
                radius: 12
                color: profileButton.hovered || (appState.currentPage === "settings" && appState.settingsCategory === "profile")
                    ? Style.Theme.sidebarSoft : "transparent"
                border.color: profileButton.activeFocus ? Style.Theme.lilac : "transparent"
            }
            contentItem: RowLayout {
                spacing: 10
                AccountAvatar {
                    id: sidebarAvatar
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    Layout.alignment: Qt.AlignVCenter
                }
                Text {
                    Layout.fillWidth: true
                    text: sidebarAvatar.displayName
                    elide: Text.ElideRight
                    color: "white"
                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 14
                    Layout.alignment: Qt.AlignVCenter
                }
                Text {
                    text: "›"
                    color: "#DDDBE4"
                    font.pixelSize: 22
                    Layout.alignment: Qt.AlignVCenter
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            onClicked: {
                appState.setSettingsCategory("profile")
                root.navigate("settings")
            }
        }
    }
}
