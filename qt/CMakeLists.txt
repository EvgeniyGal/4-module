cmake_minimum_required(VERSION 3.21)

project(AttitudeServo VERSION 4.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core Gui Qml Quick SerialPort)

qt_standard_project_setup(REQUIRES 6.5)
qt_policy(SET QTP0004 NEW)

qt_add_executable(AttitudeServo
    src/main.cpp
    src/SerialBridge.cpp
    src/SerialBridge.h
)

qt_add_qml_module(AttitudeServo
    URI AttitudeServo
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/ArtificialHorizon.qml
        qml/PlaneView.qml
        qml/ServoGauge.qml
        qml/DataTape.qml
)

target_link_libraries(AttitudeServo
    PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Qml
        Qt6::Quick
        Qt6::SerialPort
)

set_target_properties(AttitudeServo PROPERTIES
    WIN32_EXECUTABLE TRUE
)

install(TARGETS AttitudeServo
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
