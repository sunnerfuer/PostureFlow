import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Item {
    id: root
    anchors.fill: parent

    readonly property bool authBusy: authService !== null
                                      && authService !== undefined
                                      ? authService.busy : false

    readonly property bool signedIn: !!(authService && authService.userId)
    property bool confirmRemoval: false
    Dialogs.FileDialog {
        id: picker
        property string owner: ""
        title: "Выберите фото профиля"
        nameFilters: ["Изображения (*.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP)"]
        onAccepted: if (root.signedIn && owner === authService.userId)
                        authService.uploadAvatar(selectedFile)
    }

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

        function onUserIdChanged() {
            root.confirmRemoval = false
            picker.close()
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
        anchors.margins: Style.Theme.pagePadding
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
                text: "Управляйте личными данными и настройками аккаунта"
                color: Style.Theme.textSecondary
                font.family: Style.Theme.fontFamily
                font.pixelSize: 14
            }
        }

        AppCard {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(330, profileContent.implicitHeight + 44)

            Column {
                id: profileContent
                anchors.fill: parent
                anchors.margins: 22
                spacing: 18

                GridLayout {
                    id: header
                    width: parent.width
                    columns: root.signedIn && width < 500 ? 1 : 2
                    columnSpacing: Style.Theme.gap
                    rowSpacing: 12

                    Row {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        height: 64
                        Layout.preferredHeight: 64
                        spacing: 14

                        AccountAvatar {
                            id: profileAvatar
                            anchors.verticalCenter: parent.verticalCenter
                            width: 64
                            height: 64
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(0, parent.width - profileAvatar.width - parent.spacing)
                            spacing: 3

                            Text {
                                width: parent.width
                                text: profileAvatar.displayName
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
                        visible: root.signedIn
                        Layout.preferredWidth: Math.min(header.width, Math.max(actionRow.implicitWidth, hint.implicitWidth))
                        Layout.alignment: (header.columns === 1 ? Qt.AlignLeft : Qt.AlignRight) | Qt.AlignVCenter
                        spacing: 5

                        Row {
                            id: actionRow
                            spacing: 14

                            AppButton {
                                visible: !root.confirmRemoval
                                width: implicitContentWidth + 28
                                height: 36
                                padding: 0
                                enabled: !root.authBusy
                                text: authService && authService.hasAvatar ? "Изменить фото" : "Загрузить фото"
                                onClicked: {
                                    picker.owner = authService.userId
                                    picker.open()
                                }
                            }
                            Button {
                                id: removePhoto
                                visible: !!(authService && authService.hasAvatar)
                                height: 36
                                enabled: !root.authBusy
                                padding: 2
                                background: Rectangle {
                                    color: "transparent"
                                    radius: Style.Theme.controlRadius
                                    border.width: removePhoto.visualFocus ? 1 : 0
                                    border.color: "#AF5547"
                                }
                                contentItem: Text {
                                    text: removePhoto.text
                                    color: removePhoto.enabled ? "#AF5547" : Style.Theme.textMuted
                                    font.family: Style.Theme.fontFamily
                                    font.pixelSize: Style.Theme.secondary
                                    font.underline: removePhoto.hovered || removePhoto.visualFocus
                                    verticalAlignment: Text.AlignVCenter
                                }
                                text: root.confirmRemoval ? "Да, удалить" : "Удалить"
                                onClicked: {
                                    if (root.confirmRemoval) {
                                        root.confirmRemoval = false
                                        authService.removeAvatar()
                                    } else {
                                        root.confirmRemoval = true
                                    }
                                }
                            }
                            AppButton {
                                visible: root.confirmRemoval
                                height: 36
                                width: implicitContentWidth + 24
                                padding: 0
                                text: "Отмена"
                                onClicked: root.confirmRemoval = false
                            }
                            BusyIndicator {
                                width: 32
                                height: 32
                                visible: running
                                running: !!(authService && authService.avatarBusy)
                            }
                        }
                        Text {
                            id: hint
                            text: root.confirmRemoval ? "Удалить фотографию профиля?"
                                  : "PNG, JPG, JPEG или WEBP · до 5 МБ"
                            color: Style.Theme.textSecondary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: Style.Theme.micro
                        }
                        Text {
                            width: parent.width
                            text: authService ? authService.avatarMessage : ""
                            visible: text.length > 0
                            wrapMode: Text.WordWrap
                            color: "#AF5547"
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: Style.Theme.secondary
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Style.Theme.border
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
                            model: ["Понедельник", "Вторник", "Среда", "Четверг",
                                    "Пятница", "Суббота", "Воскресенье"]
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
