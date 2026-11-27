import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Flickable {
    id: root
    clip: true
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    contentWidth: width
    contentHeight: Math.max(height, content.implicitHeight + Style.Theme.pagePadding * 2)
    boundsBehavior: Flickable.StopAtBounds

    function matches(record) {
        var searchText = search.text.toLowerCase().trim()
        if (searchText.length > 0 &&
                record.date.toLowerCase().indexOf(searchText) === -1 &&
                record.time.indexOf(searchText) === -1 &&
                record.statusLabel.toLowerCase().indexOf(searchText) === -1) {
            return false
        }

        var filter = statusFilter.currentIndex
        if ((filter === 1 && record.status !== "completed") ||
                (filter === 2 && record.status !== "interrupted") ||
                (filter === 3 && record.status !== "active" && record.status !== "paused")) {
            return false
        }

        var dayFilter = dateFilter.currentIndex
        if (dayFilter === 0)
            return true

        var date = new Date(record.startedIso)
        var now = new Date()
        if (isNaN(date.getTime()))
            return false
        if (dayFilter === 1)
            return date >= new Date(now.getTime() - 30 * 86400000)
        if (dayFilter === 2)
            return date >= new Date(now.getTime() - 7 * 86400000)
        if (dayFilter === 3)
            return date.getFullYear() === now.getFullYear()
                    && date.getMonth() === now.getMonth()
        return true
    }

    property int matchingCount: {
        var records = appState.historySessions
        var count = 0
        for (var i = 0; i < records.length; i++) {
            if (matches(records[i]))
                count++
        }
        return count
    }

    Component.onCompleted: appState.refreshHistory()

    ColumnLayout {
        id: content
        x: Style.Theme.pagePadding
        y: 14
        width: root.width - Style.Theme.pagePadding * 2
        spacing: 16

        PageHeader {
            Layout.fillWidth: true
            title: "История"
            subtitle: "Сохранённые сеансы мониторинга из локальной базы данных"
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 52
            spacing: 14

            TextField {
                id: search
                Layout.fillWidth: true
                Layout.preferredWidth: 600
                Layout.fillHeight: true
                placeholderText: "Поиск по дате, времени или статусу..."
                placeholderTextColor: "#85818C"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 13
                color: Style.Theme.textPrimary
                leftPadding: 18
                verticalAlignment: TextInput.AlignVCenter
                background: Rectangle {
                    radius: Style.Theme.controlRadius
                    color: "white"
                    border.color: Style.Theme.border
                }
            }

            AppSelect {
                id: statusFilter
                Layout.preferredWidth: 195
                Layout.fillHeight: true
                model: ["Все статусы", "Завершённые", "Прерванные", "Текущие"]
                currentIndex: 0
            }

            AppSelect {
                id: dateFilter
                Layout.preferredWidth: 210
                Layout.fillHeight: true
                model: ["За всё время", "Последние 30 дней", "Последние 7 дней", "Этот месяц"]
                currentIndex: 0
            }
        }

        AppCard {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(210, historyContent.implicitHeight + 28)

            Column {
                id: historyContent
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                Row {
                    width: parent.width
                    height: 32

                    Repeater {
                        model: [
                            {t: "ДАТА", w: 0.26},
                            {t: "ВРЕМЯ МОНИТОРИНГА", w: 0.22},
                            {t: "СТАТУС", w: 0.19},
                            {t: "ПАУЗЫ", w: 0.18},
                            {t: "ДЕЙСТВИЕ", w: 0.15}
                        ]
                        delegate: Text {
                            width: historyContent.width * modelData.w
                            text: modelData.t
                            color: "#6E7186"
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 0.5
                        }
                    }
                }

                Text {
                    visible: appState.historyError.length > 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: appState.historyError
                    color: "#AF5547"
                    font.family: Style.Theme.fontFamily
                    font.pixelSize: 13
                }

                Item {
                    visible: root.matchingCount === 0 && appState.historyError.length === 0
                    width: parent.width
                    height: 130

                    Column {
                        anchors.centerIn: parent
                        spacing: 8
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: appState.historySessions.length === 0
                                  ? "Пока нет сохранённых сеансов"
                                  : "По выбранным фильтрам сеансов нет"
                            color: Style.Theme.textPrimary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: appState.historySessions.length === 0
                                  ? "Начните и завершите мониторинг — он появится здесь"
                                  : "Попробуйте изменить поиск или фильтр"
                            color: Style.Theme.textSecondary
                            font.family: Style.Theme.fontFamily
                            font.pixelSize: 12
                        }
                    }
                }

                Repeater {
                    model: appState.historySessions

                    delegate: Rectangle {
                        id: sessionRow
                        property bool match: root.matches(modelData)
                        visible: match
                        width: historyContent.width
                        height: visible ? 80 : 0
                        radius: 15
                        color: "#FFFFFF"
                        border.color: Style.Theme.border

                        Row {
                            anchors.fill: parent
                            anchors.margins: 12

                            Item {
                                width: parent.width * 0.26
                                height: parent.height
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5
                                    Text {
                                        text: modelData.date
                                        color: Style.Theme.textPrimary
                                        font.family: Style.Theme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        text: modelData.time + " – " + modelData.end
                                        color: "#7D86A7"
                                        font.family: Style.Theme.fontFamily
                                        font.pixelSize: 11
                                    }
                                }
                            }
                            Item {
                                width: parent.width * 0.22
                                height: parent.height
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.duration
                                    color: Style.Theme.textPrimary
                                    font.family: Style.Theme.fontFamily
                                    font.pixelSize: 14
                                }
                            }
                            Item {
                                width: parent.width * 0.19
                                height: parent.height
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Rectangle {
                                        width: 10
                                        height: 10
                                        radius: 5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: modelData.status === "completed" ? "#9BC68B"
                                               : modelData.status === "interrupted" ? "#F3B59C"
                                               : "#C9B6F4"
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.statusLabel
                                        color: Style.Theme.textPrimary
                                        font.family: Style.Theme.fontFamily
                                        font.pixelSize: 12
                                    }
                                }
                            }
                            Item {
                                width: parent.width * 0.18
                                height: parent.height
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.pauseCount + " (" + modelData.pausedDuration + ")"
                                    color: Style.Theme.textPrimary
                                    font.family: Style.Theme.fontFamily
                                    font.pixelSize: 12
                                }
                            }
                            Item {
                                width: parent.width * 0.15
                                height: parent.height
                                AppButton {
                                    anchors.centerIn: parent
                                    width: Math.min(132, parent.width - 6)
                                    height: 42
                                    text: "Открыть  →"
                                    leftPadding: 6
                                    rightPadding: 6
                                    baseColor: "white"
                                    hoverColor: "#F7F6F4"
                                    textColor: Style.Theme.textPrimary
                                    borderColor: Style.Theme.border
                                    onClicked: appState.openSession(index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
