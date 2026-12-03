#include "SerialBridge.h"

#include <QDateTime>
#include <QSerialPortInfo>
#include <algorithm>

SerialBridge::SerialBridge(QObject *parent)
    : QObject(parent)
{
    connect(&m_port, &QSerialPort::readyRead, this, &SerialBridge::onReadyRead);
    connect(&m_port, &QSerialPort::errorOccurred, this, &SerialBridge::onErrorOccurred);

    m_watchdog.setInterval(1000);
    connect(&m_watchdog, &QTimer::timeout, this, &SerialBridge::onWatchdog);

    m_reconnect.setSingleShot(true);
    connect(&m_reconnect, &QTimer::timeout, this, [this]() {
        if (m_wantConnected && !m_port.isOpen()) {
            connectPort(m_preferredPort);
        }
    });

    refreshPorts();
}

bool SerialBridge::connected() const { return m_port.isOpen(); }
QString SerialBridge::portName() const { return m_portName; }
QStringList SerialBridge::availablePorts() const { return m_availablePorts; }
QString SerialBridge::statusText() const { return m_statusText; }
QString SerialBridge::mode() const { return m_mode; }
bool SerialBridge::imuOk() const { return m_imuOk; }
bool SerialBridge::hasReading() const { return m_hasReading; }
double SerialBridge::roll() const { return m_roll; }
double SerialBridge::pitch() const { return m_pitch; }
double SerialBridge::yaw() const { return m_yaw; }
double SerialBridge::ax() const { return m_ax; }
double SerialBridge::ay() const { return m_ay; }
double SerialBridge::az() const { return m_az; }
double SerialBridge::gx() const { return m_gx; }
double SerialBridge::gy() const { return m_gy; }
double SerialBridge::gz() const { return m_gz; }
double SerialBridge::temperature() const { return m_temperature; }
int SerialBridge::servoAngle() const { return m_servoAngle; }
int SerialBridge::manualServo() const { return m_manualServo; }
QVariantList SerialBridge::rollHistory() const { return m_rollHistory; }
QVariantList SerialBridge::pitchHistory() const { return m_pitchHistory; }

void SerialBridge::setManualServo(int value)
{
    value = std::clamp(value, 0, 180);
    if (m_manualServo == value) {
        return;
    }
    m_manualServo = value;
    emit manualChanged();
    if (m_mode.compare(QStringLiteral("MANUAL"), Qt::CaseInsensitive) == 0) {
        sendCommand(QStringLiteral("CMD:SERVO:%1").arg(m_manualServo));
    }
}

void SerialBridge::updateStatus(const QString &text)
{
    if (m_statusText == text) {
        return;
    }
    m_statusText = text;
    emit statusTextChanged();
}

QString SerialBridge::pickBestPort() const
{
    const auto infos = QSerialPortInfo::availablePorts();
    for (const QSerialPortInfo &info : infos) {
        if (!m_preferredPort.isEmpty() && info.portName() == m_preferredPort) {
            return info.portName();
        }
    }

    for (const QSerialPortInfo &info : infos) {
        const QString hay = (info.description() + QLatin1Char(' ')
                             + info.manufacturer() + QLatin1Char(' ')
                             + info.portName()).toLower();
        if (hay.contains(QLatin1String("arduino"))
            || hay.contains(QLatin1String("ch340"))
            || hay.contains(QLatin1String("usb serial"))
            || hay.contains(QLatin1String("mega"))
            || hay.contains(QLatin1String("nanit"))) {
            return info.portName();
        }
    }

    if (!m_availablePorts.isEmpty()) {
        return m_availablePorts.first();
    }
    return {};
}

void SerialBridge::refreshPorts()
{
    QStringList ports;
    const auto infos = QSerialPortInfo::availablePorts();
    for (const QSerialPortInfo &info : infos) {
        ports << info.portName();
    }
    ports.removeDuplicates();
    std::sort(ports.begin(), ports.end());

    if (ports != m_availablePorts) {
        m_availablePorts = ports;
        emit availablePortsChanged();
    }

    if (!m_port.isOpen()) {
        if (m_availablePorts.isEmpty()) {
            updateStatus(QStringLiteral("NO PORT"));
        } else if (!m_wantConnected) {
            updateStatus(QStringLiteral("disconnected"));
        }
    }
}

void SerialBridge::scheduleReconnect(int delayMs)
{
    if (!m_wantConnected) {
        return;
    }
    updateStatus(QStringLiteral("reconnecting…"));
    m_reconnect.start(delayMs);
}

bool SerialBridge::openPort(const QString &target)
{
    m_port.setPortName(target);
    m_port.setBaudRate(kBaudRate);
    m_port.setDataBits(QSerialPort::Data8);
    m_port.setParity(QSerialPort::NoParity);
    m_port.setStopBits(QSerialPort::OneStop);
    m_port.setFlowControl(QSerialPort::NoFlowControl);

    m_ignoreErrors = true;
    m_openedAtMs = QDateTime::currentMSecsSinceEpoch();
    m_lastTelemetryMs = 0;
    m_hasReading = false;

    if (!m_port.open(QIODevice::ReadWrite)) {
        m_ignoreErrors = false;
        updateStatus(QStringLiteral("open failed"));
        emit connectedChanged();
        return false;
    }

    m_port.setDataTerminalReady(false);
    m_port.setRequestToSend(false);
    m_port.clear(QSerialPort::AllDirections);
    m_port.clearError();
    m_buffer.clear();

    m_portName = target;
    m_preferredPort = target;
    updateStatus(target + QStringLiteral(" · booting…"));
    emit portNameChanged();
    emit connectedChanged();
    emit telemetryChanged();

    m_watchdog.start();

    QTimer::singleShot(kResetGraceMs, this, [this]() {
        m_ignoreErrors = false;
        if (m_port.isOpen()) {
            m_port.clearError();
            if (m_hasReading) {
                updateStatus(m_portName);
            } else {
                updateStatus(m_portName + QStringLiteral(" · waiting…"));
            }
        }
    });

    return true;
}

void SerialBridge::connectPort(const QString &portName)
{
    m_wantConnected = true;
    m_reconnect.stop();
    refreshPorts();

    QString target = portName.trimmed();
    if (target.isEmpty()) {
        target = pickBestPort();
    }
    if (target.isEmpty()) {
        updateStatus(QStringLiteral("NO PORT"));
        scheduleReconnect(1500);
        return;
    }

    if (m_port.isOpen()) {
        if (m_port.portName() == target) {
            updateStatus(target);
            return;
        }
        m_ignoreErrors = true;
        m_port.close();
        m_ignoreErrors = false;
    }

    if (!openPort(target)) {
        scheduleReconnect(1500);
    }
}

void SerialBridge::disconnectPort()
{
    m_wantConnected = false;
    m_reconnect.stop();
    m_watchdog.stop();
    m_ignoreErrors = true;
    if (m_port.isOpen()) {
        m_port.close();
    }
    m_ignoreErrors = false;
    m_buffer.clear();
    updateStatus(QStringLiteral("disconnected"));
    emit connectedChanged();
}

void SerialBridge::setMode(const QString &mode)
{
    const QString m = mode.trimmed().toUpper();
    if (m != QLatin1String("AUTO") && m != QLatin1String("MANUAL")) {
        return;
    }
    sendCommand(QStringLiteral("CMD:MODE:%1").arg(m));
    if (m == QLatin1String("MANUAL")) {
        sendCommand(QStringLiteral("CMD:SERVO:%1").arg(m_manualServo));
    }
}

void SerialBridge::calibrate()
{
    sendCommand(QStringLiteral("CMD:CALIB"));
}

void SerialBridge::centerServo()
{
    m_manualServo = 90;
    emit manualChanged();
    if (m_mode.compare(QStringLiteral("MANUAL"), Qt::CaseInsensitive) != 0) {
        sendCommand(QStringLiteral("CMD:MODE:MANUAL"));
    }
    sendCommand(QStringLiteral("CMD:SERVO:90"));
}

void SerialBridge::sendCommand(const QString &cmd)
{
    if (!m_port.isOpen()) {
        return;
    }
    const QByteArray payload = (cmd + QLatin1Char('\n')).toUtf8();
    m_port.write(payload);
    m_port.flush();
}

void SerialBridge::onReadyRead()
{
    m_buffer.append(m_port.readAll());

    while (true) {
        const int newline = m_buffer.indexOf('\n');
        if (newline < 0) {
            break;
        }

        QByteArray raw = m_buffer.left(newline);
        m_buffer.remove(0, newline + 1);
        raw.replace('\r', "");
        const QString line = QString::fromUtf8(raw).trimmed();
        if (!line.isEmpty()) {
            parseLine(line);
        }
    }
}

void SerialBridge::onErrorOccurred(QSerialPort::SerialPortError error)
{
    if (error == QSerialPort::NoError || error == QSerialPort::TimeoutError) {
        return;
    }

    if (m_ignoreErrors
        || error == QSerialPort::ResourceError
        || error == QSerialPort::PermissionError) {
        const qint64 age = QDateTime::currentMSecsSinceEpoch() - m_openedAtMs;
        if (m_ignoreErrors || age < kResetGraceMs) {
            m_port.clearError();
            return;
        }
    }

    const bool wasOpen = m_port.isOpen();
    if (wasOpen) {
        m_ignoreErrors = true;
        m_port.close();
        m_ignoreErrors = false;
    }
    m_watchdog.stop();
    emit connectedChanged();
    updateStatus(QStringLiteral("link lost"));
    scheduleReconnect(1000);
}

void SerialBridge::onWatchdog()
{
    refreshPorts();

    if (!m_wantConnected) {
        return;
    }

    if (!m_port.isOpen()) {
        scheduleReconnect(800);
        return;
    }

    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    if (m_lastTelemetryMs > 0 && (now - m_lastTelemetryMs) > kTelemetryTimeoutMs) {
        updateStatus(QStringLiteral("no telemetry · reopen"));
        m_ignoreErrors = true;
        m_port.close();
        m_ignoreErrors = false;
        emit connectedChanged();
        scheduleReconnect(1000);
    }
}

void SerialBridge::parseLine(const QString &line)
{
    // TEL:OK:1,MODE:AUTO,ROLL:..,PITCH:..,YAW:..,AX:..,...,SERVO:90
    if (!line.startsWith(QStringLiteral("TEL:"), Qt::CaseInsensitive)) {
        return;
    }

    QString mode = m_mode;
    bool imuOk = m_imuOk;
    double roll = m_roll;
    double pitch = m_pitch;
    double yaw = m_yaw;
    double ax = m_ax;
    double ay = m_ay;
    double az = m_az;
    double gx = m_gx;
    double gy = m_gy;
    double gz = m_gz;
    double temp = m_temperature;
    int servo = m_servoAngle;
    bool gotAttitude = false;

    const QString body = line.mid(4);
    const QStringList parts = body.split(',', Qt::SkipEmptyParts);
    for (const QString &part : parts) {
        const int colon = part.indexOf(':');
        if (colon < 0) {
            continue;
        }
        const QString key = part.left(colon).trimmed().toUpper();
        const QString val = part.mid(colon + 1).trimmed();

        auto asDouble = [&](double &out) {
            bool ok = false;
            const double parsed = val.toDouble(&ok);
            if (ok) {
                out = parsed;
            }
            return ok;
        };

        if (key == QLatin1String("OK")) {
            imuOk = (val == QLatin1String("1"));
        } else if (key == QLatin1String("MODE")) {
            mode = val.toUpper();
        } else if (key == QLatin1String("ROLL")) {
            if (asDouble(roll)) {
                gotAttitude = true;
            }
        } else if (key == QLatin1String("PITCH")) {
            asDouble(pitch);
        } else if (key == QLatin1String("YAW")) {
            asDouble(yaw);
        } else if (key == QLatin1String("AX")) {
            asDouble(ax);
        } else if (key == QLatin1String("AY")) {
            asDouble(ay);
        } else if (key == QLatin1String("AZ")) {
            asDouble(az);
        } else if (key == QLatin1String("GX")) {
            asDouble(gx);
        } else if (key == QLatin1String("GY")) {
            asDouble(gy);
        } else if (key == QLatin1String("GZ")) {
            asDouble(gz);
        } else if (key == QLatin1String("TEMP")) {
            asDouble(temp);
        } else if (key == QLatin1String("SERVO")) {
            servo = val.toInt();
        }
    }

    if (!gotAttitude) {
        return;
    }

    m_mode = mode;
    m_imuOk = imuOk;
    m_roll = roll;
    m_pitch = pitch;
    m_yaw = yaw;
    m_ax = ax;
    m_ay = ay;
    m_az = az;
    m_gx = gx;
    m_gy = gy;
    m_gz = gz;
    m_temperature = temp;
    m_servoAngle = servo;
    m_hasReading = true;
    m_lastTelemetryMs = QDateTime::currentMSecsSinceEpoch();
    updateStatus(m_portName);
    emit telemetryChanged();
    pushHistory(roll, pitch);
}

void SerialBridge::pushHistory(double roll, double pitch)
{
    m_rollHistory.append(roll);
    m_pitchHistory.append(pitch);
    while (m_rollHistory.size() > kHistoryMax) {
        m_rollHistory.removeFirst();
        m_pitchHistory.removeFirst();
    }
    emit historyChanged();
}
