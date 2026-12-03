import QtQuick

Item {
    id: root

    property real roll: 0
    property real pitch: 0
    property real smoothRoll: 0
    property real smoothPitch: 0
    property real pulse: 0
    property bool live: false

    Behavior on smoothRoll { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    Behavior on smoothPitch { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

    onRollChanged: smoothRoll = roll
    onPitchChanged: smoothPitch = pitch

    readonly property real pitchPx: Math.max(-70, Math.min(70, smoothPitch)) * 2.4

    Rectangle {
        id: dial
        anchors.fill: parent
        radius: width / 2
        clip: true
        color: "#0a1420"
        border.color: live ? "#6ec8b8" : "#3a4a5a"
        border.width: 3

        // Moving sky / ground world
        Item {
            id: world
            width: parent.width * 2.2
            height: parent.height * 2.2
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.pitchPx
            rotation: -root.smoothRoll

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.height * 0.5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#1a3f6e" }
                    GradientStop { position: 0.55; color: "#2f6fa8" }
                    GradientStop { position: 1.0; color: "#5aa4d4" }
                }
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * 0.5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#8a6a3a" }
                    GradientStop { position: 0.45; color: "#5c4324" }
                    GradientStop { position: 1.0; color: "#2e2214" }
                }
            }

            // Horizon line
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 3
                color: "#f2efe6"
            }

            // Pitch ladder
            Repeater {
                model: [-60, -40, -20, 20, 40, 60]
                delegate: Item {
                    width: parent.width
                    height: 1
                    y: parent.height * 0.5 - modelData * 2.4
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.abs(modelData) >= 40 ? 70 : 110
                        height: 2
                        color: "#ccffffff"
                    }
                    Text {
                        anchors.right: parent.horizontalCenter
                        anchors.rightMargin: 62
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.abs(modelData)
                        color: "#e8f0f8"
                        font.pixelSize: 11
                        font.family: "Segoe UI"
                    }
                    Text {
                        anchors.left: parent.horizontalCenter
                        anchors.leftMargin: 62
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.abs(modelData)
                        color: "#e8f0f8"
                        font.pixelSize: 11
                        font.family: "Segoe UI"
                    }
                }
            }
        }

        // Fixed aircraft symbol
        Item {
            anchors.centerIn: parent
            width: 160
            height: 40
            z: 5

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                radius: 7
                color: "transparent"
                border.color: "#f4c95f"
                border.width: 2
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.horizontalCenter
                anchors.rightMargin: 10
                width: 52
                height: 3
                color: "#f4c95f"
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.horizontalCenter
                anchors.leftMargin: 10
                width: 52
                height: 3
                color: "#f4c95f"
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.verticalCenter
                anchors.topMargin: 8
                width: 3
                height: 16
                color: "#f4c95f"
            }
        }

        // Bank angle ticks (fixed ring)
        Canvas {
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                const w = width
                const h = height
                const cx = w * 0.5
                const cy = h * 0.5
                const r = Math.min(w, h) * 0.46
                ctx.reset()
                ctx.clearRect(0, 0, w, h)
                ctx.translate(cx, cy)

                const marks = [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]
                for (let i = 0; i < marks.length; ++i) {
                    const a = (marks[i] - 90) * Math.PI / 180
                    const longMark = (marks[i] % 30 === 0)
                    const inner = r - (longMark ? 16 : 10)
                    ctx.beginPath()
                    ctx.moveTo(Math.cos(a) * inner, Math.sin(a) * inner)
                    ctx.lineTo(Math.cos(a) * r, Math.sin(a) * r)
                    ctx.strokeStyle = "rgba(230,240,248,0.75)"
                    ctx.lineWidth = longMark ? 2.2 : 1.2
                    ctx.stroke()
                }
            }
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        // Bank pointer
        Item {
            anchors.centerIn: parent
            width: parent.width
            height: parent.height
            rotation: -root.smoothRoll

            Canvas {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 10
                width: 18
                height: 14
                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    ctx.beginPath()
                    ctx.moveTo(width * 0.5, height)
                    ctx.lineTo(0, 0)
                    ctx.lineTo(width, 0)
                    ctx.closePath()
                    ctx.fillStyle = "#f4c95f"
                    ctx.fill()
                }
                Component.onCompleted: requestPaint()
            }
        }

        // Soft vignette
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.55; color: "#00000000" }
                GradientStop { position: 1.0; color: "#66000000" }
            }
        }
    }

    // Outer bezel
    Rectangle {
        anchors.fill: parent
        anchors.margins: -8
        z: -1
        radius: width / 2
        color: "#15202c"
        border.color: "#2c3c4c"
        border.width: 2
        opacity: 0.95
    }
}
