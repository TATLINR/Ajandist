QT += core gui quick quickcontrols2 testlib dbus multimedia core-private
CONFIG += c++17 testcase
TARGET = ajanda_tests
TEMPLATE = app

INCLUDEPATH += ../src

HEADERS += ../src/backend.h ../src/obstacletextlayout.h ../src/stickersheet.h ../src/cli.h ../src/sound.h ../src/theme.h ../src/translator.h
SOURCES += ajanda_tests.cpp ../src/backend.cpp ../src/obstacletextlayout.cpp ../src/stickersheet.cpp ../src/cli.cpp ../src/sound.cpp ../src/theme.cpp ../src/translator.cpp
RESOURCES += ../src/resources.qrc
