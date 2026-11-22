
import QtQuick
import "../theme" as Style

Item {
    id: root
    anchors.fill: parent
    z: 999
    opacity: 1

    signal finished()

    Rectangle {
        anchors.fill: parent
        color: Style.Theme.canvas
    }

    MouseArea {
        anchors.fill: parent
    }

    Item {
        id: composition
        width: 460
        height: 505
        anchors.centerIn: parent
        scale: Math.min(1, root.width / 490, root.height / 535)

        Item {
            id: emblem
            width: 360
            height: 360
            y: 0
            anchors.horizontalCenter: parent.horizontalCenter

            Item {
                id: rings
                anchors.fill: parent
                opacity: 0
                rotation: -65

                Rectangle {
                    anchors.centerIn: parent
                    width: 340
                    height: 340
                    radius: width / 2
                    color: "transparent"
                    border.width: 1.5
                    border.color: "#D8C9B6"
                    opacity: 0.75
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 270
                    height: 270
                    radius: width / 2
                    color: "transparent"
                    border.width: 1.2
                    border.color: "#E4B582"
                    opacity: 0.45
                }
            }

            Item {
                id: orangeDot
                width: 17
                height: 17

                property real angle: -150
                property real orbitRadius: 179

                x: emblem.width / 2
                   + orbitRadius * Math.cos(angle * Math.PI / 180)
                   - width / 2

                y: emblem.height / 2
                   + orbitRadius * Math.sin(angle * Math.PI / 180)
                   - height / 2

                opacity: 0

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "#E8A36C"
                }
            }

            Item {
                id: beigeDot
                width: 12
                height: 12

                property real angle: 240
                property real orbitRadius: 179

                x: emblem.width / 2
                   + orbitRadius * Math.cos(angle * Math.PI / 180)
                   - width / 2

                y: emblem.height / 2
                   + orbitRadius * Math.sin(angle * Math.PI / 180)
                   - height / 2

                opacity: 0

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "#B9A68D"
                }
            }

            Item {
                id: littleDot
                width: 9
                height: 9

                property real angle: -90
                property real orbitRadius: 141

                x: emblem.width / 2
                   + orbitRadius * Math.cos(angle * Math.PI / 180)
                   - width / 2

                y: emblem.height / 2
                   + orbitRadius * Math.sin(angle * Math.PI / 180)
                   - height / 2

                opacity: 0

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "#E1B77C"
                }
            }

            Item {
                id: badge
                anchors.centerIn: parent
                width: 218
                height: 218
                opacity: 0
                scale: 0.86

                property real peek: 0
                property real eyeOpen: 1

                onPeekChanged: catCanvas.requestPaint()
                onEyeOpenChanged: catCanvas.requestPaint()

                Canvas {
                    id: catCanvas
                    anchors.fill: parent
                    antialiasing: true

                    onPaint: {
                        var ctx = getContext("2d")

                        ctx.clearRect(0, 0, width, height)
                        ctx.save()
                        ctx.scale(width / 240, height / 240)

                        ctx.beginPath()
                        ctx.arc(120, 120, 114, 0, Math.PI * 2)
                        ctx.clip()

                        ctx.fillStyle = "#E1D5C3"
                        ctx.fillRect(0, 0, 240, 240)

                        ctx.save()

                        ctx.translate(
                            0,
                            (1 - badge.peek) * 142
                        )

                        ctx.beginPath()
                        ctx.moveTo(62, 215)
                        ctx.bezierCurveTo(60, 196, 65, 180, 77, 165)
                        ctx.lineTo(89, 125)
                        ctx.quadraticCurveTo(91, 121, 95, 127)
                        ctx.lineTo(111, 157)
                        ctx.quadraticCurveTo(120, 153, 129, 157)
                        ctx.lineTo(146, 127)
                        ctx.quadraticCurveTo(150, 121, 153, 126)
                        ctx.lineTo(166, 165)
                        ctx.bezierCurveTo(179, 179, 186, 198, 182, 215)
                        ctx.bezierCurveTo(179, 240, 151, 253, 120, 253)
                        ctx.bezierCurveTo(90, 253, 64, 242, 62, 215)
                        ctx.closePath()

                        ctx.fillStyle = "#171514"
                        ctx.fill()

                        ctx.save()

                        ctx.globalAlpha = Math.max(
                            0,
                            Math.min(1, (badge.peek - 0.48) / 0.34)
                        )

                        function drawEye(x) {
                            ctx.save()
                            ctx.translate(x, 194)

                            ctx.scale(
                                1,
                                Math.max(0.07, badge.eyeOpen)
                            )

                            ctx.beginPath()
                            ctx.arc(
                                0,
                                0,
                                12,
                                0,
                                Math.PI * 2
                            )

                            ctx.strokeStyle = "#DCA44D"
                            ctx.lineWidth = 5.5
                            ctx.stroke()

                            ctx.restore()
                        }

                        drawEye(96)
                        drawEye(145)

                        ctx.restore()
                        ctx.restore()
                        ctx.restore()
                    }
                }
            }
        }

        Column {
            id: textBlock
            anchors.horizontalCenter: parent.horizontalCenter
            y: 381
            spacing: 9
            opacity: 0

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "PostureFlow"
                font.family: "Segoe UI"
                font.pixelSize: 33
                font.weight: Font.Light
                font.letterSpacing: 1.2
                color: "#282321"
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Забота об осанке начинается здесь"
                font.family: "Segoe UI"
                font.pixelSize: 15
                color: "#857C72"
            }
        }

        Row {
            id: loadingDots
            anchors.horizontalCenter: parent.horizontalCenter
            y: 472
            spacing: 8
            opacity: 0

            Repeater {
                model: 3

                Rectangle {
                    width: 7
                    height: 7
                    radius: width / 2
                    color: "#BEA88D"
                    opacity: 0.3

                    SequentialAnimation on opacity {
                        running: true
                        loops: Animation.Infinite

                        PauseAnimation {
                            duration: index * 140
                        }

                        NumberAnimation {
                            from: 0.3
                            to: 1
                            duration: 350
                        }

                        NumberAnimation {
                            from: 1
                            to: 0.3
                            duration: 350
                        }

                        PauseAnimation {
                            duration: 240
                        }
                    }
                }
            }
        }
    }

    SequentialAnimation {
        id: startupAnimation
        running: true

        PauseAnimation {
            duration: 100
        }

        ParallelAnimation {
            NumberAnimation {
                target: rings
                property: "opacity"
                from: 0
                to: 1
                duration: 500
            }

            NumberAnimation {
                target: rings
                property: "rotation"
                from: -65
                to: 0
                duration: 1650
                easing.type: Easing.OutCubic
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 170
                }

                ParallelAnimation {
                    NumberAnimation {
                        target: badge
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: 500
                    }

                    NumberAnimation {
                        target: badge
                        property: "scale"
                        from: 0.86
                        to: 1
                        duration: 720
                        easing.type: Easing.OutBack
                    }
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 530
                }

                NumberAnimation {
                    target: badge
                    property: "peek"
                    from: 0
                    to: 1
                    duration: 1120
                    easing.type: Easing.OutCubic
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 240
                }

                ParallelAnimation {
                    NumberAnimation {
                        target: orangeDot
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: 300
                    }

                    NumberAnimation {
                        target: orangeDot
                        property: "angle"
                        from: -150
                        to: -20
                        duration: 1320
                        easing.type: Easing.OutCubic
                    }
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 340
                }

                ParallelAnimation {
                    NumberAnimation {
                        target: beigeDot
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: 300
                    }

                    NumberAnimation {
                        target: beigeDot
                        property: "angle"
                        from: 240
                        to: 148
                        duration: 1300
                        easing.type: Easing.OutCubic
                    }
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 410
                }

                ParallelAnimation {
                    NumberAnimation {
                        target: littleDot
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: 300
                    }

                    NumberAnimation {
                        target: littleDot
                        property: "angle"
                        from: -90
                        to: 95
                        duration: 1300
                        easing.type: Easing.OutCubic
                    }
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 1870
                }

                NumberAnimation {
                    target: badge
                    property: "eyeOpen"
                    from: 1
                    to: 0.07
                    duration: 100
                }

                NumberAnimation {
                    target: badge
                    property: "eyeOpen"
                    from: 0.07
                    to: 1
                    duration: 155
                }

                PauseAnimation {
                    duration: 250
                }

                NumberAnimation {
                    target: badge
                    property: "eyeOpen"
                    from: 1
                    to: 0.07
                    duration: 90
                }

                NumberAnimation {
                    target: badge
                    property: "eyeOpen"
                    from: 0.07
                    to: 1
                    duration: 145
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 1900
                }

                NumberAnimation {
                    target: textBlock
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 450
                }
            }

            SequentialAnimation {
                PauseAnimation {
                    duration: 2150
                }

                NumberAnimation {
                    target: loadingDots
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 350
                }
            }
        }

        PauseAnimation {
            duration: 800
        }

        NumberAnimation {
            target: root
            property: "opacity"
            from: 1
            to: 0
            duration: 480
            easing.type: Easing.InOutQuad
        }

        ScriptAction {
            script: root.finished()
        }
    }
}
