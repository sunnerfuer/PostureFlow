import QtQuick
import "../theme" as Style

Rectangle {
    id: root
    implicitWidth: 42
    implicitHeight: 42
    radius: Math.min(width, height) / 2
    color: Style.Theme.lilacSoft
    readonly property string displayName: authService && authService.userId
        ? (authService.userName.trim() || authService.userEmail.trim() || "Пользователь")
        : "Гость"

    Image {
        id: photo
        anchors.fill: parent
        source: authService && authService.userId ? authService.avatarUrl : ""
        asynchronous: true
        cache: false
        mipmap: true
        fillMode: Image.PreserveAspectFit
        visible: status === Image.Ready
    }

    Text {
        visible: !photo.visible
        anchors.centerIn: parent
        text: root.displayName.charAt(0).toUpperCase()
        color: "#665080"
        font.family: Style.Theme.fontFamily
        font.pixelSize: Math.round(Math.min(root.width, root.height) * 0.44)
        font.weight: Font.DemiBold
    }
}
