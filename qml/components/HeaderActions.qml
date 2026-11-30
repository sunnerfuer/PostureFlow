import QtQuick
import QtQuick.Controls
import "../theme" as Style

Row {
    id: root
    spacing: 16
    width: 96
    height: 42
    readonly property bool signedIn: !!(authService && authService.userId)
    readonly property bool authBusy: !!(authService && authService.busy)
    property bool logoutPending: false

    function openSettings(category) {
        accountPopup.close()
        notificationsPopup.close()
        appState.setSettingsCategory(category)
        appState.navigate("settings")
    }

    function closeMenus() {
        if (accountPopup) accountPopup.close()
        if (notificationsPopup) notificationsPopup.close()
        if (!logoutPending && logoutPopup) logoutPopup.close()
    }

    Connections {
        target: appState
        function onCurrentPageChanged() { root.closeMenus() }
    }
    Connections {
        target: authService
        function onSignedOut(message) {
            root.logoutPending = false
            root.closeMenus()
        }
        function onErrorOccurred(message) {
            if (root.logoutPending) {
                root.logoutPending = false
                logoutPopup.errorText = message
            }
        }
        function onBusyChanged() {
            if (!root.authBusy && root.logoutPending)
                root.logoutPending = false
        }
    }
    onVisibleChanged: if (!visible) closeMenus()

    component MenuOption: Button {
        id: option
        property color labelColor: Style.Theme.textPrimary
        width: parent.width
        height: 40
        leftPadding: 12
        rightPadding: 12
        topPadding: 0
        bottomPadding: 0
        background: Rectangle {
            radius: 9
            color: option.hovered || option.activeFocus ? Style.Theme.lilacSoft : "transparent"
        }
        contentItem: Text {
            text: option.text
            color: option.enabled ? option.labelColor : Style.Theme.textMuted
            font.family: Style.Theme.fontFamily
            font.pixelSize: 13
            verticalAlignment: Text.AlignVCenter
        }
        HoverHandler { cursorShape: option.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }

    Button {
        id: bellButton
        width: 38; height: 38
        anchors.verticalCenter: parent.verticalCenter
        padding: 0
        Accessible.name: "Уведомления"
        background: Rectangle {
            radius: 19
            color: bellButton.hovered || notificationsPopup.opened ? Style.Theme.lilacSoft : Style.Theme.surface
            border.color: bellButton.activeFocus ? "#A18AC8" : Style.Theme.border
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 26; height: 26
                source: "../../assets/icons/message_dark.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }
            Rectangle {
                visible: notificationService.unread
                width: 8; height: 8; radius: 4
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 4
                color: Style.Theme.lilac
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        ToolTip.visible: hovered && !notificationsPopup.opened
        ToolTip.delay: 650
        ToolTip.text: "Уведомления"
        onClicked: {
            accountPopup.close()
            if (notificationsPopup.opened) notificationsPopup.close()
            else notificationsPopup.open()
        }
    }

    Button {
        id: accountButton
        width: 42; height: 42
        padding: 0
        Accessible.name: "Меню аккаунта"
        background: Rectangle {
            radius: 21
            color: "transparent"
            border.color: accountButton.hovered || accountButton.activeFocus || accountPopup.opened
                ? "#A18AC8" : "transparent"
        }
        contentItem: Item {
            AccountAvatar { anchors.fill: parent; anchors.margins: 2 }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        ToolTip.visible: hovered && !accountPopup.opened
        ToolTip.delay: 650
        ToolTip.text: "Меню аккаунта"
        onClicked: {
            notificationsPopup.close()
            if (accountPopup.opened) accountPopup.close()
            else accountPopup.open()
        }
    }

    Popup {
        id: notificationsPopup
        onOpened: notificationService.markRead()
        parent: root
        x: root.width - width
        y: root.height + 10
        width: 300
        height: notificationContent.implicitHeight + 2 * padding
        padding: 14
        margins: 12
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        background: Rectangle {
            color: Style.Theme.surface
            radius: 16
            border.color: Style.Theme.border
        }
        contentItem: Column {
            id: notificationContent
            spacing: 10
            Text {
                width: parent.width
                text: "Уведомления"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 17
                font.weight: Font.Bold
                color: Style.Theme.textPrimary
            }
            Rectangle { width: parent.width; height: 1; color: Style.Theme.border }
            ListView {
                width: parent.width
                height: Math.min(contentHeight, 260)
                clip: true
                spacing: 6
                model: notificationService.entries
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: message.implicitHeight + 24
                    color: Style.Theme.lilacSoft
                    radius: 12
                    Column {
                        id: message
                        x: 12; y: 12; width: parent.width - 24
                        spacing: 5
                        Text {
                            text: modelData.time + " · " + modelData.interval
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: Style.Theme.micro
                            color: Style.Theme.textSecondary
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: modelData.title
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: Style.Theme.secondary
                            font.weight: Font.DemiBold
                            color: Style.Theme.textPrimary
                        }
                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: modelData.body
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: Style.Theme.secondary
                            color: Style.Theme.textSecondary
                        }
                    }
                }
            }
            Text {
                visible: notificationService.entries.length === 0
                text: "Нет новых уведомлений"
                font.family: Style.Theme.fontFamily
                font.pixelSize: Style.Theme.secondary
                color: Style.Theme.textSecondary
            }
            Connections {
                target: notificationService
                function onMessageChanged() {
                    if (notificationsPopup.opened && notificationService.unread)
                        notificationService.markRead()
                }
            }
            MenuOption {
                text: "Настройки уведомлений  →"
                onClicked: root.openSettings("notifications")
            }
        }
    }

    Popup {
        id: accountPopup
        parent: root
        x: root.width - width
        y: root.height + 10
        width: 264
        height: accountContent.implicitHeight + 2 * padding
        padding: 14
        margins: 12
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        background: Rectangle {
            color: Style.Theme.surface
            radius: 16
            border.color: Style.Theme.border
        }
        contentItem: Column {
            id: accountContent
            spacing: 5
            Row {
                width: parent.width
                height: 56
                spacing: 10
                AccountAvatar { id: menuAvatar; width: 44; height: 44; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    width: parent.width - menuAvatar.width - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text {
                        width: parent.width
                        text: menuAvatar.displayName
                        elide: Text.ElideRight
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 15
                        font.weight: Font.Bold
                        color: Style.Theme.textPrimary
                    }
                    Text {
                        width: parent.width
                        text: root.signedIn ? authService.userEmail : "Гостевой режим"
                        elide: Text.ElideRight
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 11
                        color: Style.Theme.textSecondary
                    }
                }
            }
            Rectangle { width: parent.width; height: 1; color: Style.Theme.border }
            MenuOption { text: "Мой профиль"; onClicked: root.openSettings("profile") }
            MenuOption { text: "Настройки"; onClicked: root.openSettings("camera") }
            Rectangle { width: parent.width; height: 1; color: Style.Theme.border }
            MenuOption {
                text: root.signedIn ? "Выйти из аккаунта" : "Выйти из гостевого режима"
                labelColor: "#A84444"
                enabled: !root.authBusy
                onClicked: {
                    accountPopup.close()
                    logoutPopup.errorText = ""
                    logoutPopup.open()
                }
            }
        }
    }

    Popup {
        id: logoutPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(390, parent ? parent.width - 32 : 390)
        height: logoutContent.implicitHeight + 2 * padding
        padding: 22
        modal: true
        focus: true
        closePolicy: root.logoutPending ? Popup.NoAutoClose : Popup.CloseOnEscape
        property string errorText: ""
        background: Rectangle {
            radius: 18
            color: Style.Theme.surface
            border.color: Style.Theme.border
        }
        contentItem: Column {
            id: logoutContent
            spacing: 14
            Text {
                width: parent.width
                text: root.signedIn ? "Выйти из аккаунта?" : "Выйти из гостевого режима?"
                wrapMode: Text.WordWrap
                font.family: Style.Theme.fontFamily
                font.pixelSize: 18
                font.weight: Font.Bold
                color: Style.Theme.textPrimary
            }
            Text {
                width: parent.width
                text: appState.monitoringState === "not_started"
                    ? "Вы вернётесь на экран входа"
                    : "Текущий сеанс будет прерван. Приложение сохранит его в истории"
                wrapMode: Text.WordWrap
                font.family: Style.Theme.fontFamily
                font.pixelSize: 13
                color: Style.Theme.textSecondary
            }
            Text {
                width: parent.width
                visible: logoutPopup.errorText.length > 0
                text: logoutPopup.errorText
                wrapMode: Text.WordWrap
                font.family: Style.Theme.fontFamily
                font.pixelSize: 12
                color: "#A84444"
            }
            Row {
                width: parent.width
                spacing: 10
                AppButton {
                    width: (parent.width - parent.spacing) / 2
                    text: "Отмена"
                    baseColor: Style.Theme.surfaceSubtle
                    textColor: Style.Theme.textPrimary
                    enabled: !root.logoutPending
                    onClicked: logoutPopup.close()
                }
                AppButton {
                    width: (parent.width - parent.spacing) / 2
                    text: root.logoutPending ? "Подождите..." : "Выйти"
                    baseColor: "#A84444"
                    enabled: !root.authBusy && !root.logoutPending
                    onClicked: {
                        logoutPopup.errorText = ""
                        root.logoutPending = true
                        authService.signOut()
                    }
                }
            }
        }
    }
}
