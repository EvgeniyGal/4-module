import QtQuick

Item {
    id: root

    property real roll: 0
    property real pitch: 0
    property real yaw: 0
    property real smoothRoll: 0
    property real smoothPitch: 0
    property real pulse: 0

    Behavior on smoothRoll { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
    Behavior on smoothPitch { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

    onRollChanged: smoothRoll = roll
    onPitchChanged: smoothPitch = pitch

    Rectangle {
        anchors.fill: parent
        radius: 16
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#17324a" }
            GradientStop { position: 0.55; color: "#0f1c28" }
            GradientStop { position: 1.0; color: "#0a121a" }
        }
        border.color: "#33ffffff"
        border.width: 1

        // Distant haze bands
        Repeater {
            model: 5
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                y: parent.height * (0.35 + index * 0.1)
                height: 2
                color: Qt.rgba(0.55, 0.72, 0.82, 0.08 + index * 0.02)
            }
        }

        // Ground strip perspective
        Canvas {
            anchors.fill: parent
            opacity: 0.55
            onPaint: {
                const ctx = getContext("2d")
                const w = width
                const h = height
                ctx.reset()
                ctx.clearRect(0, 0, w, h)
                ctx.beginPath()
                ctx.moveTo(0, h)
                ctx.lineTo(w * 0.5, h * 0.42)
                ctx.lineTo(w, h)
                ctx.closePath()
                const g = ctx.createLinearGradient(0, h * 0.42, 0, h)
                g.addColorStop(0, "rgba(90,120,70,0.25)")
                g.addColorStop(1, "rgba(40,55,30,0.55)")
                ctx.fillStyle = g
                ctx.fill()
            }
            Component.onCompleted: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        // Flying plane silhouette
        Item {
            id: craft
            anchors.centerIn: parent
            anchors.verticalCenterOffset: root.smoothPitch * 1.6
            width: 220
            height: 120
            rotation: root.smoothRoll

            // Wing shadow
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 18
                width: 180
                height: 8
                radius: 4
                color: "#33000000"
                rotation: 0
            }

            Canvas {
                id: planeCanvas
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d")
                    const w = width
                    const h = height
                    const cx = w * 0.5
                    const cy = h * 0.52
                    ctx.reset()
                    ctx.clearRect(0, 0, w, h)

                    // fuselage
                    ctx.beginPath()
                    ctx.moveTo(cx - 70, cy)
                    ctx.quadraticCurveTo(cx - 20, cy - 10, cx + 55, cy - 4)
                    ctx.quadraticCurveTo(cx + 78, cy, cx + 55, cy + 8)
                    ctx.quadraticCurveTo(cx - 20, cy + 14, cx - 70, cy)
                    ctx.closePath()
                    ctx.fillStyle = "#d9e2ea"
                    ctx.fill()

                    // wing
                    ctx.beginPath()
                    ctx.moveTo(cx - 8, cy)
                    ctx.lineTo(cx - 95, cy + 18)
                    ctx.lineTo(cx - 20, cy + 6)
                    ctx.lineTo(cx + 8, cy + 4)
                    ctx.lineTo(cx + 95, cy + 18)
                    ctx.lineTo(cx + 14, cy)
                    ctx.closePath()
                    ctx.fillStyle = "#9eb4c6"
                    ctx.fill()

                    // tail
                    ctx.beginPath()
                    ctx.moveTo(cx - 62, cy - 2)
                    ctx.lineTo(cx - 78, cy - 28)
                    ctx.lineTo(cx - 54, cy - 4)
                    ctx.closePath()
                    ctx.fillStyle = "#b7c7d4"
                    ctx.fill()

                    // accent stripe
                    ctx.beginPath()
                    ctx.moveTo(cx - 40, cy + 1)
                    ctx.lineTo(cx + 48, cy - 1)
                    ctx.strokeStyle = "#2f8f7a"
                    ctx.lineWidth = 3
                    ctx.stroke()

                    // cockpit glass
                    ctx.beginPath()
                    ctx.ellipse(cx + 28, cy - 8, 22, 10)
                    ctx.fillStyle = "#4fc3e0"
                    ctx.fill()
                }
                Component.onCompleted: requestPaint()
            }

            // Prop blur
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 2
                anchors.right: parent.right
                anchors.rightMargin: 18
                width: 4
                height: 36 + 6 * Math.sin(root.pulse * 3)
                radius: 2
                color: "#88ffffff"
                rotation: (root.pulse * 420) % 360
                transformOrigin: Item.Center
            }
        }

        Text {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: 14
            text: "3D ATTITUDE"
            color: "#8aa0b4"
            font.pixelSize: 11
            font.bold: true
            font.letterSpacing: 1.2
        }

        Text {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 14
            text: "HDG " + root.yaw.toFixed(0) + "°"
            color: "#c5d6e4"
            font.pixelSize: 14
            font.bold: true
        }
    }
}
