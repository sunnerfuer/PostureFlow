
import QtQuick
import QtQuick.Controls
import "../theme" as Style

Item {
    id: root
    anchors.fill: parent

    readonly property bool authBusy:
        authService !== null && authService !== undefined
        ? authService.busy
        : false

    signal continueAsGuest()
    signal authenticated()
    signal passwordRecoveryRequested()

    property bool isRegister: false
    property bool showPassword: false
    property string errorText: ""
    property string noticeText: ""

    Connections {
        target: authService

        function onSignedIn() {
            root.errorText = ""
            root.noticeText = ""

            passwordField.text = ""
            confirmationField.text = ""

            root.authenticated()
        }

        function onConfirmationRequired() {
            root.errorText = ""
            root.noticeText =
                "Регистрация выполнена. Проверьте почту " +
                "и подтвердите адрес по ссылке из письма. " +
                "После этого вернитесь к форме входа."

            passwordField.text = ""
            confirmationField.text = ""
        }

        function onErrorOccurred(message) {
            root.noticeText = ""
            root.errorText = message
        }
    }


    function switchMode() {
        isRegister = !isRegister
        showPassword = false
        errorText = ""
        noticeText = ""
        passwordField.text = ""
        confirmationField.text = ""
    }

    function submitForm() {
        errorText = ""
        noticeText = ""

        if (isRegister && nameField.text.trim().length < 2) {
            errorText = "Укажите имя — хотя бы два символа."
            return
        }

        var email = emailField.text.trim()

        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
            errorText = "Введите корректный адрес электронной почты."
            return
        }

        if (passwordField.text.length < 8) {
            errorText = "Пароль должен содержать не менее 8 символов."
            return
        }

        if (isRegister && passwordField.text !== confirmationField.text) {
            errorText = "Пароли не совпадают."
            return
        }

        if (isRegister) {
            authService.signUp(
                nameField.text.trim(),
                email,
                passwordField.text
            )
        } else {
            authService.signIn(
                email,
                passwordField.text
            )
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
        contentHeight: Math.max(
            height,
            formColumn.y + formColumn.height + 32
        )

        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }

        Column {
            id: formColumn

            width: Math.min(460, scroller.width - 48)
            x: (scroller.width - width) / 2
            y: Math.max(28, (scroller.height - height) / 2)

            spacing: 17

            Row {
                width: parent.width
                height: 52
                spacing: 12

                Rectangle {
                    width: 48
                    height: 48
                    radius: 15
                    color: "#E1D5C3"

                    anchors.verticalCenter: parent.verticalCenter

                    Canvas {
                        anchors.fill: parent
                        antialiasing: true

                        onPaint: {
                            var ctx = getContext("2d")

                            ctx.clearRect(0, 0, width, height)

                            ctx.fillStyle = "#171514"
                            ctx.beginPath()

                            ctx.moveTo(10, 28)
                            ctx.lineTo(11, 14)
                            ctx.lineTo(18, 20)
                            ctx.quadraticCurveTo(24, 17, 30, 20)
                            ctx.lineTo(37, 14)
                            ctx.lineTo(38, 28)

                            ctx.bezierCurveTo(
                                40, 39, 32, 42, 24, 42
                            )

                            ctx.bezierCurveTo(
                                16, 42, 8, 39, 10, 28
                            )

                            ctx.closePath()
                            ctx.fill()

                            ctx.strokeStyle = "#DCA44D"
                            ctx.lineWidth = 2.3

                            ctx.beginPath()
                            ctx.arc(18, 30, 4.2, 0, Math.PI * 2)
                            ctx.stroke()

                            ctx.beginPath()
                            ctx.arc(30, 30, 4.2, 0, Math.PI * 2)
                            ctx.stroke()
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter

                    text: "PostureFlow"
                    color: "#282321"

                    font.family: "Segoe UI"
                    font.pixelSize: 24
                    font.weight: Font.Medium
                    font.letterSpacing: 0.3
                }
            }

            Rectangle {
                id: card

                width: parent.width
                height: cardContent.implicitHeight + 52

                radius: 24
                color: "#FFFFFF"

                border.width: 1
                border.color: "#ECE7E0"

                Column {
                    id: cardContent

                    x: 27
                    y: 26
                    width: parent.width - 54

                    spacing: 13

                    Text {
                        width: parent.width

                        text: root.isRegister
                              ? "Создать аккаунт"
                              : "С возвращением!"

                        horizontalAlignment: Text.AlignHCenter

                        color: "#282321"

                        font.family: "Segoe UI"
                        font.pixelSize: 28
                        font.weight: Font.DemiBold
                    }

                    Text {
                        width: parent.width

                        text: root.isRegister
                              ? "Зарегистрируйтесь, чтобы сохранить свой прогресс"
                              : "Войдите, чтобы продолжить заботу об осанке"

                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap

                        color: "#857C72"

                        font.family: "Segoe UI"
                        font.pixelSize: 13
                    }

                    Item {
                        width: parent.width
                        height: 4
                    }

                    Column {
                        id: nameGroup

                        width: parent.width
                        spacing: 7
                        visible: root.isRegister

                        Text {
                            text: "Имя"
                            color: "#282321"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        TextField {
                            id: nameField

                            width: parent.width
                            height: 48

                            placeholderText: "Как к вам обращаться?"

                            font.family: "Segoe UI"
                            font.pixelSize: 14
                            color: "#282321"

                            verticalAlignment: TextInput.AlignVCenter
                            topPadding: 0
                            bottomPadding: 0

                            leftPadding: 14
                            rightPadding: 14
                            selectByMouse: true

                            background: Rectangle {
                                radius: 12
                                color: "#FFFFFF"

                                border.width: 1
                                border.color: nameField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }

                            onAccepted: root.submitForm()
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 7

                        Text {
                            text: "Электронная почта"
                            color: "#282321"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        TextField {
                            id: emailField

                            width: parent.width
                            height: 48

                            placeholderText: "example@mail.com"

                            inputMethodHints: Qt.ImhEmailCharactersOnly
                                              | Qt.ImhNoAutoUppercase

                            font.family: "Segoe UI"
                            font.pixelSize: 14
                            color: "#282321"

                            verticalAlignment: TextInput.AlignVCenter
                            topPadding: 0
                            bottomPadding: 0

                            leftPadding: 14
                            rightPadding: 14
                            selectByMouse: true

                            background: Rectangle {
                                radius: 12
                                color: "#FFFFFF"

                                border.width: 1
                                border.color: emailField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }

                            onAccepted: root.submitForm()
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 7

                        Text {
                            text: "Пароль"
                            color: "#282321"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        Item {
                            width: parent.width
                            height: 48

                            TextField {
                                id: passwordField

                                anchors.fill: parent

                                placeholderText: "Не менее 8 символов"

                                echoMode: root.showPassword
                                          ? TextInput.Normal
                                          : TextInput.Password

                                font.family: "Segoe UI"
                                font.pixelSize: 14
                                color: "#282321"

                                verticalAlignment: TextInput.AlignVCenter
                                topPadding: 0
                                bottomPadding: 0

                                leftPadding: 14
                                rightPadding: 92
                                selectByMouse: true

                                background: Rectangle {
                                    radius: 12
                                    color: "#FFFFFF"

                                    border.width: 1
                                    border.color: passwordField.activeFocus
                                                  ? "#DCA44D"
                                                  : "#E8E5DE"
                                }

                                onAccepted: root.submitForm()
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter

                                text: root.showPassword
                                      ? "Скрыть"
                                      : "Показать"

                                color: "#A87847"

                                font.family: "Segoe UI"
                                font.pixelSize: 12

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor

                                    onClicked: {
                                        root.showPassword = !root.showPassword
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        width: parent.width
                        spacing: 7
                        visible: root.isRegister

                        Text {
                            text: "Повторите пароль"
                            color: "#282321"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                            font.weight: Font.Medium
                        }

                        TextField {
                            id: confirmationField

                            width: parent.width
                            height: 48

                            placeholderText: "Введите пароль ещё раз"
                            echoMode: TextInput.Password

                            font.family: "Segoe UI"
                            font.pixelSize: 14
                            color: "#282321"

                            verticalAlignment: TextInput.AlignVCenter
                            topPadding: 0
                            bottomPadding: 0

                            leftPadding: 14
                            rightPadding: 14
                            selectByMouse: true

                            background: Rectangle {
                                radius: 12
                                color: "#FFFFFF"

                                border.width: 1
                                border.color: confirmationField.activeFocus
                                              ? "#DCA44D"
                                              : "#E8E5DE"
                            }

                            onAccepted: root.submitForm()
                        }
                    }

                    Text {
                        width: parent.width

                        visible: root.errorText.length > 0
                                 || root.noticeText.length > 0

                        text: root.errorText.length > 0
                              ? root.errorText
                              : root.noticeText

                        wrapMode: Text.WordWrap

                        color: root.errorText.length > 0
                               ? "#AF5547"
                               : "#647A59"

                        font.family: "Segoe UI"
                        font.pixelSize: 12
                    }

                    Text {
                        visible: !root.isRegister
                        anchors.right: parent.right

                        text: "Забыли пароль?"
                        color: "#A87847"
                        font.family: "Segoe UI"
                        font.pixelSize: 13

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor

                            onClicked: root.passwordRecoveryRequested()
                        }
                    }

                    Rectangle {
                        id: submitButton

                        width: parent.width
                        height: 49
                        radius: 12
                        activeFocusOnTab: true

                        color: root.authBusy
                            ? "#282321"
                            : (
                                submitMouse.pressed
                                ? "#47413E"
                                : (
                                    submitMouse.containsMouse
                                    ? "#3B3532"
                                    : "#282321"
                                )
                            )

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }

                        Text {
                            anchors.centerIn: parent

                            text: root.authBusy
                                ? "Подождите..."
                                : (
                                    root.isRegister
                                    ? "Зарегистрироваться"
                                    : "Войти"
                                )

                            color: "#FFFFFF"

                            font.family: "Segoe UI"
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: submitMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.authBusy

                            onClicked: root.submitForm()
                        }

                        Keys.onPressed: function(event) {
                            if (
                                !root.authBusy &&
                                (
                                    event.key === Qt.Key_Return ||
                                    event.key === Qt.Key_Enter ||
                                    event.key === Qt.Key_Space
                                )
                            ) {
                                root.submitForm()
                                event.accepted = true
                            }
                        }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 6

                        Text {
                            text: root.isRegister
                                  ? "Уже есть аккаунт?"
                                  : "Нет аккаунта?"

                            color: "#857C72"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                        }

                        Text {
                            text: root.isRegister
                                  ? "Войти"
                                  : "Зарегистрироваться"

                            color: "#A87847"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                onClicked: root.switchMode()
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: "#F0ECE7"
                    }

                    Button {
                        id: guestButton

                        width: parent.width
                        height: 44

                        text: "Продолжить без входа (демо)"

                        onClicked: root.continueAsGuest()

                        background: Rectangle {
                            radius: 12

                            color: guestButton.hovered
                                   ? "#F6F0E8"
                                   : "#FAF8F4"

                            border.width: 1
                            border.color: "#E8DED3"
                        }

                        contentItem: Text {
                            text: guestButton.text
                            color: "#78604C"

                            font.family: "Segoe UI"
                            font.pixelSize: 13
                            font.weight: Font.Medium

                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            Text {
                width: parent.width

                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap

                text: "Безопасный вход через Supabase"

                color: "#857C72"

                font.family: "Segoe UI"
                font.pixelSize: 12
            }
        }
    }
}
