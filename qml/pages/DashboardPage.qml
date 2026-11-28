import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Flickable {
    id: root
    // Fit the available height by adjusting layout geometry, not by scaling
    // the rendered page (which can blur text inside layered cards).
    readonly property real designContentHeight: 833
    readonly property real verticalInset: 14
    readonly property bool largeViewport: root.Window.window !== null
                                          && root.Window.window.width >= 1366
                                          && root.Window.window.height >= 720
    readonly property real compactness: largeViewport
        ? Math.max(0.0, Math.min(1.0, (designContentHeight + 2 * verticalInset + 5 - height) / 92.0))
        : 0.0

    function compactSize(normalSize, reduction) {
        return Math.round(normalSize - reduction * compactness)
    }
    readonly property real uiScale: 1.0
    readonly property var summary: appState.dashboardSummary
    readonly property var periodData: periodSelect.currentIndex === 1 ? summary.month : summary.week
    clip: true
    contentWidth: width
    contentHeight: Math.max(height, content.y + content.height + verticalInset)
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    ColumnLayout {
        id: content
        x: Style.Theme.pagePadding
        y: root.verticalInset
        width: Math.max(0, root.width - 2 * Style.Theme.pagePadding)
        height: implicitHeight

        spacing: root.compactSize(16, 4)

        PageHeader {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compactSize(70, 8)
            title: "Главная"
            subtitle: "Краткая сводка по вашей осанке за сегодня"
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(16 * root.uiScale)
            Layout.preferredHeight: root.compactSize(260, 20)

            AppCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 430
                Layout.fillHeight: true
                cardColor: Style.Theme.lilacSoft
                strokeColor: "#DED2F7"
                Column {
                    anchors.fill: parent; anchors.margins: 20; spacing: 5
                    Text { text:"ОСАНКА СЕГОДНЯ"; color:"#443A76"; font.family:Style.Theme.fontFamily; font.pixelSize:11; font.weight:Font.Bold; font.letterSpacing:1.1 }
                    Text { text:"—"; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:50; font.weight:Font.Bold }
                    Text { text:"Нет данных об осанке"; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:16; font.weight:Font.DemiBold }
                    Text { text:"Активный мониторинг за сегодня"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:13; font.weight:Font.DemiBold }
                    Text { width:parent.width; text:root.summary.todayActive; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:32; font.weight:Font.Bold; fontSizeMode:Text.HorizontalFit; minimumPixelSize:18 }
                    Text { width: parent.width; wrapMode: Text.WordWrap; text:root.summary.ready ? "По завершённым и прерванным сеансам, без пауз" : "Не удалось загрузить данные SQLite"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:12 }
                }
            }

            ColumnLayout {
                Layout.fillHeight: true
                Layout.fillWidth: true
                Layout.preferredWidth: 305
                spacing: Math.round(14 * root.uiScale)
                AppCard {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    cardColor: Style.Theme.goodSoft; strokeColor: "#DDEDC2"
                    Row {
                        anchors.fill: parent; anchors.margins: 18; spacing: 12
                        Column { width: parent.width-95; spacing:5
                            Text { text:"ХОРОШАЯ ОСАНКА"; color:"#455261"; font.family:Style.Theme.fontFamily; font.pixelSize:10; font.weight:Font.Bold; font.letterSpacing:1 }
                            Text { width: parent.width; fontSizeMode: Text.HorizontalFit; minimumPixelSize: 20; text:"—"; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:32; font.weight:Font.Bold }
                            Text { width:parent.width; wrapMode:Text.WordWrap; text:"Нет данных"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:12 }
                        }
                        CircularProgress { width:Math.round(74 * root.uiScale);height:Math.round(74 * root.uiScale);value:0;accent:"#DAEABF";track:"#DAEABF";strokeWidth:8; anchors.verticalCenter:parent.verticalCenter
                            Text { anchors.centerIn:parent;text:"—";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:16;font.weight:Font.Bold }
                        }
                    }
                }
                AppCard {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    cardColor: Style.Theme.forwardSoft; strokeColor:"#F2CDBE"
                    Row {
                        anchors.fill:parent; anchors.margins:18
                        Column { width:parent.width-70; spacing:4
                            Text { text:"КОРРЕКТИРОВКИ"; color:"#5D4B4B"; font.family:Style.Theme.fontFamily; font.pixelSize:10; font.weight:Font.Bold; font.letterSpacing:1 }
                            Text { text:"—"; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:34; font.weight:Font.Bold }
                            Text { text:"Нет данных"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:12 }
                        }
                        Rectangle { width:48;height:48;radius:24;color:"#F7C6B3";anchors.verticalCenter:parent.verticalCenter
                            Text { anchors.centerIn:parent;text:"✎";font.pixelSize:22;color:Style.Theme.textPrimary }
                        }
                    }
                }
            }

            AppCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 290
                Layout.fillHeight: true
                cardColor: Style.Theme.sidebar
                strokeColor: Style.Theme.sidebar
                Column {
                    anchors.fill: parent; anchors.margins: 20; spacing: 9
                    Text { text:"ТЕКУЩИЙ СЕАНС"; color:"#DAD9E1"; font.family:Style.Theme.fontFamily; font.pixelSize:10; font.weight:Font.Bold; font.letterSpacing:1.2 }
                    Text { width:parent.width; fontSizeMode:Text.HorizontalFit; minimumPixelSize:20; text:appState.elapsedText; color:"white"; font.family:Style.Theme.fontFamily; font.pixelSize:36; font.weight:Font.Bold }
                    Row { spacing:8; Rectangle{width:11;height:11;radius:6;color:appState.monitoringState === "active" ? Style.Theme.good : (appState.monitoringState === "paused" ? Style.Theme.forward : "#888892");anchors.verticalCenter:parent.verticalCenter} Text{text:appState.monitoringState === "active" ? "Мониторинг идёт" : (appState.monitoringState === "paused" ? "На паузе" : "Сеанс не начат");color:"#E6E5EA";font.family:Style.Theme.fontFamily;font.pixelSize:14} }
                    AppButton { width:parent.width;height:42;text:"Открыть  →";baseColor:"white";hoverColor:"#F3F2F4";textColor:Style.Theme.textPrimary;onClicked:appState.navigate("live") }
                    Text { width:parent.width;wrapMode:Text.WordWrap;text:"Начните или продолжите мониторинг,\nчтобы отслеживать осанку в реальном времени";color:"#B7B6C0";font.family:Style.Theme.fontFamily;font.pixelSize:11;lineHeight:1.3 }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compactSize(255, 24)
            spacing: Math.round(16 * root.uiScale)
            AppCard {
                Layout.fillWidth: true; Layout.preferredWidth: 760; Layout.fillHeight: true
                Column {
                    anchors.fill:parent; anchors.margins:18; spacing:2
                    Row { width:parent.width
                        Column { width:parent.width-110; spacing:3
                            Text{text:"Динамика мониторинга";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:18;font.weight:Font.Bold}
                            Text{width:parent.width; elide:Text.ElideRight; text:periodSelect.currentIndex === 1 ? "Активное время за последние 30 дней" : "Активное время за последние 7 дней";color:"#667092";font.family:Style.Theme.fontFamily;font.pixelSize:12}
                        }
                        AppSelect { id:periodSelect; width:95; model:["Неделя","Месяц"]; currentIndex:0 }
                    }
                    Item {
                        width:parent.width; height:root.compactSize(175, 24)
                        LineChart {
                            anchors.fill:parent
                            visible:root.summary.ready && root.periodData.hasTime
                            values:root.periodData.values
                            labels:root.periodData.labels
                            axisMaximum:root.periodData.maximum
                            axisTickLabels:root.periodData.ticks
                            labelStride:periodSelect.currentIndex === 1 ? 5 : 1
                            showValueBubble:false
                        }
                        Text {
                            anchors.centerIn:parent; width:parent.width
                            horizontalAlignment:Text.AlignHCenter; wrapMode:Text.WordWrap
                            visible:!root.summary.ready || !root.periodData.hasTime
                            text:root.summary.ready ? "Нет записанного времени за выбранный период" : "Не удалось загрузить данные SQLite"
                            color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:13
                        }
                    }
                }
            }
            AppCard {
                Layout.fillWidth: true; Layout.preferredWidth: 320; Layout.fillHeight:true
                Column { anchors.fill:parent;anchors.margins:18;spacing:9
                    Text{text:"Сеансы сегодня";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:18;font.weight:Font.Bold}
                    Row { width:parent.width; spacing:12
                        Rectangle{width:54;height:54;radius:14;color:Style.Theme.lilacSoft;Text{anchors.centerIn:parent;text:"◎";font.pixelSize:26;color:"#34275E"}}
                        Column { width:parent.width-66; spacing:3
                            Text { text:root.summary.todaySessions; font.family:Style.Theme.fontFamily; font.pixelSize:24; font.weight:Font.Bold; color:Style.Theme.textPrimary }
                            Text { width:parent.width; wrapMode:Text.WordWrap; text:"Завершены или прерваны"; font.family:Style.Theme.fontFamily; font.pixelSize:12; color:Style.Theme.textSecondary }
                        }
                    }
                    Text { width:parent.width; wrapMode:Text.WordWrap; text:"Количество пауз: " + root.summary.todayPauseCount; font.family:Style.Theme.fontFamily; font.pixelSize:13; color:Style.Theme.textPrimary }
                    Text { width:parent.width; wrapMode:Text.WordWrap; text:"Время пауз: " + root.summary.todayPaused; font.family:Style.Theme.fontFamily; font.pixelSize:13; color:Style.Theme.textPrimary }
                    Text { width:parent.width; wrapMode:Text.WordWrap; text:"Учитываются по дате начала сеанса"; font.family:Style.Theme.fontFamily; font.pixelSize:11; color:Style.Theme.textSecondary }
                    Text { text:"История сеансов  →"; color:"#6D48DF"; font.family:Style.Theme.fontFamily; font.pixelSize:12; font.weight:Font.DemiBold; MouseArea { anchors.fill:parent; cursorShape:Qt.PointingHandCursor; onClicked:appState.navigate("history") } }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compactSize(200, 28)
            spacing: Math.round(16 * root.uiScale)
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:590;Layout.fillHeight:true
                Column{anchors.fill:parent;anchors.margins:18;spacing:8
                    Text{text:"Осанка сегодня";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:18;font.weight:Font.Bold}
                    Text { width:parent.width; wrapMode:Text.WordWrap; text:"Нет данных о распределении поз"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:14 }
                    Text { width:parent.width; wrapMode:Text.WordWrap; text:"Допустимая осанка, наклон вперёд, влево и вправо будут определяться после подключения распознавания"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:12 }
                }
            }
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:490;Layout.fillHeight:true
                Column{anchors.fill:parent;anchors.margins:18;spacing:root.compactSize(7, 2)
                    Text { text:"Последние сеансы"; color:Style.Theme.textPrimary; font.family:Style.Theme.fontFamily; font.pixelSize:18; font.weight:Font.Bold }
                    Text { width:parent.width; wrapMode:Text.WordWrap; visible:root.summary.recent.length === 0; text:root.summary.ready ? "Пока нет сохранённых сеансов" : "Не удалось загрузить данные SQLite"; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:13 }
                    Repeater {
                        model:root.summary.recent
                        delegate: Row {
                            required property var modelData
                            width:parent.width; height:root.compactSize(27, 4); spacing:10
                            Rectangle { width:10; height:10; radius:5; color:Style.Theme.lilac; anchors.verticalCenter:parent.verticalCenter }
                            Text { text:modelData.time; width:90; color:"#657095"; font.family:Style.Theme.fontFamily; font.pixelSize:11 }
                            Text { text:modelData.status; width:95; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:11 }
                            Text { text:modelData.duration; color:Style.Theme.textSecondary; font.family:Style.Theme.fontFamily; font.pixelSize:11 }
                        }
                    }
                    Text{text:"История сеансов  →";color:"#6D48DF";font.family:Style.Theme.fontFamily;font.pixelSize:11;font.weight:Font.DemiBold;MouseArea{anchors.fill:parent;cursorShape:Qt.PointingHandCursor;onClicked:appState.navigate("history")}}
                }
            }
        }
    }
}
