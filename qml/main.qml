
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "theme" as Style
import "components"

ApplicationWindow {
    id: window

    width: 1440
    height: 900
    minimumWidth: 1280
    minimumHeight: 720

    visible: true

    title: "PostureFlow"
    color: Style.Theme.canvas

    property string entryStage: "splash"
    property bool livePageOpened: appState.currentPage === "live"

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
        anchors.fill: parent
        spacing: 0

        visible: window.entryStage === "app"
        enabled: window.entryStage === "app"

        Sidebar {
            Layout.preferredWidth: Style.Theme.sidebarWidth
            Layout.fillHeight: true

            onNavigate: appState.navigate(page)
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
    }

    SplashScreen {
        id: splashScreen

        anchors.fill: parent

        visible: window.entryStage === "splash"

        onFinished: {
            if (window.entryStage === "splash") {
                window.entryStage = "auth"
            }
        }
    }

    Shortcut {
        sequence: "1"
        enabled: window.entryStage === "app"

        onActivated: appState.setPostureState("good")
    }

    Shortcut {
        sequence: "2"
        enabled: window.entryStage === "app"

        onActivated: appState.setPostureState("forward")
    }

    Shortcut {
        sequence: "3"
        enabled: window.entryStage === "app"

        onActivated: appState.setPostureState("left")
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

    Shortcut {
        sequence: "Ctrl+Shift+L"
        enabled: window.entryStage === "app"

        onActivated: {
            window.entryStage = "auth"
        }
    }
}
