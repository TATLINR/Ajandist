#include "backend.h"
#include "stickersheet.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QColor>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonValue>
#include <QLocale>
#include <QQuickTextDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextCharFormat>
#include <QTextCursor>
#include <QTextDocument>
#include <QDirIterator>
#include <QFileInfo>
#include <QImageReader>
#include <QUrl>
#include <QUuid>
#include <QtCore/private/qzipreader_p.h>
#include <QtCore/private/qzipwriter_p.h>

namespace {
constexpr int kSlotCount = 13; // 08:00 through 20:00

QStringList emptySlots() {
    QStringList result;
    for (int i = 0; i < kSlotCount; ++i)
        result << QString();
    return result;
}

// Plain notes stay plain; only a document with explicit coloured runs is
// stored as HTML, so ordinary writing remains readable in the JSON file.
QString storedText(const QTextDocument *doc) {
    const QString html = doc->toHtml();
    const bool hasColor = html.contains(QStringLiteral("color:#"))
                          || html.contains(QStringLiteral("color:rgb"));
    return hasColor ? html : doc->toPlainText();
}

void applyStoredText(QTextDocument *doc, const QString &value) {
    if (Qt::mightBeRichText(value))
        doc->setHtml(value);
    else
        doc->setPlainText(value);
}
} // namespace

static const QStringList &knownLabels() {
    static const QStringList labels{"important", "work", "personal", "health", "family", "idea"};
    return labels;
}

static bool pageIsUsed(const QJsonObject &page) {
    if (!page.value("text").toString().trimmed().isEmpty()
        || !page.value("strokes").toArray().isEmpty()
        || !page.value("todos").toArray().isEmpty()
        || !page.value("stickers").toArray().isEmpty()
        || !page.value("images").toArray().isEmpty()
        || !page.value("notes").toArray().isEmpty())
        return true;
    for (const QJsonValue &slot : page.value("slots").toArray())
        if (!slot.toString().trimmed().isEmpty())
            return true;
    return false;
}

Backend::Backend(const QString &dataDirectory, QObject *parent)
    : QObject(parent),
      m_rootDirectory(dataDirectory.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation)
                                              : dataDirectory),
      m_date(QDate::currentDate()),
      m_slots(emptySlots()),
      m_sound(dataDirectory.isEmpty() ? QString() : dataDirectory) {
    QDir().mkpath(m_rootDirectory);
    loadNotebooks();
    m_dataDirectory = notebookDirectory(m_notebookId);
    QDir().mkpath(m_dataDirectory);
    load();
    loadPage();

    // Typing saves after a pause, so a keystroke does not rewrite the file.
    m_saveTimer.setSingleShot(true);
    m_saveTimer.setInterval(250);
    connect(&m_saveTimer, &QTimer::timeout, this, &Backend::savePage);

    // A one-second tick keeps reminders honest across sleep/resume and makes
    // firing independent of how the reminder was added.
    m_reminderTimer.setInterval(1000);
    connect(&m_reminderTimer, &QTimer::timeout, this, &Backend::checkReminders);
    m_reminderTimer.start();
    checkReminders();
}

QString Backend::longDate() const {
    QString text = QLocale().toString(m_date, QLocale::LongFormat);
    if (!text.isEmpty())
        text[0] = text[0].toUpper();
    return text;
}

QVariantList Backend::slotTexts() const {
    QVariantList result;
    for (const QString &slot : m_slots)
        result << slot;
    return result;
}

QString Backend::exportJson() const {
    QJsonObject root;
    root.insert("cover", m_cover);
    root.insert("pages", m_pages);
    root.insert("reminders", QJsonArray::fromVariantList(m_reminders));
    return QString::fromUtf8(QJsonDocument(root).toJson(QJsonDocument::Indented));
}

QStringList Backend::defaultReminder() const {
    const QDateTime when = QDateTime::currentDateTime().addSecs(3600);
    return {when.toString("yyyy-MM-dd"), when.toString("HH:mm")};
}

QDate Backend::coverYearStart() const
{
    int year = m_cover.value("year").toString().toInt();
    if (year < 2026)
        year = QDate::currentDate().year();
    return QDate(year, 1, 1);
}

QDate Backend::coverYearEnd() const
{
    return coverYearStart().addYears(1).addDays(-1);
}

void Backend::setDate(const QString &isoDate) {
    QDate date = QDate::fromString(isoDate, Qt::ISODate);
    if (!date.isValid())
        return;
    // The notebook covers only the year chosen on the cover.
    if (date < coverYearStart()) {
        showCover();
        return;
    }
    if (date > coverYearEnd())
        date = coverYearEnd();
    const bool wasCover = m_coverMode;
    if (wasCover) {
        m_coverMode = false;
        lockCoverYear();
        emit coverModeChanged();
    }
    const bool changed = date != m_date;
    if (!changed && !wasCover)
        return;
    savePage();
    m_date = date;
    loadPage();
    emit dateChanged();
    if (changed || wasCover)
        playPageSound();
}

void Backend::stepDay(int delta) {
    // The cover is the page before the planner's first day: turning back from
    // 1 January returns to it, and the last day cannot turn into a new year.
    if (m_coverMode) {
        if (delta > 0)
            openNotebook();
        return;
    }
    if (delta < 0 && m_date <= coverYearStart()) {
        showCover();
        return;
    }
    if (delta > 0 && m_date >= coverYearEnd())
        return;
    setDate(m_date.addDays(delta).toString(Qt::ISODate));
}

void Backend::goToday() {
    QDate today = QDate::currentDate();
    if (today < coverYearStart())
        today = coverYearStart();
    if (today > coverYearEnd())
        today = coverYearEnd();
    setDate(today.toString(Qt::ISODate));
}

void Backend::showCover() {
    if (m_coverMode)
        return;
    savePage();
    m_coverMode = true;
    emit coverModeChanged();
}

void Backend::lockCoverYear() {
    if (coverYearLocked())
        return;
    m_cover.insert("yearLocked", true);
    persistCover();
    emit coverChanged();
}

void Backend::openNotebook() {
    if (!m_coverMode)
        return;
    m_coverMode = false;
    lockCoverYear();
    // If the saved page belongs to another year, start at the chosen year.
    if (m_date < coverYearStart() || m_date > coverYearEnd()) {
        m_date = coverYearStart();
        loadPage();
        emit dateChanged();
    }
    emit coverModeChanged();
    playPageSound();
}

void Backend::setCoverField(const QString &field, const QString &value) {
    QString key = field;
    if (key.startsWith("cover") && key.size() > 5) {
        key.remove(0, 5);
        key[0] = key.at(0).toLower();
    }
    static const QStringList allowed{"owner", "year", "theme", "intention", "note"};
    if (!allowed.contains(key))
        return;
    const int limit = key == "intention" || key == "note" ? 2000
                      : key == "year" ? 4
                      : key == "owner" ? 30
                      : 300;
    const QString clean = value.left(limit);
    // Four digits, starting from 2026.
    static const QRegularExpression yearPattern(
        "^(202[6-9]|20[3-9][0-9]|2[1-9][0-9]{2}|[3-9][0-9]{3})$");
    if (key == "year" && (coverYearLocked() || !yearPattern.match(clean).hasMatch()))
        return;
    if (m_cover.value(key).toString() == clean)
        return;
    m_cover.insert(key, clean);
    persistCover();
    // Changing the cover year moves the planner into that year.
    if (key == "year" && (m_date < coverYearStart() || m_date > coverYearEnd())) {
        if (!m_coverMode)
            savePage();
        m_date = coverYearStart();
        loadPage();
        emit dateChanged();
    }
    emit coverChanged();
}

void Backend::setPageType(const QString &type) {
    if (type != "agenda" && type != "lines" && type != "grid" && type != "dots"
        && type != "blank")
        return;
    if (type == m_pageType)
        return;
    savePage();
    m_pageType = type;
    savePage();
    emit pageChanged();
}

void Backend::setFontStyle(const QString &style) {
    if (style != "plain" && style != "book" && style != "hand" && style != "cursive"
        && style != "print" && style != "news" && style != "typewriter" && style != "mono")
        return;
    if (style == m_fontStyle)
        return;
    m_fontStyle = style;
    savePage();
    emit styleChanged();
}

void Backend::setFontSize(int size) {
    if (size < 11 || size > 24 || size == m_fontSize)
        return;
    m_fontSize = size;
    savePage();
    emit styleChanged();
}

void Backend::setTextColor(const QString &color) {
    // An empty colour follows the page ink; otherwise only real hex colours
    // are accepted, so a bad value cannot make the writing unreadable.
    if (!color.isEmpty() && (color.length() != 7 || color.at(0) != '#' || !QColor::isValidColorName(color)))
        return;
    if (color == m_textColor)
        return;
    m_textColor = color;
    savePage();
    emit styleChanged();
}

void Backend::setSelectionColor(QQuickTextDocument *document, int start, int end,
                                const QString &color) {
    if (!document || !document->textDocument() || start == end)
        return;
    if (!color.isEmpty()
        && (color.length() != 7 || color.at(0) != '#' || !QColor::isValidColorName(color)))
        return;
    QTextCursor cursor(document->textDocument());
    cursor.setPosition(start);
    cursor.setPosition(end, QTextCursor::KeepAnchor);
    QTextCharFormat format;
    if (color.isEmpty())
        format.clearForeground();
    else
        format.setForeground(QColor(color));
    cursor.mergeCharFormat(format);
}

void Backend::applyPageText(QQuickTextDocument *document) {
    if (!document || !document->textDocument())
        return;
    QTextDocument *doc = document->textDocument();
    const QString current = Qt::mightBeRichText(m_pageText) ? doc->toHtml() : doc->toPlainText();
    if (current == m_pageText)
        return;
    applyStoredText(doc, m_pageText);
}

void Backend::storePageText(QQuickTextDocument *document) {
    if (!document || !document->textDocument())
        return;
    const QString value = storedText(document->textDocument());
    if (m_pageText == value)
        return;
    m_pageText = value;
    m_saveTimer.start();
}

void Backend::applySlotText(int index, QQuickTextDocument *document) {
    if (!document || !document->textDocument() || index < 0 || index >= m_slots.size())
        return;
    const QString value = m_slots.at(index);
    QTextDocument *doc = document->textDocument();
    const QString current = Qt::mightBeRichText(value) ? doc->toHtml() : doc->toPlainText();
    if (current == value)
        return;
    applyStoredText(doc, value);
}

void Backend::storeSlotText(int index, QQuickTextDocument *document) {
    if (!document || !document->textDocument() || index < 0 || index >= m_slots.size())
        return;
    const QString value = storedText(document->textDocument());
    if (m_slots.at(index) == value)
        return;
    m_slots[index] = value;
    m_saveTimer.start();
}

void Backend::setSlotText(int index, const QString &text) {
    if (index < 0 || index >= m_slots.size() || m_slots.at(index) == text)
        return;
    m_slots[index] = text;
    m_saveTimer.start();
}

void Backend::setPageText(const QString &text) {
    if (m_pageText == text)
        return;
    m_pageText = text;
    m_saveTimer.start();
}

void Backend::saveStrokes(const QVariantList &strokes) {
    // Keep only well-formed, normalized strokes: the canvas stores fractions
    // of its size, so the drawing survives a window resize and a restart.
    QVariantList clean;
    for (const QVariant &entry : strokes) {
        const QVariantMap stroke = entry.toMap();
        const QString color = stroke.value("color").toString();
        if (color.isEmpty())
            continue;
        bool ok = false;
        const double width = stroke.value("width").toDouble(&ok);
        if (!ok || width <= 0)
            continue;
        // Flat [x0,y0,x1,y1,...] survives the round trip through QML, JSON
        // and back; nested pairs are also accepted for older saved pages.
        QVariantList points;
        const QVariantList raw = stroke.value("points").toList();
        auto add = [&points](double value) { points << qBound(0.0, value, 1.0); };
        for (const QVariant &item : raw) {
            const QVariantList pair = item.toList();
            if (pair.size() == 2) {
                bool okX = false, okY = false;
                const double x = pair.at(0).toDouble(&okX), y = pair.at(1).toDouble(&okY);
                if (okX && okY) {
                    add(x);
                    add(y);
                }
            } else {
                bool ok = false;
                const double value = item.toDouble(&ok);
                if (ok)
                    add(value);
            }
        }
        if (points.size() < 4 || points.size() % 2 != 0 || points.size() > 8000)
            continue;
        QVariantMap kept;
        kept.insert("color", color.left(32));
        kept.insert("width", qBound(1.0, width, 24.0));
        kept.insert("points", points);
        clean << kept;
        if (clean.size() >= 500)
            break;
    }
    m_strokes = clean;
    savePage();
    emit strokesChanged();
}

void Backend::clearStrokes() {
    if (m_strokes.isEmpty())
        return;
    m_strokes.clear();
    savePage();
    emit strokesChanged();
}

bool Backend::addReminder(const QString &title, const QString &when) {
    const QString name = title.trimmed();
    QDateTime moment = QDateTime::fromString(when.trimmed(), "yyyy-MM-dd HH:mm");
    if (!moment.isValid())
        moment = QDateTime::fromString(when.trimmed(), Qt::ISODate);
    if (name.isEmpty() || !moment.isValid()) {
        say(tr("Enter a title and a valid date and time."));
        return false;
    }

    QVariantMap reminder;
    reminder.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    reminder.insert("title", name.left(300));
    reminder.insert("when", moment.toString(Qt::ISODate));
    reminder.insert("time", moment.toString("dd.MM.yyyy HH:mm"));
    reminder.insert("fired", false);
    m_reminders << reminder;
    persistReminders();
    emit remindersChanged();
    say(tr("Reminder added."));
    checkReminders();
    return true;
}

void Backend::removeReminder(const QString &id) {
    for (int i = 0; i < m_reminders.size(); ++i) {
        if (m_reminders.at(i).toMap().value("id").toString() == id) {
            m_reminders.removeAt(i);
            persistReminders();
            emit remindersChanged();
            return;
        }
    }
}

void Backend::playPageSound() {
    if (m_soundEnabled)
        m_sound.play();
}

void Backend::setSoundEnabled(bool enabled) {
    if (enabled == m_soundEnabled)
        return;
    m_soundEnabled = enabled;
    emit soundEnabledChanged();
}

void Backend::flush() {
    savePage();
    persistCover();
}

bool Backend::addTodo(const QString &text) {
    const QString clean = text.trimmed().left(200);
    if (clean.isEmpty() || m_todos.size() >= 50)
        return false;
    QVariantMap todo;
    todo.insert("text", clean);
    todo.insert("done", false);
    m_todos << todo;
    savePage();
    emit todosChanged();
    return true;
}

int Backend::carryOverTodos() {
    if (m_coverMode || m_date >= coverYearEnd())
        return 0;
    const QString next = m_date.addDays(1).toString(Qt::ISODate);
    QJsonObject page = m_pages.value(next).toObject();
    QJsonArray nextTodos = page.value("todos").toArray();
    QStringList already;
    for (const QJsonValue &value : nextTodos)
        already << value.toObject().value("text").toString();

    int moved = 0;
    for (int i = 0; i < m_todos.size(); ++i) {
        QVariantMap todo = m_todos.at(i).toMap();
        if (todo.value("done").toBool() || todo.value("moved").toBool())
            continue;
        const QString text = todo.value("text").toString();
        if (!already.contains(text) && nextTodos.size() < 50) {
            QJsonObject copy;
            copy.insert("text", text);
            copy.insert("done", false);
            nextTodos << copy;
            already << text;
        }
        todo.insert("moved", true);
        m_todos[i] = todo;
        ++moved;
    }
    if (moved == 0)
        return 0;
    page.insert("todos", nextTodos);
    m_pages.insert(next, page);
    savePage();
    emit todosChanged();
    say(tr("Moved to tomorrow: %n", "", moved));
    return moved;
}

namespace {
QString plainText(const QString &text) {
    if (!Qt::mightBeRichText(text))
        return text;
    QTextDocument document;
    document.setHtml(text);
    return document.toPlainText();
}

// A short piece of the text around the first match, on one line.
QString snippetAround(const QString &text, qsizetype at, qsizetype length) {
    const qsizetype start = qMax<qsizetype>(0, at - 30);
    const qsizetype end = qMin<qsizetype>(text.size(), at + length + 50);
    QString piece = text.mid(start, end - start).simplified();
    if (start > 0)
        piece.prepend(QStringLiteral("…"));
    if (end < text.size())
        piece.append(QStringLiteral("…"));
    return piece;
}
} // namespace

QVariantList Backend::search(const QString &query) {
    QVariantList hits;
    const QLocale locale(QLocale::Turkish);
    const QString needle = locale.toLower(query.trimmed());
    if (needle.size() < 2)
        return hits;
    if (m_saveTimer.isActive()) {
        m_saveTimer.stop();
        savePage();
    }
    QStringList days = m_pages.keys();
    std::sort(days.begin(), days.end());
    auto consider = [&](const QString &day, const QString &kind, const QString &detail,
                        const QString &raw) {
        if (hits.size() >= 100 || raw.isEmpty())
            return;
        const QString text = plainText(raw);
        const qsizetype at = locale.toLower(text).indexOf(needle);
        if (at < 0)
            return;
        QVariantMap hit;
        hit.insert("date", day);
        hit.insert("day", QLocale().toString(QDate::fromString(day, Qt::ISODate), "d MMMM, dddd"));
        hit.insert("kind", kind);
        hit.insert("detail", detail);
        hit.insert("snippet", snippetAround(text, at, needle.size()));
        hits << hit;
    };
    for (const QString &day : days) {
        if (!QDate::fromString(day, Qt::ISODate).isValid())
            continue;
        const QJsonObject page = m_pages.value(day).toObject();
        consider(day, "note", QString(), page.value("text").toString());
        const QJsonArray slotArray = page.value("slots").toArray();
        for (int i = 0; i < slotArray.size(); ++i)
            consider(day, "hour", QString("%1:00").arg(8 + i, 2, 10, QChar('0')),
                     slotArray.at(i).toString());
        for (const QJsonValue &todo : page.value("todos").toArray())
            consider(day, "task", QString(), todo.toObject().value("text").toString());
    }
    return hits;
}

void Backend::toggleTodo(int index) {
    if (index < 0 || index >= m_todos.size())
        return;
    QVariantMap todo = m_todos.at(index).toMap();
    todo.insert("done", !todo.value("done").toBool());
    m_todos[index] = todo;
    savePage();
    emit todosChanged();
}

void Backend::removeTodo(int index) {
    if (index < 0 || index >= m_todos.size())
        return;
    m_todos.removeAt(index);
    savePage();
    emit todosChanged();
}

void Backend::toggleLabel(const QString &label) {
    if (!knownLabels().contains(label))
        return;
    if (m_labels.contains(label))
        m_labels.removeAll(label);
    else
        m_labels << label;
    // Keep the fixed order so chips never jump around.
    QStringList ordered;
    for (const QString &known : knownLabels())
        if (m_labels.contains(known))
            ordered << known;
    m_labels = ordered;
    savePage();
    emit labelsChanged();
}

void Backend::addSticker(const QString &glyph, double x, double y) {
    const QString clean = glyph.left(16);
    if (clean.trimmed().isEmpty() || m_stickers.size() >= 100)
        return;
    QVariantMap sticker;
    sticker.insert("glyph", clean);
    sticker.insert("x", qBound(0.0, x, 1.0));
    sticker.insert("y", qBound(0.0, y, 1.0));
    m_stickers << sticker;
    savePage();
    emit stickersChanged();
}

void Backend::moveSticker(int index, double x, double y) {
    if (index < 0 || index >= m_stickers.size())
        return;
    QVariantMap sticker = m_stickers.at(index).toMap();
    sticker.insert("x", qBound(0.0, x, 1.0));
    sticker.insert("y", qBound(0.0, y, 1.0));
    m_stickers[index] = sticker;
    savePage();
    emit stickersChanged();
}

void Backend::resizeSticker(int index, double scale) {
    if (index < 0 || index >= m_stickers.size())
        return;
    QVariantMap sticker = m_stickers.at(index).toMap();
    sticker.insert("s", qBound(0.5, scale, 4.0));
    m_stickers[index] = sticker;
    savePage();
    emit stickersChanged();
}

namespace {
const QStringList &noteStyles() {
    static const QStringList styles{"lined", "spiral", "kraft", "grid", "picture"};
    return styles;
}
const QStringList &noteDecos() {
    static const QStringList decos{"none", "pin", "clip", "tape", "star", "bow"};
    return decos;
}
} // namespace

bool Backend::addNote(const QString &style, const QString &deco, const QString &libraryFile) {
    if (m_coverMode || m_notes.size() >= 20)
        return false;
    QVariantMap note;
    if (!libraryFile.isEmpty()) {
        static const QRegularExpression name("^stickers/[A-Za-z0-9-]+/[0-9]+\\.png$");
        if (!name.match(libraryFile).hasMatch())
            return false;
        QDir().mkpath(m_dataDirectory + "/images");
        const QString copy = "images/" + QUuid::createUuid().toString(QUuid::WithoutBraces).left(12) + ".png";
        if (!QFile::copy(m_rootDirectory + "/" + libraryFile, m_dataDirectory + "/" + copy))
            return false;
        note.insert("style", "picture");
        note.insert("image", copy);
    } else {
        note.insert("style", noteStyles().contains(style) && style != "picture" ? style : "lined");
    }
    note.insert("deco", noteDecos().contains(deco) ? deco : "none");
    const double jitter = (m_notes.size() % 4) * 0.05;
    note.insert("x", 0.5 + jitter);
    note.insert("y", 0.4 + jitter);
    note.insert("w", 0.34);
    note.insert("text", QString());
    m_notes << note;
    savePage();
    emit notesChanged();
    return true;
}

void Backend::moveNote(int index, double x, double y) {
    if (index < 0 || index >= m_notes.size())
        return;
    QVariantMap note = m_notes.at(index).toMap();
    note.insert("x", qBound(0.0, x, 1.0));
    note.insert("y", qBound(0.0, y, 1.0));
    m_notes[index] = note;
    savePage();
    emit notesChanged();
}

void Backend::resizeNote(int index, double width) {
    if (index < 0 || index >= m_notes.size())
        return;
    QVariantMap note = m_notes.at(index).toMap();
    note.insert("w", qBound(0.15, width, 0.9));
    m_notes[index] = note;
    savePage();
    emit notesChanged();
}

// Typing does not re-emit notesChanged, so the text field keeps its caret;
// the page is written by the usual save timer.
void Backend::setNoteText(int index, const QString &text) {
    if (index < 0 || index >= m_notes.size())
        return;
    QVariantMap note = m_notes.at(index).toMap();
    if (note.value("text").toString() == text)
        return;
    note.insert("text", text.left(2000));
    m_notes[index] = note;
    m_saveTimer.start();
}

void Backend::setNoteLook(int index, const QString &style, const QString &deco) {
    if (index < 0 || index >= m_notes.size())
        return;
    QVariantMap note = m_notes.at(index).toMap();
    if (note.value("style") != "picture" && noteStyles().contains(style) && style != "picture")
        note.insert("style", style);
    if (noteDecos().contains(deco))
        note.insert("deco", deco);
    m_notes[index] = note;
    savePage();
    emit notesChanged();
}

void Backend::removeNote(int index) {
    if (index < 0 || index >= m_notes.size())
        return;
    const QString image = m_notes.at(index).toMap().value("image").toString();
    m_notes.removeAt(index);
    savePage();
    if (!image.isEmpty())
        QFile::remove(m_dataDirectory + "/" + image);
    emit notesChanged();
}

void Backend::removeSticker(int index) {
    if (index < 0 || index >= m_stickers.size())
        return;
    m_stickers.removeAt(index);
    savePage();
    emit stickersChanged();
}

QVariantList Backend::monthMarks(int year, int month) const {
    QVariantList result;
    const QDate first(year, month, 1);
    if (!first.isValid())
        return result;
    for (int day = 1; day <= first.daysInMonth(); ++day) {
        const QString key = QDate(year, month, day).toString(Qt::ISODate);
        const QJsonObject page = m_pages.value(key).toObject();
        QVariantMap mark;
        mark.insert("day", day);
        mark.insert("used", pageIsUsed(page));
        mark.insert("labels", page.value("labels").toVariant().toStringList());
        const QJsonArray todos = page.value("todos").toArray();
        int done = 0;
        for (const QJsonValue &todo : todos)
            if (todo.toObject().value("done").toBool())
                ++done;
        mark.insert("todos", int(todos.size()));
        mark.insert("done", done);
        result << mark;
    }
    return result;
}

QString Backend::dataUrl() const {
    return QUrl::fromLocalFile(m_dataDirectory + "/").toString();
}

bool Backend::addImage(const QUrl &source, double x, double y, double width) {
    const QString path = source.isLocalFile() ? source.toLocalFile() : source.toString();
    QImageReader reader(path);
    const QString format = QString::fromLatin1(reader.format()).toLower();
    static const QStringList allowed{"png", "jpeg", "jpg", "gif", "webp", "bmp"};
    if (!reader.canRead() || !allowed.contains(format) || QFileInfo(path).size() > 20 * 1024 * 1024) {
        say(tr("That file could not be added. Pick a PNG, JPEG, GIF or WebP picture under 20 MB."));
        return false;
    }
    if (m_images.size() >= 30)
        return false;
    QDir().mkpath(m_dataDirectory + "/images");
    const QString name = "images/" + QUuid::createUuid().toString(QUuid::WithoutBraces).left(12)
                         + "." + (format == "jpeg" ? QString("jpg") : format);
    if (!QFile::copy(path, m_dataDirectory + "/" + name)) {
        say(tr("That file could not be added. Pick a PNG, JPEG, GIF or WebP picture under 20 MB."));
        return false;
    }
    QVariantMap image;
    image.insert("file", name);
    image.insert("x", qBound(0.0, x, 1.0));
    image.insert("y", qBound(0.0, y, 1.0));
    image.insert("w", qBound(0.08, width, 1.0));
    m_images << image;
    savePage();
    emit imagesChanged();
    return true;
}

void Backend::moveImage(int index, double x, double y) {
    if (index < 0 || index >= m_images.size())
        return;
    QVariantMap image = m_images.at(index).toMap();
    image.insert("x", qBound(0.0, x, 1.0));
    image.insert("y", qBound(0.0, y, 1.0));
    m_images[index] = image;
    savePage();
    emit imagesChanged();
}

void Backend::resizeImage(int index, double width) {
    if (index < 0 || index >= m_images.size())
        return;
    QVariantMap image = m_images.at(index).toMap();
    image.insert("w", qBound(0.08, width, 1.0));
    m_images[index] = image;
    savePage();
    emit imagesChanged();
}

void Backend::removeImage(int index) {
    if (index < 0 || index >= m_images.size())
        return;
    const QString file = m_images.at(index).toMap().value("file").toString();
    m_images.removeAt(index);
    savePage();
    QFile::remove(m_dataDirectory + "/" + file);
    emit imagesChanged();
}

QString Backend::libraryUrl() const {
    return QUrl::fromLocalFile(m_rootDirectory + "/").toString();
}

QVariantList Backend::stickerLibrary() const {
    QVariantList result;
    QDir root(m_rootDirectory + "/stickers");
    const QStringList sets = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
    for (const QString &set : sets) {
        const QStringList files = QDir(root.filePath(set)).entryList({"*.png"}, QDir::Files, QDir::Name);
        for (const QString &file : files) {
            QVariantMap entry;
            entry.insert("file", "stickers/" + set + "/" + file);
            entry.insert("set", set);
            result << entry;
        }
    }
    return result;
}

int Backend::importStickerSheet(const QUrl &source) {
    const QString path = source.isLocalFile() ? source.toLocalFile() : source.toString();
    QImageReader reader(path);
    reader.setAutoTransform(true);
    const QImage sheet = reader.read();
    if (sheet.isNull() || QFileInfo(path).size() > 40 * 1024 * 1024) {
        say(tr("That file could not be added. Pick a PNG, JPEG, GIF or WebP picture under 20 MB."));
        return 0;
    }
    const QList<CutSticker> cuts = cutStickerSheet(sheet);
    if (cuts.isEmpty()) {
        say(tr("No stickers found. The sheet needs a plain background."));
        return 0;
    }
    // Sets are numbered in the order they were added.
    const QString set = QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss")
                        + "-" + QUuid::createUuid().toString(QUuid::WithoutBraces).left(4);
    const QString folder = m_rootDirectory + "/stickers/" + set;
    QDir().mkpath(folder);
    int saved = 0;
    for (const CutSticker &cut : cuts) {
        // Small sheets give small stickers; scale them up once with smooth
        // filtering so they stay soft rather than blocky when enlarged.
        QImage image = cut.image;
        if (qMax(image.width(), image.height()) < 240)
            image = image.scaled(image.size() * 2, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        if (image.save(QString("%1/%2.png").arg(folder).arg(++saved, 2, 10, QChar('0'))))
            continue;
        --saved;
    }
    emit stickerLibraryChanged();
    say(tr("Stickers added: %n", "", saved));
    return saved;
}

namespace {
bool isLibraryFile(const QString &file) {
    static const QRegularExpression name("^stickers/[A-Za-z0-9-]+/[0-9]+\\.png$");
    return name.match(file).hasMatch();
}
} // namespace

QVariantList Backend::builtinStickers() const {
    QVariantList result;
    const QStringList files = QDir(":/stickers").entryList({"*.svg"}, QDir::Files, QDir::Name);
    for (const QString &file : files) {
        QVariantMap entry;
        entry.insert("name", file.chopped(4));
        entry.insert("pack", file.section('-', 0, 0));
        result << entry;
    }
    return result;
}

// Built-in stickers are vector drawings: the page keeps its own copy, so
// it stays sharp at any size and survives the app changing its packs.
// Where the next sticker lands: spots around the page rather than its middle,
// where note cards start, so a few placed in a row do not cover each other.
static QPointF stickerSpot(int count) {
    static const QPointF spots[] = {{0.78, 0.26}, {0.24, 0.3}, {0.76, 0.62}, {0.26, 0.68},
                                    {0.52, 0.84}, {0.52, 0.2}};
    const int n = sizeof(spots) / sizeof(spots[0]);
    const double shift = (count / n % 3) * 0.035;
    return spots[count % n] + QPointF(shift, shift);
}

bool Backend::placeBuiltinSticker(const QString &name) {
    static const QRegularExpression valid("^[a-z]+-[0-9]{2}$");
    const QString source = ":/stickers/" + name + ".svg";
    if (m_coverMode || !valid.match(name).hasMatch() || !QFile::exists(source) || m_images.size() >= 30)
        return false;
    QDir().mkpath(m_dataDirectory + "/images");
    const QString file = "images/" + QUuid::createUuid().toString(QUuid::WithoutBraces).left(12) + ".svg";
    const QString target = m_dataDirectory + "/" + file;
    if (!QFile::copy(source, target))
        return false;
    QFile::setPermissions(target, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadGroup | QFile::ReadOther);
    const QPointF spot = stickerSpot(m_images.size());
    QVariantMap image;
    image.insert("file", file);
    image.insert("x", spot.x());
    image.insert("y", spot.y());
    image.insert("w", 0.17);
    m_images << image;
    savePage();
    emit imagesChanged();
    return true;
}

bool Backend::placeLibrarySticker(const QString &file) {
    if (!isLibraryFile(file) || m_coverMode)
        return false;
    const QPointF spot = stickerSpot(m_images.size());
    return addImage(QUrl::fromLocalFile(m_rootDirectory + "/" + file), spot.x(), spot.y(), 0.22);
}

void Backend::removeLibrarySticker(const QString &file) {
    if (!isLibraryFile(file))
        return;
    QFile::remove(m_rootDirectory + "/" + file);
    const QString folder = QFileInfo(m_rootDirectory + "/" + file).absolutePath();
    QDir(folder).rmdir(folder);   // only succeeds once the set is empty
    emit stickerLibraryChanged();
}

QString Backend::suggestedArchiveName() const {
    return "ajandist-" + QDate::currentDate().toString(Qt::ISODate) + ".zip";
}

namespace {
// Everything under the data root except earlier safety copies.
QStringList archiveEntries(const QString &root) {
    QStringList entries;
    QDirIterator it(root, QDir::Files | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString relative = QDir(root).relativeFilePath(it.next());
        if (relative.startsWith("backups/") || relative.endsWith(".wav"))
            continue;
        entries << relative;
    }
    entries.sort();
    return entries;
}

bool writeArchive(const QString &root, const QString &target) {
    QZipWriter zip(target);
    if (zip.status() != QZipWriter::NoError)
        return false;
    zip.setCompressionPolicy(QZipWriter::AutoCompress);
    for (const QString &entry : archiveEntries(root)) {
        QFile file(root + "/" + entry);
        if (!file.open(QIODevice::ReadOnly))
            return false;
        zip.addFile(entry, file.readAll());
    }
    zip.close();
    return zip.status() == QZipWriter::NoError;
}
} // namespace

bool Backend::exportArchive(const QUrl &target) {
    m_saveTimer.stop();
    savePage();
    persistCover();
    persistReminders();
    persistNotebooks();
    QString path = target.isLocalFile() ? target.toLocalFile() : target.toString();
    if (!path.endsWith(".zip", Qt::CaseInsensitive))
        path += ".zip";
    if (!writeArchive(m_rootDirectory, path)) {
        say(tr("Export failed. Check that the folder can be written to."));
        return false;
    }
    say(tr("Exported to %1").arg(QFileInfo(path).fileName()));
    return true;
}

bool Backend::importArchive(const QUrl &source) {
    const QString path = source.isLocalFile() ? source.toLocalFile() : source.toString();
    QZipReader zip(path);
    if (!zip.isReadable() || zip.status() != QZipReader::NoError) {
        say(tr("This file is not an Ajandist export."));
        return false;
    }
    // Only plain relative paths inside the data folder, of known kinds.
    static const QRegularExpression safe(
        "^(notebooks/[a-z0-9-]{1,40}/)?((pages|cover|reminders)\\.json|images/[A-Za-z0-9-]+\\.(png|jpg|gif|webp|bmp|svg))$|^notebooks\\.json$|^stickers/[A-Za-z0-9-]+/[0-9]+\\.png$");
    const auto files = zip.fileInfoList();
    bool hasData = false;
    qint64 total = 0;
    for (const auto &info : files) {
        if (info.isDir)
            continue;
        if (!safe.match(info.filePath).hasMatch()) {
            say(tr("This file is not an Ajandist export."));
            return false;
        }
        total += info.size;
        hasData = hasData || info.filePath.endsWith("pages.json") || info.filePath == "notebooks.json";
    }
    if (!hasData || total > 2LL * 1024 * 1024 * 1024) {
        say(tr("This file is not an Ajandist export."));
        return false;
    }

    // Keep what is here now before anything is replaced.
    m_saveTimer.stop();
    savePage();
    persistCover();
    const QString backups = m_rootDirectory + "/backups";
    QDir().mkpath(backups);
    const QString backup = backups + "/before-import-"
                           + QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss") + ".zip";
    if (!writeArchive(m_rootDirectory, backup)) {
        say(tr("Import stopped: the current data could not be backed up first."));
        return false;
    }
    for (const QString &entry : archiveEntries(m_rootDirectory))
        if (entry.endsWith(".json") || entry.contains("images/") || entry.startsWith("stickers/"))
            QFile::remove(m_rootDirectory + "/" + entry);
    for (const auto &info : files) {
        if (info.isDir)
            continue;
        const QString target = m_rootDirectory + "/" + info.filePath;
        QDir().mkpath(QFileInfo(target).absolutePath());
        QSaveFile file(target);
        if (!file.open(QIODevice::WriteOnly))
            continue;
        file.write(zip.fileData(info.filePath));
        file.commit();
    }

    loadNotebooks();
    openDirectory();
    emit notebooksChanged();
    emit stickerLibraryChanged();
    say(tr("Import complete. The previous data was saved in backups."));
    return true;
}

QString Backend::notebookName() const {
    for (const QVariant &entry : m_notebooks) {
        const QVariantMap notebook = entry.toMap();
        if (notebook.value("id").toString() == m_notebookId)
            return notebook.value("name").toString();
    }
    return QString();
}

QString Backend::notebookDirectory(const QString &id) const {
    // The first planner keeps the original folder, so older data stays put.
    if (id == "main")
        return m_rootDirectory;
    return m_rootDirectory + "/notebooks/" + id;
}

void Backend::loadNotebooks() {
    QFile file(m_rootDirectory + "/notebooks.json");
    QJsonObject root;
    if (file.open(QIODevice::ReadOnly))
        root = QJsonDocument::fromJson(file.readAll()).object();
    static const QRegularExpression validId("^[a-z0-9-]{1,40}$");
    m_notebooks.clear();
    bool hasMain = false;
    for (const QJsonValue &value : root.value("list").toArray()) {
        const QJsonObject entry = value.toObject();
        const QString id = entry.value("id").toString();
        if (!validId.match(id).hasMatch())
            continue;
        QVariantMap notebook;
        notebook.insert("id", id);
        notebook.insert("name", entry.value("name").toString().left(40));
        m_notebooks << notebook;
        hasMain = hasMain || id == "main";
    }
    if (!hasMain) {
        QVariantMap notebook;
        notebook.insert("id", "main");
        notebook.insert("name", tr("My planner"));
        m_notebooks.prepend(notebook);
    }
    const QString active = root.value("active").toString();
    m_notebookId = "main";
    for (const QVariant &entry : m_notebooks)
        if (entry.toMap().value("id").toString() == active)
            m_notebookId = active;
}

void Backend::persistNotebooks() {
    QJsonObject root;
    root.insert("active", m_notebookId);
    root.insert("list", QJsonArray::fromVariantList(m_notebooks));
    QSaveFile file(m_rootDirectory + "/notebooks.json");
    if (!file.open(QIODevice::WriteOnly))
        return;
    file.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
    file.commit();
}

QString Backend::addNotebook(const QString &name) {
    const QString clean = name.trimmed().left(40);
    if (clean.isEmpty() || m_notebooks.size() >= 20)
        return QString();
    const QString id = QUuid::createUuid().toString(QUuid::WithoutBraces).left(8);
    QVariantMap notebook;
    notebook.insert("id", id);
    notebook.insert("name", clean);
    m_notebooks << notebook;
    persistNotebooks();
    emit notebooksChanged();
    switchNotebook(id);
    return id;
}

void Backend::renameNotebook(const QString &id, const QString &name) {
    const QString clean = name.trimmed().left(40);
    if (clean.isEmpty())
        return;
    for (int i = 0; i < m_notebooks.size(); ++i) {
        QVariantMap notebook = m_notebooks.at(i).toMap();
        if (notebook.value("id").toString() != id)
            continue;
        if (notebook.value("name").toString() == clean)
            return;
        notebook.insert("name", clean);
        m_notebooks[i] = notebook;
        persistNotebooks();
        emit notebooksChanged();
        return;
    }
}

void Backend::switchNotebook(const QString &id) {
    bool known = false;
    for (const QVariant &entry : m_notebooks)
        known = known || entry.toMap().value("id").toString() == id;
    if (!known || id == m_notebookId)
        return;
    // Write any pending typing into the planner it belongs to first.
    m_saveTimer.stop();
    savePage();
    persistCover();
    m_notebookId = id;
    persistNotebooks();
    openDirectory();
    emit notebooksChanged();
}

void Backend::openDirectory() {
    m_dataDirectory = notebookDirectory(m_notebookId);
    QDir().mkpath(m_dataDirectory);
    m_pages = QJsonObject();
    m_cover = QJsonObject();
    m_reminders.clear();
    load();
    m_date = QDate::currentDate();
    if (m_date < coverYearStart() || m_date > coverYearEnd())
        m_date = coverYearStart();
    loadPage();
    const bool wasCover = m_coverMode;
    m_coverMode = true;
    if (!wasCover)
        emit coverModeChanged();
    emit dateChanged();
    emit coverChanged();
    emit remindersChanged();
    ++m_revision;
    emit revisionChanged();
}

void Backend::say(const QString &text) {
    m_status = text;
    emit statusChanged();
}

void Backend::notify(const QString &title) {
    if (!QDBusConnection::sessionBus().isConnected())
        return;
    QDBusMessage message = QDBusMessage::createMethodCall(
        "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
        "org.freedesktop.Notifications", "Notify");
    message << QString("ajandist") << quint32(0) << QString("ajandist")
            << tr("Reminder") << title << QStringList() << QVariantMap() << qint32(-1);
    QDBusConnection::sessionBus().call(message, QDBus::NoBlock);
}

void Backend::checkReminders() {
    const QDateTime now = QDateTime::currentDateTime();
    bool changed = false;
    for (int i = 0; i < m_reminders.size(); ++i) {
        QVariantMap reminder = m_reminders.at(i).toMap();
        if (reminder.value("fired").toBool())
            continue;
        const QDateTime moment = QDateTime::fromString(reminder.value("when").toString(), Qt::ISODate);
        if (!moment.isValid() || moment > now)
            continue;
        reminder.insert("fired", true);
        m_reminders[i] = reminder;
        notify(reminder.value("title").toString());
        emit reminderTriggered(reminder.value("title").toString());
        changed = true;
    }
    if (changed) {
        persistReminders();
        emit remindersChanged();
    }
}

void Backend::savePage() {
    QJsonObject page;
    page.insert("type", m_pageType);
    page.insert("style", m_fontStyle);
    page.insert("size", m_fontSize);
    page.insert("ink", m_textColor);
    page.insert("text", m_pageText);
    QJsonArray slotArray;
    for (const QString &slot : m_slots)
        slotArray << slot;
    page.insert("slots", slotArray);
    page.insert("strokes", QJsonArray::fromVariantList(m_strokes));
    page.insert("todos", QJsonArray::fromVariantList(m_todos));
    page.insert("labels", QJsonArray::fromStringList(m_labels));
    page.insert("stickers", QJsonArray::fromVariantList(m_stickers));
    page.insert("images", QJsonArray::fromVariantList(m_images));
    page.insert("notes", QJsonArray::fromVariantList(m_notes));
    m_pages.insert(date(), page);
    persistPages();
    ++m_revision;
    emit revisionChanged();
}

void Backend::load() {
    QFile pages(m_dataDirectory + "/pages.json");
    if (pages.open(QIODevice::ReadOnly))
        m_pages = QJsonDocument::fromJson(pages.readAll()).object();
    QFile cover(m_dataDirectory + "/cover.json");
    if (cover.open(QIODevice::ReadOnly))
        m_cover = QJsonDocument::fromJson(cover.readAll()).object();
    // These contact fields were removed from the cover; drop any old values.
    m_cover.remove("phone");
    m_cover.remove("email");
    m_cover.remove("address");
    m_cover.remove("themeUsed");
    m_cover.remove("intentionUsed");
    const QRegularExpression yearPattern(
        "^(202[6-9]|20[3-9][0-9]|2[1-9][0-9]{2}|[3-9][0-9]{3})$");
    if (!yearPattern.match(m_cover.value("year").toString()).hasMatch())
        m_cover.insert("year", QString::number(QDate::currentDate().year()));
    QFile reminders(m_dataDirectory + "/reminders.json");
    if (reminders.open(QIODevice::ReadOnly))
        m_reminders = QJsonDocument::fromJson(reminders.readAll()).array().toVariantList();
}

void Backend::loadPage() {
    const QJsonObject page = m_pages.value(date()).toObject();
    m_pageType = page.value("type").toString("agenda");
    m_fontStyle = page.value("style").toString("book");
    m_fontSize = page.value("size").toInt(15);
    if (m_fontSize < 11 || m_fontSize > 24)
        m_fontSize = 15;
    const QString ink = page.value("ink").toString();
    m_textColor = QColor::isValidColorName(ink) ? ink : QString();
    m_pageText = page.value("text").toString();

    m_slots = emptySlots();
    const QJsonArray savedSlots = page.value("slots").toArray();
    for (int i = 0; i < qMin(savedSlots.size(), kSlotCount); ++i)
        m_slots[i] = savedSlots.at(i).toString();

    m_strokes = page.value("strokes").toArray().toVariantList();
    m_todos.clear();
    for (const QJsonValue &value : page.value("todos").toArray()) {
        const QJsonObject todo = value.toObject();
        const QString text = todo.value("text").toString().trimmed().left(200);
        if (text.isEmpty())
            continue;
        QVariantMap kept;
        kept.insert("text", text);
        kept.insert("done", todo.value("done").toBool());
        if (todo.value("moved").toBool())
            kept.insert("moved", true);
        m_todos << kept;
    }
    m_labels.clear();
    for (const QJsonValue &value : page.value("labels").toArray())
        if (knownLabels().contains(value.toString()) && !m_labels.contains(value.toString()))
            m_labels << value.toString();
    m_stickers.clear();
    for (const QJsonValue &value : page.value("stickers").toArray()) {
        const QJsonObject sticker = value.toObject();
        const QString glyph = sticker.value("glyph").toString().left(16);
        if (glyph.trimmed().isEmpty())
            continue;
        QVariantMap kept;
        kept.insert("glyph", glyph);
        kept.insert("x", qBound(0.0, sticker.value("x").toDouble(), 1.0));
        kept.insert("y", qBound(0.0, sticker.value("y").toDouble(), 1.0));
        kept.insert("s", qBound(0.5, sticker.value("s").toDouble(1.0), 4.0));
        m_stickers << kept;
    }
    m_images.clear();
    static const QRegularExpression imageName("^images/[A-Za-z0-9-]+\\.(png|jpg|gif|webp|bmp|svg)$");
    for (const QJsonValue &value : page.value("images").toArray()) {
        const QJsonObject image = value.toObject();
        const QString file = image.value("file").toString();
        if (!imageName.match(file).hasMatch())
            continue;
        QVariantMap kept;
        kept.insert("file", file);
        kept.insert("x", qBound(0.0, image.value("x").toDouble(), 1.0));
        kept.insert("y", qBound(0.0, image.value("y").toDouble(), 1.0));
        kept.insert("w", qBound(0.08, image.value("w").toDouble(0.4), 1.0));
        m_images << kept;
    }
    m_notes.clear();
    for (const QJsonValue &value : page.value("notes").toArray()) {
        const QJsonObject note = value.toObject();
        QVariantMap kept;
        const QString style = note.value("style").toString();
        const QString image = note.value("image").toString();
        if (style == "picture") {
            if (!imageName.match(image).hasMatch())
                continue;
            kept.insert("image", image);
        }
        kept.insert("style", noteStyles().contains(style) ? style : "lined");
        const QString deco = note.value("deco").toString();
        kept.insert("deco", noteDecos().contains(deco) ? deco : "none");
        kept.insert("x", qBound(0.0, note.value("x").toDouble(0.5), 1.0));
        kept.insert("y", qBound(0.0, note.value("y").toDouble(0.4), 1.0));
        kept.insert("w", qBound(0.15, note.value("w").toDouble(0.34), 0.9));
        kept.insert("text", note.value("text").toString().left(2000));
        m_notes << kept;
    }
    emit pageChanged();
    emit styleChanged();
    emit strokesChanged();
    emit imagesChanged();
    emit notesChanged();
    emit todosChanged();
    emit labelsChanged();
    emit stickersChanged();
}

void Backend::persistPages() {
    QSaveFile file(m_dataDirectory + "/pages.json");
    if (!file.open(QIODevice::WriteOnly))
        return;
    file.write(QJsonDocument(m_pages).toJson(QJsonDocument::Indented));
    file.commit();
}

void Backend::persistCover() {
    QSaveFile file(m_dataDirectory + "/cover.json");
    if (!file.open(QIODevice::WriteOnly))
        return;
    file.write(QJsonDocument(m_cover).toJson(QJsonDocument::Indented));
    file.commit();
}

void Backend::persistReminders() {
    QSaveFile file(m_dataDirectory + "/reminders.json");
    if (!file.open(QIODevice::WriteOnly))
        return;
    file.write(QJsonDocument(QJsonArray::fromVariantList(m_reminders)).toJson(QJsonDocument::Indented));
    file.commit();
}
