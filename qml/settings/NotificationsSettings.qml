import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../theme" as Style
import "../components"

Item {
    anchors.fill: parent
    property bool reminders: true
    readonly property var breakIntervals: [0, 15, 30, 45, 60]
    ColumnLayout {
        anchors.fill:parent;anchors.margins:Style.Theme.pagePadding;spacing:18
        Column{spacing:4;Text{text:"Уведомления";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:30;font.weight:Font.Bold}Text{text:"Настройте, как PostureFlow будет напоминать о необходимости скорректировать позу";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:14}}
        AppCard {
            Layout.fillWidth:true;Layout.preferredHeight:notificationRows.implicitHeight + 40
            Column{id:notificationRows;anchors.fill:parent;anchors.margins:20;spacing:0
                Row{width:parent.width;spacing:14;height:Math.max(copy1.implicitHeight, control1.height) + 28
                    Column{id:copy1;anchors.verticalCenter:parent.verticalCenter;width:parent.width-control1.width-parent.spacing;spacing:4;Text{width:parent.width;wrapMode:Text.WordWrap;text:"Напоминания об осанке";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:14;font.weight:Font.DemiBold}Text{width:parent.width;wrapMode:Text.WordWrap;text:"Получайте ненавязчивое напоминание, когда стоит скорректировать позу";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:11}}
                    ToggleSwitch{id:control1;checked:reminders;anchors.verticalCenter:parent.verticalCenter;onToggled:reminders=checked}
                }
                Rectangle{width:parent.width;height:1;color:Style.Theme.border}
                Row{width:parent.width;spacing:14;height:Math.max(copy2.implicitHeight, control2.height) + 28
                    Column{id:copy2;anchors.verticalCenter:parent.verticalCenter;width:parent.width-control2.width-parent.spacing;spacing:4;Text{width:parent.width;wrapMode:Text.WordWrap;text:"Уведомлять, если неправильная поза сохраняется";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:14;font.weight:Font.DemiBold}Text{width:parent.width;wrapMode:Text.WordWrap;text:"Кратковременные изменения позы не учитываются";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:11}}
                    AppSelect{id:control2;width:210;height:44;anchors.verticalCenter:parent.verticalCenter;model:["5 секунд","10 секунд","15 секунд","30 секунд"];currentIndex:1}
                }
                Rectangle{width:parent.width;height:1;color:Style.Theme.border}
                Row {
                    width: parent.width
                    spacing: 14
                    height: breakInterval.height + 28
                    Text {
                        width: parent.width - breakInterval.width - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Перерыв после активного мониторинга"
                        wrapMode: Text.WordWrap
                        color: Style.Theme.textPrimary
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: Style.Theme.body
                        font.weight: Font.DemiBold
                    }
                    AppSelect {
                        id: breakInterval
                        width: 210
                        anchors.verticalCenter: parent.verticalCenter
                        model: ["Выключено", "15 минут", "30 минут", "45 минут", "60 минут"]
                        currentIndex: breakIntervals.indexOf(notificationService.intervalMinutes)
                        onActivated: index => notificationService.setInterval(breakIntervals[index])
                    }
                }
                Rectangle { width: parent.width; height: 1; color: Style.Theme.border }
                Row{width:parent.width;spacing:14;height:Math.max(copy3.implicitHeight, control3.height) + 28
                    Column{id:copy3;anchors.verticalCenter:parent.verticalCenter;width:parent.width-control3.width-preview.width-2*parent.spacing;spacing:4;Text{width:parent.width;wrapMode:Text.WordWrap;text:"Звук уведомлений";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:14;font.weight:Font.DemiBold}Text{width:parent.width;wrapMode:Text.WordWrap;text:"Воспроизводить тихий звук вместе с напоминанием";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:11}}
                    AppButton {
                        id: preview
                        anchors.verticalCenter: parent.verticalCenter
                        width: 136
                        height: 36
                        padding: 0
                        text: "Проверить звук"
                        enabled: notificationService.soundEnabled
                        baseColor: Style.Theme.surfaceSubtle
                        textColor: Style.Theme.textPrimary
                        onClicked: notificationService.playSound()
                    }
                    ToggleSwitch{id:control3;checked:notificationService.soundEnabled;anchors.verticalCenter:parent.verticalCenter;onToggled: value => { notificationService.setSound(value); control3.checked = Qt.binding(() => notificationService.soundEnabled) }}
                }
                Rectangle{width:parent.width;height:1;color:Style.Theme.border}
                Row{width:parent.width;spacing:14;height:Math.max(copy4.implicitHeight, control4.height) + 28
                    Column{id:copy4;anchors.verticalCenter:parent.verticalCenter;width:parent.width-control4.width-parent.spacing;spacing:4;Text{width:parent.width;wrapMode:Text.WordWrap;text:"Системные уведомления";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:14;font.weight:Font.DemiBold}Text{width:parent.width;wrapMode:Text.WordWrap;text:"Разрешить PostureFlow показывать системные уведомления";color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:11}}
                    ToggleSwitch{id:control4;checked:notificationService.systemEnabled;anchors.verticalCenter:parent.verticalCenter;onToggled: value => { notificationService.setSystem(value); control4.checked = Qt.binding(() => notificationService.systemEnabled) }}
                }
            }
        }
        AppCard{Layout.fillWidth:true;Layout.preferredHeight:95;cardColor:Style.Theme.goodSoft;strokeColor:"#DDEDC2";Text{anchors.fill:parent;anchors.margins:18;text:"Напоминания не должны отвлекать. PostureFlow уведомит вас только тогда, когда неправильная поза сохраняется некоторое время";wrapMode:Text.WordWrap;color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:12;verticalAlignment:Text.AlignVCenter}}
        Item{Layout.fillHeight:true}
    }
}
