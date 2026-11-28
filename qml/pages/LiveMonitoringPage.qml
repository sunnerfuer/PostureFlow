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
    readonly property real designContentHeight: 772
    readonly property real verticalInset: 14
    readonly property bool largeViewport: root.Window.window !== null
                                          && root.Window.window.width >= 1366
                                          && root.Window.window.height >= 720
    readonly property real compactness: largeViewport
        ? Math.max(0.0, Math.min(1.0, (designContentHeight + 2 * verticalInset + 5 - height) / 31.0))
        : 0.0

    function compactSize(normalSize, reduction) {
        return Math.round(normalSize - reduction * compactness)
    }
    clip: true
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    contentHeight: Math.max(height, content.y + content.height + verticalInset)
    interactive: contentHeight > height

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
            title: "Мониторинг"
            subtitle: "Во время сеанса осанка анализируется локально"
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 485
            spacing: 16

            AppCard {
                Layout.fillWidth: true
                Layout.preferredWidth: 760
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12
                    WebcamPreview {
                        id: webcam
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        postureKey: appState.postureKey
                        skeletonVisible: appState.skeletonVisible
                        live: true // Camera may start before the SQLite session starts
                        onAccessDenied: appState.pauseMonitoring()
                        onSkeletonToggled: appState.setSkeletonVisible(checked)
                    }
                    MonitoringControls {
                        Layout.fillWidth: true
                        monitoringState: appState.monitoringState
                        onStartRequested: appState.startMonitoring()
                        onPauseRequested: appState.pauseMonitoring()
                        onResumeRequested: appState.resumeMonitoring()
                        onEndRequested: appState.endMonitoring()
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 345
                Layout.fillHeight: true
                spacing: 12

                PostureStatusCard {
                    id: postureCard
                    Layout.fillWidth: true
                    Layout.preferredHeight: 170
                    postureKey: appState.postureKey
                    postureLabel: appState.postureLabel
                    message: appState.postureMessage
                    confidence: appState.confidence
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (appState.postureKey === "good") appState.setPostureState("forward")
                            else if (appState.postureKey === "forward") appState.setPostureState("left")
                            else appState.setPostureState("good")
                        }
                    }
                }

                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 180
                    cardColor: Style.Theme.sidebar
                    strokeColor: Style.Theme.sidebar
                    Column {
                        anchors.fill:parent;anchors.margins:18;spacing:7
                        Text{text:"СЕАНС";color:"#D7D6DF";font.family:Style.Theme.fontFamily;font.pixelSize:10;font.weight:Font.Bold;font.letterSpacing:1.2}
                        Text{text:appState.elapsedText;color:"white";font.family:Style.Theme.fontFamily;font.pixelSize:35;font.weight:Font.Bold}
                        Text{text:appState.sessionStartedAtText;color:"#B9B8C2";font.family:Style.Theme.fontFamily;font.pixelSize:12}
                        Rectangle{width:parent.width;height:1;color:"#20FFFFFF"}
                        Row{width:parent.width;height:48;spacing:12
                            Column{width:Math.max(0, (parent.width - 2 * parent.spacing - 1) / 2);spacing:4
                                Row{spacing:7;Rectangle{width:9;height:9;radius:5;color:Style.Theme.good;anchors.verticalCenter:parent.verticalCenter}Text{text:"Хорошая осанка";color:"#D7D6DF";font.family:Style.Theme.fontFamily;font.pixelSize:10}}
                                Text{text:appState.goodMinutes+" мин";color:"white";font.family:Style.Theme.fontFamily;font.pixelSize:17;font.weight:Font.DemiBold}
                            }
                            Rectangle{width:1;height:40;color:"#20FFFFFF"}
                            Column{width:Math.max(0, (parent.width - 2 * parent.spacing - 1) / 2);spacing:4
                                Row{spacing:7;Rectangle{width:9;height:9;radius:5;color:Style.Theme.peach;anchors.verticalCenter:parent.verticalCenter}Text{text:"Корректировки";color:"#D7D6DF";font.family:Style.Theme.fontFamily;font.pixelSize:10}}
                                Text{text:appState.correctionCount;color:"white";font.family:Style.Theme.fontFamily;font.pixelSize:17;font.weight:Font.DemiBold}
                            }
                        }
                    }
                }

                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Column {
                        anchors.fill:parent;anchors.margins:16;spacing:8
                        Text{text:"СОВЕТ ПО ОСАНКЕ";color:"#74778A";font.family:Style.Theme.fontFamily;font.pixelSize:10;font.weight:Font.Bold;font.letterSpacing:1}
                        Row{width:parent.width;spacing:12
                            Rectangle{width:48;height:48;radius:13;color:Style.Theme.lilacSoft;Text{anchors.centerIn:parent;text:"☼";font.pixelSize:24;color:Style.Theme.textPrimary}}
                            Text{width:parent.width-60;text:appState.postureTip;color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:11;wrapMode:Text.WordWrap;lineHeight:1.2}
                        }
                    }
                }
            }
        }

        AppCard {
            Layout.fillWidth: true
            Layout.preferredHeight: root.compactSize(185, 15)
            RowLayout {
                anchors.fill:parent;anchors.margins:16;spacing:18
                ColumnLayout {
                    Layout.fillWidth:true;Layout.preferredWidth:720;Layout.fillHeight:true;spacing:6
                    RowLayout { Layout.fillWidth:true
                        Text{text:"Хронология сеанса";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:18;font.weight:Font.Bold;Layout.fillWidth:true}
                        AppSelect{Layout.preferredWidth:160;model:["События осанки"];currentIndex:0}
                    }
                    SessionTimeline { Layout.fillWidth:true;Layout.fillHeight:true; postureKey: appState.postureKey }
                }
                Rectangle{Layout.fillHeight:true;width:1;color:Style.Theme.border}
                ColumnLayout {
                    Layout.preferredWidth:330;Layout.fillHeight:true;spacing:7
                    RowLayout{Layout.fillWidth:true;Text{text:"Последние события";color:Style.Theme.textPrimary;font.family:Style.Theme.fontFamily;font.pixelSize:15;font.weight:Font.Bold;Layout.fillWidth:true}Text{text:"Все";color:"#657095";font.family:Style.Theme.fontFamily;font.pixelSize:10}}
                    Repeater {
                        model: appState.recentEvents
                        delegate: RowLayout {
                            Layout.fillWidth:true;height:25;spacing:8
                            Rectangle{width:10;height:10;radius:5;color:Style.Theme.postureColor(modelData.key)}
                            Text{text:modelData.time;color:"#657095";font.family:Style.Theme.fontFamily;font.pixelSize:10;Layout.preferredWidth:42}
                            Text{text:modelData.label;color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:10;Layout.fillWidth:true}
                            Text{text:modelData.detail;color:Style.Theme.textSecondary;font.family:Style.Theme.fontFamily;font.pixelSize:10}
                        }
                    }
                }
            }
        }
    }
}
