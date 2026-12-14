// Ajandist — a dated planner with styled writing, drawings and reminders.

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QStandardPaths>
#include <QUrl>

#include "backend.h"
#include "cli.h"
#include "fonts.h"
#include "theme.h"
#include "translator.h"

namespace {
void copyMissingFiles(const QString &from, const QString &to) {
    const QDir source(from);
    if (!source.exists())
        return;
    QDir().mkpath(to);
    const QFileInfoList entries =
        source.entryInfoList(QDir::Files | QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QFileInfo &entry : entries) {
        const QString target = to + QLatin1Char('/') + entry.fileName();
        if (entry.isDir())
            copyMissingFiles(entry.absoluteFilePath(), target);
        else if (!QFile::exists(target))
            QFile::copy(entry.absoluteFilePath(), target);
    }
}

// The app used to be called ajanda; carry its pages and reminders over the
// first time Ajandist starts so the rename never loses the user's notes.
void migrateLegacyData() {
    const QString dataDir =
        QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    const QString legacyDir =
        QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
        + QStringLiteral("/ajanda");
    if (dataDir == legacyDir
        || QFile::exists(dataDir + QStringLiteral("/pages.json")))
        return;
    copyMissingFiles(legacyDir, dataDir);
}
} // namespace

int main(int argc, char *argv[]) {
    QStringList args;
    for (int i = 0; i < argc; ++i)
        args << QString::fromLocal8Bit(argv[i]);
    const bool headless = args.size() > 1 &&
                          (args.at(1) == "export" || args.at(1) == "list" || args.at(1) == "help"
                           || args.at(1) == "import-stickers");
    if (headless)
        qputenv("QT_QPA_PLATFORM", "offscreen");

#ifndef AJANDIST_VERSION
#define AJANDIST_VERSION "0.1.0"
#endif

    QGuiApplication app(argc, argv);
    app.setApplicationName("ajandist");
    app.setApplicationVersion(QStringLiteral(AJANDIST_VERSION));

    // Matches the window to ajandist.desktop, so the compositor (Wayland
    // app_id) and the launcher pick up the installed icon.
    app.setDesktopFileName("ajandist");
    QIcon appIcon = QIcon::fromTheme("ajandist");
    if (appIcon.isNull())
        appIcon = QIcon(":/icons/ajandist.png");
    app.setWindowIcon(appIcon);

    migrateLegacyData();

    // The writing styles must work on machines without these families, so the
    // fonts travel inside the binary and are registered before any QML loads.
    registerBundledFonts();

    QQuickStyle::setStyle("Material");

    // Installed before anything is translated, and every qsTr() binding is
    // re-evaluated when the Omarchy language changes.
    Translator translator;
    app.installTranslator(&translator);

    Theme theme;
    Backend backend;
    if (headless)
        return runCli(args.mid(1), backend);

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
