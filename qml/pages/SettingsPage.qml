
import QtQuick
import QtQuick.Effects
import QtQuick.Controls
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Flickable {
    id: root
    clip: true
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: Math.max(
        height,
        content.implicitHeight + 20
    )

    ColumnLayout {
        id: content

        x: Style.Theme.pagePadding
        y: 14
        width: root.width - Style.Theme.pagePadding * 2
        spacing: 14

        PageHeader {
            Layout.fillWidth: true
            title: "Настройки"
            subtitle: "Настройте PostureFlow под себя"
        }

        Item {
            id: panels

            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(700, root.height - 112)

            ColumnLayout {
                id: leftSettings

                x: 0
                y: 0
                width: 260
                height: panels.height
                spacing: 14

                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 320

                    SettingsNav {
                        anchors.fill: parent
                        anchors.margins: 14

                        selected: appState.settingsCategory

                        onChoose: function(key) {appState.setSettingsCategory(key)}
                    }
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: width * 3 / 4

                    Rectangle {
                        id: roundedMask
                        anchors.fill: parent
                        radius: 18
                        visible: false
                        layer.enabled: true
                    }

                    Image {
                        anchors.fill: parent
                        source: "../../assets/garfield.jpeg"
                        fillMode: Image.PreserveAspectCrop
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: roundedMask
                        }
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: 7
                        anchors.left: parent.left
                        anchors.leftMargin: parent.width * 0.29
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        text: "Большие перемены\nначинаются с мелочей"
                        horizontalAlignment: Text.AlignHCenter
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: Style.Theme.body
                        font.weight: Font.DemiBold
                    }
                }

                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 88

                    Text {
                        anchors.fill: parent
                        anchors.margins: 16
                        text: "«Немного старания сегодня — комфортнее завтра.» ✦"
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: Text.WordWrap
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: Style.Theme.secondary
                        lineHeight: 1.3
                    }
                }

                Item {
                    Layout.fillHeight: true
                }
            }

            AppCard {
                id: rightSettings

                x: leftSettings.width + 18
                y: 0

                width: Math.max(0, panels.width - x)
                height: panels.height

                cardRadius: 22

                Loader {
                    id: settingsLoader

                    anchors.fill: parent
                    anchors.margins: 0

                    source: appState.calibrationActive
                        ? "../settings/CalibrationFlow.qml"
                        : (
                            appState.settingsCategory === "notifications"
                            ? "../settings/NotificationsSettings.qml"
                            : appState.settingsCategory === "detection"
                            ? "../settings/DetectionSettings.qml"
                            : appState.settingsCategory === "appearance"
                            ? "../settings/AppearanceSettings.qml"
                            : appState.settingsCategory === "profile"
                            ? "../settings/ProfileSettings.qml"
                            : "../settings/CameraSettings.qml"
                        )
                }
            }
        }
    }
}
