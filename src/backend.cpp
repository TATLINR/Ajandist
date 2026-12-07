#include "backend.h"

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
#include <QUuid>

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

Backend::Backend(const QString &dataDirectory, QObject *parent)
    : QObject(parent),
      m_dataDirectory(dataDirectory.isEmpty() ? QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation)
                                              : dataDirectory),
      m_date(QDate::currentDate()),
      m_slots(emptySlots()),
      m_sound(dataDirectory.isEmpty() ? QString() : dataDirectory) {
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

void Backend::openNotebook() {
    if (!m_coverMode)
        return;
    m_coverMode = false;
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
    if (key == "year" && !yearPattern.match(clean).hasMatch())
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
    m_pages.insert(date(), page);
    persistPages();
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
    emit pageChanged();
    emit styleChanged();
    emit strokesChanged();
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
