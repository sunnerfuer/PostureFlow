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
    readonly property real designContentHeight: 845
    readonly property real verticalInset: 14
    readonly property bool largeViewport: root.Window.window !== null
                                          && root.Window.window.width >= 1366
                                          && root.Window.window.height >= 720
    readonly property real compactness: largeViewport
        ? Math.max(0.0, Math.min(1.0, (designContentHeight + 2 * verticalInset + 5 - height) / 120.0))
        : 0.0

    function compactSize(normalSize, reduction) {
        return Math.round(normalSize - reduction * compactness)
    }
    property int periodIndex: 1
    readonly property real uiScale: 1.0

    readonly property var summary: appState.statisticsSummary
    readonly property var period: periodIndex === 0 ? summary.day : (periodIndex === 2 ? summary.month : summary.week)
    readonly property string periodName: periodIndex === 0 ? "За сегодня" : (periodIndex === 2 ? "За последние 30 дней" : "За последние 7 дней")
    readonly property string bucketName: periodIndex === 0 ? "по часам" : "по дням"
    readonly property int labelStride: periodIndex === 0 ? 4 : (periodIndex === 2 ? 5 : 1)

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

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compactSize(72, 8)
            Column {
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; spacing:3
                Text{text:"Статистика";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:Style.Theme.pageTitle;font.weight:Font.Bold}
                Text{text:"Активность за выбранный период";color:"#657095";font.family:Style.Theme.fontFamily;font.pixelSize:14}
            }
            Row {
                anchors.right:parent.right;anchors.verticalCenter:parent.verticalCenter;spacing:parent.width < 900 ? 8 : 16
                SegmentedControl { width:parent.parent.width < 900 ? 245 : 300; currentIndex:root.periodIndex; options:["День","Неделя","Месяц"]; onSelected: root.periodIndex = index }
                Rectangle { width:1;height:34;color:Style.Theme.border;anchors.verticalCenter:parent.verticalCenter }
                Text{text:root.period.dateLabel;color:"#556080";font.family:Style.Theme.fontFamily;font.pixelSize:13;anchors.verticalCenter:parent.verticalCenter}
                HeaderActions { anchors.verticalCenter: parent.verticalCenter }
            }
        }

        RowLayout {
            Layout.fillWidth:true;Layout.preferredHeight:root.compactSize(170, 20);spacing:Math.round(16 * root.uiScale)
            MetricCard{Layout.fillWidth:true;Layout.fillHeight:true;title:"ВРЕМЯ МОНИТОРИНГА";value:root.period.active;footnote:root.summary.ready ? "Паузы: " + root.period.paused : "Не удалось загрузить данные";accent:Style.Theme.lilac;softColor:Style.Theme.lilacSoft;iconText:"ВМ"}
            AppCard {
                Layout.fillWidth:true;Layout.fillHeight:true;cardColor:Style.Theme.goodSoft;strokeColor:"#DDEDC2"
                Row{anchors.fill:parent;anchors.margins:20;spacing:12
                    Column{width:parent.width-112;spacing:5
                        Text{text:"ХОРОШАЯ ОСАНКА";color:"#455261";font.family:Style.Theme.fontFamily;font.pixelSize:11;font.weight:Font.Bold;font.letterSpacing:1}
                        Text{width:parent.width;fontSizeMode:Text.HorizontalFit;minimumPixelSize:20;text:"—";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:38;font.weight:Font.Bold}
                        Text{width:parent.width;wrapMode:Text.WordWrap;text:"Нет данных об осанке";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:14;font.weight:Font.DemiBold}
                    }
                    CircularProgress{width:90;height:90;value:0;accent:"#70B623";track:"#DCECC2";strokeWidth:10;anchors.verticalCenter:parent.verticalCenter;Text{anchors.centerIn:parent;text:"—";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:18;font.weight:Font.Bold}}
                }
            }
            MetricCard{Layout.fillWidth:true;Layout.fillHeight:true;title:"КОРРЕКТИРОВКИ";value:"—";footnote:"Нет данных об осанке";accent:Style.Theme.peach;softColor:Style.Theme.peachSoft;iconText:"КО"}
        }

        RowLayout {
            Layout.fillWidth:true;Layout.preferredHeight:root.compactSize(335, 56);spacing:Math.round(16 * root.uiScale)
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:760;Layout.fillHeight:true
                Column{anchors.fill:parent;anchors.margins:18;spacing:3
                    Row{width:parent.width
                        Column{width:parent.width;spacing:3
                            Text{text:"Динамика мониторинга";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:19;font.weight:Font.Bold}
                            Text{text:root.summary.ready ? "Активное время " + root.bucketName : "Не удалось загрузить данные";color:"#667092";font.family:Style.Theme.fontFamily;font.pixelSize:12}
                        }
                    }
                    LineChart {
                        width: parent.width; height: root.compactSize(250, 56)
                        visible: root.summary.ready
                        values: root.period.timeSeries.values
                        labels: root.period.timeSeries.labels
                        axisMaximum: root.period.timeSeries.maximum
                        axisTickLabels: root.period.timeSeries.ticks
                        showValueBubble: false
                        labelStride: root.labelStride
                    }
                }
            }
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:330;Layout.fillHeight:true
                Column{anchors.fill:parent;anchors.margins:18;spacing:11
                    Text{text:"Распределение поз";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:19;font.weight:Font.Bold}
                    Text{text:root.periodName;color:"#667092";font.family:Style.Theme.fontFamily;font.pixelSize:12}
                    Item{height:3;width:1}
                    Text{width:parent.width;text:"Нет данных";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:22;font.weight:Font.Bold;wrapMode:Text.WordWrap}
                    Text{width:parent.width;text:"Распределение появится после распознавания осанки";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:13;wrapMode:Text.WordWrap}
                }
            }
        }

        RowLayout {
            Layout.fillWidth:true;Layout.preferredHeight:root.compactSize(220, 24);spacing:Math.round(16 * root.uiScale)
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:310;Layout.fillHeight:true;cardColor:Style.Theme.forwardSoft;strokeColor:"#F2CDBE"
                Column{anchors.fill:parent;anchors.margins:20;spacing:8
                    Text{text:"Самая частая проблема";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:17;font.weight:Font.Bold}
                    Text{text:"—";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:27;font.weight:Font.Bold}
                    Text{width:parent.width;wrapMode:Text.WordWrap;text:"Нет данных об осанке";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:17;font.weight:Font.DemiBold}
                    Text{width:parent.width;wrapMode:Text.WordWrap;text:"Появится после распознавания";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:12;font.weight:Font.DemiBold}
                }
            }
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:440;Layout.fillHeight:true
                Column{anchors.fill:parent;anchors.margins:16;spacing:2
                    Row{width:parent.width
                        Column{width:parent.width;Text{text:"Сеансы " + root.bucketName;color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:17;font.weight:Font.Bold}Text{text:root.summary.ready ? "Всего сеансов: " + root.period.sessions : "Не удалось загрузить данные";color:"#667092";font.family:Style.Theme.fontFamily;font.pixelSize:12}}
                    }
                    BarChart {
                        width: parent.width; height: root.compactSize(140, 24)
                        visible: root.summary.ready
                        values: root.period.countSeries.values
                        labels: root.period.countSeries.labels
                        axisMaximum: root.period.countSeries.maximum
                        labelStride: root.labelStride
                    }
                }
            }
            AppCard {
                Layout.fillWidth:true;Layout.preferredWidth:300;Layout.fillHeight:true;cardColor:Style.Theme.lilacSoft;strokeColor:"#DED2F7"
                Column{anchors.fill:parent;anchors.margins:20;spacing:10
                    Text{text:"Дни мониторинга";color:"#403273";font.family:Style.Theme.fontFamily;font.pixelSize:17;font.weight:Font.Bold}
                    Row{spacing:8;Text{text:root.summary.ready ? root.period.daysUsed + " / " + root.period.daysTotal : "—";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:38;font.weight:Font.Bold}}
                    Text{width:parent.width;text:root.summary.ready ? "Дни с завершёнными или прерванными сеансами. Пауз: " + root.period.pauseCount : "Не удалось загрузить данные";wrapMode:Text.WordWrap;color:"#596080";font.family:Style.Theme.fontFamily;font.pixelSize:13;lineHeight:1.25}
                }
            }
        }
    }
}
