import QtQuick
import QtQuick.Controls
import QtCore
import QtMultimedia
import "../theme" as Style

Rectangle {
    id: root

    property string postureKey: "good"
    property bool skeletonVisible: true
    property bool live: true
    property bool framingGuide: false
    property bool mirrored: false
    property string cameraError: ""
    property bool userApprovedCamera: false
    property bool permissionAsked: false
    property bool permissionPromptVisible: false
    property string pendingAction: "" // "start" or "resume", before camera becomes active
    // Watch the actual session state, including End pressed while paused.
    readonly property string sessionState: appState.monitoringState

    readonly property bool trackPose: live && webcamCamera.active && sessionState === "active" && cameraError === ""
    onTrackPoseChanged: {
        if (live && posePipeline) posePipeline.setSink(trackPose ? videoOutput.videoSink : null)
    }

    signal skeletonToggled(bool checked)
    signal accessDenied()

    readonly property bool cameraAvailable: devices.videoInputs.length > 0

    radius: 18
    color: "#1C1C26"
    clip: true

    function requestStart() {
        if (root.sessionState !== "not_started" || root.pendingAction !== "")
            return
        root.cameraError = ""
        root.pendingAction = "start"
        root.updateCamera()
    }

    function requestResume() {
        if (root.sessionState !== "paused" || root.pendingAction !== "")
            return
        root.cameraError = ""
        root.pendingAction = "resume"
        root.updateCamera()
    }

    function updateCamera() {
        // Starting and resuming require a running camera FIRST.
        // Once active, the AppState creates/resumes the SQLite session.
        var needsCamera = root.live
                          && (root.pendingAction !== ""
                              || root.sessionState === "active")

        if (!needsCamera) {
            if (root.live && posePipeline) posePipeline.setSink(null)
            webcamCamera.stop()
            root.permissionPromptVisible = false
            if (root.sessionState === "not_started") {
                root.userApprovedCamera = false
                root.permissionAsked = false
            }
            return
        }

        if (!root.cameraAvailable) {
            root.pendingAction = ""
            webcamCamera.stop()
            root.cameraError = "Веб-камера не обнаружена"
            return
        }

        if (!root.userApprovedCamera) {
            webcamCamera.stop()
            if (root.visible && !root.permissionAsked) {
                root.permissionAsked = true
                root.permissionPromptVisible = true
            }
            return
        }

        if (systemCameraPermission.status === Qt.PermissionStatus.Granted) {
            root.cameraError = ""
            if (webcamCamera.active) {
                if (root.pendingAction !== "")
                    root.cameraActivated()
            } else {
                webcamCamera.start()
            }
        } else if (systemCameraPermission.status === Qt.PermissionStatus.Undetermined) {
            webcamCamera.stop()
            systemCameraPermission.request()
        } else {
            root.pendingAction = ""
            webcamCamera.stop()
            root.cameraError = "Доступ к камере запрещён в настройках системы"
        }
    }

    function cameraActivated() {
        appState.setCameraReady(true)
        var action = root.pendingAction
        root.pendingAction = ""
        if (action === "start" && root.sessionState === "not_started") {
            appState.startMonitoring()
        } else if (action === "resume" && root.sessionState === "paused") {
            appState.resumeMonitoring()
        }
        // If SQLite failed to create the session, don't keep the camera running.
        Qt.callLater(root.updateCamera)
    }

    function allowCamera() {
        root.permissionPromptVisible = false
        root.userApprovedCamera = true
        root.updateCamera()
    }

    function denyCamera() {
        root.permissionPromptVisible = false
        root.userApprovedCamera = false
        root.permissionAsked = false
        root.pendingAction = ""
        webcamCamera.stop()
        root.accessDenied()
        root.updateCamera()
    }

    Connections {
        target: appState

        function onCameraStartRequested() {
            root.requestStart()
        }

        function onCameraResumeRequested() {
            root.requestResume()
        }
    }

    CameraPermission {
        id: systemCameraPermission
        onStatusChanged: {
            if (root.userApprovedCamera)
                root.updateCamera()
        }
    }

    MediaDevices {
        id: devices
        onVideoInputsChanged: root.updateCamera()
    }

    CaptureSession {
        id: captureSession
        camera: Camera {
            id: webcamCamera
            cameraDevice: devices.defaultVideoInput

            onActiveChanged: {
                if (webcamCamera.active) {
                    root.cameraActivated()
                } else {
                    appState.setCameraReady(false)
                }
            }

            onErrorOccurred: function(error, errorString) {
                root.cameraError = errorString
                root.pendingAction = ""
                webcamCamera.stop()
                appState.setCameraReady(false)
            }
        }
        videoOutput: videoOutput
    }

    VideoOutput {
        id: videoOutput
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectFit

        Canvas {
            x: videoOutput.contentRect.x
            y: videoOutput.contentRect.y
            width: videoOutput.contentRect.width
            height: videoOutput.contentRect.height
            visible: root.trackPose && root.skeletonVisible
            readonly property var points: posePipeline ? posePipeline.points : []
            readonly property var edges: [[7,0],[0,8],[11,12],[11,13],[13,15],
                                          [12,14],[14,16],[11,23],[12,24],[23,24]]
            onPointsChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.lineCap = "round"
                ctx.beginPath()
                for (const [a, b] of edges) {
                    if (!points[a] || !points[b]) continue
                    ctx.moveTo(points[a].x * width, points[a].y * height)
                    ctx.lineTo(points[b].x * width, points[b].y * height)
                }
                ctx.strokeStyle = Style.Theme.sidebar
                ctx.lineWidth = 3.5
                ctx.stroke()
                ctx.lineWidth = 2
                ctx.strokeStyle = Style.Theme.lilac
                ctx.stroke()
                ctx.fillStyle = Style.Theme.lime
                for (const i of [0,7,8,11,12,13,14,15,16,23,24]) {
                    const p = points[i]
                    if (!p) continue
                    ctx.beginPath()
                    ctx.arc(p.x * width, p.y * height, 3, 0, Math.PI * 2)
                    ctx.fill()
                }
            }
        }
        transform: Scale {
            origin.x: videoOutput.width / 2
            xScale: root.mirrored ? -1 : 1
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#1C1C26"
        radius: root.radius
        visible: !webcamCamera.active || root.cameraError !== ""

        Column {
            width: parent.width - 48
            anchors.centerIn: parent
            spacing: 10

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.family: Style.Theme.fontFamily
                font.pixelSize: 17
                color: "white"
                text: root.cameraError !== ""
                      ? "Ошибка камеры: " + root.cameraError
                      : (!root.cameraAvailable
                         ? "Веб-камера не обнаружена"
                         : (!root.live
                            ? "Камера выключена или сеанс на паузе"
                            : "Подключение к веб-камере..."))
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.family: Style.Theme.fontFamily
                font.pixelSize: 12
                color: "#B9B8C2"
                text: "Предпросмотр без записи видео"
            }
        }
    }

    Canvas {
        anchors.fill: parent
        visible: root.framingGuide && webcamCamera.active

        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.strokeStyle = "#C9B6F4"
            ctx.lineWidth = 3
            ctx.lineCap = "round"
            var x = width * 0.20
            var y = height * 0.24
            var w = width * 0.60
            var h = height * 0.61
            var l = 34
            function line(x1, y1, x2, y2) {
                ctx.beginPath()
                ctx.moveTo(x1, y1)
                ctx.lineTo(x2, y2)
                ctx.stroke()
            }
            line(x, y, x + l, y)
            line(x, y, x, y + l)
            line(x + w, y, x + w - l, y)
            line(x + w, y, x + w, y + l)
            line(x, y + h, x + l, y + h)
            line(x, y + h, x, y + h - l)
            line(x + w, y + h, x + w - l, y + h)
            line(x + w, y + h, x + w, y + h - l)
        }
    }

    Rectangle {
        visible: root.live && webcamCamera.active && !root.framingGuide
        x: 12
        y: 12
        width: 68
        height: 32
        radius: 10
        color: "#DD292825"

        Row {
            anchors.centerIn: parent
            spacing: 7
            Rectangle {
                width: 8
                height: 8
                radius: 4
                color: Style.Theme.lime
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "ЭФИР"
                color: "white"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }
    }

    Rectangle {
        visible: webcamCamera.active && !root.framingGuide
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        width: 165
        height: 32
        radius: 10
        color: "#DD292825"

        Text {
            anchors.centerIn: parent
            text: root.skeletonVisible && posePipeline ? posePipeline.status : "Скелет скрыт"
            color: "white"
            font.family: Style.Theme.fontFamily
            font.pixelSize: 11
        }
    }

    Rectangle {
        visible: webcamCamera.active && !root.framingGuide
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 34
        color: "#9925231F"

        Row {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 8

            Text {
                text: root.cameraAvailable ? devices.defaultVideoInput.description : "Камера"
                color: "white"
                elide: Text.ElideRight
                width: parent.width - 105
                font.family: Style.Theme.fontFamily
                font.pixelSize: 11
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: "Локально"
                color: "white"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 11
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    Popup {
        id: cameraPermissionPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(460, parent ? parent.width - 32 : 460)
        height: 225
        padding: 24
        modal: true
        focus: true
        closePolicy: Popup.NoAutoClose
        visible: root.permissionPromptVisible

        background: Rectangle {
            color: "#FFFFFF"
            radius: 18
            border.width: 1
            border.color: "#E7E3EB"
        }

        contentItem: Column {
            spacing: 15

            Text {
                width: parent.width
                text: "Разрешить доступ к веб-камере?"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 19
                font.weight: Font.Bold
                color: "#20202A"
                wrapMode: Text.WordWrap
            }

            Text {
                width: parent.width
                text: "PostureFlow будет использовать камеру для мониторинга осанки. Видео отображается только локально и не записывается"
                font.family: Style.Theme.fontFamily
                font.pixelSize: 12
                color: "#626273"
                wrapMode: Text.WordWrap
            }

            Row {
                width: parent.width
                height: 42
                spacing: 12

                Rectangle {
                    id: denyButton
                    width: (parent.width - parent.spacing) / 2
                    height: 42
                    radius: 12
                    activeFocusOnTab: true
                    color: denyMouse.pressed ? "#E8E3E8"
                           : denyMouse.containsMouse ? "#EEEAF0" : "#F4F2F3"
                    border.width: 1
                    border.color: activeFocus ? "#A99BB6" : "#DEDAE2"

                    Behavior on color {
                        ColorAnimation { duration: 130 }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "Запретить"
                        color: "#282321"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.Medium
                    }

                    MouseArea {
                        id: denyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.denyCamera()
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return ||
                            event.key === Qt.Key_Enter ||
                            event.key === Qt.Key_Space) {
                            root.denyCamera()
                            event.accepted = true
                        }
                    }
                }

                Rectangle {
                    id: allowButton
                    width: (parent.width - parent.spacing) / 2
                    height: 42
                    radius: 12
                    activeFocusOnTab: true
                    color: allowMouse.pressed ? "#8FB170"
                           : allowMouse.containsMouse ? "#9DBF80" : "#A9C98C"
                    border.width: activeFocus ? 2 : 0
                    border.color: "#63864C"

                    Behavior on color {
                        ColorAnimation { duration: 130 }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "Разрешить"
                        color: "#20291B"
                        font.family: Style.Theme.fontFamily
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }

                    MouseArea {
                        id: allowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.allowCamera()
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Return ||
                            event.key === Qt.Key_Enter ||
                            event.key === Qt.Key_Space) {
                            root.allowCamera()
                            event.accepted = true
                        }
                    }
                }
            }
        }
    }

    onLiveChanged: updateCamera()
    onSessionStateChanged: updateCamera()
    onVisibleChanged: {
        // Navigation hides only the preview.  The approved camera stays on.
        // An unanswered dialog is postponed until the user returns.
        if (!root.visible && root.permissionPromptVisible) {
            root.permissionPromptVisible = false
            root.permissionAsked = false
        }
        if (root.visible)
            root.updateCamera()
    }
    Component.onCompleted: updateCamera()
    Component.onDestruction: {
        if (live && posePipeline) posePipeline.setSink(null)
        webcamCamera.stop()
    }
}
