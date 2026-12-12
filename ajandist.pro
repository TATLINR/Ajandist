QT += core gui qml quick quickcontrols2 dbus multimedia core-private

CONFIG += c++17 release
TARGET = ajandist
TEMPLATE = app

HEADERS += \
    src/backend.h src/stickersheet.h \
    src/obstacletextlayout.h \
    src/cli.h \
    src/fonts.h \
    src/sound.h \
    src/theme.h \
    src/translator.h

SOURCES += \
    src/main.cpp \
    src/backend.cpp src/stickersheet.cpp \
    src/obstacletextlayout.cpp \
    src/cli.cpp \
    src/fonts.cpp \
    src/sound.cpp \
    src/theme.cpp \
    src/translator.cpp

RESOURCES += src/resources.qrc
