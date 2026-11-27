import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Flickable {
    id: root
    clip: true
    contentWidth: width
    contentHeight: Math.max(height, content.implicitHeight + Style.Theme.pagePadding * 2)
    boundsBehavior: Flickable.StopAtBounds

    readonly property var session: appState.selectedSession
    readonly property var pauseList: session.pauses || []

    ColumnLayout {
        id: content
        x: Style.Theme.pagePadding
        y: 18
        width: root.width - Style.Theme.pagePadding * 2
        spacing: 16

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 120

            Column {
                anchors.left: parent.left
                spacing: 6
                Text {
                    text: "←  Назад к истории"
                    color: "#536089"
                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appState.backToHistory()
                    }
                }
                Item { width: 1; height: 5 }
                Text {
                    text: "Сеанс — " + (root.session.date || "")
                    color: Style.Theme.textPrimary
                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 32
                    font.weight: Font.Bold
                }
                Text {
                    text: (root.session.time || "—") + " – " + (root.session.end || "—")
                          + "  ·  " + (root.session.statusLabel || "")
                    color: "#667092"
                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 16
                }
            }
            Row {
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: 16
                Rectangle {
                    width: 38
                    height: 38
                    radius: 19
                    color: "white"
                    border.color: Style.Theme.border
                    Text { anchors.centerIn: parent; text: "♧"; font.pixelSize: 20 }
                }
                Rectangle {
                    width: 42
                    height: 42
                    radius: 21
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: "../../assets/avatar.png"
                        fillMode: Image.PreserveAspectCrop
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 125
            spacing: 16
            MetricCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: "Время мониторинга"
                value: root.session.duration || "00:00:00"
                accent: Style.Theme.lilac
                softColor: "#F5F1FF"
                iconText: "◷"
            }
            MetricCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: "Общая длительность"
                value: root.session.totalDuration || "00:00:00"
                accent: Style.Theme.good
                softColor: "#F3FBEB"
                iconText: "◷"
            }
            MetricCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: "Время пауз"
                value: root.session.pausedDuration || "00:00:00"
                accent: Style.Theme.peach
                softColor: "#FFF3ED"
                iconText: "Ⅱ"
            }
        }

        AppCard {
            Layout.fillWidth: true
            Layout.preferredHeight: 220
            Column {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 14
                Row {
                    width: parent.width
                    Text {
                        width: parent.width * 0.55
                        text: "Хронология сеанса"
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.Bold
                    }
                    Text {
                        width: parent.width * 0.45
                        text: (root.session.time || "—") + " – " + (root.session.end || "—")
                        horizontalAlignment: Text.AlignRight
                        color: "#667092"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 13
                    }
                }

                Text {
                    text: "Сиреневый — время мониторинга, персиковый — паузы"
                    color: Style.Theme.textSecondary
                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 12
                }
                Rectangle {
                    id: timelineBar
                    width: parent.width
                    height: 24
                    radius: 12
                    color: Style.Theme.lilacSoft
                    clip: true

                    Repeater {
                        model: root.pauseList
                        delegate: Rectangle {
                            x: timelineBar.width * modelData.offsetRatio
                            width: Math.min(timelineBar.width - x,
                                            Math.max(2, timelineBar.width * modelData.widthRatio))
                            height: timelineBar.height
                            color: Style.Theme.peach
                            visible: root.session.totalSeconds > 0
                                     && modelData.widthRatio > 0
                        }
                    }
                }
                Row {
                    width: parent.width
                    Text {
                        width: parent.width / 2
                        text: root.session.time || "—"
                        color: "#667092"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                    }
                    Text {
                        width: parent.width / 2
                        horizontalAlignment: Text.AlignRight
                        text: root.session.end || "—"
                        color: "#667092"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 240
            spacing: 16

            AppCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Column {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12
                    Text {
                        text: "Сведения о сеансе"
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.Bold
                    }
                    Text {
                        text: "Статус: " + (root.session.statusLabel || "—")
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 13
                    }
                    Text {
                        text: "Количество пауз: " + (root.session.pauseCount || 0)
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 13
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: "Оценка качества осанки пока недоступна: "
                              + "данные распознавания ещё не сохраняются"
                        color: "#667092"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                    }
                }
            }

            AppCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Column {
                    id: eventsColumn
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 9
                    Text {
                        text: "Зафиксированные паузы"
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.Bold
                    }
                    Text {
                        visible: root.pauseList.length === 0
                        text: "Во время сеанса пауз не было"
                        color: "#667092"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: root.pauseList.slice(0, 3)
                        delegate: Text {
                            text: (index + 1) + ". " + modelData.time + " – "
                                  + modelData.endTime + " (" + modelData.duration + ")"
                            color: Style.Theme.textPrimary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 12
                        }
                    }
                    Text {
                        visible: root.pauseList.length > 3
                        text: "Ещё " + (root.pauseList.length - 3) + " пауз(ы)"
                        color: Style.Theme.textSecondary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 11
                    }
                }
            }

            AppCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Column {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 12
                    Text {
                        text: "Итоги сеанса"
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 17
                        font.weight: Font.Bold
                    }
                    Rectangle {
                        width: parent.width
                        height: 145
                        radius: 14
                        color: "#FAFAFB"
                        border.color: Style.Theme.border
                        Text {
                            anchors.fill: parent
                            anchors.margins: 16
                            wrapMode: Text.WordWrap
                            text: "Фактическое время мониторинга: "
                                  + (root.session.duration || "00:00:00")
                                  + "\n\nСеанс: " + (root.session.statusLabel || "—")
                            color: Style.Theme.textPrimary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 12
                            lineHeight: 1.25
                        }
                    }
                }
            }
        }
    }
}
