import QtQuick
import "../theme" as Style

// Shared avatar. The next stage can add a real image source here.
Rectangle {
    id: root
    implicitWidth: 42
    implicitHeight: 42
    radius: Math.min(width, height) / 2
    color: Style.Theme.lilacSoft
    readonly property string displayName: authService && authService.userId
        ? (authService.userName.trim() || authService.userEmail.trim() || "Пользователь")
        : "Гость"

    Text {
        anchors.centerIn: parent
        text: root.displayName.charAt(0).toUpperCase()
        color: "#665080"
        font.family: Style.Theme.fontFamily
        font.pixelSize: Math.round(Math.min(root.width, root.height) * 0.44)
        font.weight: Font.DemiBold
    }
}
