import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    width: 1280
    height: 820
    visible: true
    title: "Nanit Attitude · Module 4"
    color: "#071018"

    property real pulse: 0
    property real displayRoll: 0
    property real displayPitch: 0
    property real displayYaw: 0

    Timer {
        interval: 16
        running: true
        repeat: true
        onTriggered: {
            pulse = (pulse + 0.05) % (Math.PI * 2)
            displayRoll += (serialBridge.roll - displayRoll) * 0.22
            displayPitch += (serialBridge.pitch - displayPitch) * 0.22
            displayYaw += (serialBridge.yaw - displayYaw) * 0.18
        }
    }

    // Atmospheric background
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b1a28" }
            GradientStop { position: 0.45; color: "#0a141e" }
            GradientStop { position: 1.0; color: "#060b11" }
        }
    }

    // Soft radial glow behind horizon
    Rectangle {
        width: 620
        height: 620
        radius: 310
        anchors.left: parent.left
        anchors.leftMargin: 40
        anchors.verticalCenter: parent.verticalCenter
        color: serialBridge.imuOk ? "#14324a" : "#1a2028"
        opacity: 0.35 + 0.08 * Math.sin(pulse)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 22
        spacing: 16

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            ColumnLayout {
                spacing: 2
                Label {
                    text: "NANIT"
                    color: "#6ec8b8"
                    font.pixelSize: 13
                    font.bold: true
                    font.letterSpacing: 4
                }
                Label {
                    text: "ATTITUDE  FLIGHT  DECK"
                    color: "#e8f0f6"
                    font.pixelSize: 26
                    font.bold: true
                    font.letterSpacing: 1.5
                }
                Label {
                    text: "MPU6050 · P9_1 SCL / P9_2 SDA  ·  MG90S · P4_2 follows roll (X)"
                    color: "#7a92a8"
                    font.pixelSize: 12
                }
            }

            Item { Layout.fillWidth: true }

            // Mode switch
            Rectangle {
                implicitWidth: modeRow.implicitWidth + 18
                implicitHeight: 40
                radius: 10
                color: "#13202c"
                border.color: "#33ffffff"

                Row {
                    id: modeRow
                    anchors.centerIn: parent
                    spacing: 6
                    Repeater {
                        model: ["AUTO", "MANUAL"]
                        delegate: Rectangle {
                            width: modeLbl.implicitWidth + 22
                            height: 28
                            radius: 8
                            color: serialBridge.mode === modelData ? "#1f3d3a" : "transparent"
                            border.color: serialBridge.mode === modelData ? "#6ec8b8" : "#00000000"
                            Label {
                                id: modeLbl
                                anchors.centerIn: parent
                                text: modelData
                                color: serialBridge.mode === modelData ? "#e8f0f6" : "#7a92a8"
                                font.pixelSize: 12
                                font.bold: serialBridge.mode === modelData
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: serialBridge.setMode(modelData)
                            }
                        }
                    }
                }
            }

            Rectangle {
                implicitWidth: 100
                implicitHeight: 40
                radius: 10
                color: "#13202c"
                border.color: "#33ffffff"
                Label {
                    anchors.centerIn: parent
                    text: "CALIBRATE"
                    color: "#dce6f0"
                    font.pixelSize: 12
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: serialBridge.calibrate()
                }
            }

            Rectangle {
                implicitWidth: portRow.implicitWidth + 28
                implicitHeight: 40
                radius: 10
                color: "#13202c"
                border.color: "#33ffffff"
                Row {
                    id: portRow
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        width: 10; height: 10; radius: 5
                        anchors.verticalCenter: parent.verticalCenter
                        color: serialBridge.connected
                               ? (serialBridge.hasReading ? "#48d28c" : "#f4c95f")
                               : "#dc5a5a"
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: serialBridge.statusText
                        color: "#d2dce6"
                        font.pixelSize: 12
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        serialBridge.refreshPorts()
                        serialBridge.connectPort()
                    }
                }
            }
        }

        // Main instruments
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 18

            // Left: artificial horizon + plane
            ColumnLayout {
                Layout.preferredWidth: 560
                Layout.fillHeight: true
                spacing: 16

                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 360

                    ArtificialHorizon {
                        id: horizon
                        width: Math.min(parent.width * 0.72, parent.height)
                        height: width
                        anchors.centerIn: parent
                        roll: root.displayRoll
                        pitch: root.displayPitch
                        pulse: root.pulse
                        live: serialBridge.hasReading && serialBridge.imuOk
                    }
                }

                PlaneView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    roll: root.displayRoll
                    pitch: root.displayPitch
                    yaw: root.displayYaw
                    pulse: root.pulse
                }
            }

            // Right: servo + telemetry
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                ServoGauge {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 280
                    servoAngle: serialBridge.servoAngle
                    roll: serialBridge.roll
                    mode: serialBridge.mode
                    manualServo: serialBridge.manualServo
                    enabledManual: serialBridge.mode === "MANUAL"
                    onManualServoChanged: (v) => serialBridge.manualServo = v
                    onCenterRequested: serialBridge.centerServo()
                }

                DataTape {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    ax: serialBridge.ax
                    ay: serialBridge.ay
                    az: serialBridge.az
                    gx: serialBridge.gx
                    gy: serialBridge.gy
                    gz: serialBridge.gz
                    temperature: serialBridge.temperature
                    roll: serialBridge.roll
                    pitch: serialBridge.pitch
                    yaw: serialBridge.yaw
                    imuOk: serialBridge.imuOk
                    rollHistory: serialBridge.rollHistory
                    pitchHistory: serialBridge.pitchHistory
                }
            }
        }

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            text: "Serial 9600 · R reconnect · C calibrate · M mode · Arduino sketch (NanitLib, no PlatformIO) · Qt / QML"
            color: "#5f7388"
            font.pixelSize: 12
        }
    }

    Shortcut { sequences: ["R"]; onActivated: { serialBridge.refreshPorts(); serialBridge.connectPort() } }
    Shortcut { sequences: ["C"]; onActivated: serialBridge.calibrate() }
    Shortcut { sequences: ["M"]; onActivated: serialBridge.setMode(serialBridge.mode === "MANUAL" ? "AUTO" : "MANUAL") }
    Shortcut { sequences: ["Space"]; onActivated: serialBridge.centerServo() }
}
