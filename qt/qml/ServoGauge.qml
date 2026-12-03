import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    radius: 16
    color: "#121c26"
    border.color: "#33ffffff"

    property int servoAngle: 90
    property real roll: 0
    property string mode: "AUTO"
    property int manualServo: 90
    property bool enabledManual: false

    signal manualServoChanged(int value)
    signal centerRequested()

    property real needle: 90
    Behavior on needle { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    onServoAngleChanged: needle = servoAngle

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: "SERVO  MG90S"
                color: "#8aa0b4"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.1
            }
            Item { Layout.fillWidth: true }
            Label {
                text: mode === "AUTO" ? "FOLLOW ROLL (X)" : "MANUAL"
                color: mode === "AUTO" ? "#6ec8b8" : "#f4c95f"
                font.pixelSize: 11
                font.bold: true
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 150

            Canvas {
                id: gauge
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d")
                    const w = width
                    const h = height
                    const cx = w * 0.5
                    const cy = h * 0.78
                    const r = Math.min(w * 0.42, h * 0.7)
                    ctx.reset()
                    ctx.clearRect(0, 0, w, h)

                    // arc background
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, Math.PI, 0, false)
                    ctx.strokeStyle = "rgba(255,255,255,0.10)"
                    ctx.lineWidth = 14
                    ctx.lineCap = "round"
                    ctx.stroke()

                    // value arc 0..180
                    const a = Math.PI + (root.needle / 180) * Math.PI
                    ctx.beginPath()
                    ctx.arc(cx, cy, r, Math.PI, a, false)
                    ctx.strokeStyle = "#6ec8b8"
                    ctx.lineWidth = 14
                    ctx.lineCap = "round"
                    ctx.stroke()

                    // ticks
                    for (let i = 0; i <= 6; ++i) {
                        const t = Math.PI + (i / 6) * Math.PI
                        const x1 = cx + Math.cos(t) * (r - 22)
                        const y1 = cy + Math.sin(t) * (r - 22)
                        const x2 = cx + Math.cos(t) * (r - 8)
                        const y2 = cy + Math.sin(t) * (r - 8)
                        ctx.beginPath()
                        ctx.moveTo(x1, y1)
                        ctx.lineTo(x2, y2)
                        ctx.strokeStyle = "rgba(230,240,248,0.55)"
                        ctx.lineWidth = 2
                        ctx.stroke()
                    }

                    // needle
                    ctx.beginPath()
                    ctx.moveTo(cx, cy)
                    ctx.lineTo(cx + Math.cos(a) * (r - 28), cy + Math.sin(a) * (r - 28))
                    ctx.strokeStyle = "#f4c95f"
                    ctx.lineWidth = 3
                    ctx.lineCap = "round"
                    ctx.stroke()

                    ctx.beginPath()
                    ctx.arc(cx, cy, 7, 0, Math.PI * 2)
                    ctx.fillStyle = "#f4c95f"
                    ctx.fill()
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }

            Connections {
                target: root
                function onNeedleChanged() { gauge.requestPaint() }
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                text: root.servoAngle + "°"
                color: "#ecf2f8"
                font.pixelSize: 28
                font.bold: true
            }
        }

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Roll X  " + root.roll.toFixed(1) + "°  →  servo"
            color: "#9eb0c2"
            font.pixelSize: 12
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            enabled: root.enabledManual
            opacity: root.enabledManual ? 1 : 0.45

            Slider {
                id: servoSlider
                Layout.fillWidth: true
                from: 0
                to: 180
                stepSize: 1
                value: root.manualServo
                onMoved: root.manualServoChanged(Math.round(value))

                background: Rectangle {
                    x: servoSlider.leftPadding
                    y: servoSlider.topPadding + servoSlider.availableHeight / 2 - height / 2
                    implicitWidth: 200
                    implicitHeight: 6
                    width: servoSlider.availableWidth
                    height: 6
                    radius: 3
                    color: "#243040"
                    Rectangle {
                        width: servoSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 3
                        color: "#6ec8b8"
                    }
                }
                handle: Rectangle {
                    x: servoSlider.leftPadding + servoSlider.visualPosition * (servoSlider.availableWidth - width)
                    y: servoSlider.topPadding + servoSlider.availableHeight / 2 - height / 2
                    width: 18
                    height: 18
                    radius: 9
                    color: "#f4c95f"
                }
            }

            Rectangle {
                implicitWidth: 72
                implicitHeight: 32
                radius: 8
                color: "#1e2c3a"
                border.color: "#44ffffff"
                Label {
                    anchors.centerIn: parent
                    text: "CENTER"
                    color: "#dce6f0"
                    font.pixelSize: 11
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.centerRequested()
                }
            }
        }
    }
}
