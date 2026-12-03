#pragma once

#include <QObject>
#include <QSerialPort>
#include <QStringList>
#include <QTimer>
#include <QVariantList>

class SerialBridge : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(QString portName READ portName NOTIFY portNameChanged)
    Q_PROPERTY(QStringList availablePorts READ availablePorts NOTIFY availablePortsChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)

    Q_PROPERTY(QString mode READ mode NOTIFY telemetryChanged)
    Q_PROPERTY(bool imuOk READ imuOk NOTIFY telemetryChanged)
    Q_PROPERTY(bool hasReading READ hasReading NOTIFY telemetryChanged)

    Q_PROPERTY(double roll READ roll NOTIFY telemetryChanged)
    Q_PROPERTY(double pitch READ pitch NOTIFY telemetryChanged)
    Q_PROPERTY(double yaw READ yaw NOTIFY telemetryChanged)

    Q_PROPERTY(double ax READ ax NOTIFY telemetryChanged)
    Q_PROPERTY(double ay READ ay NOTIFY telemetryChanged)
    Q_PROPERTY(double az READ az NOTIFY telemetryChanged)
    Q_PROPERTY(double gx READ gx NOTIFY telemetryChanged)
    Q_PROPERTY(double gy READ gy NOTIFY telemetryChanged)
    Q_PROPERTY(double gz READ gz NOTIFY telemetryChanged)
    Q_PROPERTY(double temperature READ temperature NOTIFY telemetryChanged)
    Q_PROPERTY(int servoAngle READ servoAngle NOTIFY telemetryChanged)

    Q_PROPERTY(int manualServo READ manualServo WRITE setManualServo NOTIFY manualChanged)
    Q_PROPERTY(QVariantList rollHistory READ rollHistory NOTIFY historyChanged)
    Q_PROPERTY(QVariantList pitchHistory READ pitchHistory NOTIFY historyChanged)

public:
    explicit SerialBridge(QObject *parent = nullptr);

    bool connected() const;
    QString portName() const;
    QStringList availablePorts() const;
    QString statusText() const;

    QString mode() const;
    bool imuOk() const;
    bool hasReading() const;

    double roll() const;
    double pitch() const;
    double yaw() const;
    double ax() const;
    double ay() const;
    double az() const;
    double gx() const;
    double gy() const;
    double gz() const;
    double temperature() const;
    int servoAngle() const;

    int manualServo() const;
    void setManualServo(int value);
    QVariantList rollHistory() const;
    QVariantList pitchHistory() const;

    Q_INVOKABLE void refreshPorts();
    Q_INVOKABLE void connectPort(const QString &portName = QString());
    Q_INVOKABLE void disconnectPort();
    Q_INVOKABLE void setMode(const QString &mode);
    Q_INVOKABLE void calibrate();
    Q_INVOKABLE void centerServo();

signals:
    void connectedChanged();
    void portNameChanged();
    void availablePortsChanged();
    void statusTextChanged();
    void telemetryChanged();
    void historyChanged();
    void manualChanged();

private slots:
    void onReadyRead();
    void onErrorOccurred(QSerialPort::SerialPortError error);
    void onWatchdog();

private:
    void parseLine(const QString &line);
    void pushHistory(double roll, double pitch);
    void sendCommand(const QString &cmd);
    QString pickBestPort() const;
    void scheduleReconnect(int delayMs = 1200);
    void updateStatus(const QString &text);
    bool openPort(const QString &target);

    QSerialPort m_port;
    QByteArray m_buffer;
    QStringList m_availablePorts;
    QString m_portName;
    QString m_statusText = QStringLiteral("disconnected");
    QString m_preferredPort;

    QTimer m_watchdog;
    QTimer m_reconnect;
    qint64 m_openedAtMs = 0;
    qint64 m_lastTelemetryMs = 0;
    bool m_wantConnected = false;
    bool m_ignoreErrors = false;

    QString m_mode = QStringLiteral("AUTO");
    bool m_imuOk = false;
    bool m_hasReading = false;

    double m_roll = 0.0;
    double m_pitch = 0.0;
    double m_yaw = 0.0;
    double m_ax = 0.0;
    double m_ay = 0.0;
    double m_az = 1.0;
    double m_gx = 0.0;
    double m_gy = 0.0;
    double m_gz = 0.0;
    double m_temperature = 0.0;
    int m_servoAngle = 90;
    int m_manualServo = 90;

    QVariantList m_rollHistory;
    QVariantList m_pitchHistory;

    static constexpr int kHistoryMax = 120;
    static constexpr int kBaudRate = 9600;
    static constexpr int kResetGraceMs = 3500;
    static constexpr int kTelemetryTimeoutMs = 4000;
};
