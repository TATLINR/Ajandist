#include "backend.h"
#include "obstacletextlayout.h"
#include "stickersheet.h"

#include <QAbstractTextDocumentLayout>
#ifdef AJANDIST_HAS_DBUS
#include <QDBusConnection>
#include <QDBusMessage>
#endif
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
#include <QTextBlock>
#include <QTextCharFormat>
#include <QTextCursor>
#include <QTextDocument>
#include <QDirIterator>
#include <QFileInfo>
#include <QImageReader>
#include <QUrl>
#include <QUuid>
#include <cmath>
#include <memory>
#if QT_VERSION >= QT_VERSION_CHECK(6, 6, 0)
#include <QtCore/private/qzipreader_p.h>
#include <QtCore/private/qzipwriter_p.h>
#else
#include <QtGui/private/qzipreader_p.h>
#include <QtGui/private/qzipwriter_p.h>
#endif

namespace {
QString normalizeSlotTime(const QString &raw) {
    static const QRegularExpression re("^\\s*([0-9]{1,2})\\s*[:.]\\s*([0-9]{2})\\s*$");
    const QRegularExpressionMatch m = re.match(raw);
    if (!m.hasMatch())
        return QString();
    const int hh = m.captured(1).toInt();
    const int mm = m.captured(2).toInt();
    if (hh < 0 || hh > 23 || mm < 0 || mm > 59)
        return QString();
    return QString("%1:%2").arg(hh, 2, 10, QChar('0')).arg(mm, 2, 10, QChar('0'));
}

QStringList buildSlotTimes(int startHour, int endHour, int stepMinutes) {
    const int start = qBound(0, startHour, 22);
    const int end = qBound(start + 1, endHour, 23);
    const int step = (stepMinutes == 30) ? 30 : 60;
    QStringList times;
    for (int mins = start * 60; mins <= end * 60; mins += step) {
        times << QString("%1:%2")
                     .arg(mins / 60, 2, 10, QChar('0'))
                     .arg(mins % 60, 2, 10, QChar('0'));
    }
    return times;
}

QStringList emptySlotsFor(int count) {
    QStringList result;
    result.reserve(count);
    for (int i = 0; i < count; ++i)
        result << QString();
    return result;
}

bool hasInlineFormatting(const QTextDocument *doc) {
    for (QTextBlock b = doc->begin(); b.isValid(); b = b.next()) {
        for (auto it = b.begin(); !it.atEnd(); ++it) {
            const QTextCharFormat fmt = it.fragment().charFormat();
            if (fmt.hasProperty(QTextFormat::ForegroundBrush)
                || fmt.hasProperty(QTextFormat::FontFamilies)
                || fmt.hasProperty(QTextFormat::FontFamily))
                return true;
        }
    }
    return false;
}

QString fontFamilyForStyle(const QString &style) {
    if (style == "book") return QStringLiteral("Noto Serif");
    if (style == "hand") return QStringLiteral("Caveat");
    if (style == "cursive") return QStringLiteral("Dancing Script");
    if (style == "print") return QStringLiteral("Patrick Hand");
    if (style == "news") return QStringLiteral("Playfair Display");
    if (style == "typewriter") return QStringLiteral("Courier Prime");
    if (style == "mono") return QStringLiteral("JetBrains Mono");
    if (style == "plain") return QStringLiteral("Noto Sans");
    return QString();
}

// Plain notes stay plain; only a document with explicit coloured or styled
// runs is stored as HTML, so ordinary writing remains readable in JSON.
// Temporary photo-avoidance margins are stripped so saved HTML stays pure.
QString storedText(const QTextDocument *doc) {
    if (!hasInlineFormatting(doc))
        return doc->toPlainText();
    std::unique_ptr<QTextDocument> clean(doc->clone());
    QTextCursor c(clean.get());
    for (QTextBlock b = clean->begin(); b.isValid(); b = b.next()) {
        QTextBlockFormat fmt = b.blockFormat();
        if (fmt.leftMargin() != 0 || fmt.rightMargin() != 0 || fmt.topMargin() != 0) {
            fmt.setLeftMargin(0);
            fmt.setRightMargin(0);
            fmt.setTopMargin(0);
            c.setPosition(b.position());
            c.setBlockFormat(fmt);
        }
    }
    return clean->toHtml();
}

double normalizeAngle(double angle) {
    if (!std::isfinite(angle))
        return 0.0;
    double a = std::fmod(angle, 360.0);
    if (a < 0.0)
        a += 360.0;
    if (qAbs(a) < 0.05 || qAbs(a - 360.0) < 0.05)
        return 0.0;
    return std::round(a * 10.0) / 10.0;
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

static const QStringList &knownImageFrames() {
    static const QStringList frames{"none", "polaroid", "classic", "vintage", "tape", "dark"};
    return frames;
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
      m_slots(emptySlotsFor(16)),
      m_slotTimes(buildSlotTimes(8, 23, 60)),
      m_sound(dataDirectory.isEmpty() ? QString() : dataDirectory) {
    QDir().mkpath(m_rootDirectory);
    loadNotebooks();
    m_dataDirectory = notebookDirectory(m_notebookId);
    QDir().mkpath(m_dataDirectory);
    load();
    if (m_date < coverYearStart() || m_date > coverYearEnd())
        m_date = coverYearStart();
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
    QJsonObject trackers;
    trackers.insert("habitSheets", QJsonArray::fromVariantList(m_habitSheets));
    trackers.insert("yearlyEntries", QJsonObject::fromVariantMap(m_yearlyEntries));
    trackers.insert("yearlyExtraPages", QJsonArray::fromVariantList(m_yearlyExtraPages));
    root.insert("trackers", trackers);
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
    const bool changed = date != m_date;
    const bool wasCover = m_coverMode;
    const bool wasFront = !m_frontSection.isEmpty();
    if (!changed && !wasCover && !wasFront)
        return;
    if (changed) {
        savePage();
        m_date = date;
        loadPage();
    }
    if (wasCover) {
        m_coverMode = false;
        lockCoverYear();
    }
    if (wasFront)
        m_frontSection.clear();
    if (wasCover)
        emit coverModeChanged();
    if (wasFront)
        emit frontSectionChanged();
    if (changed)
        emit dateChanged();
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
    const bool hadFront = !m_frontSection.isEmpty();
    if (hadFront) {
        m_frontSection.clear();
        emit frontSectionChanged();
    }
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
    const bool hadFront = !m_frontSection.isEmpty();
    const bool wasCover = m_coverMode;
    const bool dateClamped = (m_date < coverYearStart() || m_date > coverYearEnd());
    if (dateClamped) {
        m_date = coverYearStart();
        loadPage();
    }
    if (hadFront)
        m_frontSection.clear();
    if (wasCover) {
        m_coverMode = false;
        lockCoverYear();
    }
    if (dateClamped)
        emit dateChanged();
    if (hadFront)
        emit frontSectionChanged();
    if (wasCover)
        emit coverModeChanged();
    if (hadFront || wasCover)
        playPageSound();
}

void Backend::setCoverField(const QString &field, const QString &value) {
    QString key = field;
    if (key.startsWith("cover") && key.size() > 5) {
        key.remove(0, 5);
        key[0] = key.at(0).toLower();
    }
    static const QStringList allowed{"owner", "year", "theme", "intention", "note", "design"};
    if (!allowed.contains(key))
        return;
    const int limit = key == "intention" || key == "note" ? 2000
                      : key == "year" ? 4
                      : key == "owner" ? 30
                      : key == "design" ? 40
                      : 300;
    const QString clean = value.left(limit);
    static const QStringList validDesigns{
        "classic", "ataturk-portrait", "ay-yildiz", "almond-blossom", "burgundy-plaid", "ataturk-kocatepe"
    };
    if (key == "design" && !validDesigns.contains(clean))
        return;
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

void Backend::setSelectionFontStyle(QQuickTextDocument *document, int start, int end,
                                    const QString &style) {
    if (!document || !document->textDocument() || start == end)
        return;
    const QString family = fontFamilyForStyle(style);
    if (family.isEmpty())
        return;
    QTextCursor cursor(document->textDocument());
    cursor.setPosition(start);
    cursor.setPosition(end, QTextCursor::KeepAnchor);
    QTextCharFormat format;
    format.setFontFamilies({family});
    cursor.mergeCharFormat(format);
}

int Backend::toggleBulletList(QQuickTextDocument *document, int start, int end) {
    if (!document || !document->textDocument())
        return -1;
    QTextDocument *doc = document->textDocument();
    const int maxPos = qMax(0, doc->characterCount() - 1);
    const int lo = qBound(0, qMin(start, end), maxPos);
    const int hi = qBound(0, qMax(start, end), maxPos);
    static const QString kBullet = QStringLiteral("• ");

    QTextBlock first = doc->findBlock(lo);
    QTextBlock last = doc->findBlock(hi);
    if (!first.isValid())
        return -1;
    if (!last.isValid())
        last = first;

    bool allBulleted = true;
    for (QTextBlock b = first; b.isValid(); b = b.next()) {
        if (!b.text().startsWith(kBullet)) {
            allBulleted = false;
            break;
        }
        if (b == last)
            break;
    }

    QList<int> blockPositions;
    for (QTextBlock b = first; b.isValid(); b = b.next()) {
        blockPositions << b.position();
        if (b == last)
            break;
    }

    int newCursor = hi;
    QTextCursor cursor(doc);
    cursor.beginEditBlock();
    if (allBulleted) {
        // Edit from last to first so earlier positions stay stable.
        for (int i = blockPositions.size() - 1; i >= 0; --i) {
            const int pos = blockPositions.at(i);
            cursor.setPosition(pos);
            cursor.setPosition(pos + kBullet.size(), QTextCursor::KeepAnchor);
            cursor.removeSelectedText();
            if (pos < hi)
                newCursor = qMax(pos, newCursor - kBullet.size());
        }
    } else {
        int addedBeforeOrAtHi = 0;
        for (int i = blockPositions.size() - 1; i >= 0; --i) {
            const int pos = blockPositions.at(i);
            QTextBlock b = doc->findBlock(pos);
            if (!b.isValid() || b.text().startsWith(kBullet))
                continue;
            cursor.setPosition(pos);
            cursor.insertText(kBullet);
            if (pos <= hi)
                addedBeforeOrAtHi += kBullet.size();
        }
        newCursor = hi + addedBeforeOrAtHi;
    }
    cursor.endEditBlock();
    return qBound(0, newCursor, qMax(0, doc->characterCount() - 1));
}

int Backend::handleBulletReturn(QQuickTextDocument *document, int cursorPos) {
    if (!document || !document->textDocument())
        return -1;
    QTextDocument *doc = document->textDocument();
    const int maxPos = qMax(0, doc->characterCount() - 1);
    const int pos = qBound(0, cursorPos, maxPos);
    const QTextBlock block = doc->findBlock(pos);
    static const QString kBullet = QStringLiteral("• ");
    if (!block.isValid() || !block.text().startsWith(kBullet))
        return -1;

    QTextCursor cursor(doc);
    cursor.beginEditBlock();
    if (pos <= block.position()) {
        // Pressing Enter at the very start of a bullet line inserts a blank
        // line above it so the user can push text down from the top.
        cursor.setPosition(block.position());
        cursor.insertText(QStringLiteral("\n"));
        cursor.endEditBlock();
        return block.position() + 1;
    }
    if (block.text().mid(kBullet.size()).trimmed().isEmpty()) {
        cursor.setPosition(block.position());
        cursor.setPosition(block.position() + kBullet.size(), QTextCursor::KeepAnchor);
        cursor.removeSelectedText();
        cursor.endEditBlock();
        return block.position();
    }
    cursor.setPosition(pos);
    cursor.insertText(QStringLiteral("\n") + kBullet);
    cursor.endEditBlock();
    return pos + 1 + kBullet.size();
}

bool Backend::isBulletLine(QQuickTextDocument *document, int cursorPos) const {
    if (!document || !document->textDocument())
        return false;
    QTextDocument *doc = document->textDocument();
    const int maxPos = qMax(0, doc->characterCount() - 1);
    const QTextBlock block = doc->findBlock(qBound(0, cursorPos, maxPos));
    return block.isValid() && block.text().startsWith(QStringLiteral("• "));
}

void Backend::reflowTextAroundRects(QQuickTextDocument *document,
                                    const QVariantList &obstacles,
                                    double pageWidth, double padLeft,
                                    double padRight, double padTop) {
    if (!document || !document->textDocument())
        return;
    QTextDocument *doc = document->textDocument();
    const double colW = pageWidth - padLeft - padRight;
    if (colW < 60.0)
        return;

    QList<QRectF> boxes;
    const double pad = 10.0;
    for (const QVariant &entry : obstacles) {
        const QVariantMap m = entry.toMap();
        const double w = m.value("w").toDouble();
        const double h = m.value("h").toDouble();
        if (w <= 1.0 || h <= 1.0)
            continue;
        const double x = m.value("x").toDouble();
        const double y = m.value("y").toDouble();
        boxes << QRectF(x - padLeft - pad, y - padTop - pad,
                        w + 2.0 * pad, h + 2.0 * pad);
    }

    auto *layout = qobject_cast<ObstacleTextLayout *>(doc->documentLayout());
    if (!layout) {
        // Keep Qt's native QQuickTextDocument layout when there are no photos
        // on the page, avoiding unnecessary custom layout swaps during page turns.
        if (boxes.isEmpty())
            return;
        layout = new ObstacleTextLayout(doc);
        doc->setDocumentLayout(layout);
    }
    layout->setFallbackWidth(colW);
    layout->setObstacles(boxes);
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

void Backend::setAgendaHours(int startHour, int endHour, int stepMinutes) {
    const int start = qBound(0, startHour, 22);
    const int end = qBound(start + 1, endHour, 23);
    const int step = (stepMinutes == 30) ? 30 : 60;

    // Preserve any text already written on the open page by its HH:MM label.
    QMap<QString, QString> existing;
    for (int i = 0; i < qMin(m_slots.size(), m_slotTimes.size()); ++i)
        if (!m_slots.at(i).trimmed().isEmpty())
            existing.insert(m_slotTimes.at(i), m_slots.at(i));

    m_agendaStart = start;
    m_agendaEnd = end;
    m_agendaStep = step;
    m_cover.insert("agendaStart", m_agendaStart);
    m_cover.insert("agendaEnd", m_agendaEnd);
    m_cover.insert("agendaStep", m_agendaStep);
    persistCover();

    QStringList nextTimes = buildSlotTimes(m_agendaStart, m_agendaEnd, m_agendaStep);
    for (auto it = existing.constBegin(); it != existing.constEnd(); ++it)
        if (!nextTimes.contains(it.key()))
            nextTimes << it.key();
    nextTimes.sort();

    QStringList nextSlots;
    nextSlots.reserve(nextTimes.size());
    for (const QString &t : nextTimes)
        nextSlots << existing.value(t);

    m_slotTimes = nextTimes;
    m_slots = nextSlots;
    savePage();
    emit agendaConfigChanged();
    emit pageChanged();
}

bool Backend::setSlotTime(int index, const QString &time) {
    if (index < 0 || index >= m_slotTimes.size())
        return false;
    const QString norm = normalizeSlotTime(time);
    if (norm.isEmpty() || m_slotTimes.at(index) == norm)
        return !norm.isEmpty();
    m_slotTimes[index] = norm;
    savePage();
    emit pageChanged();
    return true;
}

bool Backend::addCustomSlot(const QString &time) {
    const QString norm = normalizeSlotTime(time);
    if (norm.isEmpty() || m_slotTimes.contains(norm) || m_slotTimes.size() >= 48)
        return false;
    int pos = 0;
    while (pos < m_slotTimes.size() && m_slotTimes.at(pos) < norm)
        ++pos;
    m_slotTimes.insert(pos, norm);
    m_slots.insert(pos, QString());
    savePage();
    emit pageChanged();
    return true;
}

void Backend::removeSlot(int index) {
    if (index < 0 || index >= m_slots.size() || m_slots.size() <= 1)
        return;
    m_slots.removeAt(index);
    if (index < m_slotTimes.size())
        m_slotTimes.removeAt(index);
    savePage();
    emit pageChanged();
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
        const QString tool = stroke.value("tool").toString();
        const bool isHighlighter = (tool == "highlighter");
        static const QStringList knownShapes{"triangle", "rect", "circle", "heart", "star", "arrow"};
        const QString shape = stroke.value("shape").toString();
        const bool isShape = (tool == "shape" && knownShapes.contains(shape));
        QVariantMap kept;
        kept.insert("color", color.left(32));
        kept.insert("width", qBound(1.0, width, isHighlighter ? 48.0 : 24.0));
        if (isHighlighter) {
            kept.insert("tool", QStringLiteral("highlighter"));
        } else if (isShape) {
            kept.insert("tool", QStringLiteral("shape"));
            kept.insert("shape", shape);
        }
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
        const QJsonArray timeArray = page.value("slotTimes").toArray();
        for (int i = 0; i < slotArray.size(); ++i) {
            const QString label = i < timeArray.size() && !timeArray.at(i).toString().isEmpty()
                                      ? timeArray.at(i).toString()
                                      : QString("%1:00").arg(8 + i, 2, 10, QChar('0'));
            consider(day, "hour", label, slotArray.at(i).toString());
        }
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
    static const QStringList styles{"lined", "spiral", "kraft", "grid", "picture", "text"};
    return styles;
}
const QStringList &noteDecos() {
    static const QStringList decos{"none", "pin", "clip", "tape", "star", "bow"};
    return decos;
}
} // namespace

bool Backend::addNote(const QString &style, const QString &deco, const QString &libraryFile) {
    if (m_coverMode || m_notes.size() >= 30)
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

bool Backend::addTextBox(double x, double y) {
    if (m_coverMode || m_notes.size() >= 30)
        return false;
    QVariantMap note;
    note.insert("style", QStringLiteral("text"));
    note.insert("deco", QStringLiteral("none"));
    note.insert("x", qBound(0.05, x, 0.95));
    note.insert("y", qBound(0.05, y, 0.95));
    note.insert("w", 0.36);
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
    const double minW = note.value("style").toString() == "text" ? 0.08 : 0.15;
    const double maxW = note.value("style").toString() == "text" ? 0.95 : 0.90;
    note.insert("w", qBound(minW, width, maxW));
    m_notes[index] = note;
    savePage();
    emit notesChanged();
}

void Backend::rotateNote(int index, double angle) {
    if (index < 0 || index >= m_notes.size())
        return;
    QVariantMap note = m_notes.at(index).toMap();
    const double norm = normalizeAngle(angle);
    if (norm == 0.0)
        note.remove("r");
    else
        note.insert("r", norm);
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

int Backend::bringNoteToFront(int index) {
    if (index < 0 || index >= m_notes.size())
        return -1;
    const int top = m_notes.size() - 1;
    if (index == top)
        return top;
    m_notes.move(index, top);
    savePage();
    emit notesChanged();
    return top;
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

bool Backend::addImageAuto(const QUrl &source, double pageWidth, double pageHeight,
                           double textTop, double textBottom, double width) {
    const QString path = source.isLocalFile() ? source.toLocalFile() : source.toString();
    QImageReader reader(path);
    const QSize imgSize = reader.size();
    const double aspect = (imgSize.width() > 0 && imgSize.height() > 0)
                              ? double(imgSize.height()) / double(imgSize.width())
                              : 0.75;
    const double pw = pageWidth > 40.0 ? pageWidth : 520.0;
    const double ph = pageHeight > 40.0 ? pageHeight : 640.0;
    const double wFrac = qBound(0.12, width, 0.7);
    const double hFrac = qBound(0.08, (wFrac * pw * aspect) / ph, 0.65);

    struct Rect { double l, t, r, b; };
    auto overlapArea = [](const Rect &a, const Rect &b) {
        const double ox = qMax(0.0, qMin(a.r, b.r) - qMax(a.l, b.l));
        const double oy = qMax(0.0, qMin(a.b, b.b) - qMax(a.t, b.t));
        return ox * oy;
    };

    QList<Rect> existing;
    for (const QVariant &entry : m_images) {
        const QVariantMap img = entry.toMap();
        const double iw = img.value("w", 0.36).toDouble();
        const double ih = qBound(0.08, (iw * pw * 0.85) / ph, 0.7);
        const double ix = img.value("x", 0.5).toDouble();
        const double iy = img.value("y", 0.5).toDouble();
        existing << Rect{ix - iw / 2.0 - 0.02, iy - ih / 2.0 - 0.02,
                         ix + iw / 2.0 + 0.02, iy + ih / 2.0 + 0.02};
    }

    const bool hasText = textBottom > textTop + 4.0;
    const Rect textRect{0.02, qBound(0.0, textTop / ph, 1.0),
                        0.98, qBound(0.0, (textBottom + 14.0) / ph, 1.0)};

    const double minX = qMin(0.5, wFrac / 2.0 + 0.03);
    const double maxX = qMax(0.5, 1.0 - wFrac / 2.0 - 0.03);
    const double minY = qMin(0.5, hFrac / 2.0 + 0.03);
    const double maxY = qMax(0.5, 1.0 - hFrac / 2.0 - 0.03);

    double bestX = (minX + maxX) / 2.0;
    double bestY = hasText ? qBound(minY, textRect.b + hFrac / 2.0 + 0.02, maxY) : minY;
    double bestScore = 1e18;

    const int cols = 7;
    const int rows = 9;
    for (int r = 0; r < rows; ++r) {
        const double cy = rows == 1 ? minY : minY + (maxY - minY) * (double(r) / (rows - 1));
        for (int c = 0; c < cols; ++c) {
            const double cx = cols == 1 ? minX : minX + (maxX - minX) * (double(c) / (cols - 1));
            const Rect cand{cx - wFrac / 2.0, cy - hFrac / 2.0, cx + wFrac / 2.0, cy + hFrac / 2.0};
            double imgOverlap = 0.0;
            for (const Rect &ex : existing)
                imgOverlap += overlapArea(cand, ex);
            const double txtOverlap = hasText ? overlapArea(cand, textRect) : 0.0;
            // Strongly prefer zero overlap with text and existing pictures;
            // break ties by sitting neatly below text or in clean upper-right/left spots.
            const double tieBreak = (hasText ? (cand.t < textRect.b ? 0.02 : (cy - textRect.b) * 0.01)
                                             : (cy * 0.01 + cx * 0.004));
            const double score = txtOverlap * 100.0 + imgOverlap * 80.0 + tieBreak;
            if (score < bestScore) {
                bestScore = score;
                bestX = cx;
                bestY = cy;
            }
        }
    }

    return addImage(source, bestX, bestY, wFrac);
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

void Backend::rotateImage(int index, double angle) {
    if (index < 0 || index >= m_images.size())
        return;
    QVariantMap image = m_images.at(index).toMap();
    const double norm = normalizeAngle(angle);
    if (norm == 0.0)
        image.remove("r");
    else
        image.insert("r", norm);
    m_images[index] = image;
    savePage();
    emit imagesChanged();
}

void Backend::setImageFrame(int index, const QString &frame) {
    if (index < 0 || index >= m_images.size() || !knownImageFrames().contains(frame))
        return;
    QVariantMap image = m_images.at(index).toMap();
    if (frame == "none")
        image.remove("frame");
    else
        image.insert("frame", frame);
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
    const QStringList files = QDir(":/stickers").entryList({"*.svg", "*.png"}, QDir::Files, QDir::Name);
    for (const QString &file : files) {
        QVariantMap entry;
        entry.insert("name", QFileInfo(file).completeBaseName());
        entry.insert("file", file);
        entry.insert("pack", file.section('-', 0, 0));
        result << entry;
    }
    return result;
}

// Built-in stickers are bundled inside the binary: the page keeps its own copy,
// so it survives the app changing its packs.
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
    static const QRegularExpression valid("^[a-z]+-[0-9]{2,3}$");
    if (m_coverMode || !valid.match(name).hasMatch() || m_images.size() >= 30)
        return false;
    QString ext = ".svg";
    QString source = ":/stickers/" + name + ext;
    if (!QFile::exists(source)) {
        ext = ".png";
        source = ":/stickers/" + name + ext;
    }
    if (!QFile::exists(source))
        return false;
    QDir().mkpath(m_dataDirectory + "/images");
    const QString file = "images/" + QUuid::createUuid().toString(QUuid::WithoutBraces).left(12) + ext;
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
    persistTrackers();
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
        "^(notebooks/[a-z0-9-]{1,40}/)?((pages|cover|reminders|trackers)\\.json|images/[A-Za-z0-9-]+\\.(png|jpg|gif|webp|bmp|svg))$|^notebooks\\.json$|^stickers/[A-Za-z0-9-]+/[0-9]+\\.png$");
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
    persistTrackers();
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
    m_habitSheets.clear();
    m_yearlyEntries.clear();
    m_yearlyExtraPages.clear();
    m_habitSpread = 0;
    m_yearlySpread = 0;
    load();
    m_date = QDate::currentDate();
    if (m_date < coverYearStart() || m_date > coverYearEnd())
        m_date = coverYearStart();
    loadPage();
    const bool wasCover = m_coverMode;
    const bool wasFront = !m_frontSection.isEmpty();
    m_frontSection.clear();
    m_coverMode = true;
    if (!wasCover)
        emit coverModeChanged();
    if (wasFront)
        emit frontSectionChanged();
    emit dateChanged();
    emit coverChanged();
    emit remindersChanged();
    emit trackersChanged();
    ++m_revision;
    emit revisionChanged();
}

void Backend::say(const QString &text) {
    m_status = text;
    emit statusChanged();
}

void Backend::notify(const QString &title) {
#ifdef AJANDIST_HAS_DBUS
    if (!QDBusConnection::sessionBus().isConnected())
        return;
    QDBusMessage message = QDBusMessage::createMethodCall(
        "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
        "org.freedesktop.Notifications", "Notify");
    message << QString("ajandist") << quint32(0) << QString("ajandist")
            << tr("Reminder") << title << QStringList() << QVariantMap() << qint32(-1);
    QDBusConnection::sessionBus().call(message, QDBus::NoBlock);
#else
    Q_UNUSED(title);
#endif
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
    page.insert("slotTimes", QJsonArray::fromStringList(m_slotTimes));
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
    m_agendaStart = qBound(0, m_cover.value("agendaStart").toInt(8), 22);
    m_agendaEnd = qBound(m_agendaStart + 1, m_cover.value("agendaEnd").toInt(23), 23);
    m_agendaStep = (m_cover.value("agendaStep").toInt(60) == 30) ? 30 : 60;
    QFile reminders(m_dataDirectory + "/reminders.json");
    if (reminders.open(QIODevice::ReadOnly))
        m_reminders = QJsonDocument::fromJson(reminders.readAll()).array().toVariantList();
    QFile trackers(m_dataDirectory + "/trackers.json");
    if (trackers.open(QIODevice::ReadOnly)) {
        const QJsonObject obj = QJsonDocument::fromJson(trackers.readAll()).object();
        m_habitSheets = obj.value("habitSheets").toArray().toVariantList();
        m_yearlyEntries = obj.value("yearlyEntries").toObject().toVariantMap();
        m_yearlyExtraPages = obj.value("yearlyExtraPages").toArray().toVariantList();
    }
    ensureDefaultHabitSheets();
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

    const QJsonArray savedSlots = page.value("slots").toArray();
    const QJsonArray savedTimes = page.value("slotTimes").toArray();
    if (!savedTimes.isEmpty()) {
        m_slotTimes.clear();
        m_slots.clear();
        for (int i = 0; i < savedTimes.size() && m_slotTimes.size() < 48; ++i) {
            const QString norm = normalizeSlotTime(savedTimes.at(i).toString());
            if (norm.isEmpty())
                continue;
            m_slotTimes << norm;
            m_slots << (i < savedSlots.size() ? savedSlots.at(i).toString() : QString());
        }
    } else {
        m_slotTimes = buildSlotTimes(m_agendaStart, m_agendaEnd, m_agendaStep);
        m_slots = emptySlotsFor(m_slotTimes.size());
        // Legacy pages stored 08:00..20:00 without explicit slotTimes; map by hour.
        for (int i = 0; i < savedSlots.size(); ++i) {
            const QString text = savedSlots.at(i).toString();
            if (text.isEmpty())
                continue;
            const QString legacyTime = QString("%1:00").arg(8 + i, 2, 10, QChar('0'));
            const int idx = m_slotTimes.indexOf(legacyTime);
            if (idx >= 0) {
                m_slots[idx] = text;
            } else {
                int pos = 0;
                while (pos < m_slotTimes.size() && m_slotTimes.at(pos) < legacyTime)
                    ++pos;
                m_slotTimes.insert(pos, legacyTime);
                m_slots.insert(pos, text);
            }
        }
    }
    if (m_slotTimes.isEmpty()) {
        m_slotTimes = buildSlotTimes(m_agendaStart, m_agendaEnd, m_agendaStep);
        m_slots = emptySlotsFor(m_slotTimes.size());
    }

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
        const QString frame = image.value("frame").toString();
        if (knownImageFrames().contains(frame) && frame != "none")
            kept.insert("frame", frame);
        const double rot = normalizeAngle(image.value("r").toDouble(0.0));
        if (rot != 0.0)
            kept.insert("r", rot);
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
        const double minW = style == "text" ? 0.08 : 0.15;
        const double maxW = style == "text" ? 0.95 : 0.90;
        kept.insert("w", qBound(minW, note.value("w").toDouble(0.34), maxW));
        if (note.contains("r")) {
            const double rot = normalizeAngle(note.value("r").toDouble(0.0));
            if (rot != 0.0)
                kept.insert("r", rot);
        }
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

void Backend::persistTrackers() {
    QJsonObject obj;
    obj.insert("habitSheets", QJsonArray::fromVariantList(m_habitSheets));
    obj.insert("yearlyEntries", QJsonObject::fromVariantMap(m_yearlyEntries));
    obj.insert("yearlyExtraPages", QJsonArray::fromVariantList(m_yearlyExtraPages));
    QSaveFile file(m_dataDirectory + "/trackers.json");
    if (!file.open(QIODevice::WriteOnly))
        return;
    file.write(QJsonDocument(obj).toJson(QJsonDocument::Indented));
    file.commit();
}

void Backend::ensureDefaultHabitSheets() {
    if (!m_habitSheets.isEmpty())
        return;
    QVariantMap habit;
    habit.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    habit.insert("name", QString());
    habit.insert("color", "#e58a9e");
    QVariantMap sheet;
    sheet.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    sheet.insert("title", QString());
    sheet.insert("habits", QVariantList{habit});
    sheet.insert("marks", QVariantMap());
    m_habitSheets << sheet;
}

void Backend::setFrontSection(const QString &section) {
    const QString clean = (section == "habits" || section == "yearly") ? section : QString();
    if (clean == m_frontSection)
        return;
    const bool wasCover = m_coverMode;
    if (!clean.isEmpty() && wasCover) {
        m_coverMode = false;
        lockCoverYear();
    } else if (!clean.isEmpty()) {
        savePage();
    }
    m_frontSection = clean;
    if (!clean.isEmpty() && wasCover)
        emit coverModeChanged();
    emit frontSectionChanged();
    playPageSound();
}

void Backend::openFrontSection(const QString &section, int spreadIndex) {
    const QString clean = (section == "habits" || section == "yearly") ? section : QString();
    if (clean == "habits") {
        const int maxSpread = qMax(0, m_habitSheets.size() - 1);
        m_habitSpread = qBound(0, spreadIndex, maxSpread);
    } else if (clean == "yearly") {
        const int totalYearlyPages = 4 + m_yearlyExtraPages.size();
        const int maxSpread = qMax(0, (totalYearlyPages - 1) / 2);
        m_yearlySpread = qBound(0, spreadIndex, maxSpread);
    }
    const bool wasCover = m_coverMode;
    const bool sectionChanged = (clean != m_frontSection);
    if (!clean.isEmpty() && wasCover) {
        m_coverMode = false;
        lockCoverYear();
    } else if (!clean.isEmpty()) {
        savePage();
    }
    m_frontSection = clean;
    if (!clean.isEmpty() && wasCover)
        emit coverModeChanged();
    if (sectionChanged)
        emit frontSectionChanged();
    emit trackersChanged();
    playPageSound();
}

void Backend::setHabitSpread(int spread) {
    const int maxSpread = qMax(0, m_habitSheets.size() - 1);
    const int clamped = qBound(0, spread, maxSpread);
    if (clamped == m_habitSpread)
        return;
    m_habitSpread = clamped;
    emit trackersChanged();
    playPageSound();
}

void Backend::setYearlySpread(int spread) {
    const int totalYearlyPages = 4 + m_yearlyExtraPages.size();
    const int maxSpread = qMax(0, (totalYearlyPages - 1) / 2);
    const int clamped = qBound(0, spread, maxSpread);
    if (clamped == m_yearlySpread)
        return;
    m_yearlySpread = clamped;
    emit trackersChanged();
    playPageSound();
}

int Backend::addHabitSheet() {
    if (m_habitSheets.size() >= 12)
        return m_habitSheets.size() - 1;
    static const QStringList palette{"#e58a9e", "#ebd057", "#84c99b", "#7ab3e6", "#b89ae8", "#f0a476"};
    const QString color = palette.at(m_habitSheets.size() % palette.size());
    QVariantMap habit;
    habit.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    habit.insert("name", QString());
    habit.insert("color", color);
    QVariantMap sheet;
    sheet.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    sheet.insert("title", QString());
    sheet.insert("habits", QVariantList{habit});
    sheet.insert("marks", QVariantMap());
    m_habitSheets << sheet;
    const int newIdx = m_habitSheets.size() - 1;
    m_habitSpread = newIdx;
    persistTrackers();
    emit trackersChanged();
    playPageSound();
    return newIdx;
}

void Backend::removeHabitSheet(int sheetIndex) {
    if (sheetIndex < 1 || sheetIndex >= m_habitSheets.size())
        return;
    m_habitSheets.removeAt(sheetIndex);
    const int maxSpread = qMax(0, m_habitSheets.size() - 1);
    if (m_habitSpread > maxSpread)
        m_habitSpread = maxSpread;
    persistTrackers();
    emit trackersChanged();
}

void Backend::setHabitSheetTitle(int sheetIndex, const QString &title) {
    if (sheetIndex < 0 || sheetIndex >= m_habitSheets.size())
        return;
    QVariantMap sheet = m_habitSheets.at(sheetIndex).toMap();
    const QString clean = title.trimmed().left(80);
    if (sheet.value("title").toString() == clean)
        return;
    sheet.insert("title", clean);
    m_habitSheets[sheetIndex] = sheet;
    persistTrackers();
    emit trackersChanged();
}

void Backend::addHabitLegend(int sheetIndex, const QString &name, const QString &color) {
    if (sheetIndex < 0 || sheetIndex >= m_habitSheets.size())
        return;
    QVariantMap sheet = m_habitSheets.at(sheetIndex).toMap();
    QVariantList habits = sheet.value("habits").toList();
    if (habits.size() >= 10)
        return;
    static const QStringList palette{"#e58a9e", "#ebd057", "#84c99b", "#7ab3e6", "#b89ae8", "#f0a476", "#d98880", "#76c7c0"};
    const QString validColor = (color.length() == 7 && color.startsWith('#') && QColor::isValidColorName(color))
                                   ? color
                                   : palette.at(habits.size() % palette.size());
    QVariantMap item;
    item.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    item.insert("name", name.trimmed().left(60));
    item.insert("color", validColor);
    habits << item;
    sheet.insert("habits", habits);
    m_habitSheets[sheetIndex] = sheet;
    persistTrackers();
    emit trackersChanged();
}

void Backend::updateHabitLegend(int sheetIndex, int habitIndex,
                                const QString &name, const QString &color) {
    if (sheetIndex < 0 || sheetIndex >= m_habitSheets.size())
        return;
    QVariantMap sheet = m_habitSheets.at(sheetIndex).toMap();
    QVariantList habits = sheet.value("habits").toList();
    if (habitIndex < 0 || habitIndex >= habits.size())
        return;
    QVariantMap item = habits.at(habitIndex).toMap();
    const QString oldColor = item.value("color").toString();
    const QString cleanName = name.left(60);
    const QString cleanColor = (color.length() == 7 && color.startsWith('#') && QColor::isValidColorName(color))
                                   ? color
                                   : oldColor;
    if (item.value("name").toString() == cleanName && oldColor == cleanColor)
        return;
    item.insert("name", cleanName);
    item.insert("color", cleanColor);
    habits[habitIndex] = item;
    // Recolor existing marks (both solo string and multi-habit arrays) on this sheet.
    if (oldColor != cleanColor && !oldColor.isEmpty()) {
        QVariantMap marks = sheet.value("marks").toMap();
        for (auto it = marks.begin(); it != marks.end(); ++it) {
            if (it.value().typeId() == QMetaType::QVariantList) {
                QVariantList cols = it.value().toList();
                bool changed = false;
                for (int i = 0; i < cols.size(); ++i) {
                    if (cols.at(i).toString().compare(oldColor, Qt::CaseInsensitive) == 0) {
                        cols[i] = cleanColor;
                        changed = true;
                    }
                }
                if (changed)
                    it.value() = cols;
            } else if (it.value().toString().compare(oldColor, Qt::CaseInsensitive) == 0) {
                it.value() = cleanColor;
            }
        }
        sheet.insert("marks", marks);
    }
    sheet.insert("habits", habits);
    m_habitSheets[sheetIndex] = sheet;
    persistTrackers();
    emit trackersChanged();
}

void Backend::removeHabitLegend(int sheetIndex, int habitIndex) {
    if (sheetIndex < 0 || sheetIndex >= m_habitSheets.size())
        return;
    QVariantMap sheet = m_habitSheets.at(sheetIndex).toMap();
    QVariantList habits = sheet.value("habits").toList();
    if (habits.size() <= 1 || habitIndex < 0 || habitIndex >= habits.size())
        return;
    habits.removeAt(habitIndex);
    sheet.insert("habits", habits);
    m_habitSheets[sheetIndex] = sheet;
    persistTrackers();
    emit trackersChanged();
}

void Backend::toggleHabitMark(int sheetIndex, int month, int day, const QString &color) {
    if (sheetIndex < 0 || sheetIndex >= m_habitSheets.size())
        return;
    if (month < 1 || month > 12 || day < 1 || day > daysInCoverMonth(month))
        return;
    if (color.length() != 7 || !color.startsWith('#') || !QColor::isValidColorName(color))
        return;
    QVariantMap sheet = m_habitSheets.at(sheetIndex).toMap();
    QVariantMap marks = sheet.value("marks").toMap();
    const QString key = QString("%1-%2").arg(month, 2, 10, QChar('0')).arg(day, 2, 10, QChar('0'));

    QStringList existing;
    if (marks.contains(key)) {
        const QVariant val = marks.value(key);
        if (val.typeId() == QMetaType::QVariantList) {
            for (const QVariant &v : val.toList()) {
                const QString c = v.toString();
                if (!c.isEmpty())
                    existing << c;
            }
        } else {
            const QString c = val.toString();
            if (!c.isEmpty())
                existing << c;
        }
    }

    int found = -1;
    for (int i = 0; i < existing.size(); ++i) {
        if (existing.at(i).compare(color, Qt::CaseInsensitive) == 0) {
            found = i;
            break;
        }
    }
    if (found >= 0)
        existing.removeAt(found);
    else
        existing << color;

    if (existing.isEmpty()) {
        marks.remove(key);
    } else if (existing.size() == 1) {
        marks.insert(key, existing.first());
    } else {
        QVariantList list;
        for (const QString &c : existing)
            list << c;
        marks.insert(key, list);
    }
    sheet.insert("marks", marks);
    m_habitSheets[sheetIndex] = sheet;
    persistTrackers();
    emit trackersChanged();
}

void Backend::setYearlyText(int month, int day, const QString &text) {
    if (month < 1 || month > 12 || day < 1 || day > daysInCoverMonth(month))
        return;
    const QString key = QString("%1-%2").arg(month, 2, 10, QChar('0')).arg(day, 2, 10, QChar('0'));
    QVariantMap entry = m_yearlyEntries.value(key).toMap();
    const QString clean = text.left(180);
    if (entry.value("text").toString() == clean)
        return;
    if (clean.isEmpty() && entry.value("color").toString().isEmpty()) {
        m_yearlyEntries.remove(key);
    } else {
        entry.insert("text", clean);
        m_yearlyEntries.insert(key, entry);
    }
    persistTrackers();
    emit trackersChanged();
}

void Backend::setYearlyColor(int month, int day, const QString &color) {
    if (month < 1 || month > 12 || day < 1 || day > daysInCoverMonth(month))
        return;
    const QString clean = (color.length() == 7 && color.startsWith('#') && QColor::isValidColorName(color))
                              ? color
                              : QString();
    const QString key = QString("%1-%2").arg(month, 2, 10, QChar('0')).arg(day, 2, 10, QChar('0'));
    QVariantMap entry = m_yearlyEntries.value(key).toMap();
    if (entry.value("color").toString() == clean)
        return;
    if (clean.isEmpty() && entry.value("text").toString().isEmpty()) {
        m_yearlyEntries.remove(key);
    } else {
        if (clean.isEmpty())
            entry.remove("color");
        else
            entry.insert("color", clean);
        m_yearlyEntries.insert(key, entry);
    }
    persistTrackers();
    emit trackersChanged();
}

int Backend::addYearlyExtraPage() {
    if (m_yearlyExtraPages.size() >= 8)
        return m_yearlyExtraPages.size() - 1;
    QVariantMap page;
    page.insert("id", QUuid::createUuid().toString(QUuid::WithoutBraces));
    page.insert("title", QString());
    page.insert("rows", QVariantList());
    m_yearlyExtraPages << page;
    const int extraIdx = m_yearlyExtraPages.size() - 1;
    // Base yearly spreads are 0 (Jan-Jun, pages 0-1) and 1 (Jul-Dec, pages 2-3); extra pages start at page 4 (spread 2).
    m_yearlySpread = (4 + extraIdx) / 2;
    persistTrackers();
    emit trackersChanged();
    playPageSound();
    return extraIdx;
}

void Backend::removeYearlyExtraPage(int extraIndex) {
    if (extraIndex < 0 || extraIndex >= m_yearlyExtraPages.size())
        return;
    m_yearlyExtraPages.removeAt(extraIndex);
    const int totalPages = 4 + m_yearlyExtraPages.size();
    const int maxSpread = qMax(0, (totalPages - 1) / 2);
    if (m_yearlySpread > maxSpread)
        m_yearlySpread = maxSpread;
    persistTrackers();
    emit trackersChanged();
}

void Backend::setYearlyExtraTitle(int extraIndex, const QString &title) {
    if (extraIndex < 0 || extraIndex >= m_yearlyExtraPages.size())
        return;
    QVariantMap page = m_yearlyExtraPages.at(extraIndex).toMap();
    const QString clean = title.left(80);
    if (page.value("title").toString() == clean)
        return;
    page.insert("title", clean);
    m_yearlyExtraPages[extraIndex] = page;
    persistTrackers();
    emit trackersChanged();
}

void Backend::setYearlyExtraRow(int extraIndex, int rowIndex,
                                const QString &label, const QString &text,
                                const QString &color) {
    if (extraIndex < 0 || extraIndex >= m_yearlyExtraPages.size() || rowIndex < 0 || rowIndex >= 31)
        return;
    QVariantMap page = m_yearlyExtraPages.at(extraIndex).toMap();
    QVariantList rows = page.value("rows").toList();
    while (rows.size() <= rowIndex)
        rows << QVariantMap();
    QVariantMap row = rows.at(rowIndex).toMap();
    const QString cleanLabel = label.left(20);
    const QString cleanText = text.left(200);
    const QString cleanColor = (color.length() == 7 && color.startsWith('#') && QColor::isValidColorName(color))
                                   ? color
                                   : QString();
    if (row.value("label").toString() == cleanLabel
        && row.value("text").toString() == cleanText
        && row.value("color").toString() == cleanColor)
        return;
    row.insert("label", cleanLabel);
    row.insert("text", cleanText);
    if (cleanColor.isEmpty())
        row.remove("color");
    else
        row.insert("color", cleanColor);
    rows[rowIndex] = row;
    page.insert("rows", rows);
    m_yearlyExtraPages[extraIndex] = page;
    persistTrackers();
    emit trackersChanged();
}

int Backend::daysInCoverMonth(int month) const {
    return daysInYearMonth(coverYearStart().year(), month);
}

int Backend::weekdayOfCoverDate(int month, int day) const {
    return weekdayOfDate(coverYearStart().year(), month, day);
}

int Backend::daysInYearMonth(int year, int month) const {
    if (month < 1 || month > 12)
        return 31;
    const int y = (year >= 1900 && year <= 9999) ? year : coverYearStart().year();
    return QDate(y, month, 1).daysInMonth();
}

int Backend::weekdayOfDate(int year, int month, int day) const {
    if (month < 1 || month > 12)
        return 1;
    const int y = (year >= 1900 && year <= 9999) ? year : coverYearStart().year();
    const QDate d(y, month, day);
    return d.isValid() ? d.dayOfWeek() : 1;
}
