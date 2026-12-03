import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    radius: 16
    color: "#121c26"
    border.color: "#33ffffff"

    property real ax: 0
    property real ay: 0
    property real az: 1
    property real gx: 0
    property real gy: 0
    property real gz: 0
    property real temperature: 0
    property real roll: 0
    property real pitch: 0
    property real yaw: 0
    property bool imuOk: false
    property var rollHistory: []
    property var pitchHistory: []

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: "IMU TELEMETRY"
                color: "#8aa0b4"
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1.1
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                width: 10; height: 10; radius: 5
                color: root.imuOk ? "#48d28c" : "#dc5a5a"
            }
            Label {
                text: root.imuOk ? "MPU6050 LOCK" : "NO IMU"
                color: root.imuOk ? "#48d28c" : "#dc5a5a"
                font.pixelSize: 11
                font.bold: true
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: [
                    { k: "ROLL",  v: root.roll.toFixed(1) + "°",  c: "#6ec8b8" },
                    { k: "PITCH", v: root.pitch.toFixed(1) + "°", c: "#7eb6e8" },
                    { k: "YAW",   v: root.yaw.toFixed(1) + "°",   c: "#f4c95f" },
                    { k: "AX",    v: root.ax.toFixed(2) + " g",   c: "#c5d6e4" },
                    { k: "AY",    v: root.ay.toFixed(2) + " g",   c: "#c5d6e4" },
                    { k: "AZ",    v: root.az.toFixed(2) + " g",   c: "#c5d6e4" },
                    { k: "GX",    v: root.gx.toFixed(1) + " °/s", c: "#9eb0c2" },
                    { k: "GY",    v: root.gy.toFixed(1) + " °/s", c: "#9eb0c2" },
                    { k: "GZ",    v: root.gz.toFixed(1) + " °/s", c: "#9eb0c2" }
                ]
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: 10
                    color: "#0d1520"
                    border.color: "#22ffffff"

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.k
                            color: "#7a8fa3"
                            font.pixelSize: 10
                            font.bold: true
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.v
                            color: modelData.c
                            font.pixelSize: 15
                            font.bold: true
                        }
                    }
                }
            }
        }

        Label {
            text: "TEMP  " + root.temperature.toFixed(1) + " °C"
            color: "#9eb0c2"
            font.pixelSize: 12
        }

        // Attitude trend
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Canvas {
                id: chart
                anchors.fill: parent
                onPaint: {
                    const ctx = getContext("2d")
                    const w = width
                    const h = height
                    ctx.reset()
                    ctx.clearRect(0, 0, w, h)

                    ctx.fillStyle = "#0d1520"
                    ctx.beginPath()
                    const rr = 10
                    ctx.moveTo(rr, 0)
                    ctx.arcTo(w, 0, w, h, rr)
                    ctx.arcTo(w, h, 0, h, rr)
                    ctx.arcTo(0, h, 0, 0, rr)
                    ctx.arcTo(0, 0, w, 0, rr)
                    ctx.closePath()
                    ctx.fill()

                    // zero line
                    ctx.beginPath()
                    ctx.moveTo(8, h * 0.5)
                    ctx.lineTo(w - 8, h * 0.5)
                    ctx.strokeStyle = "rgba(255,255,255,0.12)"
                    ctx.lineWidth = 1
                    ctx.stroke()

                    function drawSeries(arr, color) {
                        if (!arr || arr.length < 2) return
                        const n = arr.length
                        ctx.beginPath()
                        for (let i = 0; i < n; ++i) {
                            const x = 8 + (w - 16) * (i / Math.max(1, n - 1))
                            const v = Math.max(-90, Math.min(90, arr[i]))
                            const y = h * 0.5 - (v / 90) * (h * 0.42)
                            if (i === 0) ctx.moveTo(x, y)
                            else ctx.lineTo(x, y)
                        }
                        ctx.strokeStyle = color
                        ctx.lineWidth = 2
                        ctx.stroke()
                    }

                    drawSeries(root.rollHistory, "#6ec8b8")
                    drawSeries(root.pitchHistory, "#7eb6e8")
                }
                Component.onCompleted: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }

            Connections {
                target: root
                function onRollHistoryChanged() { chart.requestPaint() }
                function onPitchHistoryChanged() { chart.requestPaint() }
            }

            Row {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 12
                Row {
                    spacing: 6
                    Rectangle { width: 10; height: 3; radius: 1; color: "#6ec8b8"; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: "roll"; color: "#8aa0b4"; font.pixelSize: 10 }
                }
                Row {
                    spacing: 6
                    Rectangle { width: 10; height: 3; radius: 1; color: "#7eb6e8"; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: "pitch"; color: "#8aa0b4"; font.pixelSize: 10 }
                }
            }
        }
    }
}
