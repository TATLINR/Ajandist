QT += core gui qml quick quickcontrols2 dbus multimedia

CONFIG += c++17 release
TARGET = ajandist
TEMPLATE = app

HEADERS += \
    src/backend.h \
    src/cli.h \
    src/fonts.h \
    src/sound.h \
    src/theme.h \
    src/translator.h

SOURCES += \
    src/main.cpp \
    src/backend.cpp \
    src/cli.cpp \
    src/fonts.cpp \
    src/sound.cpp \
    src/theme.cpp \
    src/translator.cpp

RESOURCES += src/resources.qrc
