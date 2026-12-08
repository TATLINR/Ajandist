#include "cli.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFileInfo>
#include <QTextStream>
#include <QUrl>

int runCli(const QStringList &args, Backend &backend) {
    QTextStream out(stdout);
    QTextStream err(stderr);

    if (args.isEmpty())
        return 1;
    if (args.first() == "help") {
        out << "Usage: ajandist <command> [options]\n"
               "  export --json   Print every page, drawing and reminder as JSON\n"
               "  list --json     Print the list of page dates and reminders\n"
               "  import-stickers FILE...  Cut sticker sheets into the sticker library\n"
               "  help            Show this help\n";
        return 0;
    }
    if (args.first() == "import-stickers") {
        int total = 0;
        for (const QString &file : args.mid(1)) {
            const int count = backend.importStickerSheet(QUrl::fromLocalFile(QFileInfo(file).absoluteFilePath()));
            out << file << ": " << count << "\n";
            total += count;
        }
        return total > 0 ? 0 : 1;
    }
    if (!args.contains("--json")) {
        err << "ajandist: this command needs --json\n";
        return 1;
    }

    if (args.first() == "export") {
        out << backend.exportJson();
        return 0;
    }
    if (args.first() == "list") {
        QJsonObject result;
        QJsonArray dates;
        for (const QString &date : backend.pageDates())
            dates << date;
        result.insert("dates", dates);
        result.insert("reminders", QJsonArray::fromVariantList(backend.reminders()));
        out << QJsonDocument(result).toJson(QJsonDocument::Indented);
        return 0;
    }

    err << "ajandist: unknown command '" << args.first() << "'\n";
    return 1;
}
