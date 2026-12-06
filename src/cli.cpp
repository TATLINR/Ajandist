#include "cli.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QTextStream>

int runCli(const QStringList &args, const Backend &backend) {
    QTextStream out(stdout);
    QTextStream err(stderr);

    if (args.isEmpty())
        return 1;
    if (args.first() == "help") {
        out << "Usage: ajandist <command> [options]\n"
               "  export --json   Print every page, drawing and reminder as JSON\n"
               "  list --json     Print the list of page dates and reminders\n"
               "  help            Show this help\n";
        return 0;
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
