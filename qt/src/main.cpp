#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QTimer>

#include "SerialBridge.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName(QStringLiteral("Nanit Attitude Servo"));
    QGuiApplication::setOrganizationName(QStringLiteral("Nanit"));

    SerialBridge bridge;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("serialBridge"), &bridge);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);

    engine.loadFromModule("AttitudeServo", "Main");

    QTimer::singleShot(800, &bridge, [&bridge]() {
        bridge.connectPort();
    });

    return app.exec();
}
