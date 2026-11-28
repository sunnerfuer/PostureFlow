
import QtQuick
import QtQuick.Controls
import "../theme" as Style

Item {
    id: root
    anchors.fill: parent

    readonly property bool recoveryBusy:
    recoveryService !== null
    && recoveryService !== undefined
    ? recoveryService.busy
    : false

    signal backToLogin()

    property string stage: "email"
    property string message: ""
    property bool hasError: false

    Connections {
        target: recoveryService

        function onMailSent() {
            root.stage = "change"
            root.hasError = false
            root.message = ""
        }

        function onPasswordChanged() {
            root.stage = "done"
            root.hasError = false
            root.message = ""

            linkField.text = ""
            passwordField.text = ""
            repeatField.text = ""
        }

        function onErrorOccurred(text) {
            root.hasError = true
            root.message = text
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Style.Theme.canvas
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        clip: true
        contentWidth: width
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        contentHeight: Math.max(
            height,
            content.y + content.height + 32
        )

        Column {
            id: content

            width: Math.min(460, parent.width - 48)
            x: (parent.width - width) / 2
            y: Math.max(28, (scroller.height - height) / 2)

            spacing: 18

            Text {
                text: "PostureFlow"
                color: "#282321"
                font.family: "Segoe UI"
                font.pixelSize: 26
                font.weight: Font.Medium
            }

            Rectangle {
                width: parent.width
                height: fields.implicitHeight + 54
                radius: 24
                color: "#FFFFFF"
                border.width: 1
                border.color: "#ECE7E0"

                Column {
                    id: fields

                    x: 27
                    y: 27
                    width: parent.width - 54
                    spacing: 15

                    Text {
                        width: parent.width

                        text: root.stage === "email"
                              ? "Забыли пароль?"
                              : root.stage === "change"
                                ? "Новый пароль"
                                : "Пароль изменён!"

                        color: "#282321"
                        font.family: "Segoe UI"
                        font.pixelSize: 27
                        font.weight: Font.DemiBold

                        horizontalAlignment: Text.AlignHCenter
                    }

                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter

                        text: root.stage === "email"
                              ? "Укажите почту, привязанную к аккаунту"
                              : root.stage === "change"
                                ? "Скопируйте адрес ссылки из письма и задайте новый пароль"
                                : "Теперь можно войти с новым паролем"

                        color: "#857C72"
                        font.family: "Segoe UI"
                        font.pixelSize: 13
                    }

                    Column {
                        width: parent.width
                        spacing: 7
                        visible: root.stage === "email"

                        Text {
                            text: "Электронная почта"
                            color: "#282321"
                            font.pixelSize: 13
                        }

                        TextField {
                            id: emailField
                            width: parent.width
                            height: 48

                            placeholderText: "example@mail.com"
                            color: "#282321"
                            font.pixelSize: 14
                            selectByMouse: true

                            leftPadding: 14
                            rightPadding: 14
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter

                            background: Rectangle {
                                color: "#FFFFFF"
                                radius: 12
                                border.width: 1
                                border.color: emailField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 12
                        visible: root.stage === "change"

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "В письме нажмите правой кнопкой на «Reset password» и выберите «Копировать адрес ссылки». Не открывайте ссылку в браузере"

                            color: "#857C72"
                            font.pixelSize: 12
                        }

                        Text {
                            text: "Ссылка из письма"
                            color: "#282321"
                            font.pixelSize: 13
                        }

                        TextField {
                            id: linkField
                            width: parent.width
                            height: 48

                            placeholderText: "Вставьте скопированную ссылку"
                            color: "#282321"
                            font.pixelSize: 13
                            selectByMouse: true

                            leftPadding: 14
                            rightPadding: 14
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter

                            background: Rectangle {
                                color: "#FFFFFF"
                                radius: 12
                                border.width: 1
                                border.color: linkField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }
                        }

                        Text {
                            text: "Новый пароль"
                            color: "#282321"
                            font.pixelSize: 13
                        }

                        TextField {
                            id: passwordField
                            width: parent.width
                            height: 48

                            placeholderText: "Не менее 8 символов"
                            echoMode: TextInput.Password
                            color: "#282321"
                            font.pixelSize: 14

                            leftPadding: 14
                            rightPadding: 14
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter

                            background: Rectangle {
                                color: "#FFFFFF"
                                radius: 12
                                border.width: 1
                                border.color: passwordField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }
                        }

                        Text {
                            text: "Повторите пароль"
                            color: "#282321"
                            font.pixelSize: 13
                        }

                        TextField {
                            id: repeatField
                            width: parent.width
                            height: 48

                            placeholderText: "Введите пароль ещё раз"
                            echoMode: TextInput.Password
                            color: "#282321"
                            font.pixelSize: 14

                            leftPadding: 14
                            rightPadding: 14
                            topPadding: 0
                            bottomPadding: 0
                            verticalAlignment: TextInput.AlignVCenter

                            background: Rectangle {
                                color: "#FFFFFF"
                                radius: 12
                                border.width: 1
                                border.color: repeatField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }
                        }
                    }

                    Text {
                        visible: root.message.length > 0
                        width: parent.width
                        wrapMode: Text.WordWrap

                        text: root.message
                        color: root.hasError ? "#AF5547" : "#647A59"
                        font.pixelSize: 12
                    }

                    Rectangle {
                        id: actionButton

                        width: parent.width
                        height: 49
                        radius: 12

                        color: actionMouse.pressed
                               ? "#47413E"
                               : actionMouse.containsMouse
                                 ? "#3B3532"
                                 : "#282321"

                        Text {
                            anchors.centerIn: parent

                            text: root.recoveryBusy
                                  ? "Подождите..."
                                  : root.stage === "email"
                                    ? "Отправить письмо"
                                    : root.stage === "change"
                                      ? "Изменить пароль"
                                      : "Вернуться ко входу"

                            color: "#FFFFFF"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: actionMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.recoveryBusy

                            onClicked: {
                                root.message = ""
                                root.hasError = false

                                if (root.stage === "done") {
                                    root.backToLogin()
                                    return
                                }

                                if (root.stage === "email") {
                                    var email = emailField.text.trim()

                                    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
                                        root.hasError = true
                                        root.message = "Введите корректную почту"
                                        return
                                    }

                                    recoveryService.requestReset(email)
                                    return
                                }

                                if (!linkField.text.trim()) {
                                    root.hasError = true
                                    root.message = "Вставьте ссылку из письма"
                                    return
                                }

                                if (passwordField.text.length < 8) {
                                    root.hasError = true
                                    root.message = "Пароль должен содержать минимум 8 символов"
                                    return
                                }

                                if (passwordField.text !== repeatField.text) {
                                    root.hasError = true
                                    root.message = "Пароли не совпадают"
                                    return
                                }

                                recoveryService.changePassword(
                                    linkField.text.trim(),
                                    passwordField.text
                                )
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.stage === "change"

                        text: "Запросить новое письмо"
                        color: "#A87847"
                        font.pixelSize: 13

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.recoveryBusy
                            cursorShape: Qt.PointingHandCursor

                            onClicked: {
                                root.stage = "email"
                                root.message = ""
                                linkField.text = ""
                                passwordField.text = ""
                                repeatField.text = ""
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.stage !== "done"

                        text: "Вернуться ко входу"
                        color: "#A87847"
                        font.pixelSize: 13

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.recoveryBusy
                            cursorShape: Qt.PointingHandCursor

                            onClicked: root.backToLogin()
                        }
                    }
                }
            }
        }
    }
}
