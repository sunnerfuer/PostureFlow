import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Item {
    id: root
    anchors.fill: parent

    readonly property bool authBusy: authService !== null
                                      && authService !== undefined
                                      ? authService.busy : false

    Component.onCompleted: {
        if (authService !== null && authService !== undefined)
            nameField.text = authService.userName
    }

    Connections {
        target: authService

        function onProfileChanged() {
            nameField.text = authService.userName
            profileMessage.text = ""
        }

        function onProfileSaved() {
            profileMessage.color = "#647A59"
            profileMessage.text = "Имя успешно сохранено"
        }

        function onProfileErrorOccurred(message) {
            profileMessage.color = "#AF5547"
            profileMessage.text = message
        }

        function onErrorOccurred(message) {
            logoutError.text = message
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 30
        spacing: 18

        Column {
            spacing: 4

            Text {
                text: "Профиль"
                color: Style.Theme.textPrimary
                font.family: Style.Theme.fontFamily
                font.pixelSize: 30
                font.weight: Font.Bold
            }

            Text {
                text: "Настройте основные параметры ежедневного мониторинга"
                color: Style.Theme.textSecondary
                font.family: Style.Theme.fontFamily
                font.pixelSize: 14
            }
        }

        AppCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 330

            Column {
                anchors.fill: parent
                anchors.margins: 22
                spacing: 18

                Row {
                    width: parent.width
                    height: 72
                    spacing: 14

                    Rectangle {
                        width: 64
                        height: 64
                        radius: 32
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: "../../assets/avatar.png"
                            fillMode: Image.PreserveAspectCrop
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 78
                        spacing: 3

                        Text {
                            width: parent.width
                            text: authService !== null && authService !== undefined
                                  && authService.userName.length > 0
                                  ? authService.userName : "Пользователь"
                            elide: Text.ElideRight
                            color: Style.Theme.textPrimary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }

                        Text {
                            width: parent.width
                            text: authService !== null && authService !== undefined
                                  && authService.userEmail.length > 0
                                  ? authService.userEmail : "Почта не указана"
                            elide: Text.ElideRight
                            color: Style.Theme.textSecondary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 7

                    Text {
                        text: "Имя"
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Row {
                        width: parent.width
                        height: 46
                        spacing: 12

                        TextField {
                            id: nameField
                            width: parent.width - saveButton.width - parent.spacing
                            height: 46
                            placeholderText: "Введите имя"
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 13
                            color: Style.Theme.textPrimary
                            leftPadding: 14
                            rightPadding: 14
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter
                            selectByMouse: true

                            background: Rectangle {
                                radius: Style.Theme.controlRadius
                                color: "white"
                                border.width: 1
                                border.color: nameField.activeFocus
                                              ? "#DCA44D" : Style.Theme.border
                            }

                            onTextEdited: profileMessage.text = ""
                            onAccepted: {
                                if (!root.authBusy)
                                    authService.updateProfileName(nameField.text)
                            }
                        }

                        Rectangle {
                            id: saveButton
                            width: 124
                            height: 46
                            radius: 12
                            activeFocusOnTab: true

                            color: saveMouse.pressed
                                   ? "#47413E"
                                   : saveMouse.containsMouse && !root.authBusy
                                     ? "#3B3532" : "#282321"

                            Text {
                                anchors.centerIn: parent
                                text: root.authBusy ? "Подождите..." : "Сохранить"
                                color: "#FFFFFF"
                                font.family: Style.Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                            }

                            MouseArea {
                                id: saveMouse
                                anchors.fill: parent
                                enabled: !root.authBusy
                                hoverEnabled: true
                                cursorShape: enabled ? Qt.PointingHandCursor
                                                     : Qt.ArrowCursor
                                onClicked: authService.updateProfileName(nameField.text)
                            }

                            Keys.onPressed: function(event) {
                                if (!root.authBusy &&
                                    (event.key === Qt.Key_Return ||
                                     event.key === Qt.Key_Enter ||
                                     event.key === Qt.Key_Space)) {
                                    authService.updateProfileName(nameField.text)
                                    event.accepted = true
                                }
                            }
                        }
                    }

                    Text {
                        id: profileMessage
                        width: parent.width
                        visible: text.length > 0
                        text: ""
                        color: "#647A59"
                        wrapMode: Text.WordWrap
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                Row {
                    width: parent.width
                    spacing: 18

                    Column {
                        width: (parent.width - 18) / 2
                        spacing: 7

                        Text {
                            text: "Цель мониторинга по умолчанию"
                            color: Style.Theme.textPrimary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        AppSelect {
                            width: parent.width
                            model: ["1 час в день", "2 часа в день", "3 часа в день"]
                            currentIndex: 1
                        }
                    }

                    Column {
                        width: (parent.width - 18) / 2
                        spacing: 7

                        Text {
                            text: "Начало недели"
                            color: Style.Theme.textPrimary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        AppSelect {
                            width: parent.width
                            model: ["Понедельник", "Воскресенье"]
                            currentIndex: 0
                        }
                    }
                }
            }
        }

        AppCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 90
            cardColor: Style.Theme.goodSoft
            strokeColor: "#DDEDC2"

            Text {
                anchors.fill: parent
                anchors.margins: 18
                text: "Цель мониторинга используется только для отображения прогресса и не является медицинской рекомендацией"
                wrapMode: Text.WordWrap
                color: Style.Theme.textSecondary
                font.family: Style.Theme.fontFamily
                font.pixelSize: 12
                verticalAlignment: Text.AlignVCenter
            }
        }

        Rectangle {
            id: logoutButton
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            radius: 12

            color: root.authBusy
                   ? "#282321"
                   : logoutMouse.pressed
                     ? "#47413E"
                     : logoutMouse.containsMouse
                       ? "#3B3532" : "#282321"

            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            Text {
                anchors.centerIn: parent
                text: root.authBusy ? "Подождите..." : "Выйти из аккаунта"
                color: "#FFFFFF"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }

            MouseArea {
                id: logoutMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: !root.authBusy

                onClicked: {
                    logoutError.text = ""
                    authService.signOut()
                }
            }
        }

        Text {
            id: logoutError
            Layout.fillWidth: true
            visible: text.length > 0
            text: ""
            color: "#AF5547"
            wrapMode: Text.WordWrap
            font.family: Style.Theme.fontFamily
            font.pixelSize: 12
        }

        Item { Layout.fillHeight: true }
    }
}
