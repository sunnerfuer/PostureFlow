
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "theme" as Style
import "components"

ApplicationWindow {
    id: window

    width: 1440
    height: 900
    minimumWidth: 1100
    minimumHeight: 600

    // Keep the desktop layout proportions when the available width is smaller.
    readonly property real workspaceScale: Math.min(1.0, contentItem.width / 1440.0)

    visible: true
    title: "PostureFlow"
    color: Style.Theme.canvas

    property string entryStage: "splash"

    property bool splashFinished: false
    property bool sessionChecked: false
    property bool sessionAccepted: false

    property bool livePageOpened:
        appState.currentPage === "live"

    function completeEntry() {
        if (!splashFinished || !sessionChecked)
            return

        if (sessionAccepted) {
            entryStage = "app"
        } else {
            entryStage = "auth"
        }
    }

    Component.onCompleted: {
        authService.restoreSession()
    }

    Connections {
        target: authService

    function onRestoreFinished(valid) {
        window.sessionAccepted = valid
        window.sessionChecked = true
        window.completeEntry()
        }

    function onSignedOut(message) {
        appState.shutdown()
        window.sessionAccepted = false
        window.sessionChecked = true

        authPage.isRegister = false
        authPage.errorText = ""
        authPage.noticeText = message

        window.entryStage = "auth"
        }
    }

    Connections {
        target: appState

        function onCurrentPageChanged() {
            if (appState.currentPage === "live") {
                window.livePageOpened = true
            }
        }
    }

    function sourceForPage(page) {
        if (page === "live")
            return "pages/LiveMonitoringPage.qml"

        if (page === "statistics")
            return "pages/StatisticsPage.qml"

        if (page === "history")
            return "pages/HistoryPage.qml"

        if (page === "historyDetail")
            return "pages/HistoryDetailPage.qml"

        if (page === "settings")
            return "pages/SettingsPage.qml"

        return "pages/DashboardPage.qml"
    }

    RowLayout {
        x: 0
        y: 0
        width: parent.width / Math.max(0.01, window.workspaceScale)
        height: parent.height / Math.max(0.01, window.workspaceScale)
        transformOrigin: Item.TopLeft
        scale: window.workspaceScale
        spacing: 0

        visible: window.entryStage === "app"
        enabled: window.entryStage === "app"

        Sidebar {
            Layout.preferredWidth: Style.Theme.sidebarWidth
            Layout.fillHeight: true

            onNavigate: function(page) {appState.navigate(page)}
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true

            color: Style.Theme.canvas

            Loader {
                id: livePageLoader

                anchors.fill: parent

                active: window.entryStage === "app"
                        && window.livePageOpened

                visible: appState.currentPage === "live"

                source: "pages/LiveMonitoringPage.qml"
                asynchronous: false
            }

            Loader {
                id: pageLoader

                anchors.fill: parent

                active: window.entryStage === "app"

                visible: appState.currentPage !== "live"

                source: appState.currentPage === "live"
                        ? ""
                        : window.sourceForPage(appState.currentPage)

                asynchronous: false
            }
        }
    }

    AuthPage {
        id: authPage

        anchors.fill: parent

        visible: window.entryStage === "auth"
        enabled: window.entryStage === "auth"

        onContinueAsGuest: {
            window.entryStage = "app"
        }

        onPasswordRecoveryRequested: {
            window.entryStage = "recover"
        }

        onAuthenticated: {
            window.entryStage = "app"
        }
    }


    RecoveryPage {
        id: recoveryPage

        anchors.fill: parent

        visible: window.entryStage === "recover"
        enabled: window.entryStage === "recover"

        onBackToLogin: {
            window.entryStage = "auth"
        }
    }


    SplashScreen {
        id: splashScreen

        anchors.fill: parent

        visible: window.entryStage === "splash"

        onFinished: {
            window.splashFinished = true
            window.completeEntry()
        }
    }

    Rectangle {
        anchors.fill: parent
        z: 1000

        visible: window.entryStage === "splash"
                 && window.splashFinished
                 && !window.sessionChecked

        color: Style.Theme.canvas

        Text {
            anchors.centerIn: parent

            text: "Проверяем вход..."
            color: Style.Theme.textSecondary

            font.family: "Segoe UI"
            font.pixelSize: 17
        }
    }

    Popup {
        id: breakReminder
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(420, window.width - 32)
        padding: 22
        visible: window.entryStage === "app" && notificationService.pending
        closePolicy: Popup.NoAutoClose
        background: Rectangle {
            radius: Style.Theme.cardRadius
            color: Style.Theme.surface
            border.color: Style.Theme.border
        }
        contentItem: Column {
            spacing: 12
            readonly property var latest: notificationService.entries[0]
            Text {
                width: parent.width
                text: parent.latest ? parent.latest.title : ""
                wrapMode: Text.WordWrap
                color: Style.Theme.textPrimary
                font.family: Style.Theme.fontFamily
                font.pixelSize: Style.Theme.cardTitle
                font.weight: Font.Bold
            }
            Text {
                width: parent.width
                text: parent.latest ? parent.latest.body + " · " + parent.latest.interval : ""
                wrapMode: Text.WordWrap
                color: Style.Theme.textSecondary
                font.family: Style.Theme.fontFamily
                font.pixelSize: Style.Theme.body
            }
            Row {
                spacing: 12
                AppButton { text: "Продолжить"; onClicked: notificationService.respond(false) }
                AppButton {
                    text: "Сделать перерыв"
                    baseColor: Style.Theme.lilacSoft
                    textColor: Style.Theme.textPrimary
                    onClicked: notificationService.respond(true)
                }
            }
        }
    }

    Shortcut {
        sequence: "Space"
        enabled: window.entryStage === "app"

        onActivated: {
            if (appState.currentPage === "live") {
                if (appState.monitoringState === "active") {
                    appState.pauseMonitoring()
                } else if (appState.monitoringState === "paused") {
                    appState.resumeMonitoring()
                } else {
                    appState.startMonitoring()
                }
            }
        }
    }
}
